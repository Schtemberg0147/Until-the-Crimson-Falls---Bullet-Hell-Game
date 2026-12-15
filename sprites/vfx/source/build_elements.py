"""Model and render the four element orbs (cast + flight loop) and their impact bursts.

Same base as build_weapons.py: the Rift Hound file only for its camera, lights and toon materials; elements_pixelize.py finishes the raw 4x renders.
The orbs are drawn in the camera plane flying right (+x in Godot), because the orb's Area2D turns to its flight direction.
Per element: orb_0..2 cast (anticipation), orb_3..8 flight loop, hit_0..7 impact and follow-through.

usage: blender -b rift_hound.blend -P build_elements.py -- <out.blend> <raw_dir>
"""
import math, os, random, sys
import bpy

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "mobs", "source"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mob_parts import Geo, claim, toon

OUT, RAW = sys.argv[sys.argv.index("--") + 1:]
rig = claim("RH_", "EV_")
rig.animation_data_clear(); rig.location = (0, 0, 0)
for o in list(bpy.data.objects):
    if o.type in ("MESH", "EMPTY"): bpy.data.objects.remove(o)
from vfx_parts import *                                  # after claim(): it reads the claimed scene
ORB_CELL, HIT_CELL = 48, 96
CAST, FLY, HIT = 3, 6, 8

# Element colours follow elemental_orb.gd, kept a step darker than pure glow so they never wash out the dark floor.
FIRE_OUT = toon("FireOut", "Horn", [(96, 18, 16), (176, 40, 22), (230, 84, 30), (255, 138, 52)])
FIRE_MID = toon("FireMid", "Horn", [(160, 40, 18), (232, 96, 30), (255, 150, 48), (255, 196, 90)])
FIRE_CORE = toon("FireCore", "Horn", [(220, 110, 30), (255, 168, 60), (255, 214, 120), (255, 238, 190)])
SMOKE = toon("Smoke", "Horn", [(30, 24, 36), (48, 38, 54), (68, 56, 74), (90, 76, 96)])
ICE = toon("Ice", "Horn", [(26, 62, 112), (52, 130, 196), (126, 206, 244), (214, 244, 255)])
FROST = toon("Frost", "Horn", [(88, 140, 186), (146, 198, 232), (200, 234, 250), (236, 250, 255)])
WIND = toon("Wind", "Horn", [(36, 110, 92), (78, 184, 148), (146, 232, 196), (212, 252, 234)])
GUST = toon("Gust", "Horn", [(70, 150, 124), (130, 214, 178), (190, 244, 218), (230, 255, 244)])
LEAF = toon("Leaf", "Horn", [(52, 56, 24), (92, 104, 38), (142, 154, 62), (192, 200, 104)])
BOLT = toon("Bolt", "Horn", [(156, 112, 34), (236, 196, 62), (255, 230, 118), (255, 246, 196)])
SPARK = toon("Spark", "Horn", [(255, 214, 90), (255, 236, 150), (255, 246, 206), (255, 252, 232)])


# ---------- fire: aggressive tongues licking back, embers shed in the wake ----------
def fire_orb(shot, t, ph, rng):
    g = Geo()
    for k, y0 in enumerate((-4.5, -1.5, 1.5, 4.5)):
        L = (15 + 3 * sin(ph + k * 2.1) + (4 if k in (1, 2) else 0)) * t
        pts = [(3 - L * s, y0 * (1 + 0.5 * s) + 2.6 * s * sin(5 * s - ph + k * 1.7), -0.6) for s in (i / 6 for i in range(7))]
        tube(g, pts, [3.4 * (1 - i / 6) ** 0.8 * t + 0.3 for i in range(7)])
    part(shot, g, FIRE_OUT, 1)
    g = Geo(); blob(g, (5, 0), 7.2 * t, 0.16, ph); part(shot, g, FIRE_MID, 2)
    g = Geo(); blob(g, (6.5, 0, 1), 4.4 * t, 0.1, -ph); part(shot, g, FIRE_CORE, 3)
    g = Geo()
    for k in range(4):
        s = (k / 4 + ph / tau) % 1
        blob(g, (-2 - 17 * s * t, (5.5 * sin(k * 2.3 + 1) * (0.5 + s) + 1.5 * sin(ph + k)) * t, 2), 1.3 * (1 - 0.4 * s), seg=6)
    part(shot, g, FIRE_CORE, 4)


def fire_cast(shot, f, rng):
    t = (f + 1) / CAST; fire_orb(shot, t, f * 1.4, rng)
    g = Geo()
    for k in range(5):                                   # sparks spiral in as the fireball gathers
        a = k * tau / 5 + t * 2; R = 15 * (1 - t) + 3
        blob(g, (6 + R * cos(a), R * sin(a), 2), 1.3, seg=6)
    part(shot, g, FIRE_CORE, 4)


def fire_hit(shot, f, rng):
    lim = 58; fixed = random.Random(7)
    angs = [k * tau / 9 + fixed.uniform(-0.2, 0.2) for k in range(9)]; curls = [fixed.choice((-1, 1)) * fixed.uniform(0.3, 0.6) for _ in range(9)]
    rc, rs = (10, 15, 12, 8, 4, 0, 0, 0)[f], (14, 24, 26, 22, 16, 0, 0, 0)[f]
    reach, start, width = (0, 30, 44, 52, 54, 50, 44, 36)[f], (0, 8, 12, 16, 22, 30, 34, 38)[f], (0, 5, 5.5, 5, 4.2, 3.2, 2.2, 1.2)[f]
    for inner, mat, group in ((False, FIRE_OUT, 1), (True, FIRE_MID, 2)):
        if reach - start < 2 or (inner and f > 4): continue
        g = Geo()
        for a, curl in zip(angs, curls):
            r1 = start + (reach - start) * (0.7 if inner else 1.0); pts, radii = [], []
            for i in range(8):
                s = i / 7; r = start + (r1 - start) * s; an = a + curl * s * 0.6 + 0.15 * sin(f * 1.7 + a * 3)
                pts.append(fit((r * cos(an), r * sin(an), 1.0 if inner else -1.0), lim))
                shape = (1 - s) ** 0.7 if f < 4 else sin(math.pi * min(s + 0.1, 1.0)) ** 0.6   # detached flames turn into teardrops
                radii.append(width * shape * (0.55 if inner else 1.0) + 0.3)
            tube(g, pts, radii)
        part(shot, g, mat, group)
    g = Geo(); blob(g, (0, 0), rs, 0.22, f * 1.3); part(shot, g, FIRE_MID, 2)
    g = Geo(); blob(g, (0, 0, 2), rc, 0.15, -f); part(shot, g, FIRE_CORE, 3)
    if f >= 3:
        g = Geo()
        for k in range(7):
            a = fixed.uniform(0, tau); r = (20 + 6 * (f - 3)) * fixed.uniform(0.8, 1.3)
            blob(g, fit((r * cos(a), r * sin(a) + 1.5 * (f - 3), 3), lim - 2), 1.6 - 0.15 * (f - 3), seg=6)
        part(shot, g, FIRE_CORE, 4)
    if f >= 4:                                           # smoke lingers and rises after the blast
        g = Geo()
        for k in range(3):
            a = fixed.uniform(0, tau); r = fixed.uniform(10, 24)
            blob(g, fit((r * cos(a), r * sin(a) + 3 * (f - 4), -3), lim - 8), 3 + 1.3 * (f - 4), 0.2, k + f)
        part(shot, g, SMOKE, 5)


