"""Raw mob renders -> pixel art in 128 px cells (256 for the big bosses): <mob>_sheet.png and strips/<anim>_<dir>.png.

usage: python mob_pixelize.py <raw_dir> <mob_dir>
"""
import glob, json, os, sys
import numpy as np
from PIL import Image

from pixel_art import finish, priorities

RAW, OUT = sys.argv[1:3]
DIRS = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
NAME = os.path.basename(os.path.normpath(OUT))
BIG = NAME in ("hollow_lieutenant", "red_eyed_architect")
N = 256 if BIG else 128
ANIMS = {"idle": 16 if BIG else 6, "walk": 8}     # more than 8 frames wrap onto a second line
EYE, GLOWING = 12, 14
PRIO = priorities({
    # 5 legs, 2 body, 13 plates, 7 spurs, 10 head, 11 brows, 6 vines
    "briar_stalker": {5: 1, 2: 2, 13: 3, 7: 3.5, 10: 4, 11: 5, 6: 6},
    # 4 robe lining, 3 robe, 13 mantle and stole, 5 sleeves, 9 trim, 6 hands, 10 hood, 11 cowl, 7 censer and chains
    "censer_warden": {4: 1, 3: 2, 13: 3, 5: 4, 9: 4.5, 6: 5, 10: 6, 11: 6.5, 7: 8},
    # 1 legs, 2 torso, 4 inner sash, 3 sash, 5 arms, 6 hands, 7 spikes, 10 helm, 11 horns, 9 claws, 13 greatsword
    "hollow_lieutenant": {1: 1, 2: 2, 4: 3, 3: 3.5, 5: 4, 6: 4.5, 7: 5.5, 10: 6, 11: 6.5, 9: 7, 13: 8},
    # 1 trousers, 15 boots, 9 shirt, 2 robe, 4 lining, 3 overcoat, 5 lapel and cuffs, 6 sash, 13 shirt cuffs, 7 gloves, 16 mantle, 11 hair
    "red_eyed_architect": {1: 1, 15: 2, 9: 2.5, 2: 3, 4: 3.5, 3: 4, 5: 4.5, 6: 5, 13: 5.2, 7: 5.5, 16: 6, 11: 7},
}[NAME])
# The glowing part's outline, and the tint it casts on the pixels it touches.
GLOW_OUTLINE, GLOW = {"briar_stalker": ((8, 66, 58), (24, 150, 112)), "censer_warden": ((92, 10, 34), (176, 22, 50)),
                      "hollow_lieutenant": ((92, 10, 34), (150, 20, 46)), "red_eyed_architect": ((92, 10, 34), (120, 16, 42))}[NAME]
GLINT, RUBY = (255, 150, 158), (255, 30, 66)
LASH, EMBER, SMIRK = (14, 12, 18), (168, 14, 40), (128, 92, 100)


def glint_on(group):
    """A face with modelled eyes: one bright pixel where each eye that faces the camera lies on the given group."""
    def face(img, ids, eyes):
        for x, y, facing in eyes[:2]:
            if facing < 0.05: continue
            ys, xs = np.nonzero(ids == group); gap = (xs + 0.5 - x * N) ** 2 + (ys + 0.5 - y * N) ** 2
            if len(gap) and gap.min() < 9: img[ys[gap.argmin()], xs[gap.argmin()]] = GLINT
    return face


def warden_face(img, ids, eyes):
    """The Acolyte's face: two ruby eyes in the hood's shadow and a sigil upright between them."""
    def dot(x, y, c):
        if ids[y, x] in (10, 11, EYE): img[y, x] = c        # never over the censer
    (lx, ly, lf), (rx, ry, rf), (sx, sy, sf) = eyes
    centre = (lx + rx) / 2
    for x, y, facing in ((lx, ly, lf), (rx, ry, rf)):
        if facing < 0.05: continue
        px, py = int(x * N), int(y * N); dot(px, py, GLINT)
        if facing > 0.4: dot(px + (1 if x > centre else -1), py, RUBY)
    if sf > 0.4:
        px, py = int(sx * N), int(sy * N)
        for dy, c in ((-2, RUBY), (-1, GLINT), (0, RUBY)): dot(px, py + dy, c)


def architect_face(img, ids, eyes):
    """Crimson eyes under black lashes, each with a dark red flick at its outer corner, and the villain's half-smirk."""
    def dot(x, y, c):
        if ids[y, x] in (10, EYE): img[y, x] = c            # skin and brows only
    (lx, ly, lf), (rx, ry, rf), (mx, my, _) = eyes
    centre = (lx + rx) / 2
    for x, y, facing in ((lx, ly, lf), (rx, ry, rf)):
        if facing < 0.05: continue
        py = int(y * N) - 1; out = 1 if x > centre else -1
        if facing <= 0.4: dot(int(x * N), py, LASH); dot(int(x * N), py + 1, RUBY); continue
        left = round(x * N - 1); outer = left + (out > 0)
        for px in (left, left + 1): dot(px, py, LASH)
        dot(outer, py + 1, RUBY); dot(outer - out, py + 1, GLINT); dot(outer + out, py, EMBER)
    if max(lf, rf) > 0.15:
        px, py = int(mx * N), int(my * N) - 1
        if min(lf, rf) > 0.3: spots = ((-1, 0), (0, 0), (1, -1))
        else: spots = ((0, 0), (1, -1) if lf > rf else (-1, 0))
        for dx, dy in spots: dot(px + dx, py + dy, SMIRK)


FACE = {"briar_stalker": glint_on(EYE), "censer_warden": warden_face, "hollow_lieutenant": glint_on(GLOWING),
        "red_eyed_architect": architect_face}


def frame(key):
    return finish(os.path.join(RAW, key), PRIO, [GLOWING], GLOW_OUTLINE, GLOW, [EYE], lambda img, ids: FACE[NAME](img, ids, eyes[key]))


eyes = {}
for p in glob.glob(os.path.join(RAW, "eyes_*.json")): eyes.update(json.load(open(p)))
rows = []
for anim, count in ANIMS.items():
    for d in DIRS:
        cells = [frame(f"{anim}_{d}_{i}") for i in range(count)]
        strip = np.concatenate([np.concatenate(cells[i:i + 8], 1) for i in range(0, count, 8)], 0)
        Image.fromarray(strip).save(os.path.join(OUT, "strips", f"{anim}_{d}.png"), optimize=True)
        rows.append(np.pad(strip, ((0, 0), (0, 8 * N - strip.shape[1]), (0, 0))))
Image.fromarray(np.concatenate(rows, 0)).save(os.path.join(OUT, f"{NAME}_sheet.png"), optimize=True)
print(f"{NAME}: {len(rows)} strips, {len(eyes)} frames")
