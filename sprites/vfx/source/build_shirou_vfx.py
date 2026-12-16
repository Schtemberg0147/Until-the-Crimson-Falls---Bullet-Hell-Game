"""Model and render Shirou's spear effects in his emerald-and-brass alchemy: the pixel sheets his left-click plays in Godot.

Same base as build_kyle_vfx.py; shirou_vfx_pixelize.py finishes the raw 4x renders into vfx/shirou/.
  shirou_thrust_0..5     LMB tap, odd swings: a straight spear streak with a leaf glint, speed lines and a ring round the tip (128 px)
  shirou_sweep_0..5      LMB tap, even swings: one broad crescent carved by the blade, brass edge, leaf glint leading (128 px)
  shirou_drive_0..5      charged LMB: a long drill lance, brass and emerald coils twisting round it, a shock cone at the tip (160 px)
  shirou_hit_0..7        impact: a puncture star stretched along the thrust, a ring and sparks (96 px)
  shirou_hit_charged_0..7 heavy impact for the charged lunge: an eight-point star, twin rings and brass shards (128 px)
Everything is drawn pointing toward +x; Godot turns it to the aim.

usage: blender -b rift_hound.blend -P build_shirou_vfx.py -- <out.blend> <raw_dir>
"""
import math, os, random, sys
import bpy

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "mobs", "source"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mob_parts import Geo, claim, toon

OUT, RAW = sys.argv[sys.argv.index("--") + 1:]
rig = claim("RH_", "SV_")
rig.animation_data_clear(); rig.location = (0, 0, 0)
for o in list(bpy.data.objects):
    if o.type in ("MESH", "EMPTY"): bpy.data.objects.remove(o)
from vfx_parts import *                                  # after claim(): it reads the claimed scene

HIT, SLASH = 8, 6
# Shirou's smear colours (core/vfx/slash_smear.gd): emerald and brass, a pale mint core, deep green ink.
EMERALD_DEEP = toon("EmeraldDeep", "Horn", [(14, 70, 52), (22, 110, 80), (36, 150, 108), (56, 190, 140)])
EMERALD = toon("Emerald", "Horn", [(40, 170, 120), (82, 230, 170), (140, 250, 205), (200, 255, 232)])
BRASS_DEEP = toon("BrassDeep", "Horn", [(110, 72, 24), (160, 112, 40), (200, 150, 60), (230, 186, 92)])
BRASS = toon("Brass", "Horn", [(200, 150, 60), (240, 206, 116), (255, 230, 160), (255, 246, 214)])
CORE = toon("Core", "Horn", [(200, 255, 232), (230, 255, 244), (246, 255, 250), (255, 255, 255)])
INK = toon("Ink", "Horn", [(10, 36, 30), (16, 52, 42), (24, 70, 56), (34, 90, 70)])


def line(x0, x1, y, n=8, z=1.0): return [(x0 + (x1 - x0) * i / (n - 1), y, z) for i in range(n)]


def point(n, w): return [w * (1 - i / (n - 1)) ** 0.6 + 0.3 for i in range(n)]      # thick at the hilt end, sharp at the tip


def crescent(span, R, a0=-1.15, a1=1.15):
    b = a0 + (a1 - a0) * span; n = max(3, int(26 * span) + 1)
    return [(R * cos(a0 + (b - a0) * i / (n - 1)), R * sin(a0 + (b - a0) * i / (n - 1))) for i in range(n)]


def ring_at(cx, r, squash=0.38, n=24):
    """A ring seen edge-on round the spear's line: an upright ellipse."""
    return [(cx + r * squash * cos(tau * i / n), r * sin(tau * i / n), 2) for i in range(n + 1)]


# ---------- LMB tap: straight thrust ----------
def shirou_thrust(shot, f, rng):
    fixed = random.Random(91); lim = 56
    ext = (0.55, 1, 1, 1, 1, 1)[f]; w = (3.4, 4.0, 3.2, 2.2, 1.2, 0.5)[f]; push = (0, 0, 3, 6, 9, 12)[f]
    x0 = 10 + push; x1 = min(10 + 44 * ext + push, 54)
    g = Geo(); tube(g, [fit(p, lim) for p in line(x0, x1, 0)], point(8, w)); part(shot, g, EMERALD, 1)
    if f <= 3:
        g = Geo(); tube(g, [fit(p, lim) for p in line(x0 + 2, x1 - 1, 0, 8, 1.6)], point(8, w * 0.42)); part(shot, g, CORE, 3)
    if f <= 2:                                           # leaf glint riding the tip
        g = Geo(); crystal(g, fit((x1 - 9, 0, 2), lim), fit((x1 + 1, 0, 2), lim), 3.0 - 0.6 * f, 4, 0.0); part(shot, g, BRASS, 1)
    if 1 <= f <= 4:
        g = Geo()
        for k, y in enumerate((-7, 7, -12, 12)):         # speed lines peeling back alongside
            L = (18, 14, 10, 6)[f - 1] * (1.0 if k < 2 else 0.7)
            sx = x1 - 14 - 4 * k
            tube(g, [fit(p, lim) for p in line(sx - L, sx, y, 5, 0.5)], [0.4, 0.9, 1.0, 0.9, 0.4])
        part(shot, g, BRASS_DEEP, 2)
        g = Geo(); r = (5, 8, 10, 11)[f - 1]
        tube(g, [fit(p, lim) for p in ring_at(x1 - 6, r)], [(1.4, 1.1, 0.8, 0.5)[f - 1]] * 25, 4); part(shot, g, EMERALD if f <= 2 else EMERALD_DEEP, 2)
    g = Geo()
    for k in range(5 if 1 <= f <= 5 else 0):            # sparks flicked off the tip
        a = fixed.uniform(-0.8, 0.8); r = 4 + 3 * f * fixed.uniform(0.7, 1.2)
        blob(g, fit((x1 - 2 + r * cos(a), r * sin(a), 3), lim - 2), 1.2 - 0.15 * f, seg=6)
    part(shot, g, CORE, 5)


