"""Download pinned official Godot 4.4.1 binaries, validate the project, export Web."""
from pathlib import Path
import os, shutil, subprocess, tempfile, zipfile, sys

ROOT = Path(__file__).resolve().parent
VERSION = "4.4.1-stable"
NAME = "Godot_v" + VERSION
BASE = "https://github.com/godotengine/godot-builds/releases/download/" + VERSION + "/"

def download(url, dest):
    subprocess.run(["curl", "--fail", "--location", "--retry", "3", "--connect-timeout", "20", "--output", str(dest), url], check=True)

def godot_run(binary, *args):
    p = subprocess.run([str(binary), "--headless", "--path", str(ROOT), *args], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(p.stdout, flush=True)
    if p.returncode or "SCRIPT ERROR:" in p.stdout or "Parse Error:" in p.stdout or "ERROR: Failed to load script" in p.stdout or "ECHO_MOTION_FAIL" in p.stdout:
        raise SystemExit("Godot validation/export failed")

subprocess.run([sys.executable, str(ROOT / "fetch_assets.py")], check=True)
subprocess.run([sys.executable, str(ROOT / "fetch_surfaces.py")], check=True)
subprocess.run([sys.executable, str(ROOT / "export_makehuman.py")], check=True)

with tempfile.TemporaryDirectory() as td:
    tmp = Path(td)
    binary = tmp / (NAME + "_linux.x86_64")
    archive = tmp / "editor.zip"
    download(BASE + NAME + "_linux.x86_64.zip", archive)
    with zipfile.ZipFile(archive) as z:
        z.extract(binary.name, tmp)
    binary.chmod(0o755)
    templates = Path(os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))) / "godot/export_templates/4.4.1.stable"
    templates.mkdir(parents=True, exist_ok=True)
    if not (templates / "web_nothreads_release.zip").exists():
        download(BASE + NAME + "_export_templates.tpz", tmp / "templates.tpz")
        with zipfile.ZipFile(tmp / "templates.tpz") as z:
            for name in z.namelist():
                leaf = Path(name).name
                if leaf in ("web_nothreads_release.zip", "web_nothreads_debug.zip", "version.txt"):
                    with z.open(name) as src, (templates / leaf).open("wb") as dst:
                        shutil.copyfileobj(src, dst)
    if not (templates / "web_nothreads_release.zip").is_file():
        raise SystemExit("Missing Web release template")
    out = ROOT / "web-build"
    out.mkdir(exist_ok=True)
    # Import resources and execute a short headless smoke test before export.
    godot_run(binary, "--editor", "--import")
    # Dynamically loaded 3D images are not always detected by the importer.
    # Explicit mipmaps and normal-map import reduce aliasing and preserve detail.
    import re
    changed = False
    for p in (ROOT / "assets" / "surfaces").glob("*.jpg.import"):
        source = p.read_text()
        updated = re.sub(r"(?m)^mipmaps/generate=.*$", "mipmaps/generate=true", source)
        if "_normalgl.jpg" in p.name:
            updated = re.sub(r"(?m)^compress/normal_map=.*$", "compress/normal_map=1", updated)
        if source != updated:
            p.write_text(updated)
            changed = True
    if changed:
        godot_run(binary, "--editor", "--import")
    godot_run(binary, "--quit-after", "30")
    godot_run(binary, "--script", "res://scripts/smoke_motion.gd")
    godot_run(binary, "--export-release", "Web", str(out / "index.html"))
    for name in ("index.html", "index.wasm", "index.pck", "index.js"):
        if not (out / name).is_file():
            raise SystemExit("Missing export: " + name)
    # Publish a separate candidate review without changing the playable protagonist.
    subprocess.run([sys.executable, str(ROOT / "scan_preview.py")], check=True)
    print("Echo City Web export complete", flush=True)
