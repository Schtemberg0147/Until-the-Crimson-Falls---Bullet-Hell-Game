"""Frey's F / E / Kit 4 cast strips, cut from her own hand-drawn magic frames with the baked spell effects removed.

Frey has no 3D source, so each cast pose is an existing magic frame (same direction) with every fire / ice / wind
effect pixel taken out: the strips hold only her body, and the smooth VFX flipbooks play on top in Godot.
  * starfall_cast_<dir>.png     F  -- raise, command flick, settle (6 frames, 16 FPS)
  * convergence_cast_<dir>.png  E  -- coil, hover with arms wide, touchdown (8 frames, 16 FPS)
  * lightning_cast_<dir>.png    Kit 4 -- one-handed sky point (6 frames, 16 FPS)
Output: adult_mc/attacks/magic/cast/strips/.  Run with no arguments:  python gen_casts.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
MAGIC = ROOT / "attacks" / "magic"
OUT = MAGIC / "cast" / "strips"
DIRS = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
CELL = 256
JAV, DOMAIN, BURST, SUN = "ice/strips/ice3_frost_javelins", "ice/strips/ice1_glacial_domain", "wind/strips/wind1_tempest_burst", "fire/strips/fire3_sunfall"
# (source strip, frame, lift in px) per cast frame
CASTS = {
    "starfall_cast": [(JAV, 2, 0), (JAV, 5, 0), (JAV, 8, 0), (JAV, 9, 0), (JAV, 12, 0), (JAV, 15, 0)],
    "convergence_cast": [(DOMAIN, 5, 0), (DOMAIN, 6, 0), (BURST, 2, 4), (BURST, 3, 7), (BURST, 2, 7),
                         (DOMAIN, 6, 0), (DOMAIN, 14, 0), (DOMAIN, 0, 0)],
    "lightning_cast": [(SUN, 1, 0), (SUN, 2, 0), (SUN, 4, 0), (SUN, 6, 0), (SUN, 7, 0), (SUN, 0, 0)],
}


def is_effect(cell: np.ndarray) -> np.ndarray:
    """Spell pixels: translucent, or bright and saturated outside Frey's own violet accents."""
    rgb = cell[..., :3].astype(np.float32) / 255
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    violet = (b >= g) & (r >= g) & (b > 0.5 * mx)        # purple / lavender: hue between blue and red
    pale_cyan = (g > r + 0.12) & (b > r + 0.12) & (mx > 0.6)    # ice glints; her navy coat is far darker
    pale_gold = (r > b + 0.15) & (g > b + 0.15) & (mx > 0.7)    # sparks; her hair leans lavender, never yellow
    return (cell[..., 3] < 255) | ((sat * mx > 0.25) & ~violet) | pale_cyan | pale_gold


def grow(seed: np.ndarray, allowed: np.ndarray) -> np.ndarray:
    """Every allowed pixel connected (8-way) to the seed."""
    cur = seed & allowed
    while True:
        p = np.pad(cur, 1)
        nxt = allowed & np.any([p[1 + dy:1 + dy + CELL, 1 + dx:1 + dx + CELL] for dy in (-1, 0, 1) for dx in (-1, 0, 1)], 0)
        if (nxt == cur).all(): return cur
        cur = nxt


def body_only(cell: np.ndarray, rest: np.ndarray) -> np.ndarray:
    """The frame's body: non-effect pixels joined to where she stands in her rest frame (floating effects drop out)."""
    keep = (cell[..., 3] > 0) & ~is_effect(cell)
    body = grow(rest[..., 3] > 0, keep)
    out = cell.copy(); out[~body] = 0
    return out


def frame(path: str, i: int, d: str) -> np.ndarray:
    sheet = np.asarray(Image.open(MAGIC / f"{path}_{d}.png").convert("RGBA"))
    return sheet[:, i * CELL:(i + 1) * CELL]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for d in DIRS:
        rest = frame(JAV, 0, d)
        for name, keys in CASTS.items():
            cells = []
            for path, i, lift in keys:
                cell = body_only(frame(path, i, d), rest)
                cells.append(np.roll(cell, -lift, 0) if lift else cell)       # hover: her feet leave the floor
            Image.fromarray(np.concatenate(cells, 1)).save(OUT / f"{name}_{d}.png", optimize=True)
    print(f"{len(CASTS) * len(DIRS)} strips in {OUT}")


if __name__ == "__main__":
    assert is_effect(np.array([[[255, 140, 40, 255], [139, 5, 242, 255], [30, 30, 40, 255]]], np.uint8)).tolist() == [[True, False, False]]
    main()
