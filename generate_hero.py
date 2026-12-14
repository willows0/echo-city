"""Retarget the existing male hoodie character using pinned Ara3D.
Only idle/walk/run clips, no props or weapons. Preserve prior hero on failure.
"""
import json, struct, subprocess, tempfile, shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parent
DEST=ROOT/"assets"/"urban"/"hero_hoodie_mocap.glb"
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
            source=DEST.parent/"hero.glb"
            if not source.is_file():
                raise RuntimeError("Hoodie source missing")
            output=out/"retarget"
            subprocess.run(["npx","--yes","ara3d@0.28.0","export","--model",str(source),"--formats","glb","--animations","idle,walk,run","--out",str(output)],check=True,timeout=180)
            models=list(output.rglob("*.glb"))
            if len(models)!=1:
                raise ValueError("expected exactly one character GLB")
            validate(models[0])
            shutil.copyfile(models[0],DEST)
            print("HERO_HOODIE_RETARGET_OK",flush=True)
except Exception as exc:
    DEST.unlink(missing_ok=True)
    print("HERO_REAL_FALLBACK",str(exc),flush=True)
