"""Turn combat_render.py's raw 4x renders into 256 px pixel-art strips: <out_dir>/<anim>_<dir>.png.

Same rules as the base characters: majority downsampling, hard alpha, darkened creases between parts, 1 px outline,
eyes painted at their projected positions. Slash effects are composited last with a stepped opacity and no outline,
unless --no-fx is given: then the strips hold only the body and weapon, and the smooth VFX flipbooks play on top in Godot.

usage: python combat_pixelize.py <kyle|shirou> <raw_dir> <out_dir> [--no-fx] [--aura-outline R,G,B]
       (--aura-outline: the rim round Kyle's arm, for an arm drawn in another weapon's colour)
"""
import glob, json, os, sys
from multiprocessing import Pool

import numpy as np
from PIL import Image

NO_FX = "--no-fx" in sys.argv
CHAR, RAW, OUT = [a for a in sys.argv[1:] if not a.startswith("--") and "," not in a][:3]
K, CELL = 4, 256
CHARGE_COLUMNS = 4
OUTLINE = (30, 26, 44)
AURA_OUTLINE = tuple(map(int, sys.argv[sys.argv.index("--aura-outline") + 1].split(","))) if "--aura-outline" in sys.argv else (16, 32, 104)
GEAR, FX = 14, 15
# ID groups and priorities come from each character's own pixelize script; 14 is the spectral arm / spear and buckler.
PRIO = {"kyle": {1: 1, 2: 2, 3: 3, 13: 3.5, 4: 4, 5: 4, 6: 5, 7: 6, 9: 6, 10: 6, 11: 7, GEAR: 8},
        "shirou": {3: 1, 4: 2, 2: 2.5, 1: 3, 6: 3.5, 5: 4, 13: 4.2, 7: 4.5, 9: 4.5, 11: 7, GEAR: 8}}[CHAR]
NO_CREASE = {"kyle": [0, 8, 10, 12, GEAR], "shirou": [0, 7, 8, 9, 10, 12, GEAR]}[CHAR]
PRIO_LUT = np.array([PRIO.get(g, 0) for g in range(16)], float)
P = {"kyle": "MN_", "shirou": "TB_"}[CHAR]


def srgb(v): return 255 * (v * 12.92 if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055)


REDS = np.array([srgb(g / 16.0) for g in range(1, 16)], np.float32)


def blocks(path):
    """The image as (rows, cols, 16, 4) blocks, cropped to what is drawn, plus the crop's cell offset."""
    a = np.asarray(Image.open(path).convert("RGBA"))
    ys, xs = np.nonzero(a[..., 3] > 127)
    if len(ys) == 0: return None, 0, 0
    y0, y1, x0, x1 = ys.min() // K, ys.max() // K + 1, xs.min() // K, xs.max() // K + 1
    a = a[y0 * K:y1 * K, x0 * K:x1 * K]
    return a.reshape(y1 - y0, K, x1 - x0, K, 4).transpose(0, 2, 1, 3, 4).reshape(y1 - y0, x1 - x0, K * K, 4), y0, x0


def mode_rgb(path):
    out = np.zeros((CELL, CELL, 4), np.uint8)
    b, y, x = blocks(path)
    if b is None: return out
    rgb = b[..., :3].astype(np.int64); solid = b[..., 3] > 127
    key = np.where(solid, (rgb[..., 0] << 16) | (rgb[..., 1] << 8) | rgb[..., 2], -1)
    counts = ((key[..., :, None] == key[..., None, :]) & solid[..., None, :]).sum(-1)
    best = np.take_along_axis(key, counts.argmax(-1)[..., None], -1)[..., 0]
    opaque = solid.sum(-1) >= K * K // 2
    cell = np.stack([(best >> 16) & 255, (best >> 8) & 255, best & 255, opaque * 255], -1).astype(np.uint8)
    cell[~opaque] = 0
    out[y:y + cell.shape[0], x:x + cell.shape[1]] = cell
    return out


def mode_id(path):
    out = np.zeros((CELL, CELL), np.int64)
    b, y, x = blocks(path)
    if b is None: return out
    g = np.abs(b[..., 0, None].astype(np.float32) - REDS).argmin(-1) + 1
    g[b[..., 3] <= 127] = 0
    votes = np.stack([(g == i).sum(-1) for i in range(1, 16)], -1)
    ids = np.where(votes.max(-1) > 0, votes.argmax(-1) + 1, 0)
    out[y:y + ids.shape[0], x:x + ids.shape[1]] = ids
    return out


NEAR = ((0, 1), (0, -1), (1, 0), (-1, 0))


def near(a, dy, dx): return np.roll(np.roll(a, dy, 0), dx, 1)


def crease(img, ids):
    prio = PRIO_LUT[ids]; dark = np.zeros(ids.shape, bool)
    for dy, dx in NEAR:
        nid = near(ids, dy, dx)
        dark |= (img[..., 3] > 0) & (nid != ids) & (nid != 0) & (PRIO_LUT[nid] > prio) & ~np.isin(ids, NO_CREASE) & ~np.isin(nid, [8, 12])
    img[dark, :3] = (img[dark, :3] * np.array([0.66, 0.64, 0.76])).astype(np.uint8)


def outline(img, ids):
    solid = img[..., 3] > 0; body = solid & (ids != GEAR)
    ring, by_body = np.zeros_like(solid), np.zeros_like(solid)
    for dy, dx in NEAR:
        ring |= near(solid, dy, dx); by_body |= near(body, dy, dx)
    ring &= ~solid
    img[ring] = (*OUTLINE, 255)
    if CHAR == "kyle": img[ring & ~by_body] = (*AURA_OUTLINE, 255)      # blue rim, so the flame never looks inked


