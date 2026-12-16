"""Raw element renders -> one orb sheet (3 cast + 6 flight frames) and one hit sheet (8 frames) per element in vfx/elements/,
plus Frey's fire arrow and its charged hit.

usage: python elements_pixelize.py <raw_dir>
"""
import os, sys
from pathlib import Path

import numpy as np
from PIL import Image

SPRITES = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(SPRITES / "mobs" / "source"))
from pixel_art import finish, priorities

RAW = sys.argv[1]
# Every part glows, so each element gets its own dark outline instead of the shared purple one.
OUTLINES = {"fire": (70, 16, 14), "ice": (16, 40, 74), "wind": (14, 54, 46), "lightning": (60, 38, 84), "fire_arrow": (70, 16, 14),
            "fire_arrow_charged": (70, 16, 14), "ice_charged": (16, 40, 74), "wind_charged": (14, 54, 46), "lightning_charged": (60, 38, 84)}
CREASES = {"ice": {1: 1, 2: 2, 3: 3}, "ice_charged": {1: 1, 2: 2, 3: 3}}                     # only the crystals get creases where they overlap


def strip(el, kind, n):
    cells = [finish(os.path.join(RAW, f"{el}_{kind}_{i}"), priorities(CREASES.get(el, {})), list(range(1, 7)), OUTLINES[el], (0, 0, 0)) for i in range(n)]
    out = SPRITES / "vfx" / "elements" / f"{el}_{kind}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(cells, 1)).save(out, optimize=True)


for el in ("fire", "ice", "wind", "lightning", "fire_arrow"):
    strip(el, "orb", 9)
    strip(el, "hit", 8)
strip("fire_arrow_charged", "hit", 8)                   # Frey's fully charged fire shot
for el in ("fire_arrow_charged", "ice_charged", "wind_charged", "lightning_charged"):
    strip(el, "orb", 9)                                  # Frey's fully charged bow shots in flight
for el in ("fire", "ice", "wind", "lightning"):
    strip(el, "dash", 6)                                 # Frey's dash trail per element
strip("fire", "spin", 6)                                # flame ring round Frey during a fire dash
for el in ("fire", "ice", "wind", "lightning"):
    strip(el, "blade", 6)                                # sheath on Frey's sword
    strip(el, "slash", 6)                                # crescent each swing leaves
print("elements: 28 sheets")
