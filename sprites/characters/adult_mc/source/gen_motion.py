"""Derive Frey's moving-attack and dash strips from his existing pixel art.

Frey is hand-drawn (no 3D source), so every new set is built out of his own frames:
  * <attack>_move_<dir>.png   -- each attack frame with the run cycle's leg stride and body bob.
  * <attack>_charge_<dir>.png -- a grid: one row per wind-up pose, one column per stride phase.
    While a charge is held the pose is pinned to the charge level, so the stride needs its own
    axis or the legs freeze mid-step.
  * dash_<dir>.png            -- the run pose pitched head-first toward the dash direction.

Run with no arguments from anywhere:  python gen_motion.py
"""

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DIRS = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
# Screen direction of each suffix, y down. Diagonals are not normalised on y:
# the view is near top-down, so vertical travel reads shorter than horizontal.
DIR_VEC = {
    "n": (0.0, -1.0), "ne": (0.7, -0.7), "e": (1.0, 0.0), "se": (0.7, 0.7),
    "s": (0.0, 1.0), "sw": (-0.7, 0.7), "w": (-1.0, 0.0), "nw": (-0.7, -0.7),
}

ATTACKS = {
    "sword1_twin_crescent": "attacks/sword/strips",
    "sword2_earthsplitter": "attacks/sword/strips",
    "sword3_piercing_tempest": "attacks/sword/strips",
    "bow1_normal_shot": "attacks/bow/strips",
    "bow2_spin_slide_volley": "attacks/bow/strips",
    "bow3_charged_heavy_shot": "attacks/bow/strips",
}

# One step: contact, pass, contact on the other foot, pass. The legs run in anti-phase --
# a planted leg reaches down, a lifted one pulls up under the coat.
LEG_NEAR = [1.60, 1.15, 0.80, 1.15]
LEG_FAR = [0.80, 1.15, 1.60, 1.15]
BODY_BOB = [1, 0, 1, 0]  # the body sinks on each contact
PHASES = 4
LEG_ROWS = 18  # how far the boots reach up from the feet, in every pose
BOOT_LUMA = 40  # boots sit near black; the coat is lighter and every FX colour lighter still

# Wind-up poses held while a charge builds, per attack. Matches STRIKE_FRAME in
# sprites/visuals/directional_sprite_sync.gd -- these two have to agree.
CHARGE_POSES = {"sword3_piercing_tempest": 4, "bow3_charged_heavy_shot": 9}

# Dash: pitch of the body away from vertical, per frame, in degrees. Nearly flat at the peak.
DASH_PITCH = [40.0, 72.0, 72.0, 48.0]
DASH_LEAN = 0.8  # how much of the pitch shows as screen travel rather than foreshortening
# The view is near top-down, so a lean towards or away from the camera mostly foreshortens.
DASH_LEAN_Y = 0.22
DASH_MIN_KEEP = 0.42  # never squash the body below this, or n/s dashes smear into a blob
DASH_FRAME = 256  # room for the head to swing out past the walk frame's 128
DASH_SOURCE_FRAME = 2  # the run frame with the leg already extended


