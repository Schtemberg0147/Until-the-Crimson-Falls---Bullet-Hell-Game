"""Model and render Shirou's right-click formulas as his own kit: Acid, Flare, Shrapnel and Ward.

Same base as build_elements.py; formulas_pixelize.py finishes the raw 4x renders.
Per kit <k>:
  <k>_flask_0..5            quick throw: the tumbling vessel, drawn flying right with its trail behind
  <k>_zone_0..              its landing (0..7), then the zone's loop (8..13); shrapnel only bursts
  <k>_charged_flask_0..5    full charge (and F, Catalyst Concoction): a heavier, oversized vessel
  <k>_charged_zone_0..      its own, bigger landing and loop; charged shrapnel is a 20 frame pressure mine
  <k>_aura_0..5             charge-up round Shirou's feet and body while the throw is held
  <k>_hit_0..7              impact burst (landings, the charged throw leaving his hand, Catalyst's detonation)
  shrapnel_orb / ward_orb   the needles and ward bolts in flight: 3 launch + 6 flight frames, flying right
  acid: corrosive pool that shreds armour, flare: blinding phosphor flash + lantern beacon,
  shrapnel: pressurised brass canister that bursts into needles, ward: sanctuary rune seal with a bolt crystal.

usage: blender -b rift_hound.blend -P build_formulas.py -- <out.blend> <raw_dir>
"""
import math, os, random, sys
import bpy

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "mobs", "source"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mob_parts import Geo, claim, toon

OUT, RAW = sys.argv[sys.argv.index("--") + 1:]
rig = claim("RH_", "FM_")
rig.animation_data_clear(); rig.location = (0, 0, 0)
for o in list(bpy.data.objects):
    if o.type in ("MESH", "EMPTY"): bpy.data.objects.remove(o)
from vfx_parts import *                                  # after claim(): it reads the claimed scene
from mathutils import Vector as V

FLASK_CELL, BOMB_CELL, ZONE_CELL, BIG_CELL, AURA_CELL, ORB_CELL, HIT_CELL = 48, 64, 192, 256, 128, 48, 96
FLIM, BLIM, LIM, BIG, ALIM, OLIM, HLIM = 22, 30, 86, 118, 60, 22, 44
LAND, LOOP, SPIN = 8, 6, 6

# Kit colours (character_kit_data.gd): acid #6be85a, flare #ffd24c, shrapnel #e0a85c, ward #4ce8b4 with gold.
ACID = toon("Acid", "Horn", [(28, 92, 30), (62, 168, 52), (107, 232, 90), (196, 255, 170)])
ACID_DEEP = toon("AcidDeep", "Horn", [(14, 44, 20), (26, 80, 32), (44, 124, 44), (76, 170, 64)])
VAPOR = toon("Vapor", "Horn", [(64, 104, 66), (110, 160, 104), (162, 208, 146), (214, 240, 200)])
ETCH = toon("Etch", "Horn", [(20, 28, 18), (32, 44, 28), (48, 62, 38), (66, 82, 50)])
SUN = toon("Sun", "Horn", [(176, 112, 26), (236, 176, 48), (255, 210, 76), (255, 240, 176)])
SUNCORE = toon("SunCore", "Horn", [(255, 210, 110), (255, 232, 166), (255, 246, 214), (255, 255, 244)])
FLASH = toon("Flash", "Horn", [(255, 196, 96), (255, 224, 150), (255, 242, 204), (255, 252, 240)])
AMBER = toon("Amber", "Horn", [(104, 60, 24), (170, 106, 44), (224, 168, 92), (255, 220, 156)])
STEAM = toon("Steam", "Horn", [(110, 104, 100), (160, 154, 148), (206, 200, 194), (240, 236, 232)])
SMOKE = toon("Smoke", "Horn", [(30, 26, 30), (50, 44, 46), (72, 64, 64), (96, 88, 86)])
SCORCH = toon("Scorch", "Horn", [(26, 18, 16), (42, 30, 24), (60, 44, 32), (82, 60, 42)])
DUST = toon("Dust", "Horn", [(64, 58, 50), (102, 92, 78), (148, 136, 116), (196, 184, 160)])
WARD = toon("Ward", "Horn", [(18, 88, 72), (36, 156, 124), (76, 232, 180), (186, 255, 230)])
WARD_LIGHT = toon("WardLight", "Horn", [(120, 240, 200), (170, 250, 224), (214, 255, 240), (240, 255, 250)])
RUNE = toon("Rune", "Horn", [(12, 44, 42), (20, 68, 62), (32, 96, 84), (48, 124, 106)])
GILD = toon("Gild", "Horn", [(120, 84, 30), (196, 150, 58), (242, 213, 126), (255, 244, 196)])
PAPER = toon("Paper", "Horn", [(110, 92, 64), (170, 150, 112), (220, 204, 164), (246, 236, 206)])
GLASS = toon("Glass", "Horn", [(70, 90, 110), (130, 160, 180), (190, 215, 230), (236, 248, 255)])
CORK = toon("Cork", "Horn", [(60, 36, 22), (110, 70, 40), (160, 110, 66), (200, 156, 100)])
STEEL = toon("Steel", "Horn", [(38, 42, 60), (92, 100, 128), (168, 176, 200), (236, 240, 250)])
BRASS = toon("Brass", "Horn", [(72, 44, 26), (142, 96, 40), (214, 164, 72), (255, 236, 168)])


# ---------- shared shapes ----------
def axes(rot, cx=0.0, cy=0.0):
    """Local axes of a spinning vessel centred on (cx, cy): a along its length, b across it."""
    return lambda a, b=0.0, z=0.0: (cx + a * cos(rot) - b * sin(rot), cy + a * sin(rot) + b * cos(rot), z)


def shards(g, f, r0s, n=6, size=1.6, seed=0.3):
    """Glass of the broken vessel flying out of the impact for the first frames."""
    if f >= len(r0s): return
    for k in range(n):
        a = k * tau / n + seed; r0 = r0s[f]
        crystal(g, (r0 * cos(a), r0 * sin(a), 4), ((r0 + 5) * cos(a + 0.3), (r0 + 5) * sin(a + 0.3), 5), size, 4, k)


def splash(g, reach, start, width, n, lim, z=1.0, seed=7, ph=0.0):
    """Liquid thrown outward from the centre in curling tongues."""
    if reach - start < 2: return
    fixed = random.Random(seed)
    for k in range(n):
        a = k * tau / n + fixed.uniform(-0.2, 0.2); curl = fixed.choice((-1, 1)) * fixed.uniform(0.3, 0.6)
        pts, radii = [], []
        for i in range(8):
            s = i / 7; r = start + (reach - start) * s; an = a + curl * s * 0.6 + 0.15 * sin(ph * 1.7 + a * 3)
            pts.append(fit((r * cos(an), r * sin(an), z), lim)); radii.append(width * (1 - s) ** 0.7 + 0.3)
        tube(g, pts, radii)


