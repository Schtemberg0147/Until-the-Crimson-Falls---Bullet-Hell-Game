"""Model and render Kyle's attack effects in his azure aura: the pixel sheets his swings and projections play in Godot.

Same base as build_elements.py; kyle_vfx_pixelize.py finishes the raw 4x renders into vfx/kyle/.
  kyle_slash_0..5        LMB tap: a three-claw rake, cut along the arc and thrown outward (128 px, swing toward +x)
  kyle_slam_0..5         charged LMB: a four-claw cleave with a shock front and shards torn up ahead (160 px)
  Projections, one per aura form (keys 1-4), each in its own shade of his azure; 3 gather + 6 flight frames, flying right,
  and a <form>_charged version (96 px) for a full charge:
  kyle_rend_orb          Rend (azure): a spectral claw wave of three tearing claws, licks pouring off the tips
  kyle_bulwark_orb       Bulwark (pale steel-sky): a broad, heavy aura wall pushing forward
  kyle_breaker_orb       Breaker (royal blue): a rail lance, a crystal head on a coiling shaft
  kyle_vortex_orb        Overdrive (bright cyan): a spinning vortex bolt with swirling arms
  kyle_hit_0..7          impact: three claw marks torn across the target, a ring and sparks (96 px)
  kyle_hit_charged_0..7  heavy impact for the charged slam: a double rake, a bigger ring and shards (128 px)
  kyle_bulwark_slam_0..7 Bulwark's palm-slam shockwave round a struck foe: twin rings, ground cracks, shards (128 px)

usage: blender -b rift_hound.blend -P build_kyle_vfx.py -- <out.blend> <raw_dir>
"""
import math, os, random, sys
import bpy

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "mobs", "source"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mob_parts import Geo, claim, toon

OUT, RAW = sys.argv[sys.argv.index("--") + 1:]
rig = claim("RH_", "KV_")
rig.animation_data_clear(); rig.location = (0, 0, 0)
for o in list(bpy.data.objects):
    if o.type in ("MESH", "EMPTY"): bpy.data.objects.remove(o)
from vfx_parts import *                                  # after claim(): it reads the claimed scene

CAST, FLY, HIT, SLASH = 3, 6, 8, 6
# Kyle's aura (smooth_kyle.py palette): electric azure, bright cyan, white-hot core, deep indigo ink; never gold.
DEEP = toon("AuraDeep", "Horn", [(14, 30, 96), (22, 58, 170), (36, 96, 214), (56, 140, 240)])
AURA = toon("Aura", "Horn", [(30, 78, 214), (56, 150, 255), (92, 200, 255), (160, 232, 255)])
CORE = toon("AuraCore", "Horn", [(120, 210, 255), (176, 236, 255), (220, 248, 255), (240, 252, 255)])
INK = toon("AuraInk", "Horn", [(10, 18, 52), (14, 26, 70), (20, 36, 92), (28, 48, 112)])
# Each form's own shade, still inside the azure palette, so the active form reads at a glance (accent colours in character_kit_data.gd).
STEEL_DEEP = toon("SteelDeep", "Horn", [(20, 52, 110), (40, 92, 170), (70, 140, 210), (110, 180, 240)])
STEEL = toon("Steel", "Horn", [(70, 140, 210), (120, 190, 245), (170, 224, 255), (220, 242, 255)])
ROYAL_DEEP = toon("RoyalDeep", "Horn", [(14, 22, 90), (24, 44, 160), (40, 72, 210), (62, 110, 240)])
ROYAL = toon("Royal", "Horn", [(40, 72, 220), (79, 140, 255), (130, 180, 255), (190, 216, 255)])
CYAN_DEEP = toon("CyanDeep", "Horn", [(10, 60, 110), (16, 110, 170), (30, 160, 210), (60, 200, 240)])
CYAN = toon("Cyan", "Horn", [(40, 170, 230), (92, 232, 255), (160, 246, 255), (220, 252, 255)])


def crescent(span, R, a0=-1.0, a1=1.0, c=(0, 0)):
    """Points along an arc from a0 toward a1; span 0..1 says how much of it has been cut."""
    b = a0 + (a1 - a0) * span; n = max(3, int(26 * span * abs(a1 - a0) / 2) + 1)
    return [(c[0] + R * cos(a0 + (b - a0) * i / (n - 1)), c[1] + R * sin(a0 + (b - a0) * i / (n - 1))) for i in range(n)]