# ---------- ice: a faceted spear with orbiting shards, snowflakes left behind ----------
def ice_orb(shot, t, ph, rng, flakes=True):
    g = Geo(); crystal(g, (16 - 30 * t, 0), (16, 0), 4.0 * t + 0.3, 6, ph / 6, 0.35); part(shot, g, ICE, 1)
    g = Geo()
    for k in range(2):
        an = ph + k * math.pi; y, z = 6.5 * cos(an), 6.5 * sin(an)
        crystal(g, (6 - 14 * t, y, z), (6, y * 0.8, z * 0.8), 2.0 * t, 4, ph)
    part(shot, g, FROST, 2)
    if flakes:
        g = Geo()
        for k in range(4):
            s = (k / 4 + ph / tau) % 1
            snowflake(g, (-8 - 12 * s, 5 * sin(k * 2.5 + 1.2) * (0.4 + 0.8 * s), 3), 2.6 * (1 - 0.45 * s), k + ph / 6)
        part(shot, g, FROST, 3)


def ice_cast(shot, f, rng):
    t = (f + 1) / CAST; ice_orb(shot, t, f * 0.5, rng, False)
    g = Geo()
    for k in range(6):                                   # frost condenses onto the tip
        a = k * tau / 6 + t; R = 14 * (1 - t) + 2
        snowflake(g, (6 + R * cos(a), R * sin(a), 3), 2.0, a)
    part(shot, g, FROST, 3)


def ice_hit(shot, f, rng):
    fixed = random.Random(11)
    spikes = [(k * tau / 8 + fixed.uniform(-0.25, 0.25), fixed.uniform(18, 28), fixed.uniform(3.2, 4.6), fixed.uniform(-6, 6)) for k in range(8)]
    grow = (0.2, 0.55, 0.9, 1.06, 1.0, 1.0, 0, 0)[f]
    g = Geo()
    if f <= 5:                                           # crystals burst out of the target and lock in place
        for k, (a, L, w, tilt) in enumerate(spikes):
            crystal(g, (0, 0, 0), (L * grow * cos(a), L * grow * sin(a), tilt * grow), w * min(1, grow * 1.4), 4, k * 0.6, 0.25)
            if f >= 2: crystal(g, (0, 0, 0), (10 * cos(a + tau / 16), 10 * sin(a + tau / 16), 0), 2.0, 4, k, 0.3)
    else:                                                # then shatter into drifting fragments
        for k, (a, L, w, tilt) in enumerate(spikes):
            for j in range(3):
                d = (f - 5) * 5 + j * 2; an = a + fixed.uniform(-0.5, 0.5) * (f - 5); s = (j + 0.5) / 3 * L + d
                n = V((cos(a), sin(a), 0)); m = V((cos(an), sin(an), 0)) * (L / 6 * (1 if f == 6 else 0.75))
                c = n * s + V((-n.y, n.x, 0)) * fixed.uniform(-2, 2)
                crystal(g, c - m, c + m, w * 0.7 * (1 - 0.25 * (f - 6)), 4, k + j)
    part(shot, g, ICE, 1)
    g = Geo()
    if f <= 5: crystal(g, (0, 0, -4), (0, 0, 10 * grow), 6 * min(1, grow * 1.3), 6, 0.3)
    part(shot, g, FROST, 2)
    if f >= 3:
        g = Geo(); R, arm = (12, 20, 28, 30, 34)[f - 3], (2.4, 2.4, 2.2, 1.8, 1.2)[f - 3]
        for k in range(10): snowflake(g, (R * cos(k * tau / 10 + f * 0.1), R * sin(k * tau / 10 + f * 0.1), 3), arm, k)
        part(shot, g, FROST, 3)


# ---------- wind: a pressure crescent riding spiral currents, leaves caught in them ----------
def helix(k, s, ph, t):
    th = ph + k * math.pi + s * 2.2 * math.pi; R = (2.5 + 7 * s) * t
    return (4 - 24 * s * t, R * sin(th), R * cos(th))


def wind_orb(shot, t, ph, rng):
    pulse = t * (1 + 0.06 * sin(ph)); ths = [-1.15 + 2.3 * i / 12 for i in range(13)]
    g = Geo(); tube(g, [(2 + 9 * cos(th) * pulse, 13 * sin(th) * pulse) for th in ths], [(0.4 + 1.5 * cos(th) ** 1.5) * t for th in ths]); part(shot, g, WIND, 1)
    g = Geo(); tube(g, [(-3 + 7 * cos(th) * pulse, 9 * sin(th) * pulse, 1) for th in ths], [(0.3 + 0.9 * cos(th) ** 1.5) * t for th in ths])
    for k in range(2):
        ss = [i / 15 for i in range(16)]; tube(g, [helix(k, s, ph, t) for s in ss], [1.0 * (1 - 0.5 * s) for s in ss], 5)
    part(shot, g, GUST, 2)
    g = Geo()
    for k in range(2):
        s = (k * 0.5 + ph / tau) % 1; x, y, z = helix(k, s, ph, t); leaf(g, (x, y, z + 1), ph * 2 + k * 1.3 + s * 5)
    part(shot, g, LEAF, 3)
    g = Geo()
    for k in range(3):
        s = (k / 3 + ph / tau + 0.15) % 1; blob(g, (6 - 22 * s * t, (k - 1) * 7 * (0.5 + s) * t, 2), 0.9, seg=6)
    part(shot, g, GUST, 4)


def wind_cast(shot, f, rng):
    t = (f + 1) / CAST; wind_orb(shot, t, f * 1.2, rng)
    g = Geo()
    for k in range(3):                                   # air winds up into a vortex before the gust lets go
        a0 = k * tau / 3 + t * 3; R = 4 + 10 * (1 - t)
        tube(g, [(2 + R * cos(a0 + 1.8 * i / 7), R * sin(a0 + 1.8 * i / 7)) for i in range(8)], [0.9] * 8, 5)
    part(shot, g, GUST, 2)


