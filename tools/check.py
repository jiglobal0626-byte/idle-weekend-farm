"""Run Godot checks once; retain full logs and print bounded results."""
import argparse
import os
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
logs = root / "build" / "checks"
logs.mkdir(parents=True, exist_ok=True)
env = os.environ.copy()
for key, folder in (("XDG_DATA_HOME", "data"), ("XDG_CONFIG_HOME", "config"), ("XDG_CACHE_HOME", "cache")):
    env.setdefault(key, str(logs / folder))
steps = [
    ("import", ["--editor", "--import", "--quit"]),
    ("system", ["--script", "res://tests/farm_test.gd"]),
    ("orders", ["--script", "res://tests/orders_test.gd"]),
    ("automation", ["--script", "res://tests/automation_test.gd"]),
    ("play", ["--script", "res://tests/playtest.gd", "--", "--dev"]),
]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("scope", nargs="?", choices=["all", "import", "system", "orders", "automation", "play"], default="all")
scope = parser.parse_args().scope
for name, args in steps:
    if scope != "all" and name != scope:
        continue
    path = logs / (name + ".log")
    try:
        with path.open("w") as output:
            result = subprocess.run(["godot", "--headless", "--path", str(root), *args], cwd=root, env=env, stdout=output, stderr=subprocess.STDOUT, timeout=120)
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f"FAIL {name}: {error}; log: {path}")
        sys.exit(1)
    text = path.read_text(errors="replace")
    errors = [line for line in text.splitlines() if "ERROR:" in line or line.startswith("FAIL ")]
    if result.returncode or errors:
        print(f"FAIL {name} (exit {result.returncode}); log: {path}")
        print("\n".join(text.splitlines()[-25:]))
        sys.exit(1)
    summary = next((line for line in text.splitlines() if "checks," in line), "completed")
    print(f"PASS {name}: {summary}")
