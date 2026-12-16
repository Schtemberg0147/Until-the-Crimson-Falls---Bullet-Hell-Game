"""Model and render Shirou's elemental right-click throws: Fire, Ice, Wind and Lightning.

Same base as build_elements.py; formulas_pixelize.py finishes the raw 4x renders.
Per element <el>:
  <el>_flask_0..5            quick throw: the tumbling flask, drawn flying right with its trail behind
  <el>_zone_0..              its landing (0..7), then the zone's loop (8..13); wind only bursts
  <el>_charged_flask_0..5    full charge: a heavier bomb, nothing like the flask
  <el>_charged_zone_0..      its own, bigger landing and loop; charged wind is a 20 frame tornado
  <el>_aura_0..5             charge-up round Shirou's feet and body while the throw is held
The element reskins the kit it sits on (player.gd keeps the kit ids): fire = acid pool, ice = flare burst,
wind = shrapnel burst, lightning = ward turret.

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

FLASK_CELL, BOMB_CELL, ZONE_CELL, BIG_CELL, AURA_CELL = 48, 64, 192, 256, 128
FLIM, BLIM, LIM, BIG, ALIM = 22, 30, 86, 118, 60
LAND, LOOP, SPIN = 8, 6, 6

# Same element colours as build_elements.py, so Shirou's throws read as the same Fire / Ice / Wind / Lightning as Frey's.
FIRE_OUT = toon("FireOut", "Horn", [(96, 18, 16), (176, 40, 22), (230, 84, 30), (255, 138, 52)])
FIRE_MID = toon("FireMid", "Horn", [(160, 40, 18), (232, 96, 30), (255, 150, 48), (255, 196, 90)])
FIRE_CORE = toon("FireCore", "Horn", [(220, 110, 30), (255, 168, 60), (255, 214, 120), (255, 238, 190)])
SMOKE = toon("Smoke", "Horn", [(30, 24, 36), (48, 38, 54), (68, 56, 74), (90, 76, 96)])
SCORCH = toon("Scorch", "Horn", [(26, 16, 18), (44, 26, 24), (66, 36, 28), (92, 50, 34)])
CRUST = toon("Crust", "Horn", [(30, 20, 22), (56, 34, 30), (84, 50, 38), (116, 70, 48)])
ICE = toon("Ice", "Horn", [(26, 62, 112), (52, 130, 196), (126, 206, 244), (214, 244, 255)])
ICE_DEEP = toon("IceDeep", "Horn", [(16, 40, 84), (30, 78, 140), (60, 130, 196), (110, 180, 232)])
FROST = toon("Frost", "Horn", [(88, 140, 186), (146, 198, 232), (200, 234, 250), (236, 250, 255)])
WIND = toon("Wind", "Horn", [(36, 110, 92), (78, 184, 148), (146, 232, 196), (212, 252, 234)])
GUST = toon("Gust", "Horn", [(70, 150, 124), (130, 214, 178), (190, 244, 218), (230, 255, 244)])
LEAF = toon("Leaf", "Horn", [(52, 56, 24), (92, 104, 38), (142, 154, 62), (192, 200, 104)])
BOLT = toon("Bolt", "Horn", [(156, 112, 34), (236, 196, 62), (255, 230, 118), (255, 246, 196)])
SPARK = toon("Spark", "Horn", [(255, 214, 90), (255, 236, 150), (255, 246, 206), (255, 252, 232)])
STORM = toon("Storm", "Horn", [(48, 30, 86), (86, 58, 150), (130, 100, 210), (186, 160, 250)])
GLASS = toon("Glass", "Horn", [(70, 90, 110), (130, 160, 180), (190, 215, 230), (236, 248, 255)])
CORK = toon("Cork", "Horn", [(60, 36, 22), (110, 70, 40), (160, 110, 66), (200, 156, 100)])
STEEL = toon("Steel", "Horn", [(38, 42, 60), (92, 100, 128), (168, 176, 200), (236, 240, 250)])
BRASS = toon("Brass", "Horn", [(72, 44, 26), (142, 96, 40), (214, 164, 72), (255, 236, 168)])


# ---------- shared shapes ----------
def axes(rot, cx=0.0, cy=0.0):
    """Local axes of a spinning vessel centred on (cx, cy): a along its length, b across it."""
    return lambda a, b=0.0, z=0.0: (cx + a * cos(rot) - b * sin(rot), cy + a * sin(rot) + b * cos(rot), z)


def flame(g, base, h, w, ph, lim):
    """Upright teardrop flame."""
    b = v3(base); pts = [fit((b.x + 1.4 * sin(i * 1.3 + ph) * i / 5, b.y + h * i / 5, b.z + 1), lim) for i in range(6)]
    tube(g, pts, [w * sin(math.pi * min(i / 5 + 0.15, 1.0)) ** 0.6 + 0.3 for i in range(6)])


def tongues(g, x0, n, length, width, ph, spread, z=-1.0):
    """Flames streaming back (-x) off something flying right."""
    for k in range(n):
        y0 = (k - (n - 1) / 2) * spread; L = length * (1 + 0.15 * sin(ph + k * 2.1))
        tube(g, [(x0 - L * s, y0 * (1 + 0.6 * s) + 2.2 * s * sin(5 * s - ph + k * 1.7), z) for s in (i / 6 for i in range(7))],
             [width * (1 - i / 6) ** 0.8 + 0.3 for i in range(7)])


def shards(g, f, r0s, n=6, size=1.6, seed=0.3):
    """Glass of the broken flask flying out of the impact for the first frames."""
    if f >= len(r0s): return
    for k in range(n):
        a = k * tau / n + seed; r0 = r0s[f]
        crystal(g, (r0 * cos(a), r0 * sin(a), 4), ((r0 + 5) * cos(a + 0.3), (r0 + 5) * sin(a + 0.3), 5), size, 4, k)


def radial_tongues(g, f, reach, start, width, n, lim, z=1.0, seed=7):
    """Flame tongues splashed outward from the centre, curling as they go."""
    if reach - start < 2: return
    fixed = random.Random(seed)
    for k in range(n):
        a = k * tau / n + fixed.uniform(-0.2, 0.2); curl = fixed.choice((-1, 1)) * fixed.uniform(0.3, 0.6)
        pts, radii = [], []
        for i in range(8):
            s = i / 7; r = start + (reach - start) * s; an = a + curl * s * 0.6 + 0.15 * sin(f * 1.7 + a * 3)
            pts.append(fit((r * cos(an), r * sin(an), z), lim)); radii.append(width * (1 - s) ** 0.7 + 0.3)
        tube(g, pts, radii)


def dashes(g, R, r, n, ph, frac=0.55, z=0.0, upto=1.0):
    """Dashed circle; upto < 1 draws only the first part of it, so it can draw itself in."""
    for k in range(int(n * upto + 0.999)):
        a0 = ph + k * tau / n; arc(g, (0, 0), R, r, a0, a0 + tau / n * frac, 24, z)


def bolt_down(g, rng, top, bottom, x0, n, r, jit=7.0, branch=0.35, lim=BIG):
    """Thunderbolt from the sky to the ground, forking on the way down."""
    pts = [(x0, top, 2)]
    for i in range(1, n + 1):
        s = i / n; pts.append((x0 * (1 - s) + (rng.uniform(-jit, jit) if i < n else 0), top + (bottom - top) * s, 2))
    tube(g, pts, [r] * len(pts), 4)
    for p in pts[2:-2]:
        if rng.random() < branch: zap(g, rng, p, -math.pi / 2 + rng.choice((-1, 1)) * rng.uniform(0.4, 1.0), 3, 7, 0.7, r * 0.6, lim)


def ground(g, c, r, seed, z):
    """Puddle lying flat on the floor, kept thin and below z 0 so whatever stands on it stays in front."""
    splat(g, (c[0], c[1], z), r, seed, 0.02)


def foot_ring(t, rx=30, ry=10, y0=-28):
    """Point on the ellipse round Shirou's feet; its back half sits behind him."""
    return (rx * cos(t), y0 + ry * sin(t), -12 * sin(t))