def wind_hit(shot, f, rng):
    p = f / 7; dx = 5 * p                                # the gust keeps travelling with the knockback
    R = 6 + 30 * p; thick = 1.8 * (1 - p) + 0.5
    g = Geo()
    for k in range(6):
        a = k * tau / 6 + 0.9 * p
        tube(g, [(dx + R * cos(a + 0.75 * i / 5), R * sin(a + 0.75 * i / 5)) for i in range(6)], [thick] * 6, 5)
    part(shot, g, WIND, 1)
    g = Geo()
    if 1 <= f <= 5:
        for k in range(6):
            a = k * tau / 6 + 0.5 - 0.6 * p
            tube(g, [(dx + 0.6 * R * cos(a + 0.6 * i / 5), 0.6 * R * sin(a + 0.6 * i / 5), 1) for i in range(6)], [thick * 0.7] * 6, 5)
    s0, s1 = max(0, p * 0.9 - 0.35), min(1, p * 0.9 + 0.25)
    for k in range(4):                                   # curling gust lines peel off outward
        a = k * tau / 4 + 0.4; ss = [s0 + (s1 - s0) * i / 7 for i in range(8)]
        tube(g, [(dx + (3 + 32 * s) * cos(a + 2.2 * s), (3 + 32 * s) * sin(a + 2.2 * s)) for s in ss], [1.1 * (1 - 0.6 * s) for s in ss], 5)
    part(shot, g, GUST, 2)
    if f >= 1:
        g = Geo()
        for k in range(4):
            a = k * tau / 4 + 1.1 + 1.5 * p; r = 5 + 29 * p
            leaf(g, (dx + r * cos(a), r * sin(a), 2), f * 1.1 + k)
        part(shot, g, LEAF, 3)


# ---------- lightning: a crackling core, arcs redrawn at random every frame ----------
def lightning_orb(shot, t, f, rng, trail=True):
    c = V((6 + rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), 1)); lim = 21
    g = Geo(); blob(g, c, 3.8 * t + 0.4, 0.2, f); part(shot, g, SPARK, 3)
    g = Geo()
    for _ in range(4):
        a = math.pi + rng.uniform(-1.2, 1.2) if rng.random() < 0.6 else rng.uniform(0, tau)
        zap(g, rng, c + V((cos(a), sin(a), 0)) * 3.5 * t, a, 3, 2.8 * t + 0.6, 0.9, 0.7, lim, 0.25)
    part(shot, g, BOLT, 2)
    if trail:
        g = Geo(); pts = [(2 - 21 * i / 6, 0 if i == 0 else rng.uniform(-3.5, 3.5) * (i / 6 + 0.3)) for i in range(7)]
        tube(g, pts, [0.9 - 0.3 * i / 6 for i in range(7)], 4); part(shot, g, BOLT, 1)
        g = Geo()
        for _ in range(3): blob(g, (rng.uniform(-18, 6), rng.uniform(-8, 8), 2), 0.9, seg=6)
        part(shot, g, SPARK, 4)


def lightning_cast(shot, f, rng):
    t = (f + 1) / CAST; lightning_orb(shot, t, f, rng, False)
    g = Geo()
    for k in range(6):                                   # stray charge jumps in towards the core
        a = k * tau / 6 + rng.uniform(-0.4, 0.4); R = 14 * (1 - t) + 5
        zap(g, rng, (6 + R * cos(a), R * sin(a)), a + math.pi, 2, 2.5, 0.8, 0.6, 21)
    part(shot, g, BOLT, 2)


def lightning_hit(shot, f, rng):
    lim = 42; core = (8, 5, 3, 0, 0, 0, 0, 0)[f]
    g = Geo(); blob(g, (0, 0, 1), core, 0.25, f); part(shot, g, SPARK, 3)
    g = Geo()
    if f <= 2:                                           # the strike: branching bolts thrown outward
        n, steps, step, r, br = ((7, 6, 4.5, 1.1, 0.35), (8, 8, 4.6, 1.0, 0.4), (5, 7, 4.4, 0.85, 0.3))[f]
        for k in range(n):
            a = k * tau / n + rng.uniform(-0.3, 0.3)
            zap(g, rng, (6 * cos(a) * (f == 2), 6 * sin(a) * (f == 2)), a, steps, step, 0.7, r, lim, br)
    elif f == 3:                                         # discharge ring
        pts = [((22 + rng.uniform(-2.5, 2.5)) * cos(k * tau / 24), (22 + rng.uniform(-2.5, 2.5)) * sin(k * tau / 24)) for k in range(24)]
        tube(g, pts + [pts[0]], [0.9] * 25, 4)
        for _ in range(3): zap(g, rng, (0, 0), rng.uniform(0, tau), 4, 4, 0.8, 0.8, lim)
    else:                                                # lingering sparks
        for _ in range((5, 4, 3, 2)[f - 4]):
            a, r = rng.uniform(0, tau), rng.uniform(8, 30)
            zap(g, rng, (r * cos(a), r * sin(a)), rng.uniform(0, tau), rng.randint(2, 3), 2.5, 1.0, 0.7, lim)
    part(shot, g, BOLT, 2)
    if f >= 3:
        g = Geo()
        for _ in range((5, 4, 3, 2, 1)[f - 3]):
            a, r = rng.uniform(0, tau), rng.uniform(6, 34); blob(g, (r * cos(a), r * sin(a), 2), 1.0, seg=6)
        part(shot, g, SPARK, 4)


# ---------- fire arrow: Frey's bow shot, a burning arrow instead of a fireball ----------
WOOD = toon("Wood", "Horn", [(46, 26, 20), (90, 54, 34), (138, 92, 56), (184, 136, 90)])
HEAD = toon("ArrowHead", "Horn", [(38, 42, 60), (92, 100, 128), (168, 176, 200), (236, 240, 250)])
FEATHER = toon("Feather", "Horn", [(60, 14, 20), (120, 28, 36), (180, 52, 52), (226, 110, 90)])


def flame(g, base, h, w, ph, lim):
    """Upright teardrop flame."""
    b = v3(base); pts = [fit((b.x + 1.4 * sin(i * 1.3 + ph) * i / 5, b.y + h * i / 5, b.z + 1), lim) for i in range(6)]
    tube(g, pts, [w * sin(math.pi * min(i / 5 + 0.15, 1.0)) ** 0.6 + 0.3 for i in range(6)])


