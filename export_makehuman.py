"""Export a fully dressed MakeHuman/MPFB character with CharacterCreator's free exporter.
No Fal, no paid API or account. Source is pinned. Keep existing game asset if export fails.
"""
import json, os, shutil, struct, subprocess, tempfile, threading, functools
from pathlib import Path
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler

ROOT=Path(__file__).resolve().parent
DEST=ROOT/"assets/urban/hero_makehuman.glb"
PIN="e41b9b4368fe923ea2d83e4e635b898ce233d815"
DEST.parent.mkdir(parents=True,exist_ok=True)

def validate(path):
    data=path.read_bytes()
    if len(data)<24 or len(data)>30_000_000 or data[:4]!=b"glTF":
        raise ValueError("invalid or oversized GLB")
    v,total,n,kind=struct.unpack_from("<4I",data,4)
    if v!=2 or total!=len(data) or kind!=0x4E4F534A:
        raise ValueError("invalid GLB header")
    doc=json.loads(data[20:20+n])
    names={a.get("name","").lower() for a in doc.get("animations",[])}
    if not {"idle","walk","run"}.issubset(names) or not doc.get("skins"):
        raise ValueError("missing rig/locomotion: "+str(names))
    cc=doc.get("extras",{}).get("characterCreator",{})
    settings=cc.get("settings",{})
    if settings.get("sex")!="male" or not {"hoodie","jeans","shoes"}.issubset(set(settings.get("outfit",[]))):
        raise ValueError("incorrect exported character/outfit")
    meshes=" ".join(x.get("name","") for x in doc.get("meshes",[])).lower()
    if not all(x in meshes for x in ("hoodie","jeans","shoes")):
        raise ValueError("clothing meshes not found")
    if len(doc.get("images",[]))<3:
        raise ValueError("missing surface textures")
    # Use the authored in-place velocity, not a guessed stride distance.
    speeds={}
    for a in doc.get("animations",[]):
        name=a.get("name","").lower()
        if name in ("walk","run"):
            speed=float(a.get("extras",{}).get("rootMotion",{}).get("speed",0))
            if not 0.3<=speed<=8.0:
                raise ValueError("invalid rootMotion speed "+name+": "+str(speed))
            speeds[name]=speed
    if set(speeds)!={"walk","run"} or speeds["run"]<=speeds["walk"]:
        raise ValueError("missing locomotion metadata")
    (ROOT/"scripts/hero_motion_data.gd").write_text("extends RefCounted\nconst WALK_SPEED:float="+str(speeds["walk"])+"\nconst RUN_SPEED:float="+str(speeds["run"])+"\n")
    print("MAKEHUMAN_MOTION_SPEEDS",speeds,flush=True)
    print("MAKEHUMAN_EXPORT_OK",len(data),"clips",sorted(names),"outfit",settings["outfit"],"images",len(doc.get("images",[])),flush=True)

class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self,*args): pass

try:
    if DEST.exists():
        validate(DEST)
    else:
        with tempfile.TemporaryDirectory(prefix="echo-mpfb-") as td:
            work=Path(td)
            src=work/"src"
            subprocess.run(["git","init",str(src)],check=True,timeout=30)
            subprocess.run(["git","-C",str(src),"fetch","--depth=1","https://github.com/kblood/CharacterCreator.git",PIN],check=True,timeout=120)
            subprocess.run(["git","-C",str(src),"checkout","--detach","FETCH_HEAD"],check=True,timeout=60)
            if subprocess.check_output(["git","-C",str(src),"rev-parse","HEAD"],text=True).strip()!=PIN:
                raise ValueError("unexpected source revision")
            site=src/"web"
            for p in (src/"output").iterdir():
                if p.is_file():
                    dest=site/p.name
                    if not dest.exists(): shutil.copyfile(p,dest)
            for name in ("base_body.glb","clothing_hoodie.glb","clothing_jeans.glb","clothing_shoes.glb","hair_short02.glb"):
                if not (site/name).is_file() or (site/name).stat().st_size<10000:
                    raise ValueError("missing build asset "+name)
            # Pinned open-source build dependencies, used only in this temporary directory.
            subprocess.run(["npm","install","--prefix",str(work),"--no-audit","--no-fund","--ignore-scripts","playwright-core@1.49.0","@sparticuz/chromium@131.0.1","three@0.170.0"],check=True,timeout=180)
            (site/"vendor").mkdir(exist_ok=True)
            (site/"vendor"/"three").symlink_to(work/"node_modules/three",target_is_directory=True)
            index=site/"index.html"
            index.write_text(index.read_text().replace("https://cdn.jsdelivr.net/npm/three@0.170.0/","./vendor/three/"))
            shutil.copyfile(ROOT/"export_makehuman.cjs",work/"export.cjs")
            server=ThreadingHTTPServer(("127.0.0.1",0),functools.partial(QuietHandler,directory=str(site)))
            threading.Thread(target=server.serve_forever,daemon=True).start()
            target=work/"hero.glb"
            try:
                # The isolated renderer receives only a minimal environment, not app credentials.
                safe_env={k:v for k,v in os.environ.items() if k in ("PATH","HOME","TMPDIR","LANG","LC_ALL","LD_LIBRARY_PATH")}
                subprocess.run(["node",str(work/"export.cjs"),f"http://127.0.0.1:{server.server_port}",str(target)],check=True,timeout=180,env=safe_env)
                validate(target)
                shutil.copyfile(target,DEST)
            finally:
                server.shutdown()
                server.server_close()
except Exception as exc:
    DEST.unlink(missing_ok=True)
    print("MAKEHUMAN_EXPORT_FAILED",repr(exc),flush=True)
    raise SystemExit("Required MakeHuman export failed; leave previous deployment live")