def paint_kyle(img, eye, ids):
    """Right eye open, left eye shut under a vertical scar, short scar at the corner of the lips."""
    LASH, IRIS, LOW, LIGHT = (20, 16, 20), (14, 12, 16), (64, 36, 26), (240, 240, 244)
    BROW, SCAR, LIP = (44, 42, 50), (204, 150, 124), (190, 134, 108)
    L, R = eye["MN_EyeLoc.L"], eye["MN_EyeLoc.R"]
    for (x, y, facing), closed in ((L, True), (R, False)):
        if facing < 0.05: continue
        fx, iy = x * CELL, int((1 - y) * CELL) - 1
        w = 2 if facing > 0.4 else 1
        x0 = int(round(fx - 1)) if w == 2 else int(fx)
        if w == 1 and ids[iy + 1, x0] not in (10, 12): continue
        for dx in range(w):
            rows = ((1, LASH),) if closed else ((0, LASH), (1, LIGHT if dx == 0 or w == 1 else IRIS), (2, LOW))
            for dy, col in rows:
                if img[iy + dy, x0 + dx, 3]: img[iy + dy, x0 + dx, :3] = col
            if ids[iy - 2, x0 + dx] in (10, 12): img[iy - 2, x0 + dx, :3] = BROW
        if closed:
            xs = x0 + (1 if w == 2 else 0)
            for yy in (iy - 3, iy - 1, iy + 2, iy + 3):
                if ids[yy, xs] == 10: img[yy, xs, :3] = SCAR
    if L[2] > 0.05:
        x, y, _ = eye["MN_LipScar"]; px, py = int(x * CELL), int((1 - y) * CELL) - 1
        for xx, yy in ((px, py - 1), (px + (1 if L[0] >= R[0] else -1), py)):
            if ids[yy, xx] == 10: img[yy, xx, :3] = LIP


def paint_shirou(img, eye, ids):
    """Hazel eyes behind thin round wire glasses."""
    LASH, SCLERA, IRIS, BROW, WIRE = (34, 24, 20), (246, 246, 242), (104, 124, 46), (40, 27, 22), (62, 54, 54)
    L, R = eye["TB_EyeLoc.L"], eye["TB_EyeLoc.R"]; centre = (L[0] + R[0]) / 2 * CELL; lenses = []

    def face(xx, yy, c, groups=(10, 12)):
        if ids[yy, xx] in groups: img[yy, xx, :3] = c
    for x, y, facing in (L, R):
        if facing < 0.05: continue
        fx, iy = x * CELL, int((1 - y) * CELL) - 1
        w = 2 if facing > 0.4 else 1
        x0 = int(round(fx - 1)) if w == 2 else int(fx)
        if w == 1 and ids[iy + 1, x0] not in (10, 12): continue
        outer = 0 if fx < centre else 1
        for dx in range(w):
            if img[iy, x0 + dx, 3]: img[iy, x0 + dx, :3] = LASH
            if img[iy + 1, x0 + dx, 3]: img[iy + 1, x0 + dx, :3] = IRIS if (w == 1 or dx != outer) else SCLERA
            face(x0 + dx, iy - 2, BROW)
        lenses.append((x0, w, iy, outer))
    for x0, w, iy, outer in lenses:
        face(x0 - 1 if outer == 0 else x0 + w, iy + 1, WIRE, (10, 11, 12))
        for dx in range(w): face(x0 + dx, iy + 2, WIRE)
    if len(lenses) == 2:
        (a0, aw, ay, _), (b0, _, by, _) = sorted(lenses)
        for xx in range(a0 + aw, b0): face(xx, min(ay, by) + 1, WIRE)


def frame(job):
    key, meta = job
    path = os.path.join(RAW, key)
    img, ids = mode_rgb(path + ".png"), mode_id(path + "_id.png")
    crease(img, ids)
    gear = img.copy()
    {"kyle": paint_kyle, "shirou": paint_shirou}[CHAR](img, meta["eyes"], ids)
    img[ids == GEAR] = gear[ids == GEAR]                 # a weapon in front of the face stays in front
    outline(img, ids)
    if meta["fx"] and not NO_FX:
        fx = mode_rgb(path + "_fx.png"); on = (mode_id(path + "_fxid.png") == FX) & (fx[..., 3] > 0)
        a = meta["fx"]; over = on & (img[..., 3] > 0); bare = on & ~over
        img[over, :3] = (fx[over, :3] * a + img[over, :3] * (1 - a)).astype(np.uint8)
        img[bare, :3] = fx[bare, :3]; img[bare, 3] = int(255 * a)
    return key, img


if __name__ == "__main__":
    meta = {}
    for p in glob.glob(os.path.join(RAW, "meta_*.json")): meta.update(json.load(open(p)))
    strips = {}
    with Pool() as pool:
        for key, img in pool.imap_unordered(frame, sorted(meta.items()), 8):
            name, f = key.rsplit("_", 1); strips.setdefault(name, {})[int(f)] = img
    os.makedirs(OUT, exist_ok=True)
    for name, by_frame in strips.items():
        cells = [by_frame[f] for f in sorted(by_frame)]
        cols = CHARGE_COLUMNS if "_charge_" in name else len(cells)
        rows = [np.concatenate(cells[i:i + cols], 1) for i in range(0, len(cells), cols)]
        folder = os.path.join(OUT, "..", "strips") if name.startswith("form_switch") else OUT     # Kyle's morph lives with his base strips
        Image.fromarray(np.concatenate(rows, 0)).save(os.path.join(folder, name.lower() + ".png"), optimize=True)
    print(f"{CHAR}: {len(strips)} strips, {len(meta)} frames")