def frames(path: Path) -> list[np.ndarray]:
    img = np.array(Image.open(path).convert("RGBA"))
    size = img.shape[0]
    return [img[:, i * size:(i + 1) * size] for i in range(img.shape[1] // size)]


def save(strip: list[np.ndarray], path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(strip, axis=1)).save(path)


def save_grid(rows: list[list[np.ndarray]], path: Path) -> None:
    """Frame n of the sheet is row n // columns, column n % columns."""
    path.parent.mkdir(parents=True, exist_ok=True)
    stacked = np.concatenate([np.concatenate(row, axis=1) for row in rows], axis=0)
    Image.fromarray(stacked).save(path)


def body_mask(frame: np.ndarray) -> np.ndarray:
    """Frey's body only. Slash arcs and sparkles are bright, so brightness separates them."""
    return (frame[..., 3] > 8) & (frame[..., :3].astype(int).mean(2) < 110)


def leg_box(frame: np.ndarray) -> tuple[int, int, int, int] | None:
    """(hem_y, bottom_y, x0, x1) of the legs: the near-black boots just above the feet.

    Keying off darkness rather than the silhouette's width is what makes this survive the
    charged-bow frames, where the orb swallows the coat and leaves nothing to measure.
    """
    mask = (frame[..., 3] > 8) & (frame[..., :3].astype(int).mean(2) < BOOT_LUMA)
    rows = np.nonzero(mask.sum(1) >= 3)[0]
    if len(rows) < LEG_ROWS:
        return None
    bottom = int(rows.max())
    hem = max(int(rows.min()), bottom - LEG_ROWS)
    if bottom - hem < 6:
        return None
    xs = np.nonzero(mask[hem:bottom + 1].any(0))[0]
    return hem, bottom, int(xs.min()), int(xs.max())


def leg_split(frame: np.ndarray, hem: int, bottom: int, x0: int, x1: int) -> int:
    """Last column of the near leg: the thinnest column is the gap between the boots."""
    if x1 - x0 < 6:
        return x1  # only one boot shows in this pose; it becomes the near leg
    filled = (frame[hem:bottom + 1, x0:x1 + 1, 3] > 8).sum(0)
    margin = max(1, (x1 - x0) // 4)
    return x0 + margin + int(np.argmin(filled[margin:len(filled) - margin]))


def step(frame: np.ndarray, phase: int) -> np.ndarray:
    """One frame of a run: the two legs swing in anti-phase under a bobbing body.

    Stretching both legs together only reads as a bob, which is invisible once the pose above
    them is frozen -- as it is while a charge is held. They have to alternate.
    """
    bob = BODY_BOB[phase]
    out = np.zeros_like(frame)
    if bob > 0:
        out[bob:] = frame[:-bob]
    else:
        out[:] = frame
    box = leg_box(frame)
    if box is None:
        return out
    hem, bottom, x0, x1 = box
    split = leg_split(frame, hem, bottom, x0, x1)
    top = hem + bob
    tall = bottom - hem + 1
    # Clear where the planted legs were, or they show through the lifted one.
    patch = out[top:top + tall, x0:x1 + 1]
    patch[body_mask(patch)] = 0
    for lo, hi, scale in ((x0, split, LEG_NEAR[phase]), (split + 1, x1, LEG_FAR[phase])):
        if hi < lo:
            continue
        leg = frame[hem:bottom + 1, lo:hi + 1]
        grown_rows = max(1, int(round(tall * scale)))
        # Nearest-neighbour keeps the pixel art crisp.
        grown = leg[(np.arange(grown_rows) * tall // grown_rows).clip(0, tall - 1)]
        grown = grown[:max(0, out.shape[0] - top)]
        dest = out[top:top + grown.shape[0], lo:hi + 1]
        opaque = grown[..., 3] > 8
        dest[opaque] = grown[opaque]
    return out


def pitch(frame: np.ndarray, degrees: float, vec: tuple[float, float]) -> np.ndarray:
    """Tip the body head-first toward `vec`, anchored at the feet."""
    mask = frame[..., 3] > 8
    rows = np.nonzero(mask.any(1))[0]
    if len(rows) == 0:
        return frame.copy()
    foot = int(rows.max())
    rad = np.deg2rad(degrees)
    lean = np.sin(rad) * DASH_LEAN
    drop = max(np.cos(rad), DASH_MIN_KEEP)
    out = np.zeros_like(frame)
    h, w = frame.shape[:2]
    # Draw feet first so the head lands on top where rows pile up.
    for y in range(foot, rows.min() - 1, -1):
        above = foot - y
        dy = int(round(foot - above * drop + above * lean * DASH_LEAN_Y * vec[1])) - y
        dx = int(round(above * lean * vec[0]))
        ty, tx0 = y + dy, max(0, dx)
        if not 0 <= ty < h:
            continue
        sx0 = max(0, -dx)
        width = w - max(abs(dx), 0)
        if width <= 0:
            continue
        row = frame[y, sx0:sx0 + width]
        dest = out[ty, tx0:tx0 + width]
        opaque = row[..., 3] > 8
        dest[opaque] = row[opaque]
    return out


def build_attacks() -> int:
    count = 0
    for name, folder in ATTACKS.items():
        for d in DIRS:
            src = ROOT / folder / f"{name}_{d}.png"
            if not src.exists():
                raise SystemExit(f"missing {src}")
            out = [step(f, i % PHASES) for i, f in enumerate(frames(src))]
            save(out, ROOT / folder / f"{name}_move_{d}.png")
            count += 1
    return count


def build_charges() -> int:
    count = 0
    for name, poses in CHARGE_POSES.items():
        folder = ATTACKS[name]
        for d in DIRS:
            wind_up = frames(ROOT / folder / f"{name}_{d}.png")[:poses]
            if len(wind_up) < poses:
                raise SystemExit(f"{name}_{d} has fewer than {poses} wind-up frames")
            save_grid([[step(f, p) for p in range(PHASES)] for f in wind_up],
                      ROOT / folder / f"{name}_charge_{d}.png")
            count += 1
    return count


def build_dash() -> int:
    for d in DIRS:
        src = frames(ROOT / "strips" / f"sword_run_{d}.png")
        small = src[min(DASH_SOURCE_FRAME, len(src) - 1)]
        pad = (DASH_FRAME - small.shape[0]) // 2
        base = np.zeros((DASH_FRAME, DASH_FRAME, 4), small.dtype)
        base[pad:pad + small.shape[0], pad:pad + small.shape[1]] = small
        save([pitch(base, p, DIR_VEC[d]) for p in DASH_PITCH],
             ROOT / "strips" / f"dash_{d}.png")
    return len(DIRS)


if __name__ == "__main__":
    print(f"{build_attacks()} attack-move strips, {build_charges()} charge sheets, "
          f"{build_dash()} dash strips")