def fire_arrow_orb(shot, t, ph, rng):
    g = Geo(); tube(g, [(-16, 0), (0, 0), (11, 0)], [0.9, 0.9, 0.9], 5); part(shot, g, WOOD, 1)
    g = Geo(); crystal(g, (10, 0), (18.5, 0), 2.6, 4, 0.785, 0.25); part(shot, g, HEAD, 2)
    g = Geo()
    for s in (1, -1): crystal(g, (-18, 0.6 * s), (-11, 2.8 * s), 1.0, 4, 0, 0.4)
    part(shot, g, FEATHER, 3)
    g = Geo()
    for k, (y0, z) in enumerate(((-1.6, 1), (0, -1), (1.6, 1))):   # flames stream back along the shaft from the head
        L = (24 + 3 * sin(ph + k * 2)) * t
        pts = [(15 - L * s, y0 * (1 + 1.2 * s) + 2.0 * s * sin(6 * s - ph + k * 2.1), z) for s in (i / 6 for i in range(7))]
        tube(g, pts, [2.6 * (1 - i / 6) ** 0.8 * t + 0.3 for i in range(7)])
    part(shot, g, FIRE_OUT, 4)
    g = Geo(); blob(g, (13, 0, 1), 3.6 * t, 0.2, ph)
    for y0 in (-0.8, 0.8):
        L = 13 * t; tube(g, [(13 - L * i / 5, y0 + 1.2 * (i / 5) * sin(ph + i), 2) for i in range(6)], [1.6 * (1 - i / 5) + 0.3 for i in range(6)])
    part(shot, g, FIRE_MID, 5)
    g = Geo(); blob(g, (12.5, 0, 2.5), 2.0 * t, 0.1, -ph)
    for k in range(3):
        s = (k / 3 + ph / tau) % 1; blob(g, (6 - 22 * s * t, 3.5 * sin(k * 2.4 + 1) * (0.5 + s) + sin(ph + k), 3), 1.1 * (1 - 0.4 * s), seg=6)
    part(shot, g, FIRE_CORE, 6)


def fire_arrow_cast(shot, f, rng):
    t = (f + 1) / CAST; fire_arrow_orb(shot, t, f * 1.4, rng)
    g = Geo()
    for k in range(4):                                   # sparks catch on the arrowhead as it lights
        a = k * tau / 4 + t * 2; R = 7 * (1 - t) + 2
        blob(g, (14 + R * cos(a), R * sin(a), 3), 1.1, seg=6)
    part(shot, g, FIRE_CORE, 6)


def fire_arrow_hit(shot, f, rng):
    """Normal shot: a quick flame bloom that sprays embers on in the arrow's direction."""
    lim = 44; fixed = random.Random(21)
    core = (6, 8, 6, 3, 0, 0, 0, 0)[f]
    g = Geo()
    if f == 0:
        for k in range(6): a = k * tau / 6; tube(g, [(0, 0), (10 * cos(a), 10 * sin(a))], [2.2, 0.3])
    r0, r1, w = ((0, 0, 0), (4, 18, 4.5), (8, 30, 4.2), (16, 38, 3.0), (26, 42, 2.0), (0, 0, 0), (0, 0, 0), (0, 0, 0))[f]
    if r1:
        for k in range(6):                               # petals of flame open out and break off
            a = k * tau / 6 + 0.5; pts = [fit(((r0 + (r1 - r0) * s) * cos(a + 0.4 * s), (r0 + (r1 - r0) * s) * sin(a + 0.4 * s), -1), lim) for s in (i / 6 for i in range(7))]
            tube(g, pts, [w * sin(math.pi * min(i / 6 + 0.1, 1.0)) ** 0.6 + 0.3 for i in range(7)])
    if f >= 5:
        for k in range((4, 2, 0)[f - 5]): a = k * tau / 4 + 0.8; flame(g, (28 * cos(a), 28 * sin(a)), (9, 7)[f - 5] if f < 7 else 0, 2.6, f + k, lim)
    part(shot, g, FIRE_MID, 1)
    g = Geo(); blob(g, (0, 0, 2), core, 0.15, f); part(shot, g, FIRE_CORE, 2)
    g = Geo()
    if 1 <= f <= 4:
        for k in range(8):                               # embers keep flying forward, past the target
            a = fixed.uniform(-0.6, 0.6); r = (14, 26, 36, 42)[f - 1] * fixed.uniform(0.8, 1.05)
            blob(g, fit((r * cos(a), r * sin(a), 3), lim - 2), 1.5 - 0.2 * (f - 1), seg=6)
    part(shot, g, FIRE_CORE, 3)
    if f >= 4:
        g = Geo()
        for k in range(2): blob(g, ((-8, 10)[k], (6, -4)[k] + 2 * (f - 4), -3), (4, 5, 6, 5)[f - 4], 0.2, k + f)
        part(shot, g, SMOKE, 4)


def fire_arrow_charged_hit(shot, f, rng):
    """Fully charged shot: a heavy detonation, a mushroom of fire, a ring of flame across the ground, burning embers left behind."""
    lim = 58; fixed = random.Random(23)
    g = Geo(); R, rr = (16, 30, 0, 0, 0, 0, 0, 0)[f], (1.4, 1.2, 0, 0, 0, 0, 0, 0)[f]
    if R: arc(g, (0, 0), R, rr)
    ring, fh = (0, 0, 44, 52, 56, 0, 0, 0)[f], (0, 0, 8, 7, 5, 0, 0, 0)[f]
    for k in range(14 if ring else 0): a = k * tau / 14; flame(g, (ring * cos(a), ring * sin(a) * 0.8), fh, 2.4, k + f, lim)
    for k in range((0, 0, 0, 0, 0, 8, 6, 4)[f]):         # the ground keeps burning
        a, r = fixed.uniform(0, tau), fixed.uniform(10, 40); flame(g, (r * cos(a), r * sin(a) * 0.8), (0, 0, 0, 0, 0, 6, 5, 4)[f], 2.0, k + f, lim)
    part(shot, g, FIRE_MID, 1)
    g = Geo()
    ball = ((0, 0, 0), (0, 22, 0), (4, 22, 0), (10, 26, 0), (16, 16, 0), (0, 0, 0), (0, 0, 0), (0, 0, 0))[f]
    if ball[1]: blob(g, (0, ball[0]), ball[1], 0.25, f * 1.3)
    if f == 3: tube(g, [(0, 0), (0, 8), (0, 16)], [8, 7, 8])
    part(shot, g, FIRE_MID if f < 2 else FIRE_OUT, 2)
    g = Geo()
    if f == 2: blob(g, (0, 4, 2), 30, 0.22, f)
    if f == 3: blob(g, (0, 18, 2), 20, 0.22, f)
    part(shot, g, FIRE_OUT, 3)
    g = Geo(); core = (12, 14, 10, 0, 0, 0, 0, 0)[f]
    blob(g, (0, (0, 0, 4, 0, 0, 0, 0, 0)[f], 4), core, 0.15, -f)
    if 3 <= f <= 4:
        for k in range(10):
            a = fixed.uniform(0, tau); r = (40, 50)[f - 3] * fixed.uniform(0.8, 1.1)
            blob(g, fit((r * cos(a), r * sin(a), 5), lim - 2), 1.6, seg=6)
    part(shot, g, FIRE_CORE, 4)
    if f >= 4:                                           # the cloud climbs and thins
        g = Geo(); cy, cr = (24, 28, 32, 36)[f - 4], (22, 22, 18, 14)[f - 4]
        blob(g, (0, cy, -3), cr, 0.2, f)
        for k in range(2): blob(g, ((-18, 18)[k], cy - 12, -4), cr * 0.45, 0.2, k + f)
        part(shot, g, SMOKE, 5)