# ---------- quick throw: flasks, 48 px, flying right and tumbling end over end ----------
def fire_flask(shot, f, rng):
    ph = f * tau / SPIN; L = axes(ph, 5)
    g = Geo(); tongues(g, 3, 3, 17, 3.0, ph, 3.0, -3); part(shot, g, FIRE_OUT, 5)       # the burning flask streams flame
    g = Geo(); blob(g, L(-1.5), 5.6, 0.05, ph); part(shot, g, FIRE_MID, 1)              # belly full of liquid fire
    g = Geo(); tube(g, [L(3.5), L(6), L(7.5)], [2.0, 1.7, 1.8]); part(shot, g, GLASS, 2)
    g = Geo(); tube(g, [L(7.5), L(9), L(10)], [2.3, 2.3, 2.0]); part(shot, g, CORK, 3)
    g = Geo(); blob(g, L(-2.5, 1.8, 4), 2.2, 0.1, ph, 8); blob(g, L(11.5, 0, 2), 1.6 + 0.5 * (f % 2), 0.3, f, 6); part(shot, g, FIRE_CORE, 4)
    g = Geo()
    for k in range(3):
        s = (k / 3 + f / SPIN) % 1; blob(g, (-2 - 16 * s, 5 * sin(k * 2.3 + 1) * (0.4 + s), 3), 1.1 * (1 - 0.4 * s), seg=6)
    part(shot, g, FIRE_CORE, 6)


def ice_flask(shot, f, rng):
    ph = f * tau / SPIN; L = axes(ph, 5)
    g = Geo(); tube(g, [(2, 0, -3), (-6, 1.5 * sin(ph), -3), (-17, -1.5 * sin(ph), -3)], [2.2, 1.4, 0.4]); part(shot, g, FROST, 5)   # cold mist
    g = Geo(); crystal(g, L(-7), L(8), 4.2, 6, ph / 2, 0.45); part(shot, g, ICE, 1)    # a vial cut from ice
    g = Geo(); crystal(g, L(8), L(12), 2.0, 4, 0, 0.3); blob(g, L(-1, 1.2, 4), 1.5, seg=6); part(shot, g, FROST, 2)
    g = Geo()
    for k in range(3):
        s = (k / 3 + f / SPIN) % 1
        snowflake(g, (-4 - 14 * s, 5 * sin(k * 2.5 + 1.2) * (0.4 + 0.8 * s), 3), 2.2 * (1 - 0.4 * s), k + f * 0.5)
    part(shot, g, FROST, 6)


def wind_flask(shot, f, rng):
    ph = f * tau / SPIN; L = axes(ph, 5)
    g = Geo()
    for k in range(2):                                   # currents spiral off behind it
        ss = [i / 11 for i in range(12)]
        tube(g, [(3 - 20 * s, (2 + 5 * s) * sin(ph + k * math.pi + s * 2.2 * math.pi), (2 + 5 * s) * cos(ph + k * math.pi + s * 2.2 * math.pi)) for s in ss], [1.0 * (1 - 0.5 * s) for s in ss], 5)
    part(shot, g, GUST, 5)
    g = Geo(); blob(g, (5, 0), 5.6, 0.04, ph); part(shot, g, WIND, 1)                  # a glass ball of bottled gale
    g = Geo()
    for k in range(2):
        a0 = ph * 1.5 + k * math.pi; tube(g, [(5 + 4.0 * cos(a0 + i * 0.4), 4.0 * sin(a0 + i * 0.4), 4.6) for i in range(7)], [0.9] * 7, 5)
    part(shot, g, GUST, 2)
    g = Geo(); tube(g, [L(5), L(7.6)], [2.0, 2.0]); blob(g, L(8.4), 1.4, seg=6); part(shot, g, BRASS, 3)
    g = Geo(); s = (f / SPIN) % 1; leaf(g, (-3 - 14 * s, 4 * sin(f * 1.3) * (0.5 + s), 3), ph * 2); part(shot, g, LEAF, 4)


def lightning_flask(shot, f, rng):
    ph = f * tau / SPIN; L = axes(ph, 5)
    g = Geo(); tube(g, [(2 - 19 * i / 6, 0 if i == 0 else rng.uniform(-3, 3) * (i / 6 + 0.3), -2) for i in range(7)], [0.8 - 0.3 * i / 6 for i in range(7)], 4)
    part(shot, g, BOLT, 5)
    g = Geo(); tube(g, [L(-6), L(0), L(6)], [2.8] * 3); part(shot, g, BOLT, 1)          # a vial of bottled storm
    g = Geo(); tube(g, [L(-8.2), L(-6)], [3.2, 3.2]); tube(g, [L(6), L(8.2)], [3.2, 3.2]); part(shot, g, STEEL, 2)
    g = Geo(); tube(g, [L(-5 + 10 * i / 16, 3.1 * cos(i * 1.6), 3.1 * sin(i * 1.6)) for i in range(17)], [0.5] * 17, 4); part(shot, g, BRASS, 3)
    g = Geo()
    for _ in range(2): zap(g, rng, L(rng.uniform(-4, 4)), rng.uniform(0, tau), 2, 2.8, 0.9, 0.6, FLIM)
    blob(g, L(rng.uniform(-3, 3), 0, 4), 1.4, seg=6)
    for _ in range(3): blob(g, (rng.uniform(-16, 0), rng.uniform(-5, 5), 2), 0.8, seg=6)
    part(shot, g, SPARK, 4)


# ---------- full charge: bombs, 64 px, flying right - bigger, heavier and with their own shape ----------
def fire_bomb(shot, f, rng):
    ph = f * tau / SPIN
    g = Geo(); tongues(g, 6, 5, 30, 4.4, ph, 3.4, -4); part(shot, g, FIRE_OUT, 1)        # a meteor wrapped in flame
    g = Geo(); tongues(g, 6, 3, 19, 2.8, ph + 1, 2.4, -1); blob(g, (6, 0), 9, 0.12, ph); part(shot, g, FIRE_MID, 2)
    g = Geo()
    for k in range(5):                                   # charred crust tumbling round the molten core
        a = ph + k * tau / 5; blob(g, (6 + 6.2 * cos(a), 6.2 * sin(a), 4), 3.1, 0.2, k, 8, 0.5)
    part(shot, g, CRUST, 3)
    g = Geo(); blob(g, (7.5, 1, 5), 3.6, 0.15, -ph)
    for k in range(5):
        a = ph + k * tau / 5 + tau / 10; tube(g, [(6 + 3 * cos(a), 3 * sin(a), 6), (6 + 8.4 * cos(a), 8.4 * sin(a), 4.5)], [0.9, 0.5], 4)
    part(shot, g, FIRE_CORE, 4)
    g = Geo()
    for k in range(6):
        s = (k / 6 + ph / tau) % 1; blob(g, (-2 - 26 * s, 11 * sin(k * 2.1 + 0.5) * (0.4 + s), 4), 1.4 * (1 - 0.4 * s), seg=6)
    part(shot, g, FIRE_CORE, 6)


