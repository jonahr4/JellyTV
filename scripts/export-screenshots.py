#!/usr/bin/env python3
"""Usage: export-screenshots.py RESULT_BUNDLE OUTPUT_DIR [NAME ...]

Copies the screenshots the UI tests captured, or just the ones named. Fails if any expected one is missing.
"""
import json, pathlib, shutil, subprocess, sys, tempfile

EXPECTED = {"home", "home-focused", "movie-detail", "empty", "offline", "signin-address", "signin-code", "signin-password", "settings", "player", "player-error"}

bundle, out = sys.argv[1], pathlib.Path(sys.argv[2])
if sys.argv[3:]:
    EXPECTED = set(sys.argv[3:])
shutil.rmtree(out, ignore_errors=True)
out.mkdir(parents=True)
found = set()
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run(
        ["xcrun", "xcresulttool", "export", "attachments", "--path", bundle, "--output-path", tmp],
        check=True, stdout=subprocess.DEVNULL,
    )
    for test in json.loads(pathlib.Path(tmp, "manifest.json").read_text()):
        for attachment in test["attachments"]:
            # Xcode names these "<name>_<index>_<uuid>.png".
            name = attachment["suggestedHumanReadableName"].split("_")[0]
            if name in EXPECTED:
                shutil.copy(pathlib.Path(tmp, attachment["exportedFileName"]), out / f"{name}.png")
                found.add(name)
                print(out / f"{name}.png")
if missing := EXPECTED - found:
    sys.exit(f"Missing screenshots: {', '.join(sorted(missing))}")