# ---------- LMB tap: wide sweep ----------
def shirou_sweep(shot, f, rng):
    fixed = random.Random(93); lim = 56
    span = (0.55, 1, 1, 1, 1, 1)[f]; w = (4.6, 5.2, 4.2, 3.0, 1.8, 0.7)[f]; push = (0, 0, 2, 4, 6, 8)[f]
    R = 40 + push; pts = crescent(min(1.0, span + (0.2 if f else 0)), R)
    taper = [w * math.sin(math.pi * min(0.08 + 0.84 * i / (len(pts) - 1), 1.0)) ** 0.7 + 0.3 for i in range(len(pts))]
    g = Geo(); tube(g, [fit(p, lim) for p in pts], taper); part(shot, g, EMERALD, 1)
    if f <= 3:
        g = Geo(); tube(g, [fit((x * 1.06, y * 1.06, 1.4), lim) for x, y in pts], [t * 0.35 for t in taper]); part(shot, g, BRASS, 3)
        g = Geo(); tube(g, [fit((x * 0.99, y * 0.99, 1.2), lim) for x, y in pts], [t * 0.4 for t in taper]); part(shot, g, CORE, 3)
    if f <= 2:                                           # dark wake on the inside of the cut
        g = Geo(); tube(g, [fit((x * 0.88, y * 0.88, -1), lim) for x, y in pts], [t * 0.5 for t in taper]); part(shot, g, INK, 4)
    if f <= 2:                                           # leaf glint on the leading end
        a = math.atan2(pts[-1][1], pts[-1][0]); tip = pts[-1]; d = (-math.sin(a), math.cos(a))
        g = Geo(); crystal(g, fit((tip[0] - d[0] * 8, tip[1] - d[1] * 8, 2), lim), fit((tip[0] + d[0] * 2, tip[1] + d[1] * 2, 2), lim), 3.0, 4, 0.0)
        part(shot, g, BRASS, 1)
    g = Geo()
    for k in range(6 if f >= 1 else 0):
        a = fixed.uniform(-1.0, 1.0); r = R + 2 + 3 * f * fixed.uniform(0.6, 1.2)
        blob(g, fit((r * cos(a), r * sin(a), 3), lim - 2), 1.3 - 0.17 * f, seg=6)
    part(shot, g, CORE, 5)