def ice_bomb(shot, f, rng):
    ph = f * tau / SPIN
    g = Geo(); tube(g, [(0, 0, -4), (-12, 3 * sin(ph), -4), (-26, -3 * sin(ph), -4)], [4.2, 2.6, 0.6]); part(shot, g, FROST, 5)
    g = Geo()
    for k in range(3):                                   # a spinning star of glacier shards
        a = ph / 3 + k * tau / 3; crystal(g, (6, 0, 0), (6 + 17 * cos(a), 17 * sin(a), 2 * sin(a + k)), 4.6, 6, k, 0.3)
    part(shot, g, ICE, 1)
    g = Geo(); blob(g, (6, 0, 2), 5.2, 0.05, ph)
    for k in range(3):
        a = ph / 3 + k * tau / 3 + math.pi / 3; crystal(g, (6, 0, 1), (6 + 10 * cos(a), 10 * sin(a), 1), 2.6, 4, k, 0.3)
    part(shot, g, FROST, 2)
    g = Geo()
    for k in range(6): a = k * tau / 6 - ph / 4; snowflake(g, (6 + 21 * cos(a), 21 * sin(a), 4), 2.0, a)   # frost halo
    for k in range(4):
        s = (k / 4 + ph / tau) % 1; snowflake(g, (-10 - 14 * s, 8 * sin(k * 1.9 + 0.4) * (0.4 + 0.8 * s), 3), 2.4 * (1 - 0.45 * s), k + ph / 6)
    part(shot, g, FROST, 3)


def wind_bomb(shot, f, rng):
    ph = f * tau / SPIN
    g = Geo(); blob(g, (6, 0), 7, 0.05, ph); part(shot, g, WIND, 1)                    # a cyclone squeezed into a ball
    g = Geo()
    for j, (R, sp) in enumerate(((10, 1.0), (13.5, -1.4), (17, 0.8))):
        a0 = ph * sp + j * 1.3
        for half in (0, math.pi): arc(g, (6, 0), R, 1.2 - 0.2 * j, a0 + half, a0 + half + tau * 0.3, 32, 3 - j)
    for k in range(2):
        a0 = ph * 1.6 + k * math.pi; tube(g, [(6 + 5 * cos(a0 + i * 0.45), 5 * sin(a0 + i * 0.45), 6) for i in range(7)], [1.0] * 7, 5)
    part(shot, g, GUST, 2)
    g = Geo()
    for k in range(3):
        y0 = (k - 1) * 8; tube(g, [(-6 - 22 * i / 7, y0 * (1 + 0.5 * i / 7) + 2 * sin(ph + i + k), -2) for i in range(8)], [1.2 * (1 - i / 8) + 0.2 for i in range(8)], 5)
    part(shot, g, WIND, 5)
    g = Geo()
    for k in range(3): a = ph + k * tau / 3; leaf(g, (6 + 15 * cos(a), 15 * sin(a), 4), a + math.pi / 2, 2.0)
    part(shot, g, LEAF, 3)


def lightning_bomb(shot, f, rng):
    c = V((6 + rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), 0))
    g = Geo(); blob(g, c - V((0, 0, 4)), 11, 0.15, f); part(shot, g, STORM, 1)          # a ball of storm, violet at its rim
    g = Geo(); blob(g, c, 7.5, 0.2, -f); part(shot, g, BOLT, 2)
    g = Geo(); blob(g, c + V((1, 1, 4)), 4.0, 0.2, f); part(shot, g, SPARK, 3)
    g = Geo()
    for _ in range(6):
        a = rng.uniform(0, tau); zap(g, rng, c + V((cos(a), sin(a), 1)) * 7, a, 3, 3.6, 0.9, 0.8, BLIM, 0.35)
    for _ in range(2):
        tube(g, [(2 - 27 * i / 7, (0 if i == 0 else rng.uniform(-6, 6) * (i / 7 + 0.3)), -2) for i in range(8)], [1.0 - 0.4 * i / 7 for i in range(8)], 4)
    part(shot, g, BOLT, 4)
    g = Geo()
    for _ in range(5): blob(g, (rng.uniform(-24, 18), rng.uniform(-14, 14), 3), 1.0, seg=6)
    part(shot, g, SPARK, 6)


# ---------- fire: the flask bursts into a splash of flame and leaves a burning pool ----------
def scorch(shot, R, lf=0, seed=1.3, cracks=0):
    """Burnt floor under the fire, embers smouldering in it."""
    g = Geo(); ground(g, (0, 0), R, seed, -9); part(shot, g, SCORCH, 1)
    g = Geo(); fixed = random.Random(seed)
    for k in range(cracks):                              # glowing cracks in the burnt floor
        a = k * tau / cracks + fixed.uniform(-0.3, 0.3); pts = [(0, 0, -6)]
        for i in range(1, 5): r = R * 0.85 * i / 4; an = a + fixed.uniform(-0.3, 0.3); pts.append((r * cos(an), r * sin(an), -6))
        tube(g, pts, [1.2, 1.0, 0.8, 0.6, 0.4], 4)
    for k in range(int(R / 6)):                          # embers in the ash, blinking
        a, r = fixed.uniform(0, tau), fixed.uniform(0.2, 0.95) * R
        if (lf + k) % 3: blob(g, (r * cos(a), r * sin(a), -6), 1.2, seg=6, zs=0.4)
    part(shot, g, FIRE_OUT, 5)


def clump(gs, base, w, h, ph, lim):
    """One natural flame: a rounded base with three tongues licking up; red outside, then orange, then a yellow heart."""
    b = v3(base)
    for layer, (g, sc, dz) in enumerate(zip(gs, (1.0, 0.66, 0.36), (0.0, 1.5, 3.0))):
        W, Hh = w * sc, h * (1.0, 0.72, 0.42)[layer]
        blob(g, fit((b.x, b.y + W * 0.35, b.z + dz), lim), W * 0.8, 0.12, ph + layer, 8, 0.6)
        for j in (-1, 0, 1):
            hj = Hh * (1 - 0.32 * abs(j)) * (0.82 + 0.18 * sin(ph * 2 + j * 2.3 + layer))
            ss = [i / 6 for i in range(7)]
            tube(g, [fit((b.x + j * W * 0.45 * (1 - 0.7 * s) + W * 0.4 * sin(ph + j * 1.9 + layer + s * 3.0) * s ** 1.3,
                          b.y + W * 0.35 + hj * s, b.z + dz + (0.6 if j == 0 else 0.0)), lim) for s in ss],
                 [W * (0.6 if j == 0 else 0.45) * (1 - s) ** 0.85 + 0.3 for s in ss])
    if sin(ph + b.x) > 0.4:                              # a tip tears off and floats up
        blob(gs[0], fit((b.x + w * 0.3 * sin(ph * 3), b.y + w * 0.35 + h * 1.12, b.z), lim), w * 0.22, 0.1, ph, 6)


