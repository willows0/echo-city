"""Optional realistic civilian protagonist, generated at build time with pinned Ara3D.
Only idle/walk/run clips, no props or weapons. Preserve prior hero on failure.
"""
import json, struct, subprocess, tempfile, shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parent
DEST=ROOT/"assets"/"urban"/"hero_real.glb"
DEST.parent.mkdir(parents=True,exist_ok=True)
def validate(path):
    data=path.read_bytes()
    if len(data)>45_000_000 or len(data)<24 or data[:4]!=b"glTF":
        raise ValueError("invalid or oversized GLB")
    v,total,n,kind=struct.unpack_from("<4I",data,4)
    if v!=2 or total!=len(data) or kind!=0x4E4F534A:
        raise ValueError("invalid header")
    doc=json.loads(data[20:20+n])
    clips={a.get("name","").split("/")[-1].lower().removesuffix("_loop") for a in doc.get("animations",[])}
    if not doc.get("skins") or not doc.get("meshes") or not {"idle","walk","run"}.issubset(clips):
        raise ValueError("missing locomotion clips: "+str(clips))
    if any(any(word in m.get("name","").lower() for word in ("rifle","pistol","grenade","sword","weapon","knife")) for m in doc.get("meshes",[])):
        raise ValueError("unexpected weapon mesh")
    if len(clips-{"idle","walk","run","reset"})>0:
        raise ValueError("unexpected animations "+str(clips))
    print("HERO_REAL_OK",len(data),sorted(clips),flush=True)
try:
    if DEST.exists():
        validate(DEST)
    else:
        if not shutil.which("npx"):
            raise RuntimeError("Node/npx is unavailable")
        with tempfile.TemporaryDirectory() as td:
            out=Path(td)
            config=out/"hero.json"
            config.write_text(json.dumps({"kind":"ara-character","version":1,"preset":"The Adventurer","params":{"name":"Echo City - civilian explorer","ageYears":32,"gender":0,"muscle":0.40,"weight":0.46,"proportions":0.50,"attractiveness":0.45,"makeup":0.10,"outfit":"female_casualsuit01","top":"none","jacket":"none","bottom":"none","shoes":"sneakers","hat":"none","accessories":[],"weapon":"none","carry":"none","rig":"game","faceBones":True}}))
            for detail in ("high","medium"):
                try:
                    output=out/detail
                    subprocess.run(["npx","--yes","ara3d@0.28.0","export","--params",str(config),"--detail",detail,"--formats","glb","--animations","idle,walk,run","--out",str(output)],check=True,timeout=180)
                    models=list(output.rglob("*.glb"))
                    if len(models)!=1:
                        raise ValueError("expected exactly one character GLB")
                    validate(models[0])
                    shutil.copyfile(models[0],DEST)
                    print("HERO_DETAIL",detail,flush=True)
                    break
                except Exception as exc:
                    print("HERO_DETAIL_FAILED",detail,str(exc),flush=True)
            if not DEST.exists():
                raise RuntimeError("Both detail levels failed")
except Exception as exc:
    DEST.unlink(missing_ok=True)
    print("HERO_REAL_FALLBACK",str(exc),flush=True)