def taper(n, w): return [w * sin(math.pi * min(0.08 + 0.84 * i / (n - 1), 1.0)) ** 0.7 + 0.3 for i in range(n)]


def licks(g, pts, every, length, w, lim, bend=-0.2, z=1.0):
    """Flame tongues standing off the outer side of an arc, curling back against the cut."""
    for p in pts[1:-1:every]:
        a = math.atan2(p[1], p[0]); r = math.hypot(*p)
        tube(g, [fit(((r + length * i / 4) * cos(a + bend * i / 4), (r + length * i / 4) * sin(a + bend * i / 4), z), lim) for i in range(5)],
             [w * (1 - i / 4) ** 0.8 + 0.3 for i in range(5)])


# ---------- LMB tap: three-claw rake ----------
def kyle_slash(shot, f, rng):
    fixed = random.Random(61); lim = 56
    span = (0.5, 1, 1, 1, 1, 1)[f]; w = (4.4, 5.0, 4.0, 2.8, 1.6, 0.6)[f]; push = (0, 0, 2, 4, 6, 8)[f]
    for k, R in enumerate((30, 38, 46)):                 # the outer claws trail the inner one
        s = max(0.0, min(1.0, span - 0.12 * k + (0.24 if f else 0)))
        if s < 0.1: continue
        pts = crescent(s, R + push)
        g = Geo(); tube(g, [fit(p, lim) for p in pts], taper(len(pts), w * (1.1 if k == 1 else 0.8))); part(shot, g, AURA, 1)
        if f <= 3:
            g = Geo(); tube(g, [fit((x * 0.99, y * 0.99, 1.2), lim) for x, y in pts], taper(len(pts), w * 0.45)); part(shot, g, CORE, 3)
        if f <= 2:                                       # dark smear on the inside of each cut
            g = Geo(); tube(g, [fit((x * 0.9, y * 0.9, -1), lim) for x, y in pts], taper(len(pts), w * 0.55)); part(shot, g, INK, 4)
    if 1 <= f <= 4:
        g = Geo(); licks(g, crescent(1.0, 46 + push), 3, (7, 9, 7, 5)[f - 1], 2.0, lim); part(shot, g, DEEP, 2)
    g = Geo()
    for k in range(6 if f >= 1 else 0):                  # sparks flung off along the cut
        a = fixed.uniform(-0.9, 0.9); r = 42 + 3 * f * fixed.uniform(0.8, 1.2)
        blob(g, fit((r * cos(a), r * sin(a), 3), lim - 2), 1.4 - 0.18 * f, seg=6)
    part(shot, g, CORE, 5)


# ---------- charged LMB: four-claw cleave with a shock front ----------
def kyle_slam(shot, f, rng):
    fixed = random.Random(67); lim = 72
    span = (0.7, 1, 1, 1, 1, 1)[f]; w = (6.5, 7.5, 6.0, 4.2, 2.4, 0.8)[f]; push = (0, 0, 2, 4, 6, 8)[f]
    for k, R in enumerate((32, 41, 50, 59)):
        s = max(0.0, min(1.0, span - 0.08 * k + (0.24 if f else 0)))
        pts = crescent(s, R + push, -1.15, 1.15)
        g = Geo(); tube(g, [fit(p, lim) for p in pts], taper(len(pts), w * (1.15 if k in (1, 2) else 0.8))); part(shot, g, AURA, 1)
        if f <= 3:
            g = Geo(); tube(g, [fit((x * 0.99, y * 0.99, 1.2), lim) for x, y in pts], taper(len(pts), w * 0.5)); part(shot, g, CORE, 3)
        if f <= 2:
            g = Geo(); tube(g, [fit((x * 0.9, y * 0.9, -1), lim) for x, y in pts], taper(len(pts), w * 0.6)); part(shot, g, INK, 4)
    if 1 <= f <= 4:
        g = Geo(); licks(g, crescent(1.0, 59 + push, -1.15, 1.15), 3, (10, 12, 9, 6)[f - 1], 2.6, lim); part(shot, g, DEEP, 2)
    if f >= 1:                                           # shock front racing ahead of the cleave
        g = Geo(); arc(g, (8, 0), 44 + 5 * f, (2.4, 2.0, 1.6, 1.1, 0.7)[f - 1], -0.7, 0.7, 40, 2); part(shot, g, CORE if f <= 2 else AURA, 3)
    g = Geo()
    for k in range(7 if 1 <= f <= 4 else 0):             # shards torn up ahead, tumbling outward
        a = -0.75 + 1.5 * k / 6; r = 50 + 4 * f + fixed.uniform(-3, 3); out = (cos(a), sin(a))
        crystal(g, fit((r * out[0], r * out[1], 2), lim - 4), fit(((r + 6) * out[0], (r + 6) * out[1] + 2, 3), lim - 2), 1.8 - 0.25 * (f - 1), 4, k + f)
    part(shot, g, DEEP, 2)
    g = Geo()
    for k in range(8 if f >= 1 else 0):
        a = fixed.uniform(-1.0, 1.0); r = 54 + 4 * f * fixed.uniform(0.8, 1.2)
        blob(g, fit((r * cos(a), r * sin(a), 3), lim - 2), 1.6 - 0.2 * f, seg=6)
    part(shot, g, CORE, 5)