def dashes(g, R, r, n, ph, frac=0.55, z=0.0, upto=1.0):
    """Dashed circle; upto < 1 draws only the first part of it, so it can draw itself in."""
    for k in range(int(n * upto + 0.999)):
        a0 = ph + k * tau / n; arc(g, (0, 0), R, r, a0, a0 + tau / n * frac, 24, z)


def ground(g, c, r, seed, z):
    """Puddle lying flat on the floor, kept thin and below z 0 so whatever stands on it stays in front."""
    splat(g, (c[0], c[1], z), r, seed, 0.02)


def foot_ring(t, rx=30, ry=10, y0=-28):
    """Point on the ellipse round Shirou's feet; its back half sits behind him."""
    return (rx * cos(t), y0 + ry * sin(t), -12 * sin(t))


def bubbles(g, lf, n, R, seed, z=-2.0, lim=LIM, size=2.2):
    """Bubbles swelling up out of a pool and popping, each on its own beat."""
    fixed = random.Random(seed)
    for k in range(n):
        a, r = fixed.uniform(0, tau), R * 0.8 * fixed.uniform(0, 1) ** 0.6
        s = ((lf + k * 1.7) % LOOP) / LOOP
        if s < 0.8: blob(g, fit((r * cos(a), r * sin(a) + 2 * s, z), lim), size * (0.4 + 0.8 * s) * fixed.uniform(0.8, 1.2), 0.05, k, 8, 0.8)


def fumes(g, lf, n, R, h, seed, lim=LIM, w=2.6, base=0.0):
    """Wisps rising off a surface, swaying and thinning as they climb."""
    fixed = random.Random(seed)
    for k in range(n):
        x0, y0 = fixed.uniform(-R, R), base + fixed.uniform(-0.3, 0.3) * R; a = (lf / LOOP + k / n) % 1
        ys = [y0 + h * (a * 0.6 + 0.4 * i / 6) for i in range(7)]
        tube(g, [fit((x0 + 4 * sin(y * 0.12 + k + lf * 0.8), y, 6), lim) for y in ys],
             [w * (1 - a * 0.6) * sin(math.pi * (0.15 + 0.7 * i / 6)) + 0.3 for i in range(7)], 5)


def rays(g, n, r0, r1, w, rot=0.0, seed=0, z=2.0, lim=LIM):
    """Starburst: long and short spikes of light radiating from the centre."""
    fixed = random.Random(seed)
    for k in range(n):
        a = rot + k * tau / n + fixed.uniform(-0.08, 0.08); L = r1 * fixed.uniform(0.85, 1.0) if k % 2 == 0 else r1 * 0.6
        if L - r0 > 1: crystal(g, (r0 * cos(a), r0 * sin(a), z), fit((L * cos(a), L * sin(a), z), lim), w * (1 if k % 2 == 0 else 0.7), 4, k, 0.2)


def needles(g, hot, n, r, length, w, seed, rot=0.0, z=3.0, lim=LIM):
    """Brass needles flying straight out, point first, a hot streak behind each."""
    fixed = random.Random(seed)
    for k in range(n):
        a = rot + k * tau / n + fixed.uniform(-0.15, 0.15); rr = r * fixed.uniform(0.8, 1.05); L = length * fixed.uniform(0.7, 1.1)
        d = V((cos(a), sin(a), 0))
        crystal(g, fit(d * (rr - L) + V((0, 0, z)), lim), fit(d * rr + V((0, 0, z)), lim), w, 4, k, 0.35)
        if hot is not None and rr - 2.4 * L > 2:
            tube(hot, [fit(d * (rr - 2.4 * L) + V((0, 0, z - 1)), lim), fit(d * (rr - L) + V((0, 0, z - 1)), lim)], [0.3, w * 0.6], 4)


def hexagram(g, R, rot, r=1.0, z=0.0, lim=LIM):
    for t in range(2):
        tube(g, [fit((R * cos(rot + t * math.pi / 3 + i * tau / 3), R * sin(rot + t * math.pi / 3 + i * tau / 3), z), lim) for i in range(4)], [r] * 4, 4)


def glyphs(g, R, n, rot, size, z=1.0, upto=1.0):
    """Little rune marks set round a ring."""
    for k in range(int(n * upto + 0.999)):
        a = rot + k * tau / n; c = V((R * cos(a), R * sin(a), z)); t = V((-sin(a), cos(a), 0)) * size; m = V((cos(a), sin(a), 0)) * size
        tube(g, [c - t, c + t], [0.7, 0.7], 4); tube(g, [c - m * 0.8, c + m * 0.8 + t * 0.5], [0.7, 0.7], 4)


# ---------- quick throw: vessels, 48 px, flying right and tumbling end over end ----------
def acid_flask(shot, f, rng):
    ph = f * tau / SPIN; L = axes(ph, 5)
    g = Geo(); tube(g, [(1, 0, -3), (-7, 1.4 * sin(ph), -3), (-16, -1.2 * sin(ph), -3)], [2.0, 1.3, 0.4]); part(shot, g, ACID_DEEP, 5)   # it dribbles acid
    g = Geo(); blob(g, L(-1.5), 5.4, 0.05, ph); part(shot, g, ACID, 1)                 # round belly of glowing acid
    g = Geo(); tube(g, [L(3.5), L(6), L(7.5)], [2.0, 1.6, 1.8]); part(shot, g, GLASS, 2)
    g = Geo(); tube(g, [L(7.5), L(9), L(10)], [2.3, 2.3, 2.0]); part(shot, g, CORK, 3)
    g = Geo(); blob(g, L(-3, 1.6, 4), 1.6, 0.1, ph, 6); blob(g, L(0.5, -1.8, 4), 1.1, 0.1, ph, 6); part(shot, g, VAPOR, 4)   # bubbles inside
    g = Geo()
    for k in range(3):
        s = (k / 3 + f / SPIN) % 1; blob(g, (-3 - 15 * s, 4 * sin(k * 2.3 + 1) * (0.4 + s) - 3 * s, 3), 1.3 * (1 - 0.4 * s), seg=6)
    part(shot, g, ACID, 6)


def flare_flask(shot, f, rng):
    ph = f * tau / SPIN; L = axes(ph, 5)
    g = Geo()
    for k in range(4):                                   # phosphor sparks trail it
        s = (k / 4 + f / SPIN) % 1; blob(g, (-2 - 17 * s, 5 * sin(k * 2.1 + 0.7) * (0.3 + s), 2), 1.2 * (1 - 0.5 * s), seg=6)
    part(shot, g, SUN, 5)
    g = Geo(); tube(g, [L(-6), L(-1), L(4)], [3.0, 3.8, 2.4]); part(shot, g, GLASS, 1)
    g = Geo(); blob(g, L(-1.5, 0, 2), 3.4, 0.05, ph); part(shot, g, SUNCORE, 2)       # bottled light, too bright to look at
    g = Geo(); tube(g, [L(4), L(6.5)], [2.2, 2.2]); blob(g, L(-6.4), 2.6, seg=8, zs=0.6); part(shot, g, BRASS, 3)
    g = Geo(); c = L(-1.5)
    for k in range(4):
        a = ph * 0.5 + k * tau / 4 + (f % 2) * tau / 8; tube(g, [(c[0] + 6 * cos(a), c[1] + 6 * sin(a), 4), (c[0] + 9.5 * cos(a), c[1] + 9.5 * sin(a), 4)], [0.8, 0.3], 4)
    part(shot, g, FLASH, 4)


