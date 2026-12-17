"""Shirou's throw strips with their baked blue release effects recoloured per kit.

The quick throws (bow2) and the charged throw (bow3) carry a blue sparkle and fan from the bake. This writes
copies of every combat strip that has those pixels into elements/<slot>/combat/, the fan and sparkle in that
slot's kit colours. directional_sprite_sync.gd swaps them in with his active_element, which for Shirou is the
slot name (player.gd LEGACY_SLOTS): fire = 1 Acid, ice = 2 Flare, wind = 3 Shrapnel, lightning = 4 Ward.

A weapon-pair folder (weapons/<primary>__<secondary>/, from build_weapon_sets.sh) can be given instead of his
root: its own elements/ folder is written the same way.

usage: python element_fx.py [root]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

SHIROU = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
# Kit colours (vfx/source/build_formulas.py): dark, mid, light; keyed by the slot folder.
RAMPS = {
    "fire": ((28, 92, 30), (107, 232, 90), (220, 255, 200)),        # acid
    "ice": ((176, 112, 26), (255, 210, 76), (255, 248, 220)),       # flare
    "wind": ((104, 60, 24), (224, 168, 92), (255, 232, 190)),       # shrapnel
    "lightning": ((18, 88, 72), (76, 232, 180), (214, 255, 240)),   # ward
}
# Luminance of the baked effect's own dark, mid (80,150,230) and light (140,214,255) blues.
SRC = (70.0, 137.0, 199.0)


def recolour(a, ramp):
    rgb = a[..., :3].astype(float); r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    fx = (a[..., 3] > 0) & (b > r + 40) & (b >= g)       # Shirou himself has no saturated blue in him
    lum = rgb @ (0.299, 0.587, 0.114)
    out = a.copy()
    for ch in range(3):
        out[..., ch] = np.where(fx, np.interp(lum, SRC, [c[ch] for c in ramp]), a[..., ch]).astype(np.uint8)
    return out, fx.any()


count = 0
for sheet in sorted((SHIROU / "combat").glob("bow*.png")):
    a = np.array(Image.open(sheet).convert("RGBA"))
    for element, ramp in RAMPS.items():
        out, has_fx = recolour(a, ramp)
        if not has_fx:
            continue
        dest = SHIROU / "elements" / element / "combat" / sheet.name
        dest.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(out).save(dest, optimize=True)
        count += 1
print(f"shirou element fx: {count} sheets")