# ---------- charged LMB: drill lance ----------
def shirou_drive(shot, f, rng):
    fixed = random.Random(97); lim = 72
    ext = (0.6, 1, 1, 1, 1, 1)[f]; w = (5.4, 6.4, 5.2, 3.6, 2.0, 0.8)[f]; push = (0, 0, 3, 6, 9, 12)[f]
    x0 = 10 + push; x1 = min(12 + 50 * ext + push, 58)
    g = Geo(); tube(g, [fit(p, lim) for p in line(x0, x1, 0, 10)], point(10, w)); part(shot, g, EMERALD, 1)
    if f <= 3:
        g = Geo(); tube(g, [fit(p, lim) for p in line(x0 + 2, x1 - 2, 0, 10, 1.6)], point(10, w * 0.4)); part(shot, g, CORE, 3)
    if f <= 4:                                           # two coils twisting round the lance
        for k, mat in enumerate((BRASS, EMERALD_DEEP)):
            n = 28; ph = f * 1.1 + k * math.pi
            pts = [(x0 + (x1 - 4 - x0) * i / (n - 1), 0, 0) for i in range(n)]
            pts = [fit((x, (w + 3) * (1 - 0.6 * i / (n - 1)) * sin(0.42 * (x - x0) + ph), 2.5 * cos(0.42 * (x - x0) + ph)), lim)
                   for i, (x, _, _) in enumerate(pts)]
            g = Geo(); tube(g, pts, [1.4 - 0.25 * max(0, f - 1)] * n, 5); part(shot, g, mat, 2 if k else 1)
    if 1 <= f <= 4:                                      # shock cone bursting off the tip
        g = Geo()
        for j in range(2):
            R = 4 + 3 * f + 4 * j
            arc(g, (x1 - 16 + 2 * f, 0), R, (2.0, 1.6, 1.2, 0.8)[f - 1] * (1 - 0.3 * j), -0.75, 0.75, 32, 2)
        part(shot, g, CORE if f <= 2 else EMERALD, 3)
        g = Geo()
        for c in (x0 + 10 + 6 * f, x0 + 24 + 6 * f):   # collars racing up the shaft
            if c < x1 - 6:
                tube(g, [fit(p, lim) for p in ring_at(c, w + 3)], [1.0] * 25, 4)
        part(shot, g, BRASS_DEEP, 2)
    g = Geo()
    for k in range(7 if 1 <= f <= 4 else 0):             # brass shards blown back off the cone
        a = math.pi + (-0.9 + 1.8 * k / 6); r = 8 + 5 * f; c = (x1 - 6, 0)
        p0 = (c[0] + r * 0.5 * cos(a) - 10, r * sin(a)); p1 = (p0[0] - 5, p0[1] + 2 * (1 if sin(a) >= 0 else -1))
        crystal(g, fit((*p0, 2), lim - 4), fit((*p1, 3), lim - 2), 1.6 - 0.25 * (f - 1), 4, k + f)
    part(shot, g, BRASS, 4)
    g = Geo()
    for k in range(8 if f >= 1 else 0):
        a = fixed.uniform(-0.9, 0.9); r = 6 + 4 * f * fixed.uniform(0.7, 1.2)
        blob(g, fit((x1 + r * cos(a), r * sin(a), 3), lim - 2), 1.5 - 0.2 * f, seg=6)
    part(shot, g, CORE, 5)


# ---------- impacts ----------
def star_hit(shot, f, lim, size, points):
    fixed = random.Random(101 + points)
    grow = min(1.0, (f + 1) / 2); w = (2.6, 3.0, 2.6, 2.0, 1.4, 0.9, 0.5, 0)[f] * size
    if w:
        g = Geo()
        for k in range(points):                          # the star is stretched along the thrust (+x)
            a = k * tau / points; L = (22 if k % (points // 2) == 0 else (15 if k % 2 == 0 else 10)) * size * grow
            crystal(g, (0, 0, 1), fit((L * cos(a), L * sin(a), 1), lim), w, 4, 0.0)
        part(shot, g, EMERALD if f >= 2 else CORE, 1 if f >= 2 else 3)
    if f <= 1:
        g = Geo(); blob(g, (0, 0, 2), (6, 4)[f] * size, 0.2, f); part(shot, g, CORE, 3)
    if 1 <= f <= 6:
        g = Geo(); arc(g, (0, 0), (8 + 5 * f) * size, (1.8, 1.6, 1.3, 1.0, 0.8, 0.5)[f - 1] * size, 0, tau, 48, -1)
        part(shot, g, BRASS if f <= 3 else BRASS_DEEP, 2)
    g = Geo()
    for k in range(8 if f <= 6 else 0):
        a = fixed.uniform(0, tau); r = (6 + 5 * f) * size * fixed.uniform(0.8, 1.2)
        tube(g, [fit((r * cos(a), r * sin(a), 2), lim), fit(((r + 3 * size) * cos(a), (r + 3 * size) * sin(a), 2), lim)], [0.9, 0.4], 4)
    part(shot, g, CORE, 5)


def shirou_hit(shot, f, rng): star_hit(shot, f, 44, 1.0, 4)


def shirou_hit_charged(shot, f, rng):
    star_hit(shot, f, 60, 1.3, 8)
    if 2 <= f <= 6:
        g = Geo(); arc(g, (0, 0), min(56, 6 + 8 * f), 1.2 - 0.15 * (f - 2), 0, tau, 48, -1); part(shot, g, EMERALD_DEEP, 2)
    g = Geo()
    for k in range(6 if 1 <= f <= 5 else 0):
        a = k * tau / 6 + 0.4; r = 14 + 6 * f
        crystal(g, (r * cos(a), r * sin(a), 2), fit(((r + 7) * cos(a), (r + 7) * sin(a), 3), 58), 1.8 - 0.25 * (f - 1), 4, k)
    part(shot, g, BRASS_DEEP, 2)


for f in range(SLASH):
    shot = f"shirou_thrust_{f}"; cells[shot] = 128; shirou_thrust(shot, f, random.Random(shot))
    shot = f"shirou_sweep_{f}"; cells[shot] = 128; shirou_sweep(shot, f, random.Random(shot))
    shot = f"shirou_drive_{f}"; cells[shot] = 160; shirou_drive(shot, f, random.Random(shot))
for f in range(HIT):
    shot = f"shirou_hit_{f}"; cells[shot] = 96; shirou_hit(shot, f, random.Random(shot))
    shot = f"shirou_hit_charged_{f}"; cells[shot] = 128; shirou_hit_charged(shot, f, random.Random(shot))

render_all(RAW, OUT, "SV_ID", "shirou_drive_1")