def fire_bed(shot, R, lf, n, wmin, wmax, seed, grow=1.0, lim=LIM, ring=0):
    """Flames scattered over the burning ground (and a ring of them on the rim); nearer ones drawn in front."""
    fixed = random.Random(seed); spots = []
    for k in range(n):
        a, r = fixed.uniform(0, tau), R * 0.78 * fixed.uniform(0, 1) ** 0.6
        spots.append((r * cos(a), r * sin(a), fixed.uniform(wmin, wmax), fixed.uniform(2.0, 2.8)))
    for k in range(ring):
        a = k * tau / ring + fixed.uniform(-0.15, 0.15)
        spots.append((R * 0.86 * cos(a), R * 0.86 * sin(a), fixed.uniform(wmin, wmax) * 0.8, fixed.uniform(1.8, 2.4)))
    gs = (Geo(), Geo(), Geo())
    for k, (x, y, w, tall) in enumerate(spots):
        if w * grow >= 1.2: clump(gs, (x, y, -0.12 * y), w * grow, w * grow * tall, tau * lf / LOOP + k * 1.7, lim)
    part(shot, gs[0], FIRE_OUT, 2); part(shot, gs[1], FIRE_MID, 3); part(shot, gs[2], FIRE_CORE, 4)
    g = Geo(); m = int(n * 0.8)
    for k in range(m if grow > 0.5 else 0):            # embers rise off the blaze
        s = (k / m + lf / LOOP) % 1; x = fixed.uniform(-0.6, 0.6) * R
        blob(g, fit((x + 3 * sin(s * 6 + k), fixed.uniform(-0.3, 0.3) * R + 30 + 50 * s, 8), lim - 2), 1.4 * (1 - 0.5 * s), seg=6)
    part(shot, g, FIRE_CORE, 6)


def fire_zone(shot, f, rng):
    if f >= LAND:
        lf = f - LAND; scorch(shot, 80, lf); return fire_bed(shot, 76, lf, 13, 8, 12, 21)
    R = (0, 0.4, 0.65, 0.85, 1, 1, 1, 1)[f] * 80
    if R: scorch(shot, R, f)
    g = Geo()
    if f == 0: blob(g, (0, 0, 3), 9, 0.3, 1, zs=0.6)
    radial_tongues(g, f, (0, 40, 62, 72, 0, 0, 0, 0)[f], (0, 8, 16, 28, 0, 0, 0, 0)[f], (0, 5, 4.5, 3.4, 0, 0, 0, 0)[f], 9, LIM)
    part(shot, g, FIRE_MID, 3)
    g = Geo(); shards(g, f, (4, 18, 26)); part(shot, g, GLASS, 1)
    g = Geo(); fixed = random.Random(9)
    for k in range(10):                                  # burning droplets fly out and catch where they land
        a = k * tau / 10 + fixed.uniform(-0.2, 0.2); r = (0, 34, 52, 66, 72)[min(f, 4)] * fixed.uniform(0.85, 1.05)
        if 1 <= f <= 3: blob(g, fit((r * cos(a), r * sin(a), 5), LIM - 4), (3.0, 2.6, 2.2)[f - 1], seg=6)
    part(shot, g, FIRE_CORE, 4)
    if f >= 2: fire_bed(shot, 76, f, 13, 8, 12, 21, (0, 0, 0.25, 0.45, 0.65, 0.8, 0.92, 1)[f])


# ---------- ice: the vial shatters into a nova of ice spikes, then a frozen patch keeps the cold ----------
def frost_patch(shot, R, lim=LIM, wide=1.0, seed=31):
    g = Geo(); ground(g, (0, 0), R * wide * 0.92, 3.0, -9); part(shot, g, FROST, 1)      # pale rime, deep ice in the middle,
    g = Geo(); ground(g, (0, 0), R * 0.55, 7.0, -6); part(shot, g, ICE_DEEP, 2)       # so the crystals standing on it stand out
    g = Geo(); fixed = random.Random(seed)
    for k in range(7):                                   # cracks in the ice
        a = k * tau / 7 + fixed.uniform(-0.3, 0.3); pts = [(0, 0, -4)]
        for i in range(1, 5): r = R * 0.85 * i / 4; an = a + fixed.uniform(-0.25, 0.25); pts.append(fit((r * cos(an), r * sin(an), -4), lim))
        tube(g, pts, [0.8] * 5, 4)
    part(shot, g, FROST, 3)


def ice_spikes(g, n, reach, w, grow, seed, up=0.0, lim=LIM):
    fixed = random.Random(seed)
    for k in range(n):
        a = k * tau / n + fixed.uniform(-0.2, 0.2); L = reach * fixed.uniform(0.8, 1.05) * grow
        crystal(g, (0, 0, 0), fit((L * cos(a), L * sin(a) + up * grow, fixed.uniform(-6, 6) * grow), lim), w * min(1, grow * 1.4), 4, k * 0.6, 0.25)


def ice_clusters(shot, lf, spots, lim=LIM, scale=1.0):
    g = Geo(); gl = Geo()
    for k, (x, y) in enumerate(spots):
        for j, (dx, h, w) in enumerate(((0, 14, 3.4), (-3, 9, 2.4), (3.5, 8, 2.2))):
            crystal(g, (x + dx * scale, y, 2), (x + dx * 1.6 * scale, y + h * scale, 3), w * scale, 4, k + j, 0.3)
        if (lf + k) % 3 == 0: blob(gl, (x, y + 15 * scale, 6), 1.4, seg=6)              # a glint runs along the crystals
    part(shot, g, ICE, 4); part(shot, gl, FROST, 6)


def snowfall(shot, lf, n, R, top, lim=LIM, seed=5):
    g = Geo(); fixed = random.Random(seed)
    for k in range(n):
        s = (k / n + lf / LOOP) % 1; x = fixed.uniform(-R, R)
        snowflake(g, fit((x + 3 * sin(s * 5 + k), top - (top + 10) * s, 7), lim - 3), 2.0 * (1 - 0.3 * s), k + s * 2)
    part(shot, g, FROST, 5)


ICE_SPOTS = ((-34, -8), (26, 18), (8, -34), (-12, 30), (40, -18))


def ice_zone(shot, f, rng):
    if f >= LAND:
        lf = f - LAND; frost_patch(shot, 80); ice_clusters(shot, lf, ICE_SPOTS); return snowfall(shot, lf, 8, 70, 40)
    R = (0, 0, 0.5, 0.8, 1, 1, 1, 1)[f] * 80
    if R: frost_patch(shot, R)
    g = Geo()
    if f == 0: blob(g, (0, 0, 3), 14, 0.2, 1, zs=0.6)
    Rr = (0, 30, 55, 74, 82, 0, 0, 0)[f]
    if Rr: arc(g, (0, 0), Rr, (0, 2.4, 2.0, 1.5, 1.0)[f])
    part(shot, g, FROST, 5)
    g = Geo(); shards(g, f, (4, 14, 22), 6, 1.6, 0.5); part(shot, g, GLASS, 3)
    g = Geo(); grow = (0, 0.45, 0.85, 1.05, 1, 1, 0, 0)[f]
    if grow: ice_spikes(g, 10, 72, 5.5, grow, 11)
    elif f >= 6:                                         # the nova shatters into drifting fragments
        fixed = random.Random(11)
        for k in range(10):
            a = k * tau / 10 + fixed.uniform(-0.2, 0.2)
            for j in range(2):
                r = 30 + j * 26 + (f - 5) * 6; an = a + fixed.uniform(-0.15, 0.15) * (f - 5); m = V((cos(an), sin(an), 0)) * 4
                c = V((r * cos(a), r * sin(a), 2)); crystal(g, c - m, c + m, 2.6 - 0.6 * (f - 6), 4, k + j)
    part(shot, g, ICE, 4)
    if f >= 3: ice_clusters(shot, 0, ICE_SPOTS, LIM, (0, 0, 0, 0.4, 0.7, 0.9, 1, 1)[f])


