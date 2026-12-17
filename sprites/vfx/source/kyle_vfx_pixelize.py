"""Raw Kyle effect renders (build_kyle_vfx.py) -> his attack sheets in vfx/kyle/:
kyle_slash, kyle_slam (6 frames each), one projection per aura form -- kyle_rend, kyle_bulwark, kyle_breaker,
kyle_vortex -- and their _charged versions (3 gather + 6 flight frames), kyle_hit, kyle_hit_charged and
kyle_bulwark_slam (8 frames).

usage: python kyle_vfx_pixelize.py <raw_dir>
"""
import os, sys
from pathlib import Path

import numpy as np
from PIL import Image

SPRITES = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(SPRITES / "mobs" / "source"))
from pixel_art import finish, priorities

RAW = sys.argv[1]
OUTLINE = (10, 20, 70)                                  # every part glows, so a deep indigo rim instead of the shared purple one


def strip(name, n):
    cells = [finish(os.path.join(RAW, f"{name}_{i}"), priorities({}), list(range(1, 7)), OUTLINE, (0, 0, 0)) for i in range(n)]
    out = SPRITES / "vfx" / "kyle" / f"{name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(cells, 1)).save(out, optimize=True)


for name in ("kyle_slash", "kyle_slam"):
    strip(name, 6)
for form in ("kyle_rend", "kyle_bulwark", "kyle_breaker", "kyle_vortex"):
    strip(form + "_orb", 9)
    strip(form + "_charged_orb", 9)
for name in ("kyle_hit", "kyle_hit_charged", "kyle_bulwark_slam"):
    strip(name, 8)
print("kyle vfx: 13 sheets")
