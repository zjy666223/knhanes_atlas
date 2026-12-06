"""Write site/app.json from src/ in the Shinylive application format (no model fitting)."""
from pathlib import Path
import base64
import json

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "src"
files = []
for path in sorted(p for p in SRC.rglob("*") if p.is_file() and not p.name.startswith(".")):
    name = path.relative_to(SRC).as_posix()
    data = path.read_bytes()
    try:
        files.append({"name": name, "content": data.decode("utf-8"), "type": "text"})
    except UnicodeDecodeError:
        files.append({"name": name, "content": base64.b64encode(data).decode(), "type": "binary"})
files.sort(key=lambda f: (f["name"] != "app.R", f["name"]))
(ROOT / "site/app.json").write_text(json.dumps(files, ensure_ascii=False))
print("app.json:", [f["name"] for f in files])
