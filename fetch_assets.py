"""Fetch selected civilian CC BY 4.0 GLB assets for Godot import.
No runtime network dependency. See ASSET_CREDITS.md.
"""
import json, struct, subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parent
DEST=ROOT/"assets"/"urban"
DEST.mkdir(parents=True,exist_ok=True)
ASSETS={
 "sedan": "https://models.vinish.dev/realistic-cars/executive-sedan.glb",
 "hatch": "https://models.vinish.dev/realistic-cars/hot-hatchback.glb",
 "street_tree": "https://models.vinish.dev/trees/young-staked-tree.glb",
 "hero": "https://vinish-models.pages.dev/casual-people/man-in-hoodie.glb",
 "nora": "https://vinish-models.pages.dev/casual-people/woman-in-denim-jacket.glb",
 "elia": "https://vinish-models.pages.dev/casual-people/older-man-in-cardigan.glb",
 "block1": "https://models.vinish.dev/city-kit/apartment-block-01.glb",
 "block2": "https://models.vinish.dev/city-kit/apartment-block-02.glb",
 "hydrant": "https://models.vinish.dev/city-kit/fire-hydrant.glb",
}
def inspect(path, name):
    data=path.read_bytes()
    if len(data)<24 or data[:4]!=b"glTF":
        raise ValueError("not a binary glTF")
    version,total,size,kind=struct.unpack_from("<4I",data,4)
    if version!=2 or total!=len(data) or kind!=0x4E4F534A:
        raise ValueError("invalid GLB header")
    doc=json.loads(data[20:20+size])
    if not doc.get("meshes"):
        raise ValueError("missing meshes")
    if name in ("hero","nora","elia"):
        names={a.get("name","").lower() for a in doc.get("animations",[])}
        if not doc.get("skins") or not {"idle","walk","run"}.issubset(names):
            raise ValueError("missing expected rig or locomotion clips: "+str(names))
    print("ASSET_OK", name, len(data), flush=True)
for name,url in ASSETS.items():
    dest=DEST/(name+".glb")
    tmp=DEST/(name+".tmp")
    try:
        if not dest.exists():
            subprocess.run(["curl","-fL","--retry","2","--connect-timeout","10","--max-time","60","-o",str(tmp),url],check=True)
            inspect(tmp,name)
            tmp.replace(dest)
        else:
            inspect(dest,name)
    except Exception as exc:
        tmp.unlink(missing_ok=True)
        dest.unlink(missing_ok=True)
        print("ASSET_FALLBACK",name,str(exc),flush=True)