def shrapnel_flask(shot, f, rng):
    ph = f * tau / SPIN; L = axes(ph, 5)
    g = Geo()
    for k in range(3):                                   # fuse smoke behind it
        s = (k / 3 + f / SPIN) % 1; blob(g, (-4 - 14 * s, 3 * sin(k * 2 + 1) * (0.5 + s) + 2 * s, -2), 1.4 + 2.2 * s, 0.2, k, 8)
    part(shot, g, SMOKE, 5)
    g = Geo(); tube(g, [L(-6), L(6)], [4.0, 4.0], 8); part(shot, g, BRASS, 1)          # riveted brass canister
    g = Geo(); tube(g, [L(-7), L(-5.5)], [4.5, 4.5], 8); tube(g, [L(5.5), L(7)], [4.5, 4.5], 8); tube(g, [L(-0.8), L(0.8)], [4.4, 4.4], 8)
    part(shot, g, STEEL, 2)
    g = Geo(); tube(g, [L(7), L(9), L(10, 1.2 * sin(ph * 2))], [0.6, 0.6, 0.5], 4); part(shot, g, CORK, 3)   # fuse
    g = Geo(); blob(g, L(10.5, 1.2 * sin(ph * 2), 4), 1.4 + 0.6 * (f % 2), 0.3, f, 6); part(shot, g, FLASH, 4)


def ward_flask(shot, f, rng):
    ph = f * tau / SPIN; L = axes(ph, 5)
    g = Geo(); tube(g, [(2, 0, -3)] + [(-4 - 3 * i, 2.5 * sin(ph + i * 0.9), -3) for i in range(5)], [1.6, 1.4, 1.2, 0.9, 0.6, 0.3], 5)
    part(shot, g, WARD, 5)                               # a ribbon of ward light behind it
    g = Geo(); crystal(g, L(-7), L(7), 3.8, 6, ph / 2, 0.5); part(shot, g, WARD, 1)    # vial cut like a gem
    g = Geo(); tube(g, [L(-2.5), L(2.5)], [4.1, 4.1], 8); part(shot, g, PAPER, 2)      # talisman wrapped round it
    g = Geo(); tube(g, [L(-1, -1.2, 4.2), L(1, 1.2, 4.2)], [0.5, 0.5], 4); tube(g, [L(-1, 1.2, 4.2), L(1, -1.2, 4.2)], [0.5, 0.5], 4)
    part(shot, g, RUNE, 3)
    g = Geo(); blob(g, L(-5.5, 0, 3), 1.3 + 0.4 * (f % 2), 0.1, f, 6); crystal(g, L(7), L(10), 1.6, 4, 0, 0.3); part(shot, g, GILD, 4)


# ---------- full charge: oversized vessels, 64 px, flying right ----------
def acid_bomb(shot, f, rng):
    ph = f * tau / SPIN; L = axes(ph * 0.5, 6)
    g = Geo()
    for k in range(3):                                   # fumes streaming back
        tube(g, [(2 - 24 * s, (k - 1) * 5 * (1 + 0.5 * s) + 2 * sin(5 * s - ph + k), -3) for s in (i / 6 for i in range(7))], [2.6 * (1 - i / 6) ** 0.8 + 0.3 for i in range(7)], 5)
    part(shot, g, VAPOR, 5)
    g = Geo(); blob(g, (6, 0, 0), 9.5, 0.04, ph); part(shot, g, ACID, 1)               # a fat carboy brimming with acid
    g = Geo(); arc(g, (6, 0), 9.6, 1.0, 0, tau, 32, 2); tube(g, [L(-9.4, 0, 3), L(-4, 0, 9), L(4, 0, 9), L(9.4, 0, 3)], [0.9] * 4, 4)
    part(shot, g, BRASS, 2)                              # its brass cage
    g = Geo(); tube(g, [L(9), L(12.5)], [3.0, 2.6]); part(shot, g, GLASS, 3)
    g = Geo(); tube(g, [L(12.5), L(15)], [3.2, 3.0]); part(shot, g, CORK, 3)
    g = Geo()
    for k in range(3): a = ph * 2 + k * 2.1; blob(g, (6 + 4 * cos(a), 4 * sin(a), 6), 1.6, 0.1, k, 6)
    part(shot, g, VAPOR, 4)
    g = Geo()
    for k in range(5):
        s = (k / 5 + ph / tau) % 1; blob(g, (-3 - 24 * s, 9 * sin(k * 2.1 + 0.5) * (0.4 + s) - 4 * s, 4), 1.6 * (1 - 0.4 * s), seg=6)
    part(shot, g, ACID, 6)


def flare_bomb(shot, f, rng):
    ph = f * tau / SPIN
    g = Geo()
    for k in range(6):
        s = (k / 6 + ph / tau) % 1; blob(g, (-2 - 26 * s, 10 * sin(k * 2.1 + 0.5) * (0.4 + s), 4), 1.5 * (1 - 0.4 * s), seg=6)
    part(shot, g, SUN, 5)
    g = Geo(); blob(g, (6, 0, 0), 8.5, 0.06, ph); part(shot, g, SUN, 1)                # a captured sun
    g = Geo(); blob(g, (6.5, 0.8, 4), 5.2, 0.08, -ph); part(shot, g, SUNCORE, 2)
    g = Geo()
    for k in range(8):
        a = ph * 0.5 + k * tau / 8; R = (15 if k % 2 == 0 else 11) + (2 if (f + k) % 2 else 0)
        crystal(g, (6 + 7 * cos(a), 7 * sin(a), 2), (6 + R * cos(a), R * sin(a), 2), 1.8, 4, k, 0.25)
    part(shot, g, FLASH, 3)
    g = Geo(); arc(g, (6, 0), 10.5, 0.9, ph, ph + tau * 0.6, 24, 5); arc(g, (6, 0), 10.5, 0.9, ph + math.pi, ph + math.pi + tau * 0.25, 12, 5)
    part(shot, g, BRASS, 4)                              # the lantern cage it was shut in


def shrapnel_bomb(shot, f, rng):
    ph = f * tau / SPIN
    g = Geo()
    for k in range(5):
        s = (k / 5 + ph / tau) % 1; blob(g, (-4 - 19 * s, 6 * sin(k * 2.3 + 1) * (0.5 + s), -3), 2 + 2.5 * s, 0.2, k, 8)
    part(shot, g, SMOKE, 5)
    g = Geo(); blob(g, (6, 0, 0), 8.5, 0.03, ph); part(shot, g, BRASS, 1)              # a spiked pressure mine
    g = Geo(); arc(g, (6, 0), 8.7, 1.2, 0, tau, 32, 1.5)
    for k in range(8): a = ph + k * tau / 8; crystal(g, (6 + 7.5 * cos(a), 7.5 * sin(a), 1), (6 + 13 * cos(a), 13 * sin(a), 1), 2.0, 4, k, 0.2)
    part(shot, g, STEEL, 2)
    g = Geo()
    for k in range(4): a = ph + tau / 16 + k * tau / 4; blob(g, (6 + 5 * cos(a), 5 * sin(a), 6), 1.1, seg=6)
    part(shot, g, AMBER, 3)
    g = Geo()
    for k in range(2):                                   # steam hissing out of its vents
        a = ph + k * math.pi + tau / 16
        tube(g, [(6 + 8 * cos(a), 8 * sin(a), 2), (6 + 13 * cos(a + 0.3), 13 * sin(a + 0.3), 2), (6 + 17 * cos(a + 0.6), 17 * sin(a + 0.6), 2)], [1.4, 2.2, 0.8], 5)
    part(shot, g, STEAM, 4)


