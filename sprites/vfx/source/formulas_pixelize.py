"""Raw formula renders -> Shirou's throw sheets in vfx/formulas/, per kit (acid, flare, shrapnel, ward):
<k>_flask (6 tumble frames), <k>_zone (8 landing + 6 loop, shrapnel 8), <k>_charged_flask (6),
<k>_charged_zone (8 landing + 6 loop, shrapnel a 20 frame pressure mine), <k>_aura (6 loop frames), <k>_hit (8),
plus shrapnel_orb and ward_orb (3 launch + 6 flight frames) for the needles and ward bolts.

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
# Every part glows, so each kit gets its own dark outline instead of the shared purple one (same as elements_pixelize.py).
OUTLINES = {"acid": (14, 48, 18), "flare": (84, 52, 12), "shrapnel": (60, 36, 18), "ward": (12, 50, 44)}
ZONES = {"acid": (14, 14), "flare": (14, 14), "shrapnel": (8, 20), "ward": (14, 14)}
ORBS = ("shrapnel", "ward")
VESSEL_CREASES = {1: 1, 2: 2, 3: 3, 4: 4}               # the vessels are solid objects, so their parts get creases


def strip(kit, kind, n, creases):
    cells = [finish(os.path.join(RAW, f"{kit}_{kind}_{i}"), priorities(creases), list(range(1, 7)), OUTLINES[kit], (0, 0, 0)) for i in range(n)]
    out = SPRITES / "vfx" / "formulas" / f"{kit}_{kind}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(cells, 1)).save(out, optimize=True)


for kit in (os.environ['FORMULA_ONLY'].split(',') if os.environ.get('FORMULA_ONLY') else OUTLINES):  # FORMULA_ONLY=acid rebuilds one kit
    strip(kit, "flask", 6, VESSEL_CREASES)
    strip(kit, "charged_flask", 6, VESSEL_CREASES)
    strip(kit, "aura", 6, {})
    strip(kit, "zone", ZONES[kit][0], {})
    strip(kit, "charged_zone", ZONES[kit][1], {})
    strip(kit, "hit", 8, {})
    if kit in ORBS: strip(kit, "orb", 9, VESSEL_CREASES)
print("formulas: done")