# ---------- charged bow shots: the normal shot plus more of everything, in a bigger cell, so a full charge reads at a glance ----------
CHARGED_CELL = 64


def fire_arrow_charged_orb(shot, t, ph, rng):
    fire_arrow_orb(shot, t, ph, rng)
    g = Geo()
    for k, y0 in enumerate((-4.5, -2, 2, 4.5)):        # a shroud of long flames around the whole arrow
        L = (34 + 4 * sin(ph + k * 1.9)) * t
        tube(g, [(19 - L * s, y0 * (1 + 0.9 * s) + 3 * s * sin(5 * s - ph + k * 1.6), -2) for s in (i / 7 for i in range(8))], [3.4 * (1 - i / 7) ** 0.8 * t + 0.3 for i in range(8)])
    part(shot, g, FIRE_OUT, 4)
    g = Geo(); ss = [i / 11 for i in range(12)]          # a flame coil spinning round the head
    tube(g, [(20 - 16 * s * t, 5.5 * t * sin(ph + s * 2.6 * math.pi), 5.5 * t * cos(ph + s * 2.6 * math.pi)) for s in ss], [1.5 * (1 - 0.5 * s) for s in ss], 5)
    part(shot, g, FIRE_MID, 5)
    g = Geo(); blob(g, (15, 0, 3), 3.0 * t, 0.15, ph)
    for k in range(6):
        s = (k / 6 + ph / tau) % 1; blob(g, (4 - 30 * s * t, 11 * sin(k * 2.1 + 0.5) * (0.4 + s) * t, 4), 1.3 * (1 - 0.4 * s), seg=6)
    part(shot, g, FIRE_CORE, 6)


def ice_charged_orb(shot, t, ph, rng, flakes=True):
    ice_orb(shot, t, ph, rng, flakes)
    g = Geo()
    for k in range(2):                                   # a second pair of shards on the other axis
        an = ph + math.pi / 2 + k * math.pi; y, z = 10 * cos(an), 10 * sin(an)
        crystal(g, (8 - 16 * t, y, z), (8, y * 0.85, z * 0.85), 2.4 * t, 4, ph)
    part(shot, g, FROST, 2)
    g = Geo()
    for k in range(6): a = k * tau / 6 + ph / 6; snowflake(g, (6 + 11 * t * cos(a), 11 * t * sin(a), 4), 2.2 * t, a)   # frost halo
    if flakes:
        for k in range(5):
            s = (k / 5 + ph / tau + 0.1) % 1; snowflake(g, (-14 - 14 * s, 8 * sin(k * 1.9 + 0.4) * (0.4 + 0.8 * s), 3), 2.4 * (1 - 0.45 * s), k + ph / 6)
    part(shot, g, FROST, 3)


def wind_charged_orb(shot, t, ph, rng):
    wind_orb(shot, t, ph, rng)
    pulse = t * (1 + 0.06 * sin(ph + 1)); ths = [-1.2 + 2.4 * i / 14 for i in range(15)]
    g = Geo(); tube(g, [(8 + 12 * cos(th) * pulse, 20 * sin(th) * pulse, -1) for th in ths], [(0.5 + 2.0 * cos(th) ** 1.5) * t for th in ths]); part(shot, g, WIND, 1)
    g = Geo()
    for k in range(2):                                   # wider currents wrapped round the inner ones
        ss = [i / 15 for i in range(16)]
        tube(g, [(6 - 30 * s * t, (5 + 9 * s) * t * sin(ph * 1.3 + math.pi / 2 + k * math.pi + s * 2.0 * math.pi), (5 + 9 * s) * t * cos(ph * 1.3 + math.pi / 2 + k * math.pi + s * 2.0 * math.pi)) for s in ss], [1.1 * (1 - 0.5 * s) for s in ss], 5)
    part(shot, g, GUST, 2)
    g = Geo()
    for k in range(3): s = (k / 3 + ph / tau + 0.2) % 1; leaf(g, (2 - 26 * s * t, 12 * sin(k * 2.2 + ph) * (0.4 + s) * t, 3), ph * 2 + k * 1.7)
    part(shot, g, LEAF, 3)


def lightning_charged_orb(shot, t, f, rng, trail=True):
    lightning_orb(shot, t, f, rng, trail)
    c = (6, 0, 1); lim = 30
    g = Geo(); pts = [(6 + (7 + rng.uniform(-1.2, 1.2)) * t * cos(k * tau / 14), (7 + rng.uniform(-1.2, 1.2)) * t * sin(k * tau / 14), 2) for k in range(14)]
    tube(g, pts + [pts[0]], [0.7] * 15, 4)                # a crackling cage round the core
    for _ in range(4):
        a = rng.uniform(0, tau); zap(g, rng, (6 + 7 * t * cos(a), 7 * t * sin(a)), a, 4, 3.4 * t + 0.6, 0.9, 0.75, lim, 0.35)
    if trail:
        tube(g, [(2 - 27 * i / 7, 0 if i == 0 else rng.uniform(-6, 6) * (i / 7 + 0.3)) for i in range(8)], [1.0 - 0.4 * i / 7 for i in range(8)], 4)
    part(shot, g, BOLT, 2)
    g = Geo()
    for _ in range(5 if trail else 0): blob(g, (rng.uniform(-26, 10), rng.uniform(-12, 12), 2), 1.0, seg=6)
    part(shot, g, SPARK, 4)


def charged_cast(orb):
    def cast(shot, f, rng): orb(shot, (f + 1) / CAST, f * 1.3, rng)
    return cast


def charged_cast_nolead(orb):
    def cast(shot, f, rng): orb(shot, (f + 1) / CAST, f * 1.3, rng, False)   # ice and lightning hold their trails until launch
    return cast


CHARGED = {"fire_arrow_charged": (charged_cast(fire_arrow_charged_orb), fire_arrow_charged_orb), "ice_charged": (charged_cast_nolead(ice_charged_orb), ice_charged_orb),
           "wind_charged": (charged_cast(wind_charged_orb), wind_charged_orb), "lightning_charged": (charged_cast_nolead(lightning_charged_orb), lightning_charged_orb)}
for el, (cast, orb) in CHARGED.items():
    for f in range(CAST + FLY):
        shot = f"{el}_orb_{f}"; cells[shot] = CHARGED_CELL; rng = random.Random(f"{el}{f}")
        if f < CAST: cast(shot, f, rng)
        elif el == "lightning_charged": orb(shot, 1.0, f, rng)
        else: orb(shot, 1.0, tau * (f - CAST) / FLY, rng)

# ---------- dash trails, 128 px: Frey's Veil Step along +x, from the start (x -54) to the end (x +54) ----------
# Frame 0 is mid-dash, frame 1 the whole path, then the trail dies away from the start end first.
DASH, DASH_CELL, DLIM = 6, 128, 60
XS = [-54 + 108 * i / 12 for i in range(13)]