def ward_bomb(shot, f, rng):
    ph = f * tau / SPIN
    g = Geo()
    for k in (-1, 1): tube(g, [(0, 0, -3)] + [(-4 - 4.5 * i, k * 3 + 2.5 * sin(ph + i * 0.9 + k), -3) for i in range(6)], [2.0, 1.8, 1.5, 1.2, 0.9, 0.6, 0.3], 5)
    part(shot, g, WARD, 5)
    g = Geo(); blob(g, (6, 0, 0), 7.5, 0.04, ph); part(shot, g, WARD, 1)               # an inscribed rune orb
    g = Geo(); blob(g, (6.5, 0.5, 4), 3.4, 0.1, -ph); part(shot, g, WARD_LIGHT, 4)
    g = Geo()
    for j, (R, sp, tilt) in enumerate(((11, 1.0, 0.4), (13.5, -0.8, 0.35))):          # two gold rings turning round it
        a0 = ph * sp + j * 1.2; pts = []
        for i in range(25):
            t = i * tau / 24; x, y = R * cos(t), R * sin(t) * tilt
            pts.append((6 + x * cos(a0) - y * sin(a0), x * sin(a0) + y * cos(a0), R * sin(t) * 0.9))
        tube(g, pts, [1.0] * 25, 4)
    part(shot, g, GILD, 2)
    g = Geo(); glyphs(g, 7.8, 4, ph, 1.6, 7.5); part(shot, g, RUNE, 3)


# ---------- acid: the flask bursts in a splash and leaves a bubbling, fuming pool that eats the floor ----------
def acid_pool(shot, R, lf, seed=3.1, nb=7, nv=5, lim=LIM):
    g = Geo(); ground(g, (0, 0), R * 1.08, seed, -9); part(shot, g, ETCH, 1)          # floor eaten away round the pool
    g = Geo(); ground(g, (0, 0), R * 0.9, seed + 1.7, -7); part(shot, g, ACID_DEEP, 2)
    g = Geo(); ground(g, (0, 0), R * 0.55, seed + 3.1, -5); part(shot, g, ACID, 3)      # bright where it is deepest
    g = Geo(); bubbles(g, lf, nb, R * 0.9, int(seed * 10), -2, lim); part(shot, g, ACID, 4)
    g = Geo(); fumes(g, lf, nv, R * 0.7, R * 0.9, int(seed * 7), lim); part(shot, g, VAPOR, 5)


def acid_zone(shot, f, rng):
    if f >= LAND: return acid_pool(shot, 70, f - LAND)               # 70: its eaten rim wobbles out to the cell edge
    grow = (0, 0.35, 0.6, 0.8, 0.92, 1, 1, 1)[f]
    if grow: acid_pool(shot, 70 * grow, f, 3.1, int(7 * grow), 0 if f < 4 else 3)
    g = Geo()
    if f == 0: blob(g, (0, 0, 3), 10, 0.3, 1, zs=0.6)
    splash(g, (0, 38, 58, 70, 0, 0, 0, 0)[f], (0, 6, 14, 26, 0, 0, 0, 0)[f], (0, 5, 4.2, 3, 0, 0, 0, 0)[f], 10, LIM, 1.0, 13, f)
    part(shot, g, ACID, 3)
    g = Geo(); shards(g, f, (4, 18, 28)); part(shot, g, GLASS, 6)
    g = Geo(); fixed = random.Random(19)
    for k in range(12):                                  # droplets arc out and splatter
        a = k * tau / 12 + fixed.uniform(-0.2, 0.2); r = (0, 30, 48, 62, 70)[min(f, 4)] * fixed.uniform(0.8, 1.05); h = (0, 10, 12, 6, 0)[min(f, 4)]
        if 1 <= f <= 4: blob(g, fit((r * cos(a), r * sin(a) + h, 5), LIM - 4), (2.8, 2.4, 2.0, 1.6)[f - 1], seg=6)
    part(shot, g, ACID, 4)


def acid_charged_zone(shot, f, rng):
    if f >= LAND:
        lf = f - LAND; acid_pool(shot, 96, lf, 5.3, 11, 8, BIG)
        g = Geo(); arc(g, (0, 0), 102 + 2 * (lf % 3), 1.0, lf * 0.2, lf * 0.2 + tau, 64, -2); return part(shot, g, VAPOR, 6)
    grow = (0.2, 0.4, 0.6, 0.75, 0.88, 0.96, 1, 1)[f]
    acid_pool(shot, 96 * grow, f, 5.3, int(11 * grow), 0 if f < 5 else 5, BIG)
    g = Geo(); D = (14, 34, 44, 40, 0, 0, 0, 0)[f]                                      # a great dome of acid bulges up...
    if D: blob(g, (0, D * 0.35, 2), D, 0.08 + 0.1 * (f >= 2), f, 14, 0.8)
    part(shot, g, ACID, 2)
    g = Geo()
    if 3 <= f <= 5: splash(g, (92, 104, 108)[f - 3], (34, 56, 78)[f - 3], (5.5, 4, 2.6)[f - 3], 14, BIG, 2.0, 37, f)   # ...and bursts
    part(shot, g, ACID, 3)
    g = Geo(); Rv = (0, 0, 40, 64, 88, 104, 112, 0)[f]
    if Rv: arc(g, (0, 0), Rv, (0, 0, 4, 3.4, 2.6, 1.8, 1.0)[f], 0, tau, 64, -2)         # a ring of fume rolling out
    part(shot, g, VAPOR, 5)
    g = Geo(); fixed = random.Random(41)
    for k in range(14 if 3 <= f <= 6 else 0):
        a = k * tau / 14 + fixed.uniform(-0.2, 0.2); r = (60, 80, 96, 104)[f - 3] * fixed.uniform(0.8, 1.05)
        blob(g, fit((r * cos(a), r * sin(a) + (26, 24, 12, 0)[f - 3], 6), BIG - 4), (3.4, 3.0, 2.4, 1.8)[f - 3], seg=6)
    part(shot, g, ACID, 4)
    g = Geo(); shards(g, f, (6, 20, 30), 8, 2.0, 0.2); part(shot, g, GLASS, 6)


