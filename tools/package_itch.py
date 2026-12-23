"""Package a Godot Web export for itch.io without embedding credentials."""
import argparse
import json
import re
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

parser = argparse.ArgumentParser()
parser.add_argument("export_directory", type=Path)
parser.add_argument("output_zip", type=Path)
args = parser.parse_args()
root = args.export_directory.resolve()
html = (root / "index.html").read_text()
match = re.search(r"const GODOT_CONFIG = (\{[^\n]+\});", html)
if not match:
    raise SystemExit("Godot Web configuration missing")
config = json.loads(match[1])
if config.get("variant/thread_support") or "const GODOT_THREADS_ENABLED = true" in html:
    raise SystemExit("Use the single-threaded Web export")
for name, size in config["fileSizes"].items():
    file = root / name
    if not file.is_file() or file.stat().st_size != size:
        raise SystemExit(f"Export asset missing or mismatched: {name}")
files = sorted(path for path in root.iterdir() if path.is_file())
if len(files) > 1000 or sum(p.stat().st_size for p in files) > 500_000_000:
    raise SystemExit("itch.io archive limit exceeded")
if any(p.stat().st_size > 200_000_000 for p in files):
    raise SystemExit("itch.io single-file limit exceeded")
args.output_zip.parent.mkdir(parents=True, exist_ok=True)
with ZipFile(args.output_zip, "w", ZIP_DEFLATED) as archive:
    for file in files:
        archive.write(file, file.name)
with ZipFile(args.output_zip) as archive:
    if archive.testzip() is not None or "index.html" not in archive.namelist():
        raise SystemExit("Archive validation failed")
print(f"Validated {len(files)} files for itch.io: {args.output_zip}")