# ---------- RMB: spectral claw wave ----------
def wave_body(shot, t, ph, n, lim, scale=1.0, deep=DEEP, aura=AURA):
    """n claw crescents bowed forward, the middle one leading, licks streaming off their tips and wisps in the wake."""
    radii = [10 + 5 * k * scale for k in range(n)]; c = (-6 * scale, 0)
    for k, R in enumerate(radii):
        lead = 1.0 + 0.08 * sin(ph + k * 1.3)
        pts = [fit(p, lim) for p in crescent(1.0, R * t * lead, -0.95, 0.95, c)]
        g = Geo(); tube(g, pts, taper(len(pts), (2.6 if k == n // 2 else 1.9) * scale * t)); part(shot, g, aura, 1)
        g = Geo(); tube(g, [(x, y, 1.2) for x, y, _ in pts], taper(len(pts), (1.2 if k == n // 2 else 0.8) * scale * t)); part(shot, g, CORE, 3)
        g = Geo(); tube(g, [fit((x - 2.0 * scale, y * 0.96, -1), lim) for x, y, _ in pts], taper(len(pts), 1.0 * scale * t)); part(shot, g, INK, 4)
    g = Geo()
    for e in (-1, 1):                                    # licks pour back off the claw tips
        R = radii[-1] * t; tip = (c[0] + R * cos(0.95), e * R * sin(0.95))
        ss = [i / 6 for i in range(7)]
        tube(g, [fit((tip[0] - 16 * scale * s * t, tip[1] + e * (2 + 2.5 * sin(4 * s - ph)) * s * scale, 0), lim) for s in ss],
             [1.8 * scale * (1 - s) ** 0.8 + 0.3 for s in ss])
    part(shot, g, deep, 2)
    g = Geo()
    for k in range(4):                                   # wisps shed into the wake
        s = (k / 4 + ph / tau) % 1
        blob(g, fit((c[0] - 4 - 18 * scale * s * t, 7 * scale * sin(k * 2.3 + 1) * (0.4 + s) * t, 2), lim), 1.3 * scale * (1 - 0.4 * s), seg=6)
    part(shot, g, CORE, 5)


def kyle_rend_orb(shot, t, ph, rng): wave_body(shot, t, ph, 3, 28)


def kyle_rend_charged_orb(shot, t, ph, rng):
    wave_body(shot, t, ph, 5, 44, 1.15)
    g = Geo(); blob(g, (4, 0, 2), 4.5 * t, 0.12, ph); part(shot, g, CORE, 6)          # white-hot heart riding the front
    g = Geo()
    for k in range(2):                                   # two wisps orbiting the wave
        an = ph * 1.5 + k * math.pi; blob(g, (2 + 6 * cos(an), 18 * t * sin(an), 3 + 2 * cos(an)), 2.0 * t, 0.2, ph, seg=6)
    part(shot, g, AURA, 6)


def gather(orb):
    def cast(shot, f, rng):
        t = (f + 1) / CAST; orb(shot, t, f * 1.3, rng)
        g = Geo()
        for k in range(5):                               # motes spiral in as the aura gathers
            a = k * tau / 5 + t * 2.2; R = 18 * (1 - t) + 4
            blob(g, (R * cos(a), R * sin(a), 3), 1.2, seg=6)
        part(shot, g, CORE, 6)
    return cast


# ---------- RMB: aura lance ----------
def lance_body(shot, t, ph, lim, head, back, coils, deep=ROYAL_DEEP, aura=ROYAL):
    g = Geo(); crystal(g, (head * 0.25 * t, 0), (head * t, 0), 3.4 * t, 6, ph * 0.3, 0.32); part(shot, g, aura, 1)
    g = Geo(); crystal(g, (head * 0.35 * t, 0, 1), (head * 0.9 * t, 0, 1), 1.6 * t, 6, ph * 0.3, 0.32); part(shot, g, CORE, 3)
    ss = [i / 10 for i in range(11)]
    g = Geo(); tube(g, [fit((head * 0.3 * t - back * s * t, 0, -0.5), lim) for s in ss], [2.2 * (1 - s) + 0.3 for s in ss]); part(shot, g, deep, 2)
    g = Geo()
    for k in range(coils):                               # flame coiling round the shaft
        tube(g, [fit((head * 0.4 * t - back * 1.05 * s * t, 4.2 * t * (1 - 0.5 * s) * sin(ph + s * 2.8 * math.pi + k * math.pi),
                      4.2 * t * (1 - 0.5 * s) * cos(ph + s * 2.8 * math.pi + k * math.pi)), lim) for s in ss], [1.3 * (1 - 0.6 * s) + 0.2 for s in ss], 5)
    part(shot, g, aura, 4)
    g = Geo()
    for k in range(4):
        s = (k / 4 + ph / tau) % 1
        blob(g, fit((-back * s * t - 2, 5 * sin(k * 2.1 + ph) * s, 2), lim), 1.2 * (1 - 0.4 * s), seg=6)
    part(shot, g, CORE, 5)


def kyle_breaker_orb(shot, t, ph, rng): lance_body(shot, t, ph, 28, 24, 26, 1)


def kyle_breaker_charged_orb(shot, t, ph, rng):
    lance_body(shot, t, ph, 44, 36, 40, 2)
    g = Geo()
    for k, x in enumerate((6, -10)):                     # shock collars ringing the shaft, tilted so they read as rings
        R = (7 - 1.5 * k) * t * (1 + 0.1 * sin(ph + k))
        tube(g, [(x + 0.35 * R * sin(a), R * cos(a), R * sin(a)) for a in (tau * i / 16 for i in range(17))], [0.8] * 17, 4)
    part(shot, g, CORE, 6)


# ---------- Bulwark: a broad aura wall shoving forward ----------
def wall_body(shot, t, ph, lim, layers, R0, span, w):
    """Thick, flat-fronted crescents stacked front to back, the front one brightest, chips of aura breaking off the ends."""
    for k in range(layers):
        R = (R0 - 5 * k) * t * (1 + 0.04 * sin(ph + k)); c = (-R0 * 0.75, 0)
        pts = [fit(p, lim) for p in crescent(1.0, R, -span, span, c)]
        g = Geo(); tube(g, pts, [w * t * (0.75 if k else 1.0)] * len(pts)); part(shot, g, STEEL if k == 0 else STEEL_DEEP, 1 if k == 0 else 2)
        if k == 0:
            g = Geo(); tube(g, [(x + 0.8, y, 1.4) for x, y, _ in pts], [w * 0.4 * t] * len(pts)); part(shot, g, CORE, 3)
    g = Geo()
    for e in (-1, 1):
        for j in range(2):                               # chips spilling off the wall's ends
            s = ((j / 2 + ph / tau) % 1)
            tip = (-R0 * 0.75 + R0 * t * cos(span), e * R0 * t * sin(span))
            crystal(g, fit((tip[0] - 8 * s, tip[1] + e * 3 * s, 2), lim), fit((tip[0] - 8 * s - 2.5, tip[1] + e * (3 * s + 2), 2), lim), 1.4 * (1 - 0.5 * s), 4, ph + j)
    part(shot, g, STEEL_DEEP, 2)


def kyle_bulwark_orb(shot, t, ph, rng): wall_body(shot, t, ph, 28, 2, 24, 0.8, 3.0)


def kyle_bulwark_charged_orb(shot, t, ph, rng):
    wall_body(shot, t, ph, 44, 3, 36, 0.85, 3.8)
    g = Geo(); blob(g, (6, 0, 2), 3.6 * t, 0.12, ph); part(shot, g, CORE, 6)


# ---------- Overdrive: a spinning vortex bolt ----------
def vortex_body(shot, t, ph, lim, arms, R, tail):
    g = Geo(); blob(g, (2, 0, 1), R * 0.45 * t, 0.15, ph); part(shot, g, CYAN, 1)
    g = Geo(); blob(g, (2.5, 0, 2), R * 0.22 * t, 0.1, -ph); part(shot, g, CORE, 3)
    g = Geo()
    for k in range(arms):                                # arms swirling round the core
        ss = [i / 8 for i in range(9)]; a0 = ph * 1.6 + k * tau / arms
        tube(g, [fit((2 + R * t * s * cos(a0 + 2.4 * s) * 0.8, R * t * s * sin(a0 + 2.4 * s), 1.5), lim) for s in ss], [1.5 * t * (1 - 0.6 * s) + 0.3 for s in ss], 5)
    part(shot, g, CYAN, 4)
    g = Geo(); ss = [i / 10 for i in range(11)]          # the spiral it leaves behind
    tube(g, [fit((-2 - tail * s * t, R * 0.45 * t * (1 - 0.6 * s) * sin(ph * 2 + s * 3 * math.pi), 0), lim) for s in ss], [1.6 * (1 - 0.7 * s) + 0.2 for s in ss])
    part(shot, g, CYAN_DEEP, 2)
    g = Geo()
    for k in range(3):
        s = (k / 3 + ph / tau) % 1
        blob(g, fit((-4 - tail * s * t, R * 0.6 * sin(k * 2.4 + ph) * s, 2), lim), 1.1 * (1 - 0.4 * s), seg=6)
    part(shot, g, CORE, 5)


def kyle_vortex_orb(shot, t, ph, rng): vortex_body(shot, t, ph, 28, 3, 12, 20)


def kyle_vortex_charged_orb(shot, t, ph, rng):
    vortex_body(shot, t, ph, 44, 5, 18, 32)
    g = Geo(); arc(g, (2, 0), 16 * t * (1 + 0.08 * sin(ph)), 0.9, 0, tau, 40, 1); part(shot, g, CORE, 6)


# ---------- impacts ----------
def rake_hit(shot, f, rng, lim, size, sets):
    fixed = random.Random(71 + sets)
    for j in range(sets):                                # parallel claw marks torn across the target
        ang = (0.75, -0.75)[j]; d = (cos(ang), sin(ang)); n = (-d[1], d[0])
        grow = min(1.0, (f + 1) / 2); w = (2.4, 2.8, 2.4, 1.8, 1.2, 0.8, 0.5, 0)[f] * size
        if not w: continue
        g = Geo()
        for k in (-1, 0, 1):
            o = (n[0] * 7 * k * size, n[1] * 7 * k * size); L = (20 - 3 * abs(k)) * size * grow
            pts = [fit((o[0] + d[0] * L * (i / 6 - 0.5), o[1] + d[1] * L * (i / 6 - 0.5), 1), lim) for i in range(7)]
            tube(g, pts, taper(7, w))
        part(shot, g, AURA if f >= 2 else CORE, 1 if f >= 2 else 3)
    if f <= 1:
        g = Geo(); blob(g, (0, 0, 2), (6, 4)[f] * size, 0.2, f); part(shot, g, CORE, 3)
    if 1 <= f <= 6:
        g = Geo(); arc(g, (0, 0), (8 + 5 * f) * size, (1.8, 1.6, 1.3, 1.0, 0.8, 0.5)[f - 1] * size, 0, tau, 48, -1); part(shot, g, AURA if f <= 3 else DEEP, 2)
    g = Geo()
    for k in range(8 if f <= 6 else 0):                  # sparks thrown out radially
        a = fixed.uniform(0, tau); r = (6 + 5 * f) * size * fixed.uniform(0.8, 1.2)
        tube(g, [fit((r * cos(a), r * sin(a), 2), lim), fit(((r + 3 * size) * cos(a), (r + 3 * size) * sin(a), 2), lim)], [0.9, 0.4], 4)
    part(shot, g, CORE, 5)


def kyle_hit(shot, f, rng): rake_hit(shot, f, rng, 44, 1.0, 1)


def kyle_hit_charged(shot, f, rng):
    rake_hit(shot, f, rng, 60, 1.3, 2)
    g = Geo()
    for k in range(6 if 1 <= f <= 5 else 0):
        a = k * tau / 6 + 0.4; r = (14 + 6 * f)
        crystal(g, (r * cos(a), r * sin(a), 2), fit(((r + 7) * cos(a), (r + 7) * sin(a), 3), 58), 1.8 - 0.25 * (f - 1), 4, k)
    part(shot, g, DEEP, 2)


def kyle_bulwark_slam(shot, f, rng):
    """Palm-slam shockwave: a flash, twin rings racing out, cracks splitting the floor, shards kicked up."""
    fixed = random.Random(83); lim = 60
    if f <= 1:
        g = Geo(); blob(g, (0, 0, 2), (9, 6)[f], 0.2, f); part(shot, g, CORE, 3)
    for k, lag in enumerate((0, 2)):
        if 0 <= f - lag <= 5:
            r = 10 + 9 * (f - lag); g = Geo(); arc(g, (0, 0), min(r, 54), (3.0, 2.6, 2.1, 1.6, 1.1, 0.6)[f - lag] * (1 if k == 0 else 0.7), 0, tau, 56, -1)
            part(shot, g, (STEEL if f - lag <= 2 else STEEL_DEEP) if k == 0 else STEEL_DEEP, 1 if k == 0 else 2)
    if 1 <= f <= 6:
        g = Geo()
        for k in range(7):                               # cracks split outward, then fade
            a = k * tau / 7 + 0.3; pts = [(0, 0)]; L = min(1.0, f / 3) * 44
            for i in range(1, 5):
                rr = L * i / 4; aa = a + fixed.uniform(-0.25, 0.25); pts.append(fit((rr * cos(aa), rr * sin(aa), -0.5), lim))
            tube(g, pts, [(1.4, 1.3, 1.1, 0.9, 0.6, 0.4)[f - 1]] * len(pts), 4)
        part(shot, g, STEEL_DEEP, 2)
    g = Geo()
    for k in range(8 if 1 <= f <= 5 else 0):
        a = fixed.uniform(0, tau); r = 12 + 8 * f
        crystal(g, fit((r * cos(a), r * sin(a), 2), lim - 3), fit(((r + 5) * cos(a), (r + 5) * sin(a) + 3, 3), lim - 1), 1.6 - 0.2 * f, 4, k)
    part(shot, g, STEEL, 4)


for f in range(SLASH):
    shot = f"kyle_slash_{f}"; cells[shot] = 128; kyle_slash(shot, f, random.Random(shot))
    shot = f"kyle_slam_{f}"; cells[shot] = 160; kyle_slam(shot, f, random.Random(shot))
ORBS = {"kyle_rend": (kyle_rend_orb, 64), "kyle_rend_charged": (kyle_rend_charged_orb, 96),
        "kyle_bulwark": (kyle_bulwark_orb, 64), "kyle_bulwark_charged": (kyle_bulwark_charged_orb, 96),
        "kyle_breaker": (kyle_breaker_orb, 64), "kyle_breaker_charged": (kyle_breaker_charged_orb, 96),
        "kyle_vortex": (kyle_vortex_orb, 64), "kyle_vortex_charged": (kyle_vortex_charged_orb, 96)}
for el, (orb, cell) in ORBS.items():
    cast = gather(orb)
    for f in range(CAST + FLY):
        shot = f"{el}_orb_{f}"; cells[shot] = cell; rng = random.Random(shot)
        if f < CAST: cast(shot, f, rng)
        else: orb(shot, 1.0, tau * (f - CAST) / FLY, rng)
for f in range(HIT):
    shot = f"kyle_hit_{f}"; cells[shot] = 96; kyle_hit(shot, f, random.Random(shot))
    shot = f"kyle_hit_charged_{f}"; cells[shot] = 128; kyle_hit_charged(shot, f, random.Random(shot))
    shot = f"kyle_bulwark_slam_{f}"; cells[shot] = 128; kyle_bulwark_slam(shot, f, random.Random(shot))

render_all(RAW, OUT, "KV_ID", "kyle_rend_orb_3")