def life(x, f):
    """How much of the trail is still alive at x on frame f: 0 gone, 1 full."""
    o = (x + 54) / 108
    if f == 0: return 1.0 if o <= 0.5 else 0.0
    return max(0.0, min(1.0, 1.15 - (f - 1) * 0.3 + 0.3 * o))


def fire_dash(shot, f, rng):
    """Two coils of flame spiral round the path Frey took, burning out from the start end."""
    fixed = random.Random(31); xs = [-54 + 108 * i / 36 for i in range(37)]
    for k, (mat, group, R, w) in enumerate(((FIRE_OUT, 1, 11, 2.8), (FIRE_MID, 2, 9, 2.0))):
        g = Geo(); alive = [x for x in xs if life(x, f) > 0.2]
        if len(alive) > 1:
            th = lambda x: x * 0.16 + k * math.pi + f * 1.4
            tube(g, [(x, R * sin(th(x)), R * cos(th(x))) for x in alive], [w * life(x, f) * (0.55 if cos(th(x)) < 0 else 1.0) + 0.3 for x in alive], 5)
        part(shot, g, mat, group)
    g = Geo()
    for x in XS[::2]:                                    # tongues lick off the coils
        l = life(x, f)
        if l > 0.3: flame(g, (x, 11 * sin(x * 0.16 + f * 1.4)), 7 * l, 2.0 * l, x + f, DLIM)
    part(shot, g, FIRE_OUT, 1)
    if f >= 2:
        g = Geo()
        for k in range((10, 8, 6, 3)[f - 2]):            # embers lift off as it dies
            x = fixed.uniform(-54, 54); blob(g, fit((x, fixed.uniform(-8, 8) + 4 * (f - 2), 3), DLIM), 1.3, seg=6)
        part(shot, g, FIRE_CORE, 3)
    if f >= 3:
        g = Geo()
        for k in range(3): blob(g, (fixed.uniform(-50, 0), 4 + 4 * (f - 3), -3), 4 + f - 3, 0.2, k + f)
        part(shot, g, SMOKE, 4)


def fire_spin(shot, f, rng):
    """Loop, 64 px: three flame tongues whirling round Frey while she dashes. 3-fold, so 6 frames turn it 120 degrees."""
    g_out, g_mid, g_core = Geo(), Geo(), Geo()
    for k in range(3):
        head = k * tau / 3 + f * tau / 18; ss = [i / 11 for i in range(12)]
        # an ellipse seen from the game camera: wide across, shallow up and down, the back half behind her
        pt = lambda s, R: (R * cos(head - s * 1.9), 0.45 * R * sin(head - s * 1.9), R * sin(head - s * 1.9))
        tube(g_out, [pt(s, 21) for s in ss], [3.0 * (1 - s) ** 0.8 * (0.6 if sin(head - s * 1.9) < 0 else 1.0) + 0.3 for s in ss], 5)
        tube(g_mid, [pt(s, 19) for s in ss[:8]], [1.6 * (1 - s) + 0.3 for s in ss[:8]], 5)
        c = pt(0, 21); blob(g_core, (c[0], c[1], c[2] + 1), 2.2, 0.2, f + k)
        e = pt(-0.25, 25); blob(g_core, fit((e[0], e[1] + 2, e[2]), 27), 1.1, seg=6)   # an ember flung off the front
    part(shot, g_out, FIRE_OUT, 1); part(shot, g_mid, FIRE_MID, 2); part(shot, g_core, FIRE_CORE, 3)


def ice_dash(shot, f, rng):
    fixed = random.Random(33)
    spikes = [(x, fixed.uniform(-4, 4), fixed.choice((-1, 1)) * fixed.uniform(0.3, 1.0), fixed.uniform(6, 11), fixed.uniform(2, 3)) for x in XS]
    g = Geo(); alive = [x for x in XS if life(x, f) > 0.15]
    if len(alive) > 1: tube(g, [(x, 0, -2) for x in alive], [2.6 * life(x, f) for x in alive])   # frozen line on the floor
    part(shot, g, FROST, 1)
    g = Geo()
    for k, (x, y, lean, L, w) in enumerate(spikes):
        l = life(x, f); a = math.pi / 2 + lean
        if l >= 0.55:                                    # crystals jut up along the path
            grow = 0.6 if f == 0 else 1.0
            crystal(g, (x, y), (x + L * grow * cos(a), y + L * grow * sin(a), 2), w, 4, k, 0.3)
        elif l > 0.1:                                    # then shatter, starting from the start end
            for j in range(2):
                s = (j + 0.5) / 2 * L; d = (1 - l) * 6; c = (x + s * cos(a) + d * (j - 0.5), y + s * sin(a) + d * 0.5, 2)
                crystal(g, (c[0] - 1.5, c[1] - 1, c[2]), (c[0] + 1.5, c[1] + 1, c[2]), w * 0.7 * l + 0.4, 4, k + j)
    part(shot, g, ICE, 2)
    if f >= 2:
        g = Geo()
        for k in range((6, 6, 4, 3)[f - 2]): snowflake(g, (fixed.uniform(-54, 54), fixed.uniform(-8, 10) + 2 * (f - 2), 3), 2.2, k + f)
        part(shot, g, FROST, 3)


def wind_dash(shot, f, rng):
    fixed = random.Random(35); drift = 5 * max(0, f - 1)  # the gust keeps going after Frey stops
    g = Geo()
    for k in range(2):                                   # two currents twisting round the path
        xs = [x for x in [-54 + 108 * i / 30 for i in range(31)] if life(x, f) > 0.2]
        if len(xs) > 1:
            pts = [(min(x + drift, 56), 7 * sin(x * 0.09 + k * math.pi + f), 7 * cos(x * 0.09 + k * math.pi + f)) for x in xs]   # drift stops at the cell edge
            tube(g, pts, [1.3 * life(x, f) for x in xs], 5)
    part(shot, g, GUST, 1)
    g = Geo()
    for k, x0 in enumerate((-36, -6, 24)):              # little curls peel off the currents
        l = life(x0, f)
        if l > 0.2: arc(g, (x0 + drift + 4, (8, -9, 7)[k]), 4 + 4 * (1 - l), 1.0 * l + 0.3, k, k + 4.2, 16)
    if f in (1, 2):
        ths = [-1.0 + 2.0 * i / 10 for i in range(11)]
        for k in range(3): tube(g, [(30 + k * 9 + drift + 6 * cos(th), 12 * sin(th)) for th in ths], [(0.4 + 1.2 * cos(th) ** 1.5) * (1.2 - 0.3 * k) for th in ths])
    part(shot, g, WIND, 2)
    g = Geo()
    for k in range(4):
        x = (-40, -14, 12, 38)[k]
        if life(x, f) > 0.2: leaf(g, (x + drift * 1.4, (6, -7, 9, -4)[k] + 2 * sin(f + k), 3), f * 1.2 + k)
    part(shot, g, LEAF, 3)


