"""Frey's elemental weapon sets: her own frames with the drawn-in sword and bow swapped for Blender-rendered ones.

For each element, every sword strip (idle, run, the three attacks) gets its old blade found and cleared
(blade_find.py) and the new sword, pixelized from the render nearest to the old blade's angle and length, put in
the hand: blade and guard over the body, the grip under it, so the hand still holds it. Every bow strip gets the
same with bow_find.py and the bow render nearest in angle, length and bend; her string and arrow stay, so a pulled
string still meets the new tips. The attack FX (blue slash arcs, purple shots) are recoloured to the element.
The derived strips -- moving attacks, charge sheets, dash -- are then rebuilt from these by gen_motion.py.

Output mirrors adult_mc/: elements/<element>/strips/..., elements/<element>/attacks/{sword,bow}/strips/...

usage: python element_swords.py <sword_raw> <bow_raw> [fire,wind,...]
       (raw renders from build_element_swords.py and build_element_bows.py)
"""
import glob, math, sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE)); sys.path.insert(0, str(ROOT.parents[1] / "mobs" / "source"))
import gen_motion
import bow_find
from blade_find import erase, strip
from pixel_art import finish, priorities

RAW, BOW_RAW = Path(sys.argv[1]), Path(sys.argv[2])
BENDS = {"relaxed": 0.0, "drawn": 0.085}  # as build_element_bows.py renders them: past this grip depth / length, drawn
ANGLES, TILTS, CELL = 32, (1.0, 0.75, 0.5, 0.3), 96          # as build_element_swords.py renders them
DIRS = gen_motion.DIRS
PRIO = priorities({1: 1, 2: 2, 3: 2, 4: 3, 5: 4, 6: 3})
# Glowing parts' outline and the tint they throw on the metal round them.
GLOW = {"fire": ((110, 30, 10), (255, 150, 60)), "wind": ((20, 90, 80), (130, 255, 205)),
        "lightning": ((110, 90, 10), (255, 236, 110)), "ice": ((30, 90, 130), (176, 242, 255))}
# Slash-arc ramp per element, deep -> base (the kit's accent colour) -> pale, picked by the arc pixel's brightness.
ARC = {"fire": ((150, 34, 12), (255, 107, 43), (255, 226, 150)), "wind": ((20, 120, 80), (110, 255, 184), (226, 255, 240)),
       "lightning": ((150, 110, 10), (255, 232, 83), (255, 252, 214)), "ice": ((28, 96, 160), (92, 225, 255), (222, 250, 255))}
SWORD_STRIPS = ["strips/sword_idle", "strips/sword_run", "attacks/sword/strips/sword1_twin_crescent",
                "attacks/sword/strips/sword2_earthsplitter", "attacks/sword/strips/sword3_piercing_tempest"]
BOW_STRIPS = ["strips/bow_idle", "strips/bow_run", "attacks/bow/strips/bow1_normal_shot",
              "attacks/bow/strips/bow2_spin_slide_volley", "attacks/bow/strips/bow3_charged_heavy_shot"]
BOW_PRIO = priorities({1: 1, 2: 2, 3: 2, 4: 3, 5: 4})
HAND = 3.5          # px round the grip where her hand stays on top of the bow


def cells(element):
    out, glow = {}, GLOW[element]
    for ai in range(ANGLES):
        for ti in range(len(TILTS)):
            out[ai, ti] = finish(str(RAW / element / f"a{ai:02d}_t{ti}"), PRIO, [5], *glow)
    return out


def bow_cells(element):
    out, glow = {}, GLOW[element]
    for bend in BENDS:
        for ai in range(ANGLES):
            for ti in range(len(TILTS)):
                out[bend, ai, ti] = finish(str(BOW_RAW / element / f"{bend}_a{ai:02d}_t{ti}"), BOW_PRIO, [5], *glow)
    return out


def plain_colours():
    """Every colour in her FX-free frames (idle, walk, run). Her eyes are purple, so the FX test must spare these."""
    seen = set()
    for p in glob.glob(str(ROOT / "strips" / "*idle_*.png")) + glob.glob(str(ROOT / "strips" / "*run_*.png")):
        a = np.asarray(Image.open(p).convert("RGBA")).reshape(-1, 4)
        a = a[a[:, 3] > 0, :3].astype(np.int64)
        seen |= set(np.unique((a[:, 0] << 16) | (a[:, 1] << 8) | a[:, 2]).tolist())
    return np.array(sorted(seen))


PLAIN = None


def recolor(frame, element):
    """The attack FX are drawn cyan-blue (sword) and purple (bow); none of those colours are on Frey herself."""
    rgb = frame[..., :3].astype(float); r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    key = (frame[..., 0].astype(np.int64) << 16) | (frame[..., 1].astype(np.int64) << 8) | frame[..., 2]
    fx = (frame[..., 3] > 0) & (((g - r >= 25) & (b - g >= 8)) | ((b - g >= 50) & (r - g >= 15))) & ~np.isin(key, PLAIN)
    if not fx.any():
        return frame
    t = np.clip((rgb[fx].mean(1) - 100) / 150, 0, 1)[:, None]
    deep, base, pale = (np.array(c, float) for c in ARC[element])
    col = np.where(t < 0.5, deep + (base - deep) * (t / 0.5), base + (pale - base) * ((t - 0.5) / 0.5))
    out = frame.copy(); out[fx, :3] = col.round().astype(np.uint8)
    return out