# ---------- wind: the ball bursts into a ring of spinning gale crescents ----------
def gust_ring(g, R, n, rot, thick, span=0.75, z=0.0, cx=0.0):
    for k in range(n):
        a = k * tau / n + rot; tube(g, [(cx + R * cos(a + span * i / 5), R * sin(a + span * i / 5), z) for i in range(6)], [thick] * 6, 5)


def wind_zone(shot, f, rng):
    if f == 0:                                           # the ball squeezes, winding the air in before it lets go
        g = Geo(); blob(g, (0, 0, 2), 7, 0.05); part(shot, g, WIND, 1)
        g = Geo()
        for k in range(3):
            a0 = k * tau / 3; tube(g, [((20 - 14 * i / 7) * cos(a0 + 2.2 * i / 7), (20 - 14 * i / 7) * sin(a0 + 2.2 * i / 7), 3) for i in range(8)], [1.0 + 0.3 * i / 7 for i in range(8)], 5)
        part(shot, g, GUST, 2)
        return
    p = (f - 1) / 6; R = 14 + 66 * p; thick = 3.6 * (1 - p) + 0.9
    g = Geo(); gust_ring(g, R, 8, 1.2 * p, thick); part(shot, g, WIND, 1)
    g = Geo()
    if f <= 5: gust_ring(g, R * 0.62, 6, 0.5 - 0.8 * p, thick * 0.7, 0.6, 1)
    s0, s1 = max(0, p * 0.9 - 0.35), min(1, p * 0.9 + 0.25)
    for k in range(5):                                   # curling gust lines peel off outward
        a = k * tau / 5 + 0.4; ss = [s0 + (s1 - s0) * i / 7 for i in range(8)]
        tube(g, [fit(((4 + 76 * s) * cos(a + 2.2 * s), (4 + 76 * s) * sin(a + 2.2 * s)), LIM) for s in ss], [1.3 * (1 - 0.6 * s) for s in ss], 5)
    if f <= 2: blob(g, (0, 0, 3), (0, 12, 7)[f], 0.2, f)
    part(shot, g, GUST, 2)
    g = Geo(); fixed = random.Random(17)
    for k in range(8):                                   # leaves and grit flung out with the gust
        a = k * tau / 8 + fixed.uniform(-0.3, 0.3); r = (10 + 70 * p) * fixed.uniform(0.75, 1.0)
        leaf(g, fit((r * cos(a + 0.6 * p), r * sin(a + 0.6 * p), 4), LIM - 3), a + f * 1.1, 2.2)
    part(shot, g, LEAF, 3)
    g = Geo()
    if 2 <= f <= 5:
        for k in range(10): a = k * tau / 10 + 0.2; blob(g, (R * 0.9 * cos(a), R * 0.9 * sin(a), -2), 3.2 * (1 - p) + 1, 0.2, k, 8, 0.5)
    part(shot, g, GUST, 4)


# ---------- lightning: the vial bursts in sparks and a storm coil spikes into the ground ----------
def tesla(shot, h, lf, rng, crown=1, big=1.0, lim=LIM):
    g = Geo(); tube(g, [(0, -6, 0), (0, h - 6, 0)], [2.2 * big] * 2); blob(g, (0, -6, 0), 7 * big, 0.05, 0, 10, 0.45); part(shot, g, STEEL, 1)
    g = Geo()
    for j in range(3 if big == 1 else 4):                # copper coils round the pole
        y = -6 + h * (0.3 + 0.18 * j) if big == 1 else -6 + h * (0.25 + 0.15 * j)
        tube(g, [(4.2 * big * cos(t * tau / 12), y + 1.1 * sin(t * tau / 12), 4.2 * big * sin(t * tau / 12)) for t in range(13)], [0.9 * big] * 13, 4)
    part(shot, g, BRASS, 2)
    g = Geo(); top = (0, h - 6, 0)
    crystal(g, top, (0, h + 9 * big, 1), 4.5 * big, 6, lf * 0.4, 0.4)
    if crown > 1:
        for s in (-1, 1): crystal(g, (2.5 * s, h - 6, 0), (9 * s * big, h + 3 * big, 1), 2.8 * big, 4, lf * 0.4 + s, 0.4)
    part(shot, g, BOLT, 3)
    g = Geo(); blob(g, (0, h + 1, 5), (3.0 + 0.8 * (lf % 2)) * big, 0.2, lf); part(shot, g, SPARK, 4)
    return V((0, h + 2, 2))


def arcs_from(g, rng, src, n, reach, lim):
    for _ in range(n):
        a = rng.uniform(-math.pi * 0.95, -math.pi * 0.05) if rng.random() < 0.7 else rng.uniform(0, tau)
        zap(g, rng, src, a, rng.randint(4, 6), reach / 5, 0.8, 0.9, lim, 0.3)


def lightning_zone(shot, f, rng):
    if f >= LAND:
        lf = f - LAND; src = tesla(shot, 34, lf, rng)
        g = Geo(); dashes(g, 80, 1.3, 12, lf * tau / 12 / LOOP); dashes(g, 56, 1.0, 8, -lf * tau / 8 / LOOP, 0.4); arcs_from(g, rng, src, 3, 70, LIM)
        part(shot, g, BOLT, 5)
        g = Geo()
        for _ in range(5): a, r = rng.uniform(0, tau), rng.uniform(20, 80); blob(g, (r * cos(a), r * sin(a), 3), 1.0, seg=6)
        return part(shot, g, SPARK, 6)
    g = Geo()
    if f == 0:
        blob(g, (0, 0, 3), 12, 0.25, 0)
        for _ in range(6): zap(g, rng, (0, 0), rng.uniform(0, tau), 4, 5, 0.8, 1.0, LIM, 0.3)
    part(shot, g, SPARK, 4)
    g = Geo(); shards(g, f, (4, 16, 24), 6, 1.6, 0.1); part(shot, g, GLASS, 3)
    if f == 1:                                           # the coil drops in from above
        tesla(shot, 34, 0, rng)
        g = Geo()
        for x in (-3, 3): tube(g, [(x, 60, -2), (x, 44, -2)], [0.8, 0.3], 4)
        part(shot, g, SPARK, 5)
        return
    if f >= 2:
        src = tesla(shot, 34, f, rng)
        g = Geo()
        if f == 2:                                       # ...and spikes into the ground in a burst of sparks
            for _ in range(8): zap(g, rng, (0, -6), rng.uniform(0, tau), 5, 9, 0.7, 1.1, LIM, 0.3)
        else:
            upto = (0, 0, 0, 0.3, 0.6, 0.9, 1, 1)[f]
            dashes(g, 80, 1.3 + 0.6 * (f == 6), 12, 0, upto=upto); dashes(g, 56, 1.0, 8, 0, 0.4, upto=upto)
            arcs_from(g, rng, src, 2, 60, LIM)
        part(shot, g, BOLT, 5)