# ---------- flare: a blinding phosphor flash, then a little sun left hanging as a lantern ----------
def beacon(shot, lf, h=26, r=6.0, n=8, halo=70, lim=LIM, big=1.0):
    g = Geo(); dashes(g, halo, 1.1 * big, 16, lf * tau / 16 / LOOP, 0.5, -2); arc(g, (0, 0), halo * 0.6, 0.8 * big, 0, tau, 48, -2)
    part(shot, g, SUN, 1)                                # light pooled on the floor under it
    bob = 1.5 * big * sin(lf * tau / LOOP)
    g = Geo(); blob(g, (0, h + bob, 6), r * 1.35, 0.05, lf); part(shot, g, SUN, 2)
    g = Geo(); blob(g, (0.6, h + bob + 0.8, 9), r * 0.85, 0.08, -lf); part(shot, g, SUNCORE, 3)
    g = Geo()
    for k in range(n):
        a = lf * tau / LOOP / n * 2 + k * tau / n; L = r * (2.4 if k % 2 == 0 else 1.8) + (1.5 * big if (lf + k) % 2 else 0)
        crystal(g, (r * 1.3 * cos(a), h + bob + r * 1.3 * sin(a), 7), (L * cos(a), h + bob + L * sin(a), 7), 1.3 * big, 4, k, 0.25)
    part(shot, g, FLASH, 4)
    g = Geo(); fixed = random.Random(int(halo))
    for k in range(6):
        s = (k / 6 + lf / LOOP) % 1; x = fixed.uniform(-0.7, 0.7) * halo
        blob(g, fit((x + 3 * sin(s * 5 + k), -10 + (h + 30) * s, 4), lim - 2), 1.1 * big * (1 - 0.4 * s), seg=6)
    part(shot, g, SUN, 5)


def flare_zone(shot, f, rng):
    if f >= LAND: return beacon(shot, f - LAND)
    g = Geo()
    if f <= 1: blob(g, (0, 0, 6), (18, 26)[f], 0.2, f, 10, 0.7)                       # the blinding flash
    part(shot, g, SUNCORE, 3)
    g = Geo(); L = (0, 46, 74, 84, 80, 0, 0, 0)[f]
    if L: rays(g, 12, (0, 8, 14, 20, 30)[f], L, (0, 4.2, 3.4, 2.4, 1.4)[f], f * 0.05, 7, 2, LIM)
    part(shot, g, FLASH, 4)
    g = Geo(); Rs = (0, 30, 54, 72, 82, 86, 0, 0)[f]
    if Rs: arc(g, (0, 0), Rs, (0, 3, 2.4, 1.8, 1.2, 0.8)[f])                            # shock ring
    part(shot, g, SUN, 1)
    g = Geo(); shards(g, f, (4, 16, 24), 6, 1.6, 0.4); part(shot, g, GLASS, 6)
    if f >= 5: beacon(shot, f, 26 * (0.7, 0.9, 1.0)[f - 5])


def flare_charged_zone(shot, f, rng):
    if f >= LAND: return beacon(shot, f - LAND, 44, 9.5, 12, 96, BIG, 1.5)
    g = Geo()
    if f <= 2: blob(g, (0, 0, 6), (24, 36, 28)[f], 0.2, f, 12, 0.7)
    part(shot, g, SUNCORE, 3)
    g = Geo(); L = (0, 70, 104, 112, 108, 90, 0, 0)[f]
    if L:
        rays(g, 16, (0, 10, 18, 26, 40, 56)[f], L, (0, 6, 5, 3.6, 2.4, 1.4)[f], f * 0.04, 17, 2, BIG)
        rays(g, 8, (0, 8, 12, 18, 26, 34)[f], L * 0.55, (0, 4, 3.4, 2.6, 1.8, 1.0)[f], math.pi / 16, 18, 3, BIG)
    part(shot, g, FLASH, 4)
    g = Geo(); Rs, Ri = (0, 40, 76, 104, 116, 0, 0, 0)[f], (0, 20, 44, 66, 80, 88, 0, 0)[f]
    if Rs: arc(g, (0, 0), Rs, (0, 4, 3, 2, 1.2)[f])                                     # two shock rings that clear bullets
    if Ri: arc(g, (0, 0), Ri, (0, 2.4, 2, 1.6, 1.2, 0.8)[f])
    part(shot, g, SUN, 1)
    g = Geo(); shards(g, f, (6, 20, 30), 8, 2.0, 0.2); part(shot, g, GLASS, 6)
    if f >= 5: beacon(shot, f, 44 * (0.7, 0.9, 1.0)[f - 5], 9.5, 12, 96, BIG, 1.5)


# ---------- shrapnel: the canister blows apart in a ring of brass needles ----------
def shrapnel_zone(shot, f, rng):
    p = f / 7
    g = Geo()
    if f <= 2: blob(g, (0, 0, 6), (12, 18, 10)[f], 0.3, f, 10, 0.7)                    # the canister blows
    part(shot, g, FLASH, 3)
    g = Geo(); fixed = random.Random(23)
    for k in range(9 if f >= 1 else 0):                  # smoke punched out in a ring
        a = k * tau / 9 + fixed.uniform(-0.2, 0.2); r = (0, 14, 26, 36, 44, 50, 54, 56)[f] * fixed.uniform(0.8, 1.0)
        blob(g, (r * cos(a), r * sin(a) * 0.85 + 4 * p, -1), (0, 7, 8, 8, 7, 6, 4, 2.5)[f], 0.25, k, 8, 0.6)
    part(shot, g, SMOKE, 1)
    gm, gh = Geo(), Geo()
    if f >= 1: needles(gm, gh, 12, (0, 26, 46, 62, 72, 78, 82, 84)[f], (0, 14, 16, 14, 11, 8, 6, 4)[f], (0, 1.8, 1.6, 1.4, 1.2, 1, 0.8, 0.6)[f], 29)
    part(shot, gm, STEEL, 4); part(shot, gh, AMBER, 5)
    g = Geo(); Rs = (0, 24, 44, 60, 72, 80, 0, 0)[f]
    if Rs: arc(g, (0, 0), Rs, (0, 2.8, 2.2, 1.6, 1.1, 0.7)[f])                           # the pressure wave
    part(shot, g, AMBER, 2)
    g = Geo(); fixed = random.Random(31)
    for k in range(6 if 1 <= f <= 5 else 0):             # torn casing tumbling out
        a = k * tau / 6 + 0.3; r = (0, 18, 32, 42, 50, 56)[f]; blob(g, (r * cos(a), r * sin(a) + 6 - 2 * f, 4), 2.2, 0.4, k + f, 6, 0.5)
    part(shot, g, BRASS, 6)


