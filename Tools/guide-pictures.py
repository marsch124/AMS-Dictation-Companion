#!/usr/bin/env python3
"""Puts a folder of guide pictures into the app's asset catalogue, shrunk, one image set per picture.
   Tools/guide-pictures.py <folder with guide-*.png>
Names: guide-<what>-light.png / guide-<what>-dark.png (How it works picks by day and night).
iPhone pictures are shrunk to 720 px wide, Mac windows to 1400 px; `guide-pill-locked-*` is cut down to
the pill itself and stored as `guide-pill-*`."""
import json, os, shutil, subprocess, sys

folder = sys.argv[1]
assets = os.path.join(os.path.dirname(__file__), "..", "App", "Resources", "Assets.xcassets")


def run(*args):
    subprocess.run(args, check=True, capture_output=True)


count = 0
for file in sorted(os.listdir(folder)):
    if not (file.startswith("guide-") and file.endswith(".png")):
        continue
    name = file[:-4]
    work = os.path.join(folder, "_" + file)
    shutil.copy(os.path.join(folder, file), work)
    if name.startswith("guide-pill-locked"):
        run("sips", "-c", "160", "1100", "--cropOffset", "300", "440", work)
        name = name.replace("guide-pill-locked", "guide-pill")
    elif name.startswith("guide-mac"):
        run("sips", "--resampleWidth", "1400", work)
    else:
        run("sips", "--resampleWidth", "720", work)
    target = os.path.join(assets, name + ".imageset")
    os.makedirs(target, exist_ok=True)
    shutil.move(work, os.path.join(target, name + ".png"))
    with open(os.path.join(target, "Contents.json"), "w") as out:
        json.dump({"images": [{"filename": name + ".png", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}, out, indent=1)
    count += 1
print(count, "image sets")