# ---------- charged fire: the meteor lands, a pillar of flame erupts, then a wide blaze ringed in flame ----------
def fire_charged_zone(shot, f, rng):
    if f >= LAND:
        lf = f - LAND; scorch(shot, 96, lf, 4.1, 7)
        return fire_bed(shot, 84, lf, 18, 10, 15, 43, 1.0, BIG, 12)
    R = (0.3, 0.45, 0.6, 0.72, 0.85, 0.95, 1, 1)[f]
    scorch(shot, 96 * R, f, 4.1, 7 if f >= 3 else 0)
    g = Geo(); Rs = (0, 40, 70, 96, 108, 0, 0, 0)[f]
    if Rs: arc(g, (0, 0), Rs, (0, 3.2, 2.6, 1.8, 1.0)[f])  # shockwave racing out over the floor
    if f == 0: radial_tongues(g, 1, 34, 4, 7, 10, BIG, 2.0, 49)                      # the meteor bursts on impact
    radial_tongues(g, f, (0, 54, 84, 96, 0, 0, 0, 0)[f], (0, 10, 20, 34, 0, 0, 0, 0)[f], (0, 6, 5, 3.6, 0, 0, 0, 0)[f], 12, BIG, 1.0, 45)
    part(shot, g, FIRE_OUT, 2)
    H, w = (0, 92, 108, 84, 56, 30, 0, 0)[f], (0, 28, 26, 22, 16, 10, 0, 0)[f]
    gs, hot = (Geo(), Geo(), Geo()), (Geo(), Geo(), Geo())
    if H:                                                # the eruption: a white-hot flame with smaller ones bursting up round its foot
        clump(hot, (0, -8, 4), w, H, f * 1.3, BIG)
        for k in range(4):
            a = k * tau / 4 + 0.4; clump(gs, (24 * cos(a), 18 * sin(a) - 8, 4 - 0.12 * 18 * sin(a)), w * 0.5, H * 0.45, f * 1.3 + k * 1.7, BIG)
    if f == 0: blob(gs[2], (0, 0, 6), 12, 0.3, 0)
    part(shot, gs[0], FIRE_OUT, 2); part(shot, gs[1], FIRE_MID, 3); part(shot, gs[2], FIRE_CORE, 4)
    part(shot, hot[0], FIRE_MID, 2); part(shot, hot[1], FIRE_CORE, 3); part(shot, hot[2], SPARK, 4)
    g = Geo(); fixed = random.Random(47)
    for k in range(10 if 1 <= f <= 5 else 0):            # chunks of meteor crust thrown out
        a = k * tau / 10 + fixed.uniform(-0.2, 0.2); r = (0, 26, 50, 70, 84, 92)[f] * fixed.uniform(0.8, 1.05)
        blob(g, fit((r * cos(a), r * sin(a) + (0, 8, 12, 10, 4, 0)[f], 6), BIG - 4), 3.0 - 0.3 * f, 0.25, k, 8)
    part(shot, g, CRUST, 6)
    if f >= 3: fire_bed(shot, 84, f, 18, 10, 15, 43, (0, 0, 0, 0.2, 0.4, 0.6, 0.8, 0.95)[f], BIG, 12)


# ---------- charged ice: a glacier erupts in a ring of great spikes round a central spire ----------
GLACIER = 12


def glacier(g, grow, seed=51, keep=None):
    fixed = random.Random(seed)
    for k in range(GLACIER):
        a = k * tau / GLACIER + fixed.uniform(-0.15, 0.15); b = fixed.uniform(36, 72); h = fixed.uniform(26, 42); w = fixed.uniform(5, 7)
        if keep is not None and k % 2 != keep: continue
        base = (b * cos(a), b * sin(a), 0); tip = (b * 1.18 * cos(a), b * sin(a) + h * grow, 6)
        crystal(g, base, fit(V(base) + (V(tip) - V(base)) * grow, BIG), w * min(1, grow * 1.4), 5, k, 0.25)