def shrapnel_charged_zone(shot, f, rng):
    """The mine lands, spins venting steam and dragging foes in as its pressure builds, then blows apart (frames 16-19)."""
    slam, finale = f <= 2, f >= 16
    if finale:
        q = (f - 15) / 4
        g = Geo()
        if f <= 17: blob(g, (0, 8, 6), (36, 24)[f - 16], 0.3, f, 12, 0.7)
        part(shot, g, FLASH, 3)
        gm, gh = Geo(), Geo(); needles(gm, gh, 18, 40 + 80 * q, 20 * (1 - q) + 6, 2.4 * (1 - q) + 0.8, 67, 0.1); part(shot, gm, STEEL, 4); part(shot, gh, AMBER, 5)
        g = Geo()
        for k in range(12): a = k * tau / 12; r = 30 + 80 * q; blob(g, fit((r * cos(a), r * sin(a) * 0.85, -1), BIG - 6), 10 * (1 - q) + 3, 0.25, k, 8, 0.6)
        part(shot, g, SMOKE, 1)
        g = Geo(); arc(g, (0, 0), 40 + 76 * q, 4 * (1 - q) + 0.8); part(shot, g, AMBER, 2)
        g = Geo()
        for k in range(8): a = k * tau / 8 + 0.2; r = 20 + 90 * q; blob(g, fit((r * cos(a), r * sin(a) + 20 * (1 - q), 4), BIG - 4), 3.0, 0.4, k, 6, 0.5)
        return part(shot, g, BRASS, 6)
    heat, spin = min(1.0, f / 15), f * 0.9 * (1 + f / 10)
    cy = 8 + ((10, 4, 0)[f] if slam else 1.2 * sin(f * 2.3) * heat)
    g = Geo(); ground(g, (0, 0), 30, 6.1, -9); part(shot, g, SCORCH, 1)
    g = Geo(); blob(g, (0, cy, 4), 15, 0.03, spin); part(shot, g, BRASS, 2)
    g = Geo(); arc(g, (0, cy), 15.3, 1.8, 0, tau, 40, 6)
    for k in range(8): a = spin + k * tau / 8; crystal(g, (14 * cos(a), cy + 14 * sin(a), 5), (23 * cos(a), cy + 23 * sin(a), 5), 3.0, 4, k, 0.2)
    part(shot, g, STEEL, 3)
    g = Geo()                                            # rivets glowing hotter as the pressure climbs
    for k in range(4): a = spin + tau / 16 + k * tau / 4; blob(g, (9 * cos(a), cy + 9 * sin(a), 12), 1.6 + 1.4 * heat * ((f + k) % 2), 0.1, k, 6)
    part(shot, g, FLASH if heat > 0.6 else AMBER, 4)
    g = Geo()
    if slam:                                             # dust blasted out by the landing
        for k in range(12): a = k * tau / 12; r = (14, 40, 62)[f]; blob(g, (r * cos(a), r * sin(a) * 0.8 - 6, -2), (5, 4.5, 3.5)[f], 0.25, k, 8, 0.6)
        part(shot, g, DUST, 5)
        return
    for k in range(3):                                   # steam venting out in spinning jets
        a = spin * 1.3 + k * tau / 3; ss = [i / 7 for i in range(8)]
        tube(g, [fit(((18 + 46 * s) * cos(a + 1.2 * s), cy + (18 + 46 * s) * sin(a + 1.2 * s) * 0.8, 2), BIG) for s in ss], [(1.4 + 4 * s) * (1 - s) ** 0.5 + 0.3 for s in ss], 5)
    part(shot, g, STEAM, 5)
    g = Geo()
    for k in range(4):                                   # grit dragged in across the floor
        sf = (f * 0.12 + k * 0.25) % 0.65; ss = [sf + 0.35 * j / 7 for j in range(8)]
        tube(g, [fit(((90 - 76 * s) * cos(k * tau / 4 + f * 0.5 + s * 2.5), (90 - 76 * s) * sin(k * tau / 4 + f * 0.5 + s * 2.5) * 0.9 - 6, -3), BIG) for s in ss], [1.4 * (0.4 + 0.6 * j / 7) for j in range(8)], 5)
    for start in (5, 10):                                # pressure pulses
        p = (f - start) / 4
        if 0 <= p < 1: arc(g, (0, cy), 24 + 40 * p, 2.2 * (1 - p) + 0.6, 0, tau, 48, 1)
    part(shot, g, DUST, 6)


# ---------- ward: a sanctuary seal draws itself on the floor, a warding crystal hovering over it ----------
def seal(shot, R, rot, lf, upto=1.0, big=1.0, lim=LIM, crystal_h=0.0, nodes=6):
    g = Geo(); arc(g, (0, 0), R, 1.3 * big, rot, rot + tau * upto, 64, -2); arc(g, (0, 0), R * 0.82, 0.9 * big, -rot, -rot + tau * upto, 56, -2)
    part(shot, g, WARD, 1)
    g = Geo()
    if upto >= 1: hexagram(g, R * 0.74, rot * 0.5, 0.9 * big, -2, lim)
    part(shot, g, GILD, 2)
    g = Geo(); glyphs(g, R * 0.91, 12, -rot * 0.7, 2.0 * big, -1, upto); part(shot, g, GILD, 3)
    g = Geo()
    for k in range(int(nodes * upto)):
        a = rot + k * tau / nodes; blob(g, (R * cos(a), R * sin(a), 0), (2.2 + 0.8 * ((lf + k) % 2)) * big, 0.1, k, 6, 0.6)
    part(shot, g, WARD_LIGHT, 4)
    if crystal_h:
        bob = 2 * big * sin(lf * tau / LOOP)
        g = Geo(); crystal(g, (0, crystal_h * 0.45 + bob, 6), fit((0, crystal_h * 1.35 + bob, 6), lim), 5 * big, 6, lf * 0.3, 0.4); part(shot, g, WARD, 5)
        g = Geo(); blob(g, (0, crystal_h * 0.85 + bob, 10), 1.8 * big + 0.6 * (lf % 2), 0.1, lf, 6); part(shot, g, WARD_LIGHT, 6)


def ward_zone(shot, f, rng):
    if f >= LAND: lf = f - LAND; return seal(shot, 76, lf * tau / 6 / LOOP, lf, 1.0, 1.0, LIM, 22)
    g = Geo()
    if f <= 1: blob(g, (0, 0, 4), (12, 8)[f], 0.2, f, 10, 0.6)
    Rs = (0, 30, 56, 74, 84, 0, 0, 0)[f]
    if Rs: arc(g, (0, 0), Rs, (0, 2.6, 2, 1.4, 0.9)[f])                                 # a pulse of ward light
    part(shot, g, WARD_LIGHT, 4)
    upto = (0, 0.2, 0.45, 0.7, 0.9, 1, 1, 1)[f]
    if upto: seal(shot, 76, 0, f, upto, 1.0, LIM, 22 * (0, 0, 0, 0, 0.5, 0.8, 1, 1)[f])
    g = Geo(); shards(g, f, (4, 16, 24), 6, 1.6, 0.1); part(shot, g, GLASS, 6)


