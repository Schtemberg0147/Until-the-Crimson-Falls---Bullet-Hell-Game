"""Build hollow_lieutenant.blend from the Lieutenant Boss rig: same body, camera, lights, idle (two lines) and walk, with
the head shut inside a cracked dark iron helm with a glowing visor, and a greatsword dragged behind the right hand.

The rig's pose script (lt_pose.py) is baked into an action here. Cells are 256 px, so the sword fits at the same scale.

usage: blender -b lieutenant_boss.blend -P build_hollow_lieutenant.py -- <out.blend>
"""
import bisect, math, os, sys
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "source"))
from mob_parts import Geo, add, bake, big_boss_layout, claim, toon

OUT = sys.argv[sys.argv.index("--") + 1]
HELM, CRACK, SWORD, GLOWING = 10, 15, 13, 14        # object-ID groups, shared with mob_pixelize.py
REACH, TIP_HEIGHT = 1.17, 0.07                      # hand to sword point, and the point's height, in rig units

# ---------- bake the pose script ----------
sc = bpy.context.scene; arm = bpy.data.objects["LT_Rig"]
ctl = bpy.data.objects.new("LT_Sword", None); sc.collection.objects.link(ctl)
ctl.parent = arm; ctl.rotation_mode = "QUATERNION"


def drag_sword(arm, f, frame):
    """The sword keeps its own angle, so the point scrapes along the ground however the arm moves."""
    hand = arm.pose.bones["Hand.R"]; hand = hand.head.lerp(hand.tail, 0.6)
    drop = (TIP_HEIGHT - hand.z) / REACH; yaw = -0.47 + 0.05 * math.sin(math.tau * f / 8)
    along = Vector((math.sin(yaw), math.cos(yaw), 0)) * math.sqrt(1 - drop * drop) + Vector((0, 0, drop))
    flat = Vector((-0.80, 0.05, 0.59)); flat = (flat - along * flat.dot(along)).normalized()
    ctl.location, ctl.rotation_quaternion = hand, Matrix((flat.cross(along), flat, along)).transposed().to_quaternion()
    ctl.keyframe_insert("location", frame=frame); ctl.keyframe_insert("rotation_quaternion", frame=frame)


bake("lt_pose.py", {"idle": 1, "coil": 11, "walk": 21}, drag_sword)

# ---------- strip what the helm hides and the unused morph arm ----------
for ob in list(bpy.data.collections["LT_LeftArm_Morph"].objects): bpy.data.objects.remove(ob)
for n in ("Cranium", "Jaw", "BrowRidge", "Crest", "EyeL", "EyeR", "ThirdEyeGem", "CheekFinL", "CheekFinR", "EarFinL", "EarFinR",
          "Fang0", "Fang1", "Fang2", "Fang3"): bpy.data.objects.remove(bpy.data.objects["LT_" + n])
claim("LT_", "HL_")
for c in bpy.data.collections: c.name = c.name.replace("LT_", "HL_", 1)
IRON = toon("Iron", "Horn", [(20, 20, 28), (44, 46, 58), (82, 86, 102), (176, 182, 196)])
GRIP = toon("Grip", "Claw", [(30, 20, 22), (58, 36, 34), (88, 56, 48)])
VOID = toon("Crack", "Claw", [(8, 6, 12)] * 3)
EMBER = toon("Visor", "Vein", [(214, 20, 44), (255, 52, 72), (255, 140, 140)])

# ---------- helm: (height, half width, front, back), in the rig's rest space ----------
SHELL = ((1.350, 0.098, 0.122, 0.112), (1.385, 0.106, 0.140, 0.122), (1.450, 0.114, 0.146, 0.130), (1.520, 0.118, 0.142, 0.134),
         (1.580, 0.117, 0.130, 0.134), (1.640, 0.103, 0.108, 0.118), (1.690, 0.070, 0.068, 0.078), (1.722, 0.012, 0.012, 0.014))


def shell(ang, z, out=0.0):
    """Point on the helm; ang 0 is the front and grows towards his left. The face comes to a keel."""
    i = min(max(bisect.bisect([s[0] for s in SHELL], z), 1), len(SHELL) - 1); a, b = SHELL[i - 1], SHELL[i]
    t = (z - a[0]) / (b[0] - a[0]); w, front, back = (a[k] + (b[k] - a[k]) * t + out for k in (1, 2, 3))
    c = math.cos(ang)
    return Vector((w * math.sin(ang), -c * (front if c > 0 else back) * (1 + 0.10 * max(0.0, c) ** 8), z))


