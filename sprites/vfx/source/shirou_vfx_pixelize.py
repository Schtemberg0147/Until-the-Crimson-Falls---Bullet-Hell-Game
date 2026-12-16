"""Raw Shirou effect renders (build_shirou_vfx.py) -> his spear sheets in vfx/shirou/:
shirou_thrust, shirou_sweep, shirou_drive (6 frames each), shirou_hit and shirou_hit_charged (8 frames).

usage: python shirou_vfx_pixelize.py <raw_dir>
"""
import os, sys
from pathlib import Path

import numpy as np
from PIL import Image

SPRITES = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(SPRITES / "mobs" / "source"))
from pixel_art import finish, priorities

RAW = sys.argv[1]
OUTLINE = (12, 40, 30)                                  # every part glows, so a deep green rim instead of the shared purple one


def strip(name, n):
    cells = [finish(os.path.join(RAW, f"{name}_{i}"), priorities({}), list(range(1, 7)), OUTLINE, (0, 0, 0)) for i in range(n)]
    out = SPRITES / "vfx" / "shirou" / f"{name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(cells, 1)).save(out, optimize=True)


for name in ("shirou_thrust", "shirou_sweep", "shirou_drive"):
    strip(name, 6)
for name in ("shirou_hit", "shirou_hit_charged"):
    strip(name, 8)
print("shirou vfx: 5 sheets")