def place(frame, cell, hilt, d):
    """Guard on the hilt; pixels ahead of it on top of the body, the grip behind it only into empty space."""
    out = frame.copy(); h, w = out.shape[:2]
    ys, xs = np.nonzero(cell[..., 3])
    ox, oy = int(round(hilt[0])) - CELL // 2, int(round(hilt[1])) - CELL // 2
    tx, ty = xs + ox, ys + oy
    ok = (tx >= 0) & (tx < w) & (ty >= 0) & (ty < h)
    xs, ys, tx, ty = xs[ok], ys[ok], tx[ok], ty[ok]
    ahead = (xs - CELL // 2) * d[0] + (ys - CELL // 2) * d[1] > 0.5
    free = out[ty, tx, 3] == 0
    put = ahead | free
    out[ty[put], tx[put]] = cell[ys[put], xs[put]]
    return out


def place_bow(frame, cell, mid, grip):
    """Bow centred on the string line; over the body except at her hand on the grip."""
    out = frame.copy(); h, w = out.shape[:2]
    ys, xs = np.nonzero(cell[..., 3])
    ox, oy = int(round(mid[0])) - CELL // 2, int(round(mid[1])) - CELL // 2
    tx, ty = xs + ox, ys + oy
    ok = (tx >= 0) & (tx < w) & (ty >= 0) & (ty < h)
    xs, ys, tx, ty = xs[ok], ys[ok], tx[ok], ty[ok]
    hand = (np.hypot(tx - grip[0], ty - grip[1]) <= HAND) & (out[ty, tx, 3] > 0)
    out[ty[~hand], tx[~hand]] = cell[ys[~hand], xs[~hand]]
    return out


def build_bows(element, bows, full):
    base = ROOT / "elements" / element
    missed = 0
    for name in BOW_STRIPS:
        for d in DIRS:
            new = []
            frames = gen_motion.frames(ROOT / f"{name}_{d}.png")
            hits = [bow_find.find(f) for f in frames]
            for i, (f, hit) in enumerate(zip(frames, hits)):
                clean = recolor(bow_find.erase(f, hit), element)        # no old wood left, found or not
                if hit is None:              # lost in a flash: hold the bow where the nearest frame has it
                    near = [hits[j] for j in (i - 1, i + 1, i - 2, i + 2) if 0 <= j < len(hits) and hits[j] is not None]
                    if not near:
                        new.append(clean); missed += 1; continue
                    hit = near[0]
                a, b, belly, stave = hit
                length = math.hypot(*(b - a)); mid = (a + b) / 2
                ys, xs = np.nonzero(stave)
                depth = float(((np.stack([xs, ys], 1) - mid) @ belly).max())
                bend = "drawn" if depth / length > BENDS["drawn"] else "relaxed"
                ai = round(-math.degrees(math.atan2(belly[1], belly[0])) / (360 / ANGLES)) % ANGLES
                ti = int(np.argmin([abs(t - min(1.0, length / full)) for t in TILTS]))
                new.append(place_bow(clean, bows[bend, ai, ti], mid, mid + belly * depth))
            gen_motion.save(new, base / f"{name}_{d}.png")
    Image.fromarray(bows["relaxed", 0, 0]).save(base / f"{element}_bow.png")
    print(f"{element}: {len(BOW_STRIPS) * len(DIRS)} bow strips ({missed} frames with no bow showing)")


def bow_length():
    """The old bow's full tip-to-tip length; shorter means tipped toward the camera."""
    lengths = []
    for d in DIRS:
        for f in gen_motion.frames(ROOT / f"attacks/bow/strips/bow1_normal_shot_{d}.png"):
            hit = bow_find.find(f)
            if hit is not None: lengths.append(math.hypot(*(hit[1] - hit[0])))
    return float(np.percentile(lengths, 90))


def build(element, swords, full):
    base = ROOT / "elements" / element
    missed = 0
    for name in SWORD_STRIPS:
        for d in DIRS:
            frames = gen_motion.frames(ROOT / f"{name}_{d}.png")
            new = []
            for f, hit in zip(frames, strip(frames)):
                if hit is None:              # blade hidden behind her this frame: nothing to swap
                    new.append(recolor(f, element)); missed += 1; continue
                hilt, tip = hit; axis = tip - hilt; length = math.hypot(*axis); u = axis / length
                ai = round(-math.degrees(math.atan2(u[1], u[0])) / (360 / ANGLES)) % ANGLES   # renders turn counter-clockwise, y up
                ti = int(np.argmin([abs(t - min(1.0, length / full)) for t in TILTS]))
                new.append(place(recolor(erase(f, hilt, tip), element), swords[ai, ti], hilt, u))
            gen_motion.save(new, base / f"{name}_{d}.png")
    Image.fromarray(swords[0, 0]).save(base / f"{element}_sword.png")
    print(f"{element}: {len(SWORD_STRIPS) * len(DIRS)} sword strips ({missed} frames with no blade showing)")


def derive(element):
    """The moving, charging and dashing strips come from the element's strips exactly as Frey's own do."""
    gen_motion.ROOT = ROOT / "elements" / element
    counts = gen_motion.build_attacks(), gen_motion.build_charges(), gen_motion.build_dash()
    print(f"{element}: {counts[0]} moving, {counts[1]} charge, {counts[2]} dash")


def full_length():
    """The old blade's full length: the long end of what was found, so shorter means tipped toward the camera."""
    lengths = []
    for d in DIRS:
        for hit in strip(gen_motion.frames(ROOT / f"strips/sword_run_{d}.png")):
            if hit is not None: lengths.append(math.hypot(*(hit[1] - hit[0])))
    return float(np.percentile(lengths, 90))


if __name__ == "__main__":
    PLAIN = plain_colours()
    full, bow_full = full_length(), bow_length()
    for element in sys.argv[3].split(",") if len(sys.argv) > 3 else GLOW:
        build(element, cells(element), full)
        build_bows(element, bow_cells(element), bow_full)
        derive(element)