def line(geo, spots, radius, out=0.0):
    """Tube laid over the helm through (angle, height) spots."""
    pts = [shell(a, z, out) for a, z in spots]
    geo.tube(pts, [radius] * len(pts), 6)


g = Geo(); g.rings([[shell(math.tau * k / 14, s[0]) for k in range(14)] for s in SHELL])
add("Helm", g, IRON, HELM, "Head", False)
g = Geo()                                            # comb over the crown, and a rolled lower edge
g.tube([shell(0, z, 0.004) for z in (1.565, 1.61, 1.65, 1.69)] + [Vector((0, 0, 1.732))] + [shell(math.pi, z, 0.004) for z in (1.69, 1.64, 1.58, 1.50)],
       [0.006, 0.012, 0.015, 0.016, 0.017, 0.016, 0.015, 0.012, 0.006], 6)
line(g, [(math.tau * k / 14, 1.356) for k in range(15)], 0.013, 0.004)
add("HelmTrim", g, IRON, HELM, "Head", True)
g = Geo(); line(g, [(-1.05 + 0.15 * k, 1.520 - 0.010 * abs(k - 7) / 7) for k in range(15)], 0.019)
line(g, [(0.42, 1.655), (0.25, 1.615)], 0.012, 0.002)             # light leaking through the widest crack
add("Visor", g, EMBER, GLOWING, "Head", True)
g = Geo()
line(g, [(0.15, 1.695), (0.42, 1.655)], 0.010, 0.002); line(g, [(0.25, 1.615), (0.58, 1.580), (0.48, 1.548)], 0.010, 0.002)
line(g, [(0.64, 1.490), (0.50, 1.455), (0.74, 1.415), (0.66, 1.375)], 0.010, 0.002)
line(g, [(-1.75, 1.640), (-1.50, 1.590), (-1.72, 1.540), (-1.55, 1.480)], 0.010, 0.002)
line(g, [(2.95, 1.680), (2.62, 1.640), (2.90, 1.580), (2.60, 1.520), (2.80, 1.450)], 0.010, 0.002)
add("Cracks", g, VOID, CRACK, "Head", True)

# ---------- greatsword: built along +Z from the hand, flat facing +Y ----------
BLADE = ((0.100, 0.056, 0.056), (0.200, 0.066, 0.066), (0.420, 0.068, 0.068), (0.455, 0.068, 0.046), (0.500, 0.070, 0.070), (0.700, 0.072, 0.072),
         (0.735, 0.050, 0.072), (0.780, 0.074, 0.074), (0.960, 0.080, 0.080), (REACH, 0.002, 0.002))     # (height, left, right), two notches
steel, grip, glow = Geo(), Geo(), Geo()
steel.rings([[Vector((r, 0, h)), Vector((0, 0.017, h)), Vector((-l, 0, h)), Vector((0, -0.017, h))] for h, l, r in BLADE])
steel.tube([Vector(p) for p in ((-0.190, 0, 0.165), (-0.120, 0, 0.105), (0, 0, 0.085), (0.120, 0, 0.105), (0.190, 0, 0.165))],
           [0.004, 0.022, 0.030, 0.022, 0.004], 6)
steel.tube([Vector((0, 0, h)) for h in (-0.290, -0.262, -0.225)], [0.014, 0.034, 0.020], 6)
grip.tube([Vector((0, 0, h)) for h in (-0.230, 0.080)], [0.019, 0.019], 8)
for side in (-1, 1):                                 # a glowing fissure down both faces
    glow.tube([Vector((x, 0.016 * side, h)) for x, h in ((0.0, 0.17), (0.012, 0.27), (-0.012, 0.36), (0.010, 0.47), (-0.010, 0.58), (0.012, 0.68), (0.0, 0.80))],
              [0.013, 0.013, 0.012, 0.012, 0.011, 0.009, 0.003], 6)
for name, geo, mat, group in (("Greatsword", steel, IRON, SWORD), ("SwordGrip", grip, GRIP, SWORD), ("SwordFissure", glow, EMBER, GLOWING)):
    add(name, geo, mat, group, None, False).parent = ctl

big_boss_layout(sc)
sc.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