def lightning_dash(shot, f, rng):
    g = Geo(); alive = [x for x in [-54 + 108 * i / 16 for i in range(17)] if life(x, f) > 0.25]
    if f <= 2 and len(alive) > 1:                        # a bolt redrawn along the path each frame
        pts = [(x, 0 if i in (0, len(alive) - 1) else rng.uniform(-6, 6)) for i, x in enumerate(alive)]
        tube(g, pts, [(1.5, 1.4, 0.9)[f]] * len(pts), 4)
        for p in pts[1:-1:3]: zap(g, rng, p, rng.choice((1, -1)) * math.pi / 2 + rng.uniform(-0.6, 0.6), 2, 4, 0.8, 0.7, DLIM)
    elif f == 3:                                         # it breaks into pieces
        for i in range(0, len(alive) - 1, 2): tube(g, [(alive[i], rng.uniform(-5, 5)), (alive[i + 1], rng.uniform(-5, 5))], [0.8, 0.8], 4)
    else:
        for _ in range((4, 2)[f - 4]): zap(g, rng, (rng.uniform(-30, 54), rng.uniform(-8, 8)), rng.uniform(0, tau), 2, 3, 1.0, 0.7, DLIM)
    part(shot, g, BOLT, 1)
    g = Geo()
    for _ in range((0, 6, 6, 5, 4, 2)[f]): blob(g, (rng.uniform(-54, 54), rng.uniform(-10, 10), 2), 1.0, seg=6)
    part(shot, g, SPARK, 2)


for el, dash in {"fire": fire_dash, "ice": ice_dash, "wind": wind_dash, "lightning": lightning_dash}.items():
    for f in range(DASH):
        shot = f"{el}_dash_{f}"; cells[shot] = DASH_CELL; dash(shot, f, random.Random(f"{el}dash{f}"))
for f in range(6):
    shot = f"fire_spin_{f}"; cells[shot] = 64; fire_spin(shot, f, None)

# ---------- Frey's sword: an element sheath on the blade (64 px loop, blade along x -18..18) ----------
# and the element crescent each swing leaves (128 px, 6 frames, arc round the origin like the old SlashVisual).
BLADE, SLASH, BLIM, SLIM = 6, 6, 28, 60
BX = [-18 + 36 * i / 8 for i in range(9)]


def fire_blade(shot, f, rng):
    ph = tau * f / BLADE; g = Geo()
    for k, x in enumerate(BX[1:]):                     # flames licking off both edges
        side = 1 if k % 2 else -1; L = 6 + 3 * sin(ph + k * 1.9)
        tube(g, [(x - 3 * i / 4, side * (1.5 + L * i / 4) + 1.2 * sin(ph + i + k), 1) for i in range(5)], [2.2 * (1 - i / 4) ** 0.8 + 0.3 for i in range(5)])
    part(shot, g, FIRE_OUT, 1)
    g = Geo(); tube(g, [(x, 0.8 * sin(x * 0.4 + ph), 2) for x in BX], [2.0 + 0.4 * sin(x + ph) for x in BX]); part(shot, g, FIRE_MID, 2)
    g = Geo()
    for k in range(3): s = (k / 3 + f / BLADE) % 1; blob(g, (14 - 30 * s, (k - 1) * 6 + 3 * s, 3), 1.1, seg=6)
    part(shot, g, FIRE_CORE, 3)


def ice_blade(shot, f, rng):
    ph = tau * f / BLADE; g = Geo(); tube(g, [(x, 0, -1) for x in BX], [1.8] * len(BX)); part(shot, g, FROST, 1)
    g = Geo()
    for k, x in enumerate(BX[1:-1]):                    # rime crystals along both edges
        side = 1 if k % 2 else -1; L = 4 + (k % 3)
        crystal(g, (x, side * 1.2), (x - 2, side * (1.2 + L), 2), 1.3, 4, ph / 4 + k, 0.3)
    part(shot, g, ICE, 2)
    g = Geo()
    for k in range(2): a = ph + k * math.pi; snowflake(g, (-4 + 16 * cos(a) * 0.9, 5 * sin(a), 3), 2.0, a)
    part(shot, g, FROST, 3)


def wind_blade(shot, f, rng):
    ph = tau * f / BLADE; g = Geo(); xs = [-20 + 40 * i / 20 for i in range(21)]
    for k in range(2): tube(g, [(x, 4.5 * sin(x * 0.3 + ph + k * math.pi), 4.5 * cos(x * 0.3 + ph + k * math.pi)) for x in xs], [0.9] * len(xs), 5)
    part(shot, g, GUST, 1)
    g = Geo()
    for k in range(3): s = (k / 3 + f / BLADE) % 1; blob(g, (18 - 36 * s, 6 * sin(k * 2.1 + ph), 3), 0.9, seg=6)
    part(shot, g, WIND, 2)


def lightning_blade(shot, f, rng):
    g = Geo(); tube(g, [(x, 0, -1) for x in BX], [1.2] * len(BX)); part(shot, g, BOLT, 1)
    g = Geo()
    for _ in range(4):                                  # arcs crawl off the blade, new ones every frame
        x = rng.uniform(-16, 16); zap(g, rng, (x, 0), rng.choice((1, -1)) * math.pi / 2 + rng.uniform(-0.6, 0.6), 2, 3.2, 0.9, 0.7, BLIM)
    part(shot, g, BOLT, 2)
    g = Geo()
    for _ in range(2): blob(g, (rng.uniform(-18, 18), rng.uniform(-8, 8), 2), 0.9, seg=6)
    part(shot, g, SPARK, 3)


def crescent(span, R=44):
    """Points along the slash arc; span 0..1 says how much of it has been cut."""
    a0, a1 = -1.0, -1.0 + 2.0 * span; n = max(3, int(24 * span) + 1)
    return [(R * cos(a0 + (a1 - a0) * i / (n - 1)), R * sin(a0 + (a1 - a0) * i / (n - 1))) for i in range(n)], a0, a1


def taper(n, w): return [w * sin(math.pi * min(0.08 + 0.84 * i / (n - 1), 1.0)) ** 0.7 + 0.3 for i in range(n)]


