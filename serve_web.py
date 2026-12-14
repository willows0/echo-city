"""Serve the exported game with correct WebAssembly MIME types."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path

class GameHandler(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map, ".wasm": "application/wasm", ".pck": "application/octet-stream", ".js": "application/javascript"}
    def end_headers(self):
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

root = Path(__file__).resolve().parent / "web-build"
if not (root / "index.html").is_file():
    raise SystemExit("Game export missing; run python build_web.py")
ThreadingHTTPServer(("0.0.0.0", int(os.environ.get("PORT", "10000"))), partial(GameHandler, directory=str(root))).serve_forever()
