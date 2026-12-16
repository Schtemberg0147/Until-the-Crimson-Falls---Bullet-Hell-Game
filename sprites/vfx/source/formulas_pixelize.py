"""Raw formula renders -> Shirou's throw sheets in vfx/formulas/, five per element:
<el>_flask (6 tumble frames), <el>_zone (8 landing + 6 loop, wind 8), <el>_charged_flask (6),
<el>_charged_zone (8 landing + 6 loop, wind a 20 frame tornado) and <el>_aura (6 loop frames).

usage: python formulas_pixelize.py <raw_dir>
"""
import os, sys
from pathlib import Path

import numpy as np
from PIL import Image

SPRITES = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(SPRITES / "mobs" / "source"))
from pixel_art import finish, priorities

RAW = sys.argv[1]
# Every part glows, so each element gets its own dark outline instead of the shared purple one (same as elements_pixelize.py).
OUTLINES = {"fire": (70, 16, 14), "ice": (16, 40, 74), "wind": (14, 54, 46), "lightning": (60, 38, 84)}
FRAMES = {"flask": 6, "charged_flask": 6, "aura": 6}
ZONES = {"fire": (14, 14), "ice": (14, 14), "wind": (8, 20), "lightning": (14, 14)}
VESSEL_CREASES = {1: 1, 2: 2, 3: 3, 4: 4}               # the flasks and bombs are solid objects, so their parts get creases


def strip(el, kind, n, creases):
    cells = [finish(os.path.join(RAW, f"{el}_{kind}_{i}"), priorities(creases), list(range(1, 7)), OUTLINES[el], (0, 0, 0)) for i in range(n)]
    out = SPRITES / "vfx" / "formulas" / f"{el}_{kind}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(cells, 1)).save(out, optimize=True)


for el in (os.environ['FORMULA_ONLY'].split(',') if os.environ.get('FORMULA_ONLY') else OUTLINES):  # FORMULA_ONLY=fire rebuilds one element
    strip(el, "flask", 6, VESSEL_CREASES)
    strip(el, "charged_flask", 6, VESSEL_CREASES)
    strip(el, "aura", 6, {})
    strip(el, "zone", ZONES[el][0], {})
    strip(el, "charged_zone", ZONES[el][1], {})
print("formulas: 20 sheets")
