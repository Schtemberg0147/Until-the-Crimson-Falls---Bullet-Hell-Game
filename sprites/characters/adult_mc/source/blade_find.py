"""Find Frey's drawn-in sword in one frame: a long, thin, straight run of blue-grey steel.

find(frame) -> (hilt_xy, tip_xy) or None; strip(frames) runs it over a whole strip and erase() clears the old blade.
Used by element_swords.py.
"""
import numpy as np

ANGLES = np.deg2rad(np.arange(0.0, 180.0, 1.5))
BAND = 1.3          # px either side of the line that still counts as on it
GAP = 3             # px of break allowed inside one blade
MIN_SPAN = 9        # shorter runs are a glint on the coat, not a blade
SIDE = 3            # px out from the line where a free-standing blade has air on both sides
NEAR = 9            # px the hand may move between neighbouring frames
NEAR_SPAN = 12      # a guided blade may lie over the coat, so it must be longer to count


def steel(frame):
    """Blade colours: mid-bright, slightly blue, unsaturated (the slash arcs are saturated)."""
    rgb = frame[..., :3].astype(int); r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    luma = rgb.mean(2)
    return (frame[..., 3] > 8) & (luma >= 70) & (luma <= 192) & (b - r >= 12) & (b - r <= 45) & (np.abs(g - r) <= 20)


def glow(frame):
    """A blade lit up mid-swing: bright and clearly blue (the coat's trim and her hair are greyer).
    Only searched next to a hand already found."""
    rgb = frame[..., :3].astype(int); r, b = rgb[..., 0], rgb[..., 2]
    return (frame[..., 3] > 8) & (rgb.mean(2) >= 150) & (b - r >= 25) & (b - r <= 120)


def shift(a, dy, dx):
    out = np.zeros_like(a); h, w = a.shape
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return out


def opening(mask, r=2):
    """Removes anything thinner than 2r+1 px: what is left is the body, not the blade."""
    er = mask.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1): er &= shift(mask, dy, dx)
    out = np.zeros_like(mask)
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1): out |= shift(er, dy, dx)
    return out


def _runs(t, gap):
    """(start, end) index pairs of sorted positions t split wherever the gap exceeds `gap`."""
    cut = np.nonzero(np.diff(t) > gap)[0]
    starts = np.r_[0, cut + 1]; ends = np.r_[cut, len(t) - 1]
    return zip(starts, ends)


def find(frame, near=None):
    """near: the hilt in a neighbouring frame. Given it, glowing and over-the-coat blades count too,
    as long as their hilt stays within NEAR px of it -- the hand never jumps between frames."""
    solid = frame[..., 3] > 8
    cand = steel(frame) | glow(frame) if near is not None else steel(frame)
    ys, xs = np.nonzero(cand)
    if len(xs) < MIN_SPAN:
        return None
    h, w = solid.shape
    dark = solid & (frame[..., :3].astype(int).mean(2) < 70)
    cy, cx = (np.mean(np.nonzero(dark), 1) if dark.any() else (h / 2, w / 2))
    best, best_score = None, 0.0
    for ang in ANGLES:
        d = np.array([np.cos(ang), np.sin(ang)]); n = np.array([-d[1], d[0]])
        rho = xs * n[0] + ys * n[1]
        hist = np.bincount(np.round(rho - rho.min()).astype(int))
        for peak in np.argsort(hist)[-3:]:
            if hist[peak] < MIN_SPAN * 0.5:
                continue
            r0 = peak + rho.min()
            on = np.abs(rho - r0) <= BAND
            t = xs[on] * d[0] + ys[on] * d[1]; order = np.argsort(t); t = t[order]
            px, py = xs[on][order], ys[on][order]
            for s, e in _runs(t, GAP):
                span = t[e] - t[s]
                if span < MIN_SPAN or (e - s + 1) < span * 0.7:
                    continue
                # Air on both sides of the line is what tells a blade from the coat's trim.
                qx, qy = px[s:e + 1], py[s:e + 1]
                free = 0
                for sx, sy in ((qx + n[0] * SIDE, qy + n[1] * SIDE), (qx - n[0] * SIDE, qy - n[1] * SIDE)):
                    ix, iy = np.round(sx).astype(int), np.round(sy).astype(int)
                    inside = (ix >= 0) & (ix < w) & (iy >= 0) & (iy < h)
                    air = np.ones(len(ix), bool); air[inside] = ~solid[iy[inside], ix[inside]]
                    free = air if isinstance(free, int) else free & air
                thin = free.mean()
                a = np.array([qx[0], qy[0]], float); b = np.array([qx[-1], qy[-1]], float)
                a = a - n * (a @ n - r0); b = b - n * (b @ n - r0)     # ends back onto the fitted line
                if near is None:
                    score = span * (0.25 + thin)
                    if thin < 0.3 or score <= best_score:
                        continue
                    if np.hypot(*(a - (cx, cy))) > np.hypot(*(b - (cx, cy))):
                        a, b = b, a
                else:
                    if np.hypot(*(b - near)) < np.hypot(*(a - near)):
                        a, b = b, a
                    # Still partly in the air: lines lying wholly on the coat or in slash FX are what fooled it.
                    score = span * (0.25 + thin)
                    if thin < 0.2 or span < NEAR_SPAN or np.hypot(*(a - near)) > NEAR or score <= best_score:
                        continue
                best, best_score = (a, b), score
    return best


def strip(frames):
    """Blade per frame; misses next to a found frame get a second, hand-guided look."""
    found = [find(f) for f in frames]
    changed = True
    while changed:
        changed = False
        for i, f in enumerate(frames):
            if found[i] is not None:
                continue
            for j in (i - 1, i + 1):
                if 0 <= j < len(frames) and found[j] is not None and found[i] is None:
                    found[i] = find(f, found[j][0])
                    changed |= found[i] is not None
    return found


def erase(frame, hilt, tip):
    """Clear the old blade where it stands free of the body; over the body the new blade covers it."""
    solid = frame[..., 3] > 8; h, w = solid.shape
    body = opening(solid)
    axis = tip - hilt; length = np.hypot(*axis); d = axis / length; n = np.array([-d[1], d[0]])
    gy, gx = np.mgrid[0:h, 0:w]
    rel_x, rel_y = gx - hilt[0], gy - hilt[1]
    along = rel_x * d[0] + rel_y * d[1]; across = np.abs(rel_x * n[0] + rel_y * n[1])
    gone = (along > 1.0) & (along < length + 2.5) & (across <= 2.3) & solid & ~body
    out = frame.copy(); out[gone] = 0
    return out
