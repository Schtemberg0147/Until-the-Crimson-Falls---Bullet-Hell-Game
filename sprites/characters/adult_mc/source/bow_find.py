"""Find Frey's drawn-in bow in one frame: the longest arc of its brown wood (her belt and straps are other browns).

find(frame) -> (tip_a, tip_b, belly, stave) or None: belly is the unit vector the limbs bow out toward, stave a
mask of the bow's own wood. Her hand, the string and the arrow cut the bow into pieces, and the arrow shaft is the
same wood, so the bow is fitted as one arc (a circle, or a line when it is held straight) through all the wood
nearby: the arc with the most wood on it, its pieces allowed short gaps. erase() clears every bit of the old wood
and its outline but the nocked arrow, and keeps the string, so a drawn string still meets the new tips.
Used by element_swords.py.
"""
import numpy as np

from blade_find import opening

WOOD = np.array([(63, 43, 31), (97, 70, 48), (92, 67, 49), (94, 68, 48), (77, 55, 41), (71, 49, 35)])
NEAR = 3            # colour distance that still counts as the wood
MIN_SPAN = 14       # shorter runs of wood are a strap or the quiver, not the bow
BAND = 2.2          # px off the arc that still counts as on it
GAP = 10            # px of arc a hand or the string may hide
REACH = 6.0         # px off the arc that wood joined to it still belongs to the bow: straight limbs, bent tips
HOP = 6.0           # px between wood pieces still joined into the bow
MIN_RADIUS = 18     # tighter curves are a strap or a buckle, never the bow
TRIES = 700


def wood(frame):
    rgb = frame[..., :3].astype(int)
    d = np.abs(rgb[..., None, :] - WOOD).max(-1).min(-1)
    return (frame[..., 3] > 8) & (d <= NEAR)


def components(mask):
    """8-connected labels, largest first, as lists of (y, x) arrays."""
    seen = np.zeros_like(mask); out = []
    for y, x in zip(*np.nonzero(mask)):
        if seen[y, x]:
            continue
        stack, pts = [(y, x)], []; seen[y, x] = True
        while stack:
            cy, cx = stack.pop(); pts.append((cy, cx))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = cy + dy, cx + dx
                    if 0 <= ny < mask.shape[0] and 0 <= nx < mask.shape[1] and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True; stack.append((ny, nx))
        out.append(np.array(pts))
    return sorted(out, key=len, reverse=True)


def grow(mask, r):
    out = mask.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1): out |= np.roll(np.roll(mask, dy, 0), dx, 1)
    return out


def _run(t, gap):
    """Index range (start, end) of the longest stretch of sorted t with no step above gap."""
    if len(t) == 0: return 0, -1
    cut = np.nonzero(np.diff(t) > gap)[0]
    starts = np.r_[0, cut + 1]; ends = np.r_[cut, len(t) - 1]
    k = int(np.argmax(ends - starts)); return starts[k], ends[k]


def _off(pts, model):
    """Distance of every point from the model's curve."""
    if model[0] == "line":
        _, p, d = model; return np.abs((pts - p) @ np.array([-d[1], d[0]]))
    _, c, r = model; return np.abs(np.hypot(*(pts - c).T) - r)


def _score(pts, model):
    """Pixels on the model's longest unbroken stretch, and their position along it."""
    on = _off(pts, model) <= BAND
    if model[0] == "line":
        _, p, d = model; t = (pts[on] - p) @ d
    else:
        _, c, r = model
        rel = pts - c
        ang = np.arctan2(rel[on, 1], rel[on, 0])
        ang = (ang - ang.mean() + np.pi) % (2 * np.pi) - np.pi   # unwrap around where the wood is
        t = ang * r
    idx = np.nonzero(on)[0]; order = np.argsort(t); t, idx = t[order], idx[order]
    s, e = _run(t, GAP)
    return idx[s:e + 1], t[s:e + 1]


def _circle(a, b, c):
    """Centre and radius through three points, or None when they are (nearly) in a line."""
    d = 2 * (a[0] * (b[1] - c[1]) + b[0] * (c[1] - a[1]) + c[0] * (a[1] - b[1]))
    if abs(d) < 1e-6: return None
    sa, sb, sc = a @ a, b @ b, c @ c
    ux = (sa * (b[1] - c[1]) + sb * (c[1] - a[1]) + sc * (a[1] - b[1])) / d
    uy = (sa * (c[0] - b[0]) + sb * (a[0] - c[0]) + sc * (b[0] - a[0])) / d
    centre = np.array([ux, uy]); return centre, float(np.hypot(*(a - centre)))


