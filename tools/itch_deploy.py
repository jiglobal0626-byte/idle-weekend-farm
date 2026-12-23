"""Resolve the authorized itch.io project and verify a Butler publication."""
import argparse
import json
import os
from pathlib import Path
import re
import sys
import time
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode, urlsplit
from urllib.request import Request, urlopen

SLUG = "idle-weekend-farm"


def select_project(games, configured_target=""):
    matches = []
    for game in games:
        if not isinstance(game, dict):
            continue
        parsed = urlsplit(game.get("url", ""))
        host = parsed.hostname or ""
        if parsed.scheme not in ("http", "https") or not re.fullmatch(r"[a-z0-9-]+\.itch\.io", host):
            continue
        if parsed.path.rstrip("/") != "/" + SLUG:
            continue
        target = host.removesuffix(".itch.io") + "/" + SLUG
        if configured_target and target != configured_target:
            continue
        game_id = game.get("id")
        if type(game_id) is not int or game_id <= 0:
            continue
        matches.append({"target": target, "url": "https://" + host + "/" + SLUG, "game_id": game_id})
    if len(matches) != 1:
        raise ValueError("Expected exactly one authorized idle-weekend-farm project; set repository variable ITCH_TARGET if ambiguous.")
    return matches[0]


def request_json(url, token=None):
    headers = {"Accept": "application/json", "User-Agent": "IdleWeekendFarm-deployment"}
    if token:
        headers["Authorization"] = "Bearer " + token
    try:
        with urlopen(Request(url, headers=headers), timeout=30) as response:
            return json.load(response)
    except HTTPError as error:
        # Do not print response bodies, request headers, or credentials.
        raise RuntimeError(f"itch.io API returned HTTP {error.code}; check API key and project access.") from None
    except (URLError, TimeoutError, ValueError):
        raise RuntimeError("itch.io API response unavailable or invalid.") from None


def resolve(output):
    token = os.environ.get("BUTLER_API_KEY", "").strip()
    if not token:
        raise RuntimeError("GitHub Actions secret BUTLER_API_KEY is missing or empty.")
    payload = request_json("https://api.itch.io/profile/games", token)
    if not isinstance(payload, dict) or not isinstance(payload.get("games"), list):
        raise RuntimeError("itch.io API did not return a game list.")
    project = select_project(payload["games"], os.environ.get("ITCH_TARGET", "").strip())
    match = re.search(r'^config/version="([^"\n]+)"$', Path("project.godot").read_text(), re.MULTILINE)
    if not match or not re.fullmatch(r"[0-9]+(?:\.[0-9]+)*(?:[-+][A-Za-z0-9.-]+)?", match[1]):
        raise RuntimeError("project.godot version is missing or invalid.")
    revision = os.environ.get("GITHUB_SHA", "local")[:7]
    if not re.fullmatch(r"[A-Za-z0-9]+", revision):
        raise RuntimeError("Invalid build revision.")
    project.update(version=match[1] + "-" + revision, channel="html5")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(project, ensure_ascii=False, indent=2) + "\n")
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a") as handle:
            for key, value in project.items():
                handle.write(f"{key}={value}\n")
    print("ITCH_PROJECT_URL=" + project["url"])
    print("ITCH_TARGET=" + project["target"])
    print("ITCH_VERSION=" + project["version"])


def verify(report):
    project = json.loads(report.read_text())
    url = "https://api.itch.io/wharf/latest?" + urlencode({"target": project["target"], "channel_name": project["channel"]})
    for attempt in range(12):
        payload = request_json(url)
        if isinstance(payload, dict) and payload.get("latest") == project["version"]:
            print("Verified itch.io channel version: " + project["version"])
            if os.environ.get("GITHUB_STEP_SUMMARY"):
                with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as handle:
                    handle.write(f'Uploaded and verified **{project["version"]}** on channel **html5**.\n\nGame: {project["url"]}\n\n')
                    handle.write("On the first Butler upload only, mark the html5 upload as 'This file will be played in the browser' on the itch.io edit page. This channel check does not prove that the page is already playing the new upload.\n")
            return
        if attempt < 11:
            time.sleep(10)
    raise RuntimeError("Upload command finished, but the expected published channel version was not confirmed.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["resolve", "verify"])
    parser.add_argument("--report", type=Path, default=Path("build/itch-deployment.json"))
    args = parser.parse_args()
    try:
        (resolve if args.command == "resolve" else verify)(args.report)
    except (RuntimeError, ValueError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
