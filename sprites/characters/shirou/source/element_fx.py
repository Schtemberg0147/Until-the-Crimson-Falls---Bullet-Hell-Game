"""Shirou's throw strips with their baked blue release effects recoloured per element.

The quick throws (bow2) and the charged throw (bow3) carry a blue sparkle and fan from the bake. This writes
copies of every combat strip that has those pixels into elements/<element>/combat/, the fan and sparkle in that
element's colours. directional_sprite_sync.gd swaps them in with his active element. Ice keeps the blue it has.

usage: python element_fx.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

SHIROU = Path(__file__).resolve().parents[1]
# Same ramps as the element effects (vfx/source/build_elements.py): dark, mid, light.
RAMPS = {
    "fire": ((176, 40, 22), (255, 150, 48), (255, 238, 190)),
    "wind": ((36, 110, 92), (78, 184, 148), (212, 252, 234)),
    "lightning": ((156, 112, 34), (255, 230, 118), (255, 252, 232)),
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
