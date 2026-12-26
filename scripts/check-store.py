#!/usr/bin/env python3
"""Checks AppStore against Apple's limits, so nothing is refused halfway through the form."""
import pathlib, re, subprocess, sys
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
STORE = ROOT / "AppStore"
problems = []

def check(good, text):
    print("ok  " if good else "FAIL", text)
    if not good:
        problems.append(text)

def text(name):
    return (STORE / name).read_text().strip()

for name, limit in {"name": 30, "subtitle": 30, "promotional-text": 170, "description": 4000}.items():
    check(0 < len(text(f"listing/{name}.txt")) <= limit, f"{name}: {len(text(f'listing/{name}.txt'))} of {limit} characters")
keywords = text("listing/keywords.txt")
check(len(keywords.encode()) <= 100, f"keywords: {len(keywords.encode())} of 100 bytes")
check(all(len(word) > 2 for word in keywords.split(",")), "every keyword is longer than two characters")
check(len(text("review/notes.txt").encode()) <= 4000, f"review notes: {len(text('review/notes.txt').encode())} of 4000 bytes")

everything = "\n".join(p.read_text() for p in STORE.rglob("*") if p.suffix in {".txt", ".md", ".html"} and p.name != "SUBMIT.md")
check(not re.search(r"itunes|made for apple", everything, re.I), "no Apple names we may not use")
check("\u2014" not in everything, "no em dashes")

shots = sorted(STORE.glob("screenshots/*.jpg"))
check(1 <= len(shots) <= 10, f"{len(shots)} screenshots, 10 allowed")
for shot in shots + sorted(STORE.glob("screenshots/plain/*.jpg")):
    image = Image.open(shot)
    if image.size not in {(3840, 2160), (1920, 1080)} or image.mode != "RGB":
        check(False, f"{shot.name} is {image.size} {image.mode}")
check(True, "screenshot sizes")

video = ROOT / "build/AppStore/video/app-preview.mp4"
if video.exists():
    info = subprocess.run(["mdls", "-raw", "-name", "kMDItemDurationSeconds", video], capture_output=True, text=True).stdout
    size = video.stat().st_size / 1_000_000
    check(size < 500, f"preview: {size:.0f} of 500 MB")
    if re.match(r"[\d.]+$", info):
        check(15 <= float(info) <= 30, f"preview: {float(info):.1f} seconds, 15 to 30 allowed")
else:
    check(False, "preview video is missing. Run make store")
sys.exit(f"{len(problems)} to fix" if problems else 0)
