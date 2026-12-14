"""Fetch selected CC0 ambientCG 1K material maps for import at build time."""
from pathlib import Path
import tempfile, subprocess, zipfile
ROOT=Path(__file__).resolve().parent
DEST=ROOT/"assets"/"surfaces"
DEST.mkdir(parents=True,exist_ok=True)
for key, asset in (("asphalt","Asphalt001"),("paving","PavingStones011"),("stone","Concrete012")):
    with tempfile.TemporaryDirectory() as td:
        archive=Path(td)/"material.zip"
        try:
            subprocess.run(["curl","-fL","--retry","1","--connect-timeout","12","--max-time","60","-o",str(archive),"https://ambientcg.com/get?file="+asset+"_1K-JPG.zip"],check=True)
            with zipfile.ZipFile(archive) as z:
                for kind in ("Color","NormalGL","Roughness"):
                    matches=[n for n in z.namelist() if n.lower().endswith("_"+kind.lower()+".jpg")]
                    if not matches: raise ValueError("missing "+kind)
                    data=z.read(matches[0])
                    if not data.startswith(b"\xff\xd8"): raise ValueError("invalid JPEG")
                    (DEST/(key+"_"+kind.lower()+".jpg")).write_bytes(data)
            print("SURFACE_OK",key,flush=True)
        except Exception as exc:
            for file in DEST.glob(key+"_*.jpg"): file.unlink()
            print("SURFACE_FALLBACK",key,str(exc),flush=True)