def ward_charged_zone(shot, f, rng):
    if f >= LAND:
        lf = f - LAND; rot = lf * tau / 6 / LOOP; seal(shot, 96, rot, lf, 1.0, 1.4, BIG, 40, 8)
        g = Geo(); arc(g, (0, 0), 44, 1.0, -rot * 2, -rot * 2 + tau, 40, -1); dashes(g, 108, 1.0, 20, rot, 0.4, -2)
        part(shot, g, WARD, 1)
        g = Geo()
        for k in range(3): a = lf * tau / LOOP + k * tau / 3; blob(g, (18 * cos(a), 56 + 6 * sin(a), 12 * sin(a) + 8), 2.2, 0.1, k, 6)
        return part(shot, g, GILD, 4)
    g = Geo()
    if f <= 1: blob(g, (0, 0, 4), (20, 14)[f], 0.2, f, 12, 0.6)
    Rs = (0, 40, 70, 96, 110, 116, 0, 0)[f]
    if Rs: arc(g, (0, 0), Rs, (0, 4, 3.2, 2.4, 1.6, 0.9)[f])                            # the sanctuary barrier sweeping out
    part(shot, g, WARD_LIGHT, 4)
    upto = (0, 0.2, 0.45, 0.7, 0.9, 1, 1, 1)[f]
    if upto: seal(shot, 96, 0, f, upto, 1.4, BIG, 40 * (0, 0, 0, 0, 0.5, 0.8, 1, 1)[f], 8)
    g = Geo(); shards(g, f, (6, 20, 30), 8, 2.0, 0.2); part(shot, g, GLASS, 6)


# ---------- charge-up auras, 128 px round Shirou: his feet at y -28, his head at about y +24 ----------
def acid_aura(shot, f, rng):
    g = Geo(); tube(g, [foot_ring(t * tau / 24) for t in range(25)], [1.6] * 25, 4); part(shot, g, ACID_DEEP, 1)
    g = Geo()
    for k in range(10):                                  # bubbles boiling up round his feet
        a = k * tau / 10 + f * 0.1; b = foot_ring(a); s = ((f + k * 1.3) % 6) / 6
        if s < 0.85: blob(g, (b[0], b[1] + 2 + 4 * s, b[2] + 1), 1.2 + 1.6 * s, 0.05, k, 8)
    part(shot, g, ACID, 2)
    g = Geo()
    for k in range(6):                                   # fumes curling up his body
        s = (k / 6 + f / 6) % 1; a = k * tau / 6 + s * 2; r = 26 * (1 - s * 0.5); ys = [-24 + 60 * (s * 0.7 + 0.3 * i / 5) for i in range(6)]
        tube(g, [(r * cos(a + y * 0.03), y, -r * sin(a) * 0.4 + 2) for y in ys], [1.6 * (1 - s * 0.5) * sin(math.pi * (0.15 + 0.7 * i / 5)) + 0.3 for i in range(6)], 5)
    part(shot, g, VAPOR, 3)


def flare_aura(shot, f, rng):
    g = Geo(); tube(g, [foot_ring(t * tau / 24) for t in range(25)], [1.4] * 25, 4); part(shot, g, SUN, 1)
    g = Geo()
    for k in range(10):                                  # shafts of light rising off the ring
        a = k * tau / 10 + 0.15; b = foot_ring(a); h = 12 + 10 * ((f + k * 2) % 3)
        tube(g, [b, (b[0] * 0.9, b[1] + h, b[2])], [1.2, 0.3], 4)
    part(shot, g, FLASH, 2)
    g = Geo()
    for k in range(8):
        s = (k / 8 + f / 6) % 1; a = k * tau / 8 + s * 3; r = 28 * (1 - s * 0.55)
        blob(g, (r * cos(a), -26 + 66 * s, -r * sin(a) * 0.4), 1.6 * (1 - 0.4 * s), seg=6)
    part(shot, g, SUNCORE, 3)


def shrapnel_aura(shot, f, rng):
    g = Geo()
    for j, (y0, rx, sp) in enumerate(((-28, 30, 1.0), (-6, 24, -1.4))):               # needles whirling round him, point first
        for k in range(6):
            a = f * tau / 6 * sp * 0.5 + k * tau / 6 + j; p, q = foot_ring(a, rx, rx / 3, y0), foot_ring(a + 0.35 * sp, rx, rx / 3, y0)
            crystal(g, p, q, 1.3, 4, k, 0.35)
    part(shot, g, STEEL, 1)
    g = Geo(); tube(g, [foot_ring(t * tau / 24) for t in range(25)], [1.2] * 25, 4); part(shot, g, AMBER, 2)
    g = Geo()
    for k in range(6):                                   # sparks spitting up
        s = (k / 6 + f / 6) % 1; a = k * tau / 6 + s * 4; r = 26 * (1 - s * 0.4)
        blob(g, (r * cos(a), -24 + 56 * s, -r * sin(a) * 0.4 + 2), 1.2 * (1 - 0.4 * s), seg=6)
    part(shot, g, FLASH, 3)
    g = Geo()
    for k in range(3): s = (k / 3 + f / 6) % 1; blob(g, ((k - 1) * 16, -22 + 30 * s, -4), 3 + 4 * s, 0.2, k, 8)
    part(shot, g, STEAM, 4)


def ward_aura(shot, f, rng):
    rot = f * tau / 6 / 4
    g = Geo()
    for k in range(12):                                  # a rune ring turning under his feet
        a0 = rot + k * tau / 12; tube(g, [foot_ring(a0 + 0.3 * i / 4) for i in range(5)], [1.3] * 5, 4)
    part(shot, g, WARD, 1)
    g = Geo()
    for k in range(6):
        a = -rot * 1.5 + k * tau / 6; b = V(foot_ring(a)); tube(g, [b + V((-2, 0, 0)), b + V((2, 0, 0))], [0.7, 0.7], 4); tube(g, [b, b + V((0, 3, 0))], [0.7, 0.7], 4)
    part(shot, g, GILD, 2)
    g = Geo()
    for k in range(7):
        s = (k / 7 + f / 6) % 1; a = k * tau / 7 + s * 2.5; r = 28 * (1 - s * 0.5)
        blob(g, (r * cos(a), -24 + 64 * s, -r * sin(a) * 0.4 + 2), 1.4 * (1 - 0.3 * s), seg=6)
    part(shot, g, WARD_LIGHT, 3)


# ---------- in flight: needles and ward bolts, 48 px, flying right (3 launch + 6 flight frames) ----------
def shrapnel_orb(shot, f, rng):
    if f < 3:
        g = Geo(); blob(g, (-6 + 3 * f, 0, 2), (3, 2.4, 1.6)[f], 0.3, f, 6); part(shot, g, FLASH, 1)
    g = Geo(); crystal(g, (-6, 0, 2), (11, 0, 2), 1.7, 4, f * 0.8, 0.35); part(shot, g, STEEL, 2)     # a gleaming brass needle
    g = Geo(); crystal(g, (6, 0, 3), (11.5, 0, 3), 1.0, 4, f * 0.8, 0.2); part(shot, g, BRASS, 3)
    g = Geo(); tube(g, [(-18, 0.8 * sin(f), 0), (-6, 0, 1)], [0.3, 1.1], 4)
    for k in range(2): s = ((k / 2 + f / 6) % 1); blob(g, (-8 - 10 * s, (k * 2 - 1) * 2.5 * s, 1), 0.8, seg=6)
    part(shot, g, AMBER, 4)


