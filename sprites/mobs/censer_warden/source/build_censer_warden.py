"""Build censer_warden.blend from the Acolyte rig: same body, camera, lights and idle/walk action, plus an iron censer
floating at the right hand and crimson energy trailing from it and circling the robe.

The censer and trails change shape every frame, so each animation frame has its own objects, shown on that frame only.

usage: blender -b acolyte.blend -P build_censer_warden.py -- <out.blend>
"""
import math, os, sys
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "source"))
from mob_parts import Geo, add, claim, toon

OUT = sys.argv[sys.argv.index("--") + 1]
IRON_ID, GLOWING = 7, 14    # object-ID groups, shared with mob_pixelize.py
IDLE, WALK = range(1, 7), range(11, 19)
rig = claim("AC_", "CW_"); sc = bpy.context.scene
IRON = toon("Iron", "Trim", [(26, 26, 34), (54, 56, 68), (96, 100, 114), (198, 204, 214)])
ENERGY = toon("Energy", "Ruby", [(182, 12, 42), (255, 44, 72), (255, 152, 152)])

# (height, radius) outlines, in metres from the gap between bowl and lid
BOWL = ((-0.185, 0.060), (-0.170, 0.072), (-0.150, 0.034), (-0.125, 0.052), (-0.075, 0.118), (-0.020, 0.142), (-0.004, 0.142))
COALS = ((-0.012, 0.116), (0.034, 0.116))
LID = ((0.026, 0.146), (0.046, 0.138), (0.100, 0.102), (0.140, 0.052), (0.156, 0.030), (0.176, 0.038), (0.215, 0.004))
RING = 0.35                 # height where the three chains meet


def lathe(geo, at, outline, seg=8):
    geo.rings([[at(r, math.tau * (k + 0.5) / seg, h) for k in range(seg)] for h, r in outline])


def build(f, t, walking):
    """Everything for action frame f; t is how far through the loop it is (0-1), so each motion repeats cleanly."""
    sc.frame_set(f)
    a = math.tau * t; up, back = Vector((0, 0, 1)), Vector((0, 1, 0))
    centre = Vector((-0.53, -0.09 if walking else -0.14, 0.92 + 0.028 * math.sin(a)))
    u = Vector((0.07 * math.sin(a + 1), (-0.18 if walking else 0.0) + 0.06 * math.cos(a), 1)).normalized()
    e1 = (Vector((1, 0, 0)) - u * u.x).normalized(); e2 = u.cross(e1)

    def at(r, ang, h): return centre + u * h + (e1 * math.cos(ang) + e2 * math.sin(ang)) * r

    iron, chain, glow = Geo(), Geo(), Geo()
    lathe(iron, at, BOWL); lathe(iron, at, LID); lathe(glow, at, COALS)
    for k in range(4):                                  # glowing slits in the lid
        ang = math.tau * (k + 0.5) / 4
        glow.tube([at(0.136, ang, 0.056), at(0.104, ang, 0.104)], [0.016, 0.011], 6)
    top = at(0, 0, RING)
    for k in range(3):
        ang = math.tau * k / 3 + 0.5
        iron.tube([at(0.135, ang, 0.005), at(0.172, ang, 0.018), at(0.176, ang, 0.050)], [0.016, 0.014, 0.006], 6)
        chain.tube([at(0.168, ang, 0.030), at(0.075, ang, 0.200), top], [0.011] * 3, 6)
    chain.tube([top - u * 0.012, top + u * 0.026], [0.026, 0.020], 8)
    hand = rig.pose.bones["Hand.R"].tail.copy()         # a slack chain back to the hand: the censer holds itself up
    sag = top.lerp(hand, 0.5) - up * 0.11
    chain.tube([top.lerp(sag, s).lerp(sag.lerp(hand, s), s) for s in (i / 10 for i in range(11))], [0.011] * 11, 6)

    stream, rise = (0.34, 0.46) if walking else (0.16, 0.56)
    for k in range(3):                                  # wisps rising out of the coals
        ang = math.tau * k / 3 + 0.2; pts, radii = [], []
        for i in range(17):
            s = i / 16; sway = 0.075 * s * math.sin(math.tau * (1.15 * s - t) + 2.1 * k)
            pts.append(at(0.125 + 0.05 * s, ang, 0.03) + up * (rise * s) + back * (stream * s * s) + e1 * sway)
            radii.append(0.001 + 0.026 * (1 - s) ** 0.75)
        glow.tube(pts, radii, 7)
    for k in range(2):                                  # two comets on a tilted ring round the robe, half a turn per loop
        head = math.pi * (t + k); pts, radii = [], []
        for i in range(25):
            s = i / 24; ang = head - 2.3 * s; r = 0.39 + 0.04 * s
            pts.append(Vector((r * math.cos(ang), r * math.sin(ang) + (0.05 if walking else 0.0), 0.60 + 0.10 * math.sin(ang + 0.7) + 0.05 * s)))
            radii.append(0.027 * min(1.0, 0.35 + 5 * s) * (1 - s) ** 0.7 + 0.001)
        glow.tube(pts, radii, 7)

    for name, geo, mat, group, smooth in (("Censer", iron, IRON, IRON_ID, False), ("Chain", chain, IRON, IRON_ID, True),
                                          ("Energy", glow, ENERGY, GLOWING, True)):
        ob = add(f"{name}_{f:02d}", geo, mat, group, None, smooth)
        for g, hidden in ((0, True), (f, False), (f + 1, True)):
            ob.hide_render = ob.hide_viewport = hidden
            ob.keyframe_insert("hide_render", frame=g); ob.keyframe_insert("hide_viewport", frame=g)


for frames in (IDLE, WALK):
    for i, f in enumerate(frames): build(f, i / len(frames), frames is WALK)
sc.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
