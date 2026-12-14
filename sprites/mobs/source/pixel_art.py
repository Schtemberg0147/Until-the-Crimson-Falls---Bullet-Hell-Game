"""The pixel pass every sprite here goes through: 4x render and object-ID render -> one finished cell.

Majority downsampling, hard alpha, darkened creases between parts, 1 px outline.
"""
import numpy as np
from PIL import Image

K = 4                                                # render pixels per sprite pixel
OUTLINE = (30, 26, 44)
REDS = np.array([255 * (1.055 * (g / 16) ** (1 / 2.4) - 0.055) for g in range(1, 17)])
NEAR = ((0, 1), (0, -1), (1, 0), (-1, 0))


def near(a, dy, dx): return np.roll(a, (dy, dx), (0, 1))


def blocks(path):
    a = np.asarray(Image.open(path).convert("RGBA")).astype(np.int64); N = len(a) // K
    return a.reshape(N, K, N, K, 4).transpose(0, 2, 1, 3, 4).reshape(N, N, K * K, 4)


def mode(key, solid):
    """Most common solid value in every block, -1 where there is none."""
    key = np.where(solid, key, -1)
    counts = ((key[..., :, None] == key[..., None, :]) & solid[..., None, :]).sum(-1)
    return np.take_along_axis(key, counts.argmax(-1)[..., None], -1)[..., 0]


def priorities(table):
    """Group -> how far in front it sits; a part is darkened where one in front of it overlaps. Unlisted groups stay clean."""
    out = np.zeros(17)
    for group, prio in table.items(): out[group] = prio
    return out


def finish(path, prio, glowing, glow_outline, glow, unlit=(), face=None):
    """Finished cell from <path>.png and <path>_id.png.

    The glowing groups tint the pixels they touch, except on unlit groups, and get their own outline colour.
    """
    b = blocks(path + ".png"); solid = b[..., 3] > 127
    rgb = mode((b[..., 0] << 16) | (b[..., 1] << 8) | b[..., 2], solid); opaque = solid.sum(-1) >= K * K // 2
    img = np.stack([rgb >> 16 & 255, rgb >> 8 & 255, rgb & 255], -1) * opaque[..., None]
    b = blocks(path + "_id.png")
    ids = mode(np.abs(b[..., 0, None] - REDS).argmin(-1) + 1, b[..., 3] > 127)
    ids = np.where(opaque, np.maximum(ids, 0), 0)

    dark, lit, ring, by_glow = (np.zeros(ids.shape, bool) for _ in range(4))
    for dy, dx in NEAR:
        nid = near(ids, dy, dx)
        dark |= (prio[nid] > prio[ids]) & (prio[ids] > 0)
        lit |= np.isin(nid, glowing) & opaque & ~np.isin(ids, [*glowing, *unlit])
        ring |= near(opaque, dy, dx) & ~opaque; by_glow |= np.isin(nid, glowing)
    img[dark] = img[dark] * (0.66, 0.64, 0.76)
    img[lit] = img[lit] * 0.55 + np.array(glow) * 0.45
    if face: face(img, ids)
    img[ring] = OUTLINE; img[ring & by_glow] = glow_outline
    out = np.dstack([img, (opaque | ring) * 255]).astype(np.uint8)
    edge = np.ones(ids.shape, bool); edge[1:-1, 1:-1] = False
    assert not out[edge, 3].any(), f"{path} touches the cell edge"
    return out