def ward_orb(shot, f, rng):
    if f < 3:
        g = Geo(); glyphs(g, (4, 6, 7)[f], 4, f * 0.6, 1.4, 1); part(shot, g, GILD, 1)
    g = Geo(); tube(g, [(-17, 2 * sin(f * 1.1), -2), (-10, -1.6 * sin(f * 1.1), -2), (-2, 0, -1)], [0.3, 1.6, 2.6], 5); part(shot, g, WARD, 2)
    g = Geo(); blob(g, (3, 0, 0), 4.4, 0.05, f); part(shot, g, WARD, 3)                # a homing bolt of ward light
    g = Geo(); blob(g, (3.6, 0.5, 3), 2.2, 0.1, f, 6); part(shot, g, WARD_LIGHT, 4)
    g = Geo(); a0 = f * tau / 6; arc(g, (3, 0), 6.4, 0.7, a0, a0 + tau * 0.45, 16, 2); part(shot, g, GILD, 5)


# ---------- impact bursts, 96 px, 8 frames ----------
def acid_hit(shot, f, rng):
    g = Geo()
    if f == 0: blob(g, (0, 0, 3), 8, 0.3, 0, zs=0.6)
    splash(g, (0, 24, 34, 40, 0, 0, 0, 0)[f], (0, 4, 10, 18, 0, 0, 0, 0)[f], (0, 3.6, 3, 2.2, 0, 0, 0, 0)[f], 8, HLIM, 1.0, 5, f)
    part(shot, g, ACID, 2)
    g = Geo(); r = (0, 0, 14, 20, 22, 22, 20, 16)[f]
    if r: ground(g, (0, 0), r, 2.2, -8)
    part(shot, g, ACID_DEEP, 1)
    g = Geo(); fixed = random.Random(3)
    for k in range(8 if 1 <= f <= 4 else 0):
        a = k * tau / 8 + fixed.uniform(-0.2, 0.2); rr = (20, 30, 38, 42)[f - 1]; blob(g, fit((rr * cos(a), rr * sin(a) + (6, 7, 3, 0)[f - 1], 4), HLIM - 2), (2, 1.8, 1.5, 1.2)[f - 1], seg=6)
    part(shot, g, ACID, 3)
    g = Geo()
    if f >= 3: fumes(g, f, 3, 14, 26, 9, HLIM, 1.8 * (1 - (f - 3) / 6))
    part(shot, g, VAPOR, 4)


def flare_hit(shot, f, rng):
    g = Geo()
    if f <= 2: blob(g, (0, 0, 4), (10, 14, 8)[f], 0.2, f, 10, 0.7)
    part(shot, g, SUNCORE, 3)
    g = Geo(); L = (0, 26, 38, 42, 40, 32, 0, 0)[f]
    if L: rays(g, 8, (0, 4, 8, 12, 18, 24)[f], L, (0, 3, 2.4, 1.8, 1.2, 0.8)[f], f * 0.06, 3, 2, HLIM)
    part(shot, g, FLASH, 2)
    g = Geo(); R = (0, 0, 22, 32, 38, 42, 44, 0)[f]
    if R: arc(g, (0, 0), R, (0, 0, 2, 1.5, 1.1, 0.8, 0.5)[f])
    part(shot, g, SUN, 1)


def shrapnel_hit(shot, f, rng):
    g = Geo()
    if f <= 1: blob(g, (0, 0, 4), (7, 10)[f], 0.3, f, 8, 0.7)
    part(shot, g, FLASH, 3)
    gm, gh = Geo(), Geo()
    if f >= 1: needles(gm, gh, 8, (0, 16, 26, 34, 39, 42, 43, 44)[f], (0, 8, 8, 7, 5, 4, 3, 2)[f], (0, 1.3, 1.2, 1, 0.9, 0.7, 0.6, 0.5)[f], 11, 0.0, 3, HLIM)
    part(shot, gm, STEEL, 4); part(shot, gh, AMBER, 5)
    g = Geo(); fixed = random.Random(13)
    for k in range(6 if f >= 1 else 0):
        a = k * tau / 6 + fixed.uniform(-0.2, 0.2); r = (0, 8, 14, 19, 23, 26, 28, 29)[f]
        blob(g, (r * cos(a), r * sin(a) + f, -1), (0, 4, 4.5, 4.5, 4, 3, 2.2, 1.4)[f], 0.25, k, 8, 0.6)
    part(shot, g, SMOKE, 1)


def ward_hit(shot, f, rng):
    g = Geo(); R = (6, 14, 22, 30, 36, 40, 42, 43)[f]; arc(g, (0, 0), R, (2.6, 2.4, 2, 1.6, 1.2, 0.9, 0.6, 0.4)[f]); part(shot, g, WARD_LIGHT, 1)
    g = Geo()
    if 1 <= f <= 5: hexagram(g, R * 0.7, f * 0.25, (1.2, 1.1, 1, 0.8, 0.6)[f - 1], 0, HLIM)
    part(shot, g, GILD, 2)
    g = Geo()
    if 2 <= f <= 6: glyphs(g, R * 0.95, 6, -f * 0.3, 1.6, 1)
    part(shot, g, WARD, 3)
    g = Geo()
    if f <= 1: blob(g, (0, 0, 4), (8, 5)[f], 0.2, f, 8, 0.6)
    part(shot, g, WARD_LIGHT, 4)


KITS = {
    "acid": (acid_flask, acid_zone, 14, acid_bomb, acid_charged_zone, 14, acid_aura, acid_hit),
    "flare": (flare_flask, flare_zone, 14, flare_bomb, flare_charged_zone, 14, flare_aura, flare_hit),
    "shrapnel": (shrapnel_flask, shrapnel_zone, 8, shrapnel_bomb, shrapnel_charged_zone, 20, shrapnel_aura, shrapnel_hit),
    "ward": (ward_flask, ward_zone, 14, ward_bomb, ward_charged_zone, 14, ward_aura, ward_hit),
}
ORBS = {"shrapnel": shrapnel_orb, "ward": ward_orb}
for kit, (flask, zone, nz, bomb, czone, ncz, aura, hit) in KITS.items():
    if os.environ.get("FORMULA_ONLY") and kit not in os.environ["FORMULA_ONLY"].split(","): continue
    for f in range(SPIN):
        shot = f"{kit}_flask_{f}"; cells[shot] = FLASK_CELL; flask(shot, f, random.Random(shot))
        shot = f"{kit}_charged_flask_{f}"; cells[shot] = BOMB_CELL; bomb(shot, f, random.Random(shot))
        shot = f"{kit}_aura_{f}"; cells[shot] = AURA_CELL; aura(shot, f, random.Random(shot))
    for f in range(nz):
        shot = f"{kit}_zone_{f}"; cells[shot] = ZONE_CELL; zone(shot, f, random.Random(shot))
    for f in range(ncz):
        shot = f"{kit}_charged_zone_{f}"; cells[shot] = BIG_CELL; czone(shot, f, random.Random(shot))
    for f in range(8):
        shot = f"{kit}_hit_{f}"; cells[shot] = HIT_CELL; hit(shot, f, random.Random(shot))
    if kit in ORBS:
        for f in range(9):
            shot = f"{kit}_orb_{f}"; cells[shot] = ORB_CELL; ORBS[kit](shot, f, random.Random(shot))

render_all(RAW, OUT, "FM_ID", next(s for s in cells if s.endswith("_zone_8")))