def fire_slash(shot, f, rng):
    fixed = random.Random(41); span = (0.55, 1, 1, 1, 1, 1)[f]; w = (5, 5.5, 4.5, 3, 1.8, 0)[f]
    pts, a0, a1 = crescent(span)
    if w:
        g = Geo(); tube(g, pts, taper(len(pts), w)); part(shot, g, FIRE_OUT, 1)
        g = Geo(); tube(g, [(x * 0.97, y * 0.97, 1) for x, y in pts], taper(len(pts), w * 0.55)); part(shot, g, FIRE_MID, 2)
    g = Geo()
    for k in range(7):                                  # tongues tear off the outer edge
        a = -0.9 + 1.8 * k / 6
        if a > a1: continue
        r0 = 46 + (0, 0, 2, 4, 6, 8)[f]; L = (6, 9, 10, 8, 6, 4)[f]
        tube(g, [((r0 + L * i / 4) * cos(a - 0.15 * i / 4), (r0 + L * i / 4) * sin(a - 0.15 * i / 4), 1) for i in range(5)], [2.4 * (1 - i / 4) ** 0.8 + 0.3 for i in range(5)])
    part(shot, g, FIRE_OUT, 1)
    g = Geo()
    for k in range(6 if f >= 1 else 0):                 # embers flung off along the cut
        a = fixed.uniform(-0.9, 0.9); r = 44 + 4 * f * fixed.uniform(0.8, 1.2)
        blob(g, fit((r * cos(a), r * sin(a), 3), SLIM), 1.4 - 0.15 * f, seg=6)
    part(shot, g, FIRE_CORE, 3)


def ice_slash(shot, f, rng):
    fixed = random.Random(43); span = (0.55, 1, 1, 1, 1, 1)[f]
    pts, a0, a1 = crescent(span)
    w = (2.6, 3, 2.6, 2.0, 1.2, 0.6)[f]
    g = Geo(); tube(g, pts, taper(len(pts), w)); part(shot, g, FROST, 1)
    g = Geo()
    for k in range(9):                                  # crystals freeze along the cut, then shatter
        a = -0.88 + 1.76 * k / 8
        if a > a1: continue
        L = fixed.uniform(5, 9); out = V((cos(a), sin(a), 0)); base = out * 44
        if f <= 2: crystal(g, base, base + out * L * (0.6 if f == 0 else 1.0) + V((0, 0, 2)), 2.2, 4, k, 0.3)
        else:
            for j in range(2):
                c = base + out * (L * (j + 0.5) / 2 + 2 * (f - 2)) + V((-out.y, out.x, 0)) * (j - 0.5) * 2 * (f - 2)
                crystal(g, c - out * 1.6, c + out * 1.6, 1.6 * (1 - 0.2 * (f - 3)), 4, k + j)
    part(shot, g, ICE, 2)
    if f >= 2:
        g = Geo()
        for k in range(5): a = fixed.uniform(-0.9, 0.9); r = 40 + 3 * f; snowflake(g, fit((r * cos(a), r * sin(a), 3), SLIM - 3), 2.2, k)
        part(shot, g, FROST, 3)


def wind_slash(shot, f, rng):
    span = (0.55, 1, 1, 1, 1, 1)[f]; push = (0, 0, 3, 6, 9, 12)[f]   # the cut keeps travelling outward
    g = Geo()
    for k, (R, w) in enumerate(((38, 1.4), (44, 2.2), (50, 1.4))):
        if f >= 4 and k != 1: continue
        pts, a0, a1 = crescent(span * (1 if k == 1 else 0.85), R + push)
        tube(g, pts, taper(len(pts), w * (1 - 0.15 * max(0, f - 2))), 5)
    part(shot, g, WIND if f < 3 else GUST, 1)
    g = Geo()
    if f >= 1:
        for e in (-1, 1): arc(g, ((44 + push * 0.5) * cos(e * 0.95), (44 + push * 0.5) * sin(e * 0.95)), 4 + min(f, 3), 0.9, e * 1.2, e * 1.2 + 4.0, 16)   # curls at the tips
    part(shot, g, GUST, 2)
    g = Geo()
    for k in range(3 if f >= 1 else 0): a = (-0.5, 0.1, 0.6)[k]; r = 44 + push * 0.6 + 2 * k; leaf(g, (r * cos(a), r * sin(a), 2), f * 1.3 + k)
    part(shot, g, LEAF, 3)


def lightning_slash(shot, f, rng):
    span = (0.55, 1, 1, 1, 0, 0)[f]
    g = Geo()
    if span:                                            # a jagged bolt traces the cut, redrawn every frame
        pts, a0, a1 = crescent(span)
        jag = [(x * (1 + rng.uniform(-0.07, 0.07)), y * (1 + rng.uniform(-0.07, 0.07))) for x, y in pts[::2]]
        if f == 3: jag = [p for i, p in enumerate(jag) if i % 3 != 1]
        tube(g, jag, [(1.6, 1.8, 1.3, 0.9)[f]] * len(jag), 4)
        for p in jag[1:-1:3]: zap(g, rng, p, math.atan2(p[1], p[0]) + rng.uniform(-0.5, 0.5), 2, 4, 0.8, 0.8, SLIM)
    else:
        for _ in range((4, 2)[f - 4]): a = rng.uniform(-0.9, 0.9); zap(g, rng, (44 * cos(a), 44 * sin(a)), rng.uniform(0, tau), 2, 3, 1.0, 0.7, SLIM)
    part(shot, g, BOLT, 1)
    g = Geo()
    for _ in range((2, 5, 5, 4, 3, 2)[f]): a = rng.uniform(-1.0, 1.0); r = rng.uniform(38, 54); blob(g, (r * cos(a), r * sin(a), 2), 1.0, seg=6)
    part(shot, g, SPARK, 2)


for el, (blade, slash) in {"fire": (fire_blade, fire_slash), "ice": (ice_blade, ice_slash), "wind": (wind_blade, wind_slash), "lightning": (lightning_blade, lightning_slash)}.items():
    for f in range(BLADE):
        shot = f"{el}_blade_{f}"; cells[shot] = 64; blade(shot, f, random.Random(f"{el}blade{f}"))
    for f in range(SLASH):
        shot = f"{el}_slash_{f}"; cells[shot] = 128; slash(shot, f, random.Random(f"{el}slash{f}"))

BUILD = {"fire": (fire_cast, fire_orb, fire_hit), "ice": (ice_cast, ice_orb, ice_hit),
         "wind": (wind_cast, wind_orb, wind_hit), "lightning": (lightning_cast, lightning_orb, lightning_hit),
         "fire_arrow": (fire_arrow_cast, fire_arrow_orb, fire_arrow_hit)}
for el, (cast, orb, hit) in BUILD.items():
    for f in range(CAST + FLY):
        shot = f"{el}_orb_{f}"; cells[shot] = ORB_CELL; rng = random.Random(f"{el}{f}")
        if f < CAST: cast(shot, f, rng)
        elif el == "lightning": orb(shot, 1.0, f, rng)
        else: orb(shot, 1.0, tau * (f - CAST) / FLY, rng)
    for f in range(HIT):
        shot = f"{el}_hit_{f}"; cells[shot] = 128 if el == "fire" else HIT_CELL   # fire's splash is 65 px wide each way
        hit(shot, f, random.Random(f"{el}hit{f}"))
for f in range(HIT):
    shot = f"fire_arrow_charged_hit_{f}"; cells[shot] = 128; fire_arrow_charged_hit(shot, f, None)

render_all(RAW, OUT, "EV_ID", "fire_orb_3")