def stave(frame):
    """Pixels (y, x) of the bow's wood, without the arrow, or None."""
    mask = wood(frame)
    # All the wood in the frame, not one connected piece: her hand cuts the bow in two.
    g = np.argwhere(mask)
    if len(g) < MIN_SPAN:
        return None
    pts = g[:, ::-1].astype(float)                           # (x, y)
    rng = np.random.default_rng(len(pts))                    # same frame, same answer
    best, best_n, best_m = None, 0, None
    for _ in range(TRIES):
        a, b, c = pts[rng.choice(len(pts), 3, replace=False)]
        if np.hypot(*(c - a)) < MIN_SPAN * 0.5:
            continue
        circ = _circle(a, b, c)
        models = [("line", a, (c - a) / np.hypot(*(c - a)))]
        if circ is not None and circ[1] >= MIN_RADIUS and circ[1] < 400: models.append(("circle", *circ))
        for m in models:
            idx, t = _score(pts, m)
            if len(idx) > best_n and len(t) and t[-1] - t[0] >= MIN_SPAN:
                best, best_n, best_m = idx, len(idx), m
    if best is None:
        return None
    # Grow along wood joined to the fitted run that stays near the curve: the limbs are not a perfect arc.
    near = np.nonzero(_off(pts, best_m) <= REACH)[0]
    take = np.zeros(len(g), bool); take[best] = True
    while True:      # hop gaps up to HOP px: the limb behind her back or her hand comes out again further on
        left = near[~take[near]]
        if not len(left): break
        d = np.hypot(*(pts[left, None] - pts[None, take]).transpose(2, 0, 1)).min(1)
        add = left[d <= HOP]
        if not len(add): break
        take[add] = True
    return g[take]


def tips(pts):
    """The two pixels furthest apart, as (x, y)."""
    d2 = ((pts[:, None] - pts[None]) ** 2).sum(-1); i, j = np.unravel_index(d2.argmax(), d2.shape)
    return pts[i].astype(float), pts[j].astype(float)


def find(frame):
    comp = stave(frame)
    if comp is None:
        return None
    pts = comp[:, ::-1].astype(float)                        # (x, y)
    a, b = tips(pts)
    if np.hypot(*(b - a)) < MIN_SPAN:
        return None
    chord = (b - a) / np.hypot(*(b - a)); n = np.array([-chord[1], chord[0]])
    dev = (pts - (a + b) / 2) @ n
    solid = frame[..., 3] > 8
    body = solid & (frame[..., :3].astype(int).mean(2) < 70)
    if max(dev.max(), -dev.min()) >= 1.5:
        belly = n if dev.max() > -dev.min() else -n
    else:                                                    # a straight stave: its belly faces away from her
        centre = np.mean(np.nonzero(body), 1)[::-1] if body.any() else np.array(frame.shape[1::-1]) / 2
        belly = n if ((a + b) / 2 - centre) @ n > 0 else -n
    mask = np.zeros(frame.shape[:2], bool); mask[comp[:, 0], comp[:, 1]] = True
    return a, b, belly, mask


def arrow(frame, hit):
    """The nocked arrow: wood off the bow on a straight line through the grip, pointing the way the bow faces."""
    a, b, belly, stave = hit
    rest = wood(frame) & ~grow(stave, 1)
    pts = np.argwhere(rest)[:, ::-1].astype(float)
    out = np.zeros(frame.shape[:2], bool)
    if len(pts) < 8:
        return out
    mid = (a + b) / 2
    ys, xs = np.nonzero(stave); grip = mid + belly * float(((np.stack([xs, ys], 1) - mid) @ belly).max())
    best = None
    for ang in np.deg2rad(np.arange(0.0, 180.0, 2.0)):
        d = np.array([np.cos(ang), np.sin(ang)])
        if abs(d @ belly) < np.cos(np.deg2rad(40)):          # an arrow flies the way the bow faces
            continue
        n = np.array([-d[1], d[0]]); r0 = grip @ n
        on = np.abs(pts @ n - r0) <= 2.0                     # through the grip, where it is nocked
        if on.sum() >= 8 and (best is None or on.sum() > best.sum()):
            best = on
    if best is not None:
        q = pts[best].astype(int); out[q[:, 1], q[:, 0]] = True
    return out


def erase(frame, hit):
    """Clear all the old bow's wood (every brown run but the nocked arrow) and its dark outline clear of the body."""
    keep = wood(frame) & ~arrow(frame, hit) if hit is not None else wood(frame)
    ring = grow(keep, 1)
    dark = frame[..., :3].astype(int).mean(2) < 40
    body = opening(frame[..., 3] > 8)
    gone = keep | (ring & dark & ~body)
    out = frame.copy(); out[gone] = 0
    return out