def ice_charged_zone(shot, f, rng):
    if f >= LAND:
        lf = f - LAND; frost_patch(shot, 84, BIG, 1.12, 53)
        g = Geo(); glacier(g, 1, keep=0); crystal(g, (0, -4, 0), (0, 64, 2), 12, 6, lf * 0.05, 0.3)
        for s in (-1, 1): crystal(g, (4 * s, -2, 1), (20 * s, 38, 2), 6, 5, s, 0.3)
        part(shot, g, ICE, 4)
        g = Geo()
        if lf % 2 == 0: blob(g, (0, 60 - 8 * (lf // 2), 8), 2.0, seg=6)                 # light running down the spire
        blob(g, ((-1) ** lf * 18, 34, 7), 1.4, seg=6); part(shot, g, FROST, 6)
        return snowfall(shot, lf, 14, 96, 100, BIG, 55)
    frost_patch(shot, (0.4, 0.6, 0.8, 0.95, 1, 1, 1, 1)[f] * 84, BIG, 1.12, 53)
    g = Geo()
    if f == 0: blob(g, (0, 0, 4), 18, 0.2, 0, zs=0.6)
    Rw = (30, 46, 74, 100, 112, 0, 0, 0)[f]
    if Rw: arc(g, (0, 0), Rw, (3.0, 3.0, 2.4, 1.6, 1.0)[f])  # frost wave rolling out
    if 4 <= f <= 6:
        for k in range(8): a = k * tau / 8 + 0.3; blob(g, (62 * cos(a), 62 * sin(a), 6), 7 - (f - 4), 0.2, k, 8, 0.6)  # mist off the ice
    part(shot, g, FROST, 5)
    g = Geo(); grow = (0, 0.5, 0.9, 1.08, 1, 1, 1, 1)[f]
    if grow:
        glacier(g, grow, keep=0 if f >= 6 else None); crystal(g, (0, -4, 0), (0, 64 * grow, 2), 12 * min(1, grow * 1.3), 6, 0, 0.3)
        for s in (-1, 1): crystal(g, (4 * s, -2, 1), (20 * s * grow, 38 * grow, 2), 6 * min(1, grow * 1.3), 5, s, 0.3)
    if f >= 6:                                           # every other spike shatters away
        fixed = random.Random(51)
        for k in range(GLACIER):
            a = k * tau / GLACIER + fixed.uniform(-0.15, 0.15); b = fixed.uniform(36, 72); fixed.uniform(26, 42); fixed.uniform(5, 7)
            if k % 2 == 0: continue
            for j in range(3):
                d = (f - 5) * 7 + j * 5; c = V(((b + d) * cos(a + 0.1 * j), (b + d) * sin(a + 0.1 * j) + 14 - 4 * j, 4)); m = V((cos(a + j), sin(a + j), 0)) * 3.5
                crystal(g, c - m, c + m, 2.8 - 0.8 * (f - 6), 4, k + j)
    part(shot, g, ICE, 4)
    g = Geo(); shards(g, f, (6, 20, 30), 8, 2.0, 0.2); part(shot, g, FROST, 3)


# ---------- charged wind: the bomb slams down, a swaying tornado sucks in debris and spits gale crescents, then blows apart ----------
DUST = toon("Dust", "Horn", [(58, 66, 60), (96, 108, 96), (146, 158, 140), (196, 206, 186)])
TORNADO_H = 108


def funnel_r(y, f, spread=1.0): return (10 + 0.46 * y) * (1 + 0.1 * sin(y * 0.11 - f * 1.4)) * spread


def funnel_x(y, H, f):
    """The funnel sways and leans, more the higher it goes."""
    return 16 * sin(f * 0.9 + y * 0.035) * (y / max(H, 1)) ** 1.2


def tornado(shot, H, f, spread=1.0, thin=1.0):
    """Tilted rings of wind stacked up the funnel, each broken in two arcs spinning at its own speed, plus streaks climbing it."""
    gw, gg = Geo(), Geo(); n = max(3, int(H / 7))
    for i in range(n):
        y = H * i / (n - 1); R = funnel_r(y, f, spread); cx = funnel_x(y, H, f); a0 = f * (2.1 - 0.05 * i) + i * 0.9
        for half in (0, math.pi):
            ts = [a0 + half + 2.4 * j / 9 for j in range(10)]
            tube(gw if i % 2 == 0 else gg, [fit((cx + R * cos(t), y - 6 + 0.28 * R * sin(t), -R * sin(t)), BIG) for t in ts],
                 [thin * (1.1 + 0.02 * y) * sin(math.pi * (0.1 + 0.8 * j / 9)) + 0.3 for j in range(10)], 5)
    for k in range(3 if spread == 1.0 else 0):          # streaks racing up inside it
        y0 = (f * 13 + k * 36) % max(H - 30, 1); ys = [y0 + 30 * j / 7 for j in range(8)]
        tube(gg, [fit((funnel_x(y, H, f) + 0.7 * funnel_r(y, f) * cos(f * 2 + k * 2.1 + y * 0.09), y - 6, 0.7 * funnel_r(y, f) * sin(f * 2 + k * 2.1 + y * 0.09)), BIG) for y in ys],
             [1.1 * sin(math.pi * (0.1 + 0.8 * j / 7)) + 0.3 for j in range(8)], 5)
    part(shot, gw, WIND, 1); part(shot, gg, GUST, 2)


def wind_charged_zone(shot, f, rng):
    slam, finale = f <= 2, f >= 16
    q = (f - 15) / 4 if finale else 0.0
    H = (14, 40, 76)[f] if slam else TORNADO_H * (1 - 0.25 * q)
    tornado(shot, H, f, 1 + 0.9 * q, 1 - 0.75 * q)
    g = Geo()                                            # gale crescents: the landing blast, a pulse every 5 frames, the final burst
    if slam: gust_ring(g, (26, 52, 78)[f], 10, f * 0.4, (4.0, 3.2, 2.2)[f], 0.7, 2)
    for start in (4, 9, 14):
        p = (f - start) / 4
        if 0 <= p < 1 and not finale: gust_ring(g, 30 + 85 * p, 8, f * 0.3 + start, 3.2 * (1 - p) + 0.8, 0.7, 2)
    if finale:
        gust_ring(g, 40 + 75 * q, 12, q * 1.5, 4.5 * (1 - q) + 0.8, 0.65, 2); gust_ring(g, 0.65 * (40 + 75 * q), 8, -q, 3 * (1 - q) + 0.6, 0.6, 3)
    part(shot, g, WIND, 4)
    g = Geo(); fixed = random.Random(61)
    if slam:                                             # dust blasted out by the landing
        for k in range(12): a = k * tau / 12 + fixed.uniform(-0.2, 0.2); r = (14, 40, 62)[f]; blob(g, (r * cos(a), r * sin(a) * 0.8 - 6, -2), (5, 4.5, 3.5)[f], 0.25, k, 8, 0.6)
    elif not finale:
        for k in range(10):                              # a skirt of dust churning round its foot
            a = f * 0.9 + k * tau / 10; r = 24 + 4 * sin(k * 2 + f); blob(g, (r * cos(a), -6 + 0.28 * r * sin(a) + 5 * ((k + f) % 3), -r * sin(a)), 5, 0.25, k + f, 8, 0.6)
        for k in range(4):                               # debris dragged in across the floor
            sf = (f * 0.12 + k * 0.25) % 0.65; ss = [sf + 0.35 * j / 7 for j in range(8)]
            tube(g, [fit(((90 - 76 * s) * cos(k * tau / 4 + f * 0.5 + s * 2.5), (90 - 76 * s) * sin(k * tau / 4 + f * 0.5 + s * 2.5) * 0.9 - 6, -3), BIG) for s in ss], [1.4 * (0.4 + 0.6 * j / 7) for j in range(8)], 5)
    else:
        for k in range(10): a = k * tau / 10; r = 30 + 85 * q; blob(g, fit((r * cos(a), r * sin(a) * 0.8 - 6, -2), BIG - 6), 4.5 * (1 - q) + 1, 0.25, k, 8, 0.6)
    part(shot, g, DUST, 5)
    gl, gp = Geo(), Geo()
    for k in range(12):                                  # leaves and grit whirled up the funnel, then flung out
        if finale:
            a = k * tau / 12 + 0.4; r = 20 + 95 * q * fixed.uniform(0.8, 1.1); c = fit((r * cos(a), r * sin(a) * 0.8 + 30 * (1 - q), 4), BIG - 4)
        else:
            y = (k * 9 + f * 8) % max(H, 1); a = f * 1.6 + k * 2.3; r = funnel_r(y, f) + 4
            c = fit((funnel_x(y, H, f) + r * cos(a), y - 6 + 0.28 * r * sin(a), -r * sin(a)), BIG - 4)
        if k % 2 == 0: leaf(gl, c, k + f * 1.3, 2.4)
        else: blob(gp, c, 1.8, 0.3, k, 6)
    part(shot, gl, LEAF, 3); part(shot, gp, CRUST, 6)


# ---------- charged lightning: a thunderbolt hammers down, raising a storm pylon inside a ring of static ----------
def lightning_charged_zone(shot, f, rng):
    if f >= LAND:
        lf = f - LAND
        g = Geo(); ground(g, (0, 0), 46, 5.0, -9); part(shot, g, SCORCH, 1)
        g = Geo(); arc(g, (0, 0), 80, 1.0, 0, tau, 64, -2); part(shot, g, STORM, 1)      # the field that eats bullets
        src = tesla(shot, 66, lf, rng, 3, 1.8, BIG)
        g = Geo()
        for k in range(3):                               # charge orbs circling the crown
            a = lf * tau / LOOP + k * tau / 3; blob(g, (20 * cos(a), 68 + 6 * sin(a), 12 * sin(a)), 3.0, 0.2, k, 8)
        part(shot, g, SPARK, 4)
        g = Geo(); dashes(g, 92, 1.6, 14, lf * tau / 14 / LOOP); dashes(g, 66, 1.2, 10, -lf * tau / 10 / LOOP, 0.45)
        for _ in range(3):                               # arcs leap from the crown down to the ring
            a = rng.uniform(0, tau); end = V((88 * cos(a), 88 * sin(a), 0)); p = V(src); pts = [tuple(p)]
            for i in range(1, 7): q = p.lerp(end, i / 6) + V((rng.uniform(-6, 6), rng.uniform(-6, 6), 0)) * (1.0 if i < 6 else 0.0); pts.append(tuple(q))
            tube(g, pts, [1.1] * 7, 4)
        part(shot, g, BOLT, 5)
        g = Geo()
        for _ in range(7): a, r = rng.uniform(0, tau), rng.uniform(20, 96); blob(g, fit((r * cos(a), r * sin(a), 3), BIG - 2), 1.1, seg=6)
        return part(shot, g, SPARK, 6)
    g = Geo()
    if f >= 2: ground(g, (0, 0), (0, 0, 30, 40, 46, 46, 46, 46)[f], 5.0, -9)
    part(shot, g, SCORCH, 1)
    g = Geo()
    if f <= 2:                                           # the thunderbolt itself
        bolt_down(g, rng, BIG, 0, rng.uniform(-14, 14), 9, (3.4, 3.0, 1.6)[f], 8, 0.4)
        for _ in range((8, 10, 6)[f]): zap(g, rng, (0, 0), rng.uniform(0, tau), 6, (8, 11, 13)[f], 0.7, 1.2, BIG, 0.3)
    part(shot, g, BOLT, 2)
    g = Geo()
    if f <= 1:
        blob(g, (0, 0, 4), (10, 13)[f], 0.3, f)
        bolt_down(g, rng, BIG, 0, 0, 9, 1.2, 4, 0.0)
    part(shot, g, SPARK, 3)
    g = Geo(); Rs = (0, 40, 75, 100, 0, 0, 0, 0)[f]
    if Rs: arc(g, (0, 0), Rs, (0, 3.0, 2.2, 1.4)[f])
    if f >= 3:
        src = tesla(shot, (0, 0, 0, 30, 56, 66, 66, 66)[f], f, rng, 3, 1.8, BIG)
        upto = (0, 0, 0, 0, 0.35, 0.7, 1, 1)[f]
        if upto: dashes(g, 92, 1.6 + 0.8 * (f == 6), 14, 0, upto=upto); dashes(g, 66, 1.2, 10, 0, 0.45, upto=upto)
        if f >= 5: arcs_from(g, rng, src, 3, 80, BIG)
    part(shot, g, BOLT, 5)


# ---------- charge-up auras, 128 px round Shirou: his feet at y -28, his head at about y +24 ----------
def fire_aura(shot, f, rng):
    g = Geo(); tube(g, [foot_ring(t * tau / 24) for t in range(25)], [1.4] * 25, 4); part(shot, g, FIRE_OUT, 1)
    gm, gc = Geo(), Geo()
    for k in range(8):                                   # a ring of flames round his feet
        a = k * tau / 8 + f * 0.12; b = foot_ring(a); h = 11 + 5 * sin(f * tau / 6 * 2 + k * 1.7)
        flame(gm, b, h, 3.0, f + k, ALIM); flame(gc, (b[0], b[1] + 1, b[2] + 1.5), h * 0.5, 1.5, f + k + 1, ALIM)
    part(shot, gm, FIRE_MID, 2); part(shot, gc, FIRE_CORE, 3)
    g = Geo()
    for k in range(8):                                   # embers spiral up round him
        s = (k / 8 + f / 6) % 1; a = k * tau / 8 + s * 3; r = 28 * (1 - s * 0.55)
        blob(g, (r * cos(a), -26 + 66 * s, -r * sin(a) * 0.4), 1.6 * (1 - 0.4 * s), seg=6)
    part(shot, g, FIRE_CORE, 4)


def ice_aura(shot, f, rng):
    g = Geo(); tube(g, [foot_ring(t * tau / 24) for t in range(25)], [1.3] * 25, 4); part(shot, g, FROST, 1)
    g = Geo()
    for k in range(8):                                   # crystals grow up out of the frost round his feet
        a = k * tau / 8 + 0.2; b = foot_ring(a); h = 9 + 3 * ((k + f) % 3)
        crystal(g, b, (b[0] * 1.1, b[1] + h, b[2]), 2.4, 4, k, 0.3)
    part(shot, g, ICE, 2)
    g = Geo()
    for k in range(7):
        s = (k / 7 + f / 6) % 1; a = k * tau / 7 + s * 2.5; r = 28 * (1 - s * 0.5)
        snowflake(g, (r * cos(a), -24 + 64 * s, -r * sin(a) * 0.4 + 2), 2.2 * (1 - 0.3 * s), k + f * 0.4)
    part(shot, g, FROST, 3)


def wind_aura(shot, f, rng):
    for j, (y0, rx, sp) in enumerate(((-28, 30, 1.0), (-4, 26, -1.3), (20, 22, 1.6))):   # rings of wind climbing his body
        g = Geo(); a0 = f * tau / 6 * sp + j
        for half in (0, math.pi):
            tube(g, [foot_ring(a0 + half + 2.0 * i / 9, rx, rx / 3, y0) for i in range(10)], [(1.6 - 0.3 * j) * sin(math.pi * (0.1 + 0.8 * i / 9)) + 0.3 for i in range(10)], 5)
        part(shot, g, WIND if j == 0 else GUST, 1 + j)
    g = Geo()
    for k in range(4):
        s = (k / 4 + f / 6) % 1; a = k * tau / 4 + s * 4; r = 26 * (1 - s * 0.4)
        leaf(g, (r * cos(a), -24 + 62 * s, -r * sin(a) * 0.4 + 2), a * 2, 2.0)
    part(shot, g, LEAF, 4)


def lightning_aura(shot, f, rng):
    g = Geo(); tube(g, [foot_ring(t * tau / 24) for t in range(25)], [1.3] * 25, 4); part(shot, g, STORM, 1)
    g = Geo()
    for _ in range(3):                                   # arcs crawl round the ring and jump up his body
        a = rng.uniform(0, tau); p = foot_ring(a); zap(g, rng, p, rng.uniform(0.3, 2.8), 3, 5, 0.9, 0.8, ALIM, 0.3)
    for _ in range(2):
        a = rng.uniform(0, tau); p = foot_ring(a, 24, 8, -20); zap(g, rng, p, math.pi / 2 + rng.uniform(-0.5, 0.5), 5, 7, 0.7, 0.8, ALIM, 0.2)
    part(shot, g, BOLT, 2)
    g = Geo()
    for _ in range(6): a = rng.uniform(0, tau); s = rng.uniform(0, 1); blob(g, (26 * cos(a) * (1 - s * 0.5), -26 + 60 * s, -8 * sin(a) + 2), 1.1, seg=6)
    part(shot, g, SPARK, 3)


BUILD = {
    "fire": (fire_flask, fire_zone, 14, fire_bomb, fire_charged_zone, 14, fire_aura),
    "ice": (ice_flask, ice_zone, 14, ice_bomb, ice_charged_zone, 14, ice_aura),
    "wind": (wind_flask, wind_zone, 8, wind_bomb, wind_charged_zone, 20, wind_aura),
    "lightning": (lightning_flask, lightning_zone, 14, lightning_bomb, lightning_charged_zone, 14, lightning_aura),
}
for el, (flask, zone, nz, bomb, czone, ncz, aura) in BUILD.items():
    if os.environ.get("FORMULA_ONLY") and el not in os.environ["FORMULA_ONLY"].split(","): continue
    for f in range(SPIN):
        shot = f"{el}_flask_{f}"; cells[shot] = FLASK_CELL; flask(shot, f, random.Random(shot))
        shot = f"{el}_charged_flask_{f}"; cells[shot] = BOMB_CELL; bomb(shot, f, random.Random(shot))
        shot = f"{el}_aura_{f}"; cells[shot] = AURA_CELL; aura(shot, f, random.Random(shot))
    for f in range(nz):
        shot = f"{el}_zone_{f}"; cells[shot] = ZONE_CELL; zone(shot, f, random.Random(shot))
    for f in range(ncz):
        shot = f"{el}_charged_zone_{f}"; cells[shot] = BIG_CELL; czone(shot, f, random.Random(shot))

render_all(RAW, OUT, "FM_ID", "fire_zone_8")
