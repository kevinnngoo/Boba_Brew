#!/usr/bin/env python3
"""Run the automated suite and write RELEASE_MANIFEST.json.

Usage: python3 scripts/release_manifest.py [path/to/built.rbxlx]

Manual (Studio) results are NOT inferred: they are copied from the "manual" block of the existing
manifest, which a person edits after a real playtest. Nothing here publishes anything.
"""
import datetime
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
MANIFEST = "RELEASE_MANIFEST.json"

version_src = open("src/shared/Config/Version.luau", encoding="utf-8").read()
version = re.search(r'Version = "([^"]+)"', version_src).group(1)
channel = re.search(r'Channel = "([^"]+)"', version_src).group(1)

proc = subprocess.run(["./scripts/test.sh"], capture_output=True, text=True)
log = proc.stdout + proc.stderr


def grab(pattern):
    m = re.search(pattern, log)
    return m.groups() if m else None


results = {
    "exit_code": proc.returncode,
    "syntax": grab(r"checked (\d+) files, (\d+) with syntax errors"),
    "unit": grab(r"(\d+) passed, (\d+) failed\n== Headless"),
    "smoke": grab(r"smoke: (\d+) passed, (\d+) failed"),
    "server_e2e": grab(r"e2e: (\d+) passed, (\d+) failed"),
    "layout": grab(r"layout: (\d+) checks, (\d+) problems"),
}
results = {k: (list(v) if isinstance(v, tuple) else v) for k, v in results.items()}

old = {}
if os.path.exists(MANIFEST):
    try:
        old = json.load(open(MANIFEST, encoding="utf-8"))
    except (ValueError, OSError):
        old = {}

commit = subprocess.run(["git", "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
dirty = subprocess.run(["git", "status", "--porcelain", "--", "src"], capture_output=True, text=True).stdout.strip() != ""

manifest = {
    "game": "Boba Barista Simulator",
    "version": version,
    "channel": channel,
    "build_date": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
    "source_commit": commit + (" (+ uncommitted src changes)" if dirty else ""),
    "local_build": sys.argv[1] if len(sys.argv) > 1 else old.get("local_build", "not built"),
    "automated_tests": results,
    "manual_tests": old.get("manual_tests", {
        "note": "Edit by hand after a real Studio playtest. Never mark untested items as passing.",
        "last_studio_playtest": "0.4.1 by owner (feedback fixed in 0.4.2)",
        "0.5.0": "not playtested",
        "0.6.0": "not playtested (no Roblox Studio in the build environment; see docs/TESTING.md B35-B52)",
        "0.7.0": "staff + Tier 3 not playtested (no Roblox Studio in the build environment; see docs/TESTING.md B53-B58)",
    }),
    "known_issues": old.get("known_issues", ["See docs/KNOWN_ISSUES.md and docs/SPEC_STATUS.md"]),
    "intended_place_id": old.get("intended_place_id"),
    "intended_universe_id": old.get("intended_universe_id"),
    "publishing_status": "NOT PUBLISHED. Local development build only; publishing needs the owner's approval.",
}
with open(MANIFEST, "w", encoding="utf-8") as f:
    json.dump(manifest, f, indent=2, ensure_ascii=False)
    f.write("\n")
print(json.dumps(manifest["automated_tests"]))
sys.exit(proc.returncode)
