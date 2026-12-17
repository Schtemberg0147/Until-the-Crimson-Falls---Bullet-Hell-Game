"""Render Kyle's and Shirou's combat frames from their rigs (raw 4x renders; combat_pixelize.py finishes them).

Adds what the base rigs lack -- Kyle's spectral claw arm, Shirou's spear and buckler -- then poses and renders
every animation in 8 directions. The character faces -Y and +X is their left. Arm angles are (raise, roll, yaw):
raise < 0 lifts the arm forward, yaw > 0 swings it towards their left.

Kyle's arm takes the form of the chosen weapon with --weapon <id> (aura_nocturneclaw, the claw, by default).

--skip-fx leaves out the slash-effect renders, for strips pixelized with --no-fx, and keeps frames already rendered
into raw_dir, so a stopped build picks up where it was.

usage: blender -b <char>.blend -P combat_render.py -- <kyle|shirou> <raw_dir> [--dirs N,NE] [--anims idle,walk] [--weapon id] [--kit id] [--skip-fx]
"""
import json, math, os, random, sys
import bpy
from mathutils import Euler, Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
CHAR, RAW = ARGS[0], ARGS[1]


def opt(name, default):
    return ARGS[ARGS.index(name) + 1].split(",") if name in ARGS else default


# The rig's own pose script supplies arm, sc, base(), loco(), idle_params(), apply(), pose(), eyes(), DIRS.
TEXT = {"kyle": "mn_pose.py", "shirou": "tb_pose.py"}[CHAR]
exec(compile(bpy.data.texts[TEXT].as_string(), TEXT, "exec"), globals())
PFX = {"kyle": "MN_", "shirou": "TB_"}[CHAR]
GEAR, FX = 14, 15     # object-ID groups, shared with combat_pixelize.py

sc.render.resolution_x = sc.render.resolution_y = 1024     # 256 px cells: the base 128 cell, same scale, wider view
sc.camera.data.ortho_scale *= 2
TO_CAM = (sc.camera.matrix_world.to_3x3() @ Vector((0, 0, 1))).normalized()


# ---------- materials and meshes ----------
def lin(c):
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def flat(name, rgb):
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; t.nodes.clear()
    e = t.nodes.new("ShaderNodeEmission"); o = t.nodes.new("ShaderNodeOutputMaterial")
    e.inputs[0].default_value = (*[lin(v) for v in rgb], 1.0)
    t.links.new(e.outputs[0], o.inputs[0])
    return m


def toon(name, bands, src):
    m = bpy.data.materials[src].copy(); m.name = name
    cr = next(n for n in m.node_tree.nodes if n.type == "VALTORGB").color_ramp
    pos = [0.0, 0.2, 0.55] if len(bands) == 3 else [0.0, 0.18, 0.45, 0.82]
    while len(cr.elements) < len(bands): cr.elements.new(0.95)
    while len(cr.elements) > len(bands): cr.elements.remove(cr.elements[-1])
    for e, p, c in zip(cr.elements, pos, bands):
        e.position = p; e.color = (*[lin(v) for v in c], 1.0)
    return m


class Geo:
    """Vertex/face soup in world space, rebuilt every frame."""
    def __init__(self): self.v, self.f = [], []

    def tube(self, pts, radii, seg=10):
        """Tapered tube through pts, closed at both ends."""
        first = len(self.v)
        for i, (p, r) in enumerate(zip(pts, radii)):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = t.orthogonal().normalized(); b = t.cross(a)
            for k in range(seg):
                w = math.tau * k / seg
                self.v.append(p + (a * math.cos(w) + b * math.sin(w)) * max(r, 0.0005))
        for i in range(len(pts) - 1):
            for k in range(seg):
                n = (k + 1) % seg
                self.f.append((first + i * seg + k, first + i * seg + n, first + (i + 1) * seg + n, first + (i + 1) * seg + k))
        self.f.append(tuple(range(first, first + seg)))
        self.f.append(tuple(range(len(self.v) - seg, len(self.v))))

    def ribbon(self, inner, outer):
        first = len(self.v)
        for a, b in zip(inner, outer): self.v += [a, b]
        for i in range(len(inner) - 1):
            k = first + 2 * i
            self.f.append((k, k + 1, k + 3, k + 2))


def make(name, mat, group):
    ob = bpy.data.objects.new(name, bpy.data.meshes.new(name))
    ob.data.materials.append(mat); ob.color = (group / 16.0, 0.2, 0.2, 1.0)
    sc.collection.objects.link(ob)
    return ob


def fill(ob, geo, smooth=False):
    me = ob.data; me.clear_geometry()
    me.from_pydata([tuple(v) for v in geo.v], [], geo.f)
    if smooth: me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.update()


# Flames are three nested copies of one shape, each nudged towards the (orthographic) camera so the hotter,
# smaller layer draws over the cooler one without moving on screen.
WEAPON = opt("--weapon", ["aura_nocturneclaw" if CHAR == "kyle" else "spear_vanguardpike"])[0]
KIT = opt("--kit", ["kit_volatileflask"])[0]       # Shirou's secondary; Vanguard Pike + Volatile Flask is his base art
# Kyle's flame colours per weapon (outer, mid, core): all in his azure family, so they match his attack effects.
ARM_COLOURS = {
    "aura_nocturneclaw": ((30, 78, 214), (64, 164, 255), (206, 244, 255)),
    "aura_greatsword": ((24, 48, 170), (56, 120, 240), (190, 224, 255)),     # deep cobalt
    "aura_phantompalm": ((24, 110, 200), (92, 200, 255), (226, 250, 255)),   # sky
    "proj_riftgrasp": ((52, 40, 180), (110, 110, 255), (214, 214, 255)),     # indigo
    "proj_veillash": ((14, 110, 170), (60, 214, 240), (210, 252, 255)),      # teal
    "proj_soullance": ((40, 120, 210), (140, 224, 255), (244, 252, 255)),    # white-hot cyan
}
if CHAR == "kyle":
    FLAME = [(n, c, s, o) for (n, s, o), c in zip((("outer", 1.0, 0.0), ("mid", 0.66, 0.07), ("core", 0.30, 0.11)), ARM_COLOURS[WEAPON])]
    arm_layers = [(make("MN_Aura_" + n, flat("MN_Aura_" + n, c), GEAR), s, o) for n, c, s, o in FLAME]
    TRAIL = [(30, 92, 226), (84, 184, 255), (222, 248, 255)]
else:
    TRAIL = [(80, 150, 230), (140, 214, 255), (255, 255, 255)]
    STEEL = toon("TB_Steel", [(52, 58, 76), (112, 120, 138), (168, 176, 190), (240, 244, 250)], "TB_Leather")
    WOOD = toon("TB_Wood", [(62, 38, 28), (104, 68, 44), (142, 98, 62)], "TB_Leather")
    BRASS = toon("TB_Brass", [(96, 66, 30), (160, 118, 52), (214, 174, 92)], "TB_Leather")
    IRON = toon("TB_Iron", [(40, 46, 58), (70, 80, 96), (104, 116, 132)], "TB_Leather")
    shaft, blade, collar = make("TB_SpearShaft", WOOD, GEAR), make("TB_SpearBlade", STEEL, GEAR), make("TB_SpearCollar", BRASS, GEAR)
    disc, rim, boss = make("TB_BucklerDisc", IRON, GEAR), make("TB_BucklerRim", STEEL, GEAR), make("TB_BucklerBoss", BRASS, GEAR)
    vial = make("TB_HeldVial", flat("TB_HeldVial", (255, 168, 52)), GEAR)
    PARCH = toon("TB_Parchment", [(150, 132, 104), (196, 182, 152), (226, 216, 190)], "TB_Leather")
    glow = make("TB_Glow", flat("TB_Glow", (110, 240, 180)), GEAR)          # emerald: javelin edge, ward sigil
    parch = make("TB_Scroll", PARCH, GEAR)
fx_layers = [(make(f"FX_{i}", flat(f"FX_{i}", c), FX), w, o)
             for i, (c, w, o) in enumerate(zip(TRAIL, (1.0, 0.66, 0.30), (0.0, 0.02, 0.04)))]


# ---------- pose helpers ----------
def mix(a, b, u):
    if isinstance(a, (tuple, list)): return tuple(mix(x, y, u) for x, y in zip(a, b))
    if isinstance(a, dict): return a
    return a + (b - a) * u


def blend(A, B, u): return {k: mix(A[k], B[k], u) for k in A}


def world_dir(v): return arm.matrix_world.to_3x3().normalized() @ Vector(v)


def joint(bone, t):
    pb = arm.pose.bones[bone]
    return arm.matrix_world @ (pb.head + (pb.tail - pb.head) * t)


def frame_of(bone):
    """World rotation a bone has picked up from its rest pose."""
    R = arm.matrix_world.to_3x3().normalized()
    return R @ arm.pose.bones[bone].matrix.to_3x3().normalized() @ arm.data.bones[bone].matrix_local.to_3x3().inverted()


# ---------- Kyle: spectral claw ----------
def claw_frame(P):
    Q = frame_of("Forearm.R")
    axis = (Q @ Vector((0, 0, -1))).normalized()
    roll = Matrix.Rotation(P["roll"], 3, axis)
    side, palm = roll @ (Q @ Vector((1, 0, 0))), roll @ (Q @ Vector((0, -1, 0)))
    return joint("Forearm.R", 0.48), axis, side.normalized(), palm.normalized()


FINGERS = (-1.0, -0.36, 0.30, 0.92)


def claw_tips(P):
    o, axis, side, palm = claw_frame(P); k = P["pow"]
    hand = o + axis * (0.25 * k)
    return [hand + axis * 0.23 * k + side * 0.125 * k * s + palm * 0.02 * k for s in FINGERS[:3]]


def claw_hand(g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick, reach=1.0, curl=1.0):
    """Nocturne Claw: four flame fingers and a thumb. reach and curl stretch and hook the talons (Rift Grasp)."""
    for f in FINGERS:
        a = hand + side * 0.062 * k * f + axis * 0.04 * k
        b = a + (axis * 0.095 + side * 0.040 * f - palm * 0.016) * k * grow * reach
        c = b + (axis * 0.105 + side * 0.020 * f + palm * 0.050 * curl) * k * grow * reach
        g.tube([a + n, b + n, c + n], [0.031 * k * s, 0.025 * k * s, 0.002], 8)
    a = wrist.lerp(hand, 0.5) - side * 0.060 * k                                        # thumb
    g.tube([a + n, a + (axis * 0.06 - side * 0.070 + palm * 0.03) * k * grow + n,
            a + (axis * 0.15 - side * 0.080 + palm * 0.07) * k * grow + n], [0.028 * k * s, 0.022 * k * s, 0.002], 8)


def ring(g, n, centre, u, v, radius, thick, seg=16):
    """A flame band round the arm: a closed tube in the plane of u and v."""
    pts = [centre + (u * math.cos(math.tau * i / seg) + v * math.sin(math.tau * i / seg)) * radius + n for i in range(seg + 1)]
    g.tube(pts, [thick] * len(pts), 6)


def arm_claw(g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick):
    claw_hand(g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick)


def arm_greatsword(g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick):
    """Aura Greatsword: a crossguard of flame and a broad claymore blade, two crossed planes so it never goes edge-on."""
    g.tube([hand - side * 0.11 * k + n, hand + n, hand + side * 0.11 * k + n], [0.026 * k * s, 0.034 * k * s, 0.026 * k * s], 8)
    base, tip = hand + axis * 0.02 * k, hand + axis * 0.62 * k * grow
    for across in (side, palm):
        pts = [base.lerp(tip, i / 8) for i in range(9)]
        w = [0.070 * k * s * (1.0 if i < 6 else (8 - i) / 2.4) for i in range(9)]
        g.ribbon([p - across * h + n for p, h in zip(pts, w)], [p + across * h + n for p, h in zip(pts, w)])


def arm_palm(g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick):
    """Phantom Palm: an oversized open hand, thick round-tipped fingers splayed wide, a shockwave ring at the wrist."""
    big = hand + axis * 0.04 * k
    g.tube([hand + n, big + n, big + axis * 0.07 * k * grow + n], [0.10 * k * s, 0.12 * k * s, 0.09 * k * s], 14)
    for f in FINGERS:
        a = big + side * 0.085 * k * f + axis * 0.06 * k
        b = a + (axis * 0.085 + side * 0.060 * f) * k * grow
        c = b + (axis * 0.060 + side * 0.030 * f + palm * 0.02) * k * grow
        g.tube([a + n, b + n, c + n], [0.040 * k * s, 0.036 * k * s, 0.026 * k * s], 8)
    a = big - side * 0.10 * k
    g.tube([a + n, a + (axis * 0.04 - side * 0.09) * k * grow + n], [0.038 * k * s, 0.026 * k * s], 8)
    ring(g, n, wrist, side, palm, 0.13 * k, 0.018 * k * s)


def arm_riftgrasp(g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick):
    """Rift Grasp: the claw with long hooked talons for dragging foes in, and two rift bands slanted round the forearm."""
    claw_hand(g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick, reach=1.7, curl=2.2)
    for t, lean in ((0.25, 0.35), (0.75, -0.35)):
        ring(g, n, o.lerp(wrist, t), (side + axis * lean).normalized(), palm, 0.09 * k, 0.014 * k * s)


def arm_veillash(g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick):
    """Veil Lash: no hand -- two long whip tendrils stream from the wrist and sway apart."""
    g.tube([hand + n, hand + axis * 0.05 * k + n], [0.07 * k * s, 0.05 * k * s], 12)
    for sign in (-1, 1):
        pts = []
        for i in range(12):
            t = i / 11
            sway = math.sin(t * math.pi * 2 + flick * 0.9 + sign) * 0.06 * t
            pts.append(hand + axis * 0.62 * k * t * grow + side * (sign * 0.05 * t + sway) * k + palm * 0.04 * math.sin(t * 3 + flick) * k + n)
        g.tube(pts, [0.036 * k * s * (1 - t) + 0.002 for t in (i / 11 for i in range(12))], 8)


def arm_soullance(g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick):
    """Soul Lance: the hand closed into a fist round a long aura spear, four fins at its base."""
    g.tube([hand + n, hand + axis * 0.05 * k + n, hand + axis * 0.08 * k + n], [0.085 * k * s, 0.09 * k * s, 0.06 * k * s], 12)
    head = hand + axis * 0.06 * k
    g.tube([head + n, head + axis * 0.12 * k + n, head + axis * 0.55 * k * grow + n], [0.045 * k * s, 0.040 * k * s, 0.002], 10)
    for d in (side, -side, palm, -palm):
        g.tube([head + axis * 0.08 * k + n, head + (axis * 0.02 + d * 0.07) * k * grow + n], [0.020 * k * s, 0.002], 6)


ARMS = {"aura_nocturneclaw": arm_claw, "aura_greatsword": arm_greatsword, "aura_phantompalm": arm_palm,
        "proj_riftgrasp": arm_riftgrasp, "proj_veillash": arm_veillash, "proj_soullance": arm_soullance}


def draw_arm(P, flick):
    o, axis, side, palm = claw_frame(P); k = P["pow"]
    wrist, hand = o + axis * 0.15 * k, o + axis * 0.25 * k
    rng = random.Random(flick * 7919 + 3)
    licks = []                                     # flames rise and stream back off the arm
    up, back = Vector((0, 0, 1)), world_dir((0, 1, 0)) * P["stream"]
    for i in range(9):
        t = (i + rng.random() * 0.7) / 9
        root = o.lerp(hand, t) + side * rng.uniform(-0.05, 0.05) * k
        tall = rng.uniform(0.09, 0.19) * k
        sway = side * rng.uniform(-0.05, 0.05) * k
        licks.append((root, root + (up * 0.55 + back * 0.6) * tall + sway, root + (up + back) * tall - sway * 0.6,
                      rng.uniform(0.032, 0.048) * k))
    for ob, s, off in arm_layers:
        g, n = Geo(), TO_CAM * off
        grow = 0.4 + 0.6 * s                       # inner layers keep most of their length, so they read as a hot core
        g.tube([o - axis * 0.03 + n, o + axis * 0.04 + n, wrist + n, hand + n, hand + axis * 0.075 * k * grow + n],
               [0.050 * s, 0.064 * k * s, 0.056 * k * s, 0.092 * k * s, 0.050 * k * s], 14)
        ARMS[WEAPON](g, n, s, grow, k, o, axis, side, palm, wrist, hand, flick)
        if s > 0.4:                                # the core stays inside the arm
            for p0, p1, p2, r in licks:
                g.tube([p0 + n, p0.lerp(p1, grow) + n, p0.lerp(p2, grow) + n], [r * s, r * 0.72 * s, 0.002], 7)
        fill(ob, g, True)


# ---------- Shirou: spear and buckler ----------
SPEAR_BACK, SPEAR_FRONT, BLADE = 0.72, 0.80, 0.27


def spear_line(P):
    d = world_dir(P["spear"]).normalized()
    return joint("Hand.R", 0.55) + d * P["slide"], d


def spear_tip(P):
    c, d = spear_line(P)
    return [c + d * (SPEAR_FRONT + BLADE)]


def leaf(g, b, d, side, thick, profile):
    """A flat blade facing the camera along d from b: profile is (distance along, half width) pairs."""
    first = len(g.v)
    for along, w in profile:
        p = b + d * along
        g.v += [p + side * w, p + thick * (w > 0.01), p - side * w, p - thick * (w > 0.01)]
    for i in range(len(profile) - 1):
        for k in range(4):
            n = (k + 1) % 4; g.f.append((first + 4 * i + k, first + 4 * i + n, first + 4 * i + 4 + n, first + 4 * i + 4 + k))


def blade_frame(d):
    side = d.cross(TO_CAM)                         # turn blades flat-on so they never thin to a line
    side = side.normalized() if side.length > 0.05 else d.orthogonal().normalized()
    return side, d.cross(side).normalized() * 0.014


def spear_pike(c, d):
    """Vanguard Pike (base art): long ash shaft, brass collars, a leaf blade."""
    sh, bl, co, gl = Geo(), Geo(), Geo(), Geo()
    sh.tube([c - d * SPEAR_BACK, c + d * SPEAR_FRONT], [0.017, 0.017], 8)
    b = c + d * SPEAR_FRONT
    co.tube([b - d * 0.05, b - d * 0.02, b + d * 0.02], [0.022, 0.034, 0.024], 8)
    co.tube([c - d * (SPEAR_BACK + 0.05), c - d * (SPEAR_BACK - 0.03)], [0.012, 0.025], 8)
    side, thick = blade_frame(d)
    leaf(bl, b, d, side, thick, ((0.0, 0.016), (0.07, 0.052), (0.15, 0.040), (BLADE, 0.001)))
    return sh, bl, co, gl


def spear_halberd(c, d):
    """Sanctum Halberd: thicker, longer haft, a crescent axe blade on one side, a back hook and a top spike."""
    sh, bl, co, gl = Geo(), Geo(), Geo(), Geo()
    sh.tube([c - d * (SPEAR_BACK + 0.06), c + d * SPEAR_FRONT], [0.020, 0.020], 8)
    b = c + d * SPEAR_FRONT
    co.tube([b - d * 0.07, b - d * 0.03, b + d * 0.04], [0.026, 0.038, 0.028], 8)
    co.tube([c - d * (SPEAR_BACK + 0.11), c - d * (SPEAR_BACK - 0.01)], [0.014, 0.028], 8)
    side, thick = blade_frame(d)
    leaf(bl, b + d * 0.02, d, side, thick, ((0.0, 0.014), (0.05, 0.028), (0.24, 0.001)))
    inner, outer = [], []                           # axe: a crescent edge bellying out to one side
    for i in range(9):
        a = i / 8; along = -0.02 + 0.17 * a
        inner.append(b + d * along + side * 0.022)
        outer.append(b + d * (along + 0.03 * math.sin(math.pi * a) - 0.015) + side * (0.05 + 0.075 * math.sin(math.pi * a) ** 0.6))
    bl.ribbon(inner, outer)
    bl.tube([b + d * 0.05 - side * 0.02, b + d * 0.03 - side * 0.06, b - d * 0.01 - side * 0.085], [0.016, 0.010, 0.002], 6)
    return sh, bl, co, gl


def spear_javelin(c, d):
    """Luminous Javelin: a short, slim skirmisher's shaft, a long narrow glowing blade and fins at the butt."""
    sh, bl, co, gl = Geo(), Geo(), Geo(), Geo()
    back = SPEAR_BACK * 0.62
    sh.tube([c - d * back, c + d * (SPEAR_FRONT - 0.04)], [0.013, 0.013], 8)
    b = c + d * (SPEAR_FRONT - 0.04)
    co.tube([b - d * 0.04, b - d * 0.01, b + d * 0.015], [0.017, 0.026, 0.018], 8)
    side, thick = blade_frame(d)
    leaf(bl, b, d, side, thick, ((0.0, 0.012), (0.05, 0.034), (0.20, 0.022), (0.36, 0.001)))
    leaf(gl, b + d * 0.03 + TO_CAM * 0.012, d, side * 0.45, thick * 0.4, ((0.0, 0.006), (0.05, 0.024), (0.20, 0.014), (0.31, 0.001)))
    e = c - d * back
    for k in (-1, 1):                               # two fins, flat to the camera
        bl.ribbon([e + d * 0.02, e + d * 0.12], [e - d * 0.02 + side * 0.045 * k, e + d * 0.08 + side * 0.018 * k])
    return sh, bl, co, gl


SPEARS = {"spear_vanguardpike": spear_pike, "spear_halberd": spear_halberd, "spear_javelin": spear_javelin}


def forearm_face():
    Q = frame_of("Forearm.L")
    nrm = (Q @ Vector((0.94, -0.34, 0))).normalized()     # outer side of the left forearm
    return joint("Forearm.L", 0.62) + nrm * 0.062, nrm


def buckler(m, nrm, R, studs=0, spike=False):
    d, r, bo = Geo(), Geo(), Geo()
    d.tube([m, m + nrm * 0.020, m + nrm * 0.042], [R, R * 0.94, R * 0.42], 24)
    a = nrm.orthogonal().normalized(); e = nrm.cross(a)
    loop = [m + nrm * 0.012 + (a * math.cos(math.tau * i / 28) + e * math.sin(math.tau * i / 28)) * (R + 0.004) for i in range(29)]
    r.tube(loop, [0.019 * R / 0.168] * 29, 7)
    if spike:
        bo.tube([m + nrm * 0.03, m + nrm * 0.07, m + nrm * 0.15], [0.060, 0.046, 0.002], 14)
    else:
        bo.tube([m + nrm * 0.03, m + nrm * 0.055, m + nrm * 0.078], [0.056, 0.048, 0.016], 14)
    for i in range(studs):                          # brass studs round the face
        w = math.tau * i / studs; p = m + nrm * 0.03 + (a * math.cos(w) + e * math.sin(w)) * R * 0.72
        bo.tube([p, p + nrm * 0.018], [0.016, 0.006], 8)
    return d, r, bo


def held_vial(P):
    g = Geo()
    if P["vial"] > 0.5:
        h = joint("Hand.L", 0.9); u = Vector((0, 0, 1))
        g.tube([h - u * 0.035, h, h + u * 0.035, h + u * 0.075], [0.028, 0.044, 0.030, 0.014], 10)
    return g


def kit_flask(P):
    """Volatile Flask (base art): the small buckler on the forearm and a glowing flask in hand for throws."""
    return (*buckler(*forearm_face(), 0.168), held_vial(P), Geo(), Geo())


def kit_aegis(P):
    """Aegis Buckler: a broad shield with a spiked boss and studs, and the hand left free for the bash."""
    return (*buckler(*forearm_face(), 0.215, studs=8, spike=True), Geo(), Geo(), Geo())


def kit_scroll(P):
    """Scroll of Warding: no shield -- an iron bracer with a glowing sigil, and a rolled scroll in hand for throws."""
    m, nrm = forearm_face()
    br, sig, sc_, rods = Geo(), Geo(), Geo(), Geo()
    br.tube([joint("Forearm.L", 0.35), joint("Forearm.L", 0.85)], [0.052, 0.056], 14)
    a = nrm.orthogonal().normalized(); e = nrm.cross(a); c0 = m - nrm * 0.004
    sig.tube([c0 + (a * math.cos(math.tau * i / 20) + e * math.sin(math.tau * i / 20)) * 0.038 for i in range(21)], [0.009] * 21, 6)
    sig.tube([c0 - a * 0.026, c0 + a * 0.026], [0.007, 0.007], 6); sig.tube([c0 - e * 0.026, c0 + e * 0.026], [0.007, 0.007], 6)
    if P["vial"] > 0.5:
        h = joint("Hand.L", 0.9); u = Vector((0, 0, 1))
        sc_.tube([h - u * 0.06, h + u * 0.06], [0.024, 0.024], 12)
        rods.tube([h - u * 0.085, h - u * 0.06], [0.014, 0.010], 8); rods.tube([h + u * 0.06, h + u * 0.085], [0.010, 0.014], 8)
    return br, Geo(), Geo(), Geo(), sig, sc_, rods


KITS = {"kit_volatileflask": kit_flask, "kit_aegisbuckler": kit_aegis, "kit_wardscroll": kit_scroll}


def draw_weapons(P):
    c, d = spear_line(P)
    sh, bl, co, gl = SPEARS[WEAPON](c, d)
    dk, rm, bo, vi, gl2, pa, wd = (list(KITS[KIT](P)) + [Geo()] * 7)[:7]
    for into, g in ((gl, gl2), (sh, wd)):          # the ward sigil glows, the scroll rods are wood
        into.f += [tuple(i + len(into.v) for i in f) for f in g.f]; into.v += g.v
    fill(shaft, sh, True); fill(blade, bl); fill(collar, co, True); fill(glow, gl)
    fill(disc, dk); fill(rim, rm, True); fill(boss, bo, True); fill(vial, vi, True); fill(parch, pa, True)


# ---------- animations: (time, overrides) keys; whole numbers are frames, key -1 is the unseen wind-up ----------
EXTRA = {"roll": 0.0, "pow": 1.0, "stream": 0.25} if CHAR == "kyle" else {"spear": (-0.10, -0.10, 1.0), "slide": 0.10, "vial": 0.0}
native_loco, native_idle = loco, idle_params


def ready(f=0):
    """Idle stance with the weapon out."""
    P = native_idle(f % 8); P.update(EXTRA)
    if CHAR == "kyle":
        P["uaR"] = (-0.10, P["uaR"][1] + 0.16, -0.10); P["faR"] = -0.42
    else:
        P["uaR"] = (-0.42, 0.30, -0.15); P["faR"] = -0.95                     # spear planted upright beside them
        P["uaL"] = (-0.30, -0.22, 0.15); P["faL"] = -1.15                     # buckler up across the body
    return P


def running(f):
    P = native_loco(f % 8, True); P.update(EXTRA)
    s = math.sin(math.tau * f / 8)
    if CHAR == "kyle":
        P["uaR"] = (0.45 - 0.22 * s, 0.34, 0.0); P["faR"] = -0.55; P["stream"] = 1.1     # claw trails low behind
    else:
        P["uaR"] = (0.12 - 0.10 * s, 0.26, 0.0); P["faR"] = -0.75
        P["spear"] = (-0.10, -1.0, 0.12 + 0.05 * s); P["slide"] = -0.02
    return P


LEGS = ("thL", "thR", "shL", "shR", "tlL", "tlR", "flare", "spread", "air")


def lunge(d, twist=0.0):
    """Left foot forward by d, right leg driving."""
    return dict(hrot=(0.04 * d, 0.0, twist), thL=(-0.75 * d, -0.06, 0.0), shL=0.70 * d, thR=(0.62 * d, 0.08, 0.0),
                shR=0.22 * d, tlL=-0.75 * d, tlR=0.62 * d)


SWING = {0: (-0.9, 0.0, 1.0), 1: (-0.7, 1.0, 1.0), 2: (-0.1, 1.0, 0.66), 3: (0.4, 1.0, 0.33)}
STRIKE = {"sword3": 4, "bow3": 6}        # charged attacks: wind-up frames before the hit (see bake_visual.py)
GUARD = dict(uaL=(0.25, -0.34, 0.0), faL=-1.15)
SHIELD = dict(uaL=(-0.55, -0.15, 0.30), faL=-1.45)
if CHAR == "kyle":
    KEYS = {
        # forehand claw rake: coiled across the body, whips through, overshoots, the head stays on the target
        "sword1": (7, [
            (-1, dict(lunge(0.3, -0.35), chest=(0.0, 0, -0.75), uaR=(-1.10, 0.25, -1.20), faR=-0.95, roll=1.3, pow=1.05, crouch=0.04, **GUARD)),
            (0, dict(lunge(0.85, -0.05), chest=(0.18, 0, -0.10), uaR=(-1.45, 0, -0.30), faR=-0.10, roll=1.45, pow=1.35, crouch=0.03, stream=0.8, **GUARD)),
            (1, dict(lunge(1.1, 0.30), chest=(0.24, 0, 0.62), uaR=(-1.32, 0, 0.95), faR=-0.08, roll=1.55, pow=1.4, crouch=0.06, stream=1.2, **GUARD)),
            (2, dict(lunge(1.05, 0.36), chest=(0.20, 0, 0.72), uaR=(-1.10, 0, 1.10), faR=-0.40, roll=1.55, pow=1.2, crouch=0.07, stream=1.0,
                     head=(-0.10, 0, -0.45), **GUARD)),
            (3.5, dict(lunge(0.8, 0.20), chest=(0.12, 0, 0.40), uaR=(-0.70, 0.1, 0.70), faR=-0.70, roll=1.2, pow=1.05, crouch=0.04, stream=0.6, **GUARD)),
            (6, {})]),
        # rising backhand: the torso lifts with the arm and arches past the top
        "sword2": (7, [
            (-1, dict(lunge(0.5, 0.35), chest=(0.14, 0, 0.70), uaR=(-0.70, 0.1, 1.05), faR=-0.95, roll=1.25, pow=1.05, crouch=0.05, **GUARD)),
            (0, dict(lunge(0.9, 0.05), chest=(0.06, 0, 0.10), uaR=(-1.40, 0, 0.20), faR=-0.12, roll=1.15, pow=1.35, crouch=0.02, stream=0.8, **GUARD)),
            (1, dict(lunge(1.05, -0.32), chest=(-0.06, 0, -0.62), uaR=(-1.95, 0, -0.85), faR=-0.05, roll=0.95, pow=1.4, crouch=0.0, stream=1.3, **GUARD)),
            (2, dict(lunge(0.95, -0.38), chest=(-0.10, 0, -0.72), uaR=(-2.15, 0, -1.00), faR=-0.30, roll=0.85, pow=1.2, crouch=0.0, stream=1.1, **GUARD)),
            (3.5, dict(lunge(0.75, -0.2), chest=(-0.02, 0, -0.40), uaR=(-1.40, 0.1, -0.60), faR=-0.65, roll=1.0, pow=1.05, crouch=0.03, stream=0.6, **GUARD)),
            (6, {})]),
        # charged overhead slam: rears back with the claw high and swelling (held on frame 3), drops over,
        # crushes down into a deep crouch, squashes, then hauls back up
        "sword3": (12, [
            (0, dict(lunge(0.35, -0.15), chest=(-0.05, 0, -0.30), uaR=(-1.6, 0.25, -0.35), faR=-0.95, crouch=0.06, pow=1.2, stream=0.5, **GUARD)),
            (2, dict(lunge(0.45, -0.30), chest=(-0.28, 0, -0.45), uaR=(-2.6, 0.25, -0.30), faR=-0.85, crouch=0.10, pow=1.55, stream=0.9,
                     head=(0.15, 0, 0.2), **GUARD)),
            (3, dict(lunge(0.5, -0.32), chest=(-0.34, 0, -0.48), uaR=(-2.85, 0.25, -0.25), faR=-0.70, crouch=0.12, pow=1.7, stream=1.1,
                     head=(0.2, 0, 0.2), **GUARD)),
            (4, dict(lunge(1.0, 0.0), chest=(0.30, 0, 0.05), uaR=(-1.85, 0.0, 0.0), faR=-0.10, crouch=0.0, pow=1.9, stream=1.6, **GUARD)),
            (5, dict(lunge(1.35, 0.15), chest=(0.62, 0, 0.20), uaR=(-0.90, 0.0, 0.12), faR=-0.02, head=(-0.40, 0, -0.2), crouch=0.16, pow=1.95, stream=2.0, **GUARD)),
            (6, dict(lunge(1.35, 0.15), chest=(0.66, 0, 0.22), uaR=(-0.82, 0.0, 0.14), faR=-0.05, head=(-0.42, 0, -0.2), crouch=0.18, pow=1.8, stream=1.6, **GUARD)),
            (8, dict(lunge(1.2, 0.12), chest=(0.45, 0, 0.18), uaR=(-0.95, 0.0, 0.12), faR=-0.20, head=(-0.25, 0, -0.15), crouch=0.10, pow=1.45, stream=1.0, **GUARD)),
            (11, {})]),
        # palm thrust that throws the projection: full extension, then the release rocks him back
        "bow1": (7, [
            (-1, dict(lunge(0.35, -0.35), chest=(-0.02, 0, -0.60), uaR=(-0.55, 0.15, -0.40), faR=-1.95, crouch=0.04, pow=1.15, **GUARD)),
            (0, dict(lunge(0.95, 0.12), chest=(0.16, 0, 0.20), uaR=(-1.42, 0, -0.28), faR=-0.20, pow=1.55, stream=0.9, **GUARD)),
            (1, dict(lunge(1.15, 0.28), chest=(0.20, 0, 0.48), uaR=(-1.55, 0, -0.44), faR=0.0, pow=1.65, stream=1.2, **GUARD)),
            (2, dict(lunge(0.95, 0.24), chest=(0.06, 0, 0.42), uaR=(-1.50, 0, -0.40), faR=-0.10, pow=1.3, stream=0.8, crouch=0.02, **GUARD)),
            (3.5, dict(lunge(0.8, 0.15), chest=(0.08, 0, 0.30), uaR=(-1.20, 0.05, -0.30), faR=-0.45, pow=1.1, stream=0.5, **GUARD)),
            (6, {})]),
        # underhand rising throw: scoops low, the torso arches back as the arm flings up and out
        "bow2": (7, [
            (-1, dict(lunge(0.55, -0.25), chest=(0.30, 0, -0.45), uaR=(0.80, 0.25, 0.0), faR=-0.40, crouch=0.07, pow=1.15, **GUARD)),
            (0, dict(lunge(0.95, 0.0), chest=(0.15, 0, 0.0), uaR=(-0.80, 0.1, 0.0), faR=-0.12, crouch=0.03, pow=1.5, stream=1.0, **GUARD)),
            (1, dict(lunge(0.95, 0.22), chest=(-0.14, 0, 0.38), uaR=(-2.10, 0, 0.0), faR=-0.10, pow=1.6, stream=1.3, **GUARD)),
            (2, dict(lunge(0.85, 0.25), chest=(-0.18, 0, 0.42), uaR=(-2.35, 0, 0.05), faR=-0.30, pow=1.3, stream=1.0, **GUARD)),
            (3.5, dict(lunge(0.7, 0.15), chest=(-0.06, 0, 0.25), uaR=(-1.60, 0.1, 0.05), faR=-0.60, pow=1.1, stream=0.5, **GUARD)),
            (6, {})]),
        # charged: claw drawn back low and swelling, pulsing while held (frames 3-5 loop), then a full-body
        # thrust that overextends and recoils him back a step
        "bow3": (13, [
            (0, dict(lunge(0.35, -0.15), chest=(0.0, 0, -0.25), uaR=(-0.75, 0.2, -0.5), faR=-1.25, crouch=0.03, pow=1.15, **GUARD)),
            (2, dict(lunge(0.7, -0.32), chest=(0.04, 0, -0.65), uaR=(-0.95, 0.30, -0.85), faR=-1.60, crouch=0.07, pow=1.6, stream=0.6, **GUARD)),
            (3, dict(lunge(0.85, -0.38), chest=(0.06, 0, -0.80), uaR=(-1.00, 0.32, -1.00), faR=-1.70, crouch=0.09, pow=1.8, stream=0.8, **GUARD)),
            (4, dict(lunge(0.85, -0.40), chest=(0.07, 0, -0.82), uaR=(-1.02, 0.32, -1.02), faR=-1.72, crouch=0.10, pow=1.95, stream=1.0, **GUARD)),
            (5, dict(lunge(0.85, -0.38), chest=(0.06, 0, -0.80), uaR=(-1.00, 0.32, -1.00), faR=-1.70, crouch=0.09, pow=1.85, stream=0.8, **GUARD)),
            (6, dict(lunge(1.2, 0.12), chest=(0.22, 0, 0.20), uaR=(-1.45, 0, -0.25), faR=-0.30, crouch=0.04, pow=2.05, stream=1.6, **GUARD)),
            (7, dict(lunge(1.4, 0.32), chest=(0.30, 0, 0.60), uaR=(-1.60, 0, -0.55), faR=0.0, crouch=0.06, pow=2.15, stream=2.0, **GUARD)),
            (8, dict(lunge(1.25, 0.30), chest=(0.10, 0, 0.55), uaR=(-1.55, 0, -0.50), faR=-0.08, crouch=0.08, pow=1.7, stream=1.4,
                     head=(-0.05, 0, -0.5), **GUARD)),
            (10, dict(lunge(1.0, 0.22), chest=(0.12, 0, 0.40), uaR=(-1.25, 0.05, -0.40), faR=-0.40, crouch=0.05, pow=1.3, stream=0.8, **GUARD)),
            (12, {})]),
        # low tackle, claw first
        "dash": (5, [
            (0, dict(hrot=(0.55, 0, 0), chest=(0.25, 0, 0.25), head=(-0.55, 0, -0.2), uaR=(-1.5, 0.1, 0.0), faR=-0.5, uaL=(0.7, -0.3, 0), faL=-0.6,
                     thL=(-0.75, -0.05, 0), shL=0.75, thR=(0.35, 0.05, 0), shR=0.5, pow=1.25, stream=1.6)),
            (1.5, dict(hrot=(0.95, 0, 0), chest=(0.28, 0, 0.35), head=(-0.85, 0, -0.25), uaR=(-2.25, 0.1, 0.1), faR=-0.10, uaL=(1.0, -0.35, 0), faL=-0.3,
                       thL=(-0.50, -0.05, 0), shL=0.85, thR=(0.45, 0.05, 0), shR=0.15, pow=1.5, stream=2.2)),
            (3, dict(hrot=(0.85, 0, 0), chest=(0.25, 0, 0.30), head=(-0.80, 0, -0.25), uaR=(-2.15, 0.1, 0.1), faR=-0.15, uaL=(0.9, -0.35, 0), faL=-0.4,
                     thL=(-0.25, -0.05, 0), shL=0.55, thR=(0.20, 0.05, 0), shR=0.65, pow=1.4, stream=2.0)),
            (4, dict(hrot=(0.40, 0, 0), chest=(0.20, 0, 0.15), head=(-0.40, 0, -0.1), uaR=(-1.0, 0.15, 0.0), faR=-0.4, uaL=(0.4, -0.3, 0), faL=-0.6,
                     thL=(-0.60, -0.05, 0), shL=0.75, thR=(0.30, 0.05, 0), shR=0.4, pow=1.15, stream=1.4))]),
        # form switch (~0.22 s): gather the stump to the chest, flare, snap forward, settle back into the ready stance
        "form_switch": (4, [
            (0, dict(lunge(0.25, -0.15), chest=(0.10, 0, -0.35), uaR=(-0.55, 0.30, 0.70), faR=-1.55, crouch=0.06, pow=0.75, stream=0.1, **GUARD)),
            (1, dict(lunge(0.35, -0.25), chest=(0.16, 0, -0.45), uaR=(-0.70, 0.35, 0.55), faR=-1.75, crouch=0.08, pow=1.45, stream=0.6, **GUARD)),
            (2, dict(lunge(0.80, 0.20), chest=(0.18, 0, 0.35), uaR=(-1.35, 0.0, -0.10), faR=-0.10, crouch=0.03, pow=1.75, stream=1.6, **GUARD)),
            (3, {})]),
    }
    # frame: (trail from, to, opacity) and frame: (kind, size, opacity)
    TRAILS = {"sword1": SWING, "sword2": SWING, "bow2": SWING,
              "sword3": {4: (3.0, 4.0, 1.0), 5: (3.2, 5.0, 1.0), 6: (3.9, 5.0, 0.75), 7: (4.4, 5.0, 0.4)}}
    BURSTS = {"sword3": {5: ("ground", 0.55, 1.0), 6: ("ground", 0.80, 0.8), 7: ("ground", 0.98, 0.45)},
              "bow1": {1: ("palm", 0.34, 1.0), 2: ("palm", 0.46, 0.66), 3: ("palm", 0.54, 0.33)},
              "bow3": {7: ("palm", 0.60, 1.0), 8: ("palm", 0.78, 0.75), 9: ("palm", 0.90, 0.4)},
              "form_switch": {0: ("palm", 0.16, 0.7), 1: ("palm", 0.30, 1.0), 2: ("palm", 0.48, 0.8)}}
    TRAIL_WIDTH = {"sword1": 0.085, "sword2": 0.085, "sword3": 0.15, "bow2": 0.085}
    tips = claw_tips
else:
    RUSH = dict(uaL=(-1.15, -0.10, 0.45), faL=-1.25, uaR=(0.65, 0.22, 0.0), faR=-0.25, slide=0.05)
    KEYS = {
        # straight thrust: coil behind the buckler, drive off the back foot, overshoot to full reach, snap back to guard
        "sword1": (7, [
            (-1, dict(lunge(0.40, -0.35), chest=(0.04, 0, -0.62), uaR=(0.75, 0.25, 0.0), faR=-1.45, spear=(0.03, -1, 0.04), slide=-0.12, **SHIELD)),
            (0, dict(lunge(1.10, 0.10), chest=(0.18, 0, 0.20), uaR=(-0.90, 0.10, -0.15), faR=-0.55, spear=(0.02, -1, 0.0), slide=0.08, **SHIELD)),
            (1, dict(lunge(1.45, 0.35), chest=(0.30, 0, 0.56), uaR=(-1.50, 0.05, -0.48), faR=0.0, crouch=0.05, spear=(0.0, -1, -0.02), slide=0.30, **SHIELD)),
            (2, dict(lunge(1.35, 0.30), chest=(0.25, 0, 0.48), uaR=(-1.38, 0.05, -0.44), faR=-0.12, crouch=0.04, spear=(0.0, -1, -0.02), slide=0.20, **SHIELD)),
            (3.5, dict(lunge(1.00, 0.12), chest=(0.14, 0, 0.20), uaR=(-0.70, 0.15, -0.20), faR=-0.80, spear=(0.0, -1, 0.04), slide=0.0, **SHIELD)),
            (6, {})]),
        # wide sweep: spear cocked over the shoulder, torso unwinds, the blade carves past the target and drifts to rest
        "sword2": (7, [
            (-1, dict(lunge(0.45, -0.40), chest=(0.04, 0, -0.78), uaR=(-1.00, 0.20, -1.05), faR=-0.50, spear=(-1.0, -0.10, 0.18), slide=0.05, **SHIELD)),
            (0, dict(lunge(0.95, -0.05), chest=(0.14, 0, -0.10), uaR=(-1.25, 0.0, -0.35), faR=-0.25, spear=(-0.50, -1.0, 0.02), slide=0.14, **SHIELD)),
            (1, dict(lunge(1.20, 0.30), chest=(0.20, 0, 0.60), uaR=(-1.20, 0.0, 0.55), faR=-0.30, crouch=0.04, spear=(0.95, -0.50, -0.10), slide=0.16, **SHIELD)),
            (2, dict(lunge(1.15, 0.38), chest=(0.18, 0, 0.80), uaR=(-1.00, 0.0, 0.78), faR=-0.50, crouch=0.03, spear=(1.0, 0.15, -0.10), slide=0.10, **SHIELD)),
            (3.5, dict(lunge(0.90, 0.20), chest=(0.12, 0, 0.40), uaR=(-0.80, 0.10, 0.40), faR=-0.70, spear=(0.60, 0.30, 0.30), slide=0.08, **SHIELD)),
            (6, {})]),
        # charged piercing lunge: sink low and draw the spear far back (it trembles while held), then explode forward
        # into a long, low lunge that overreaches, buckler flung back for balance, and recover behind the shield
        "sword3": (12, [
            (0, dict(lunge(0.50, -0.25), chest=(0.05, 0, -0.45), uaR=(0.40, 0.22, 0.0), faR=-1.25, spear=(0.0, -1, 0.12), slide=-0.04, **SHIELD)),
            (2, dict(lunge(0.90, -0.45), chest=(0.14, 0, -0.85), uaR=(1.00, 0.26, 0.0), faR=-1.50, crouch=0.12, spear=(0.05, -1, 0.08), slide=-0.16, **SHIELD)),
            (3, dict(lunge(1.05, -0.50), chest=(0.18, 0, -0.92), uaR=(1.06, 0.27, 0.02), faR=-1.53, crouch=0.15, spear=(0.06, -1, 0.07), slide=-0.19, **SHIELD)),
            (4, dict(lunge(1.45, 0.15), chest=(0.28, 0, 0.20), uaR=(-0.90, 0.08, -0.10), faR=-0.50, crouch=0.08, spear=(0.0, -1, 0.0), slide=0.16, **SHIELD)),
            (5, dict(lunge(1.85, 0.40), chest=(0.40, 0, 0.65), uaR=(-1.55, 0.02, -0.58), faR=0.02, head=(-0.28, 0, -0.52), crouch=0.14,
                     spear=(0.0, -1, -0.04), slide=0.38, uaL=(0.80, -0.45, 0), faL=-0.55)),
            (6, dict(lunge(1.80, 0.42), chest=(0.42, 0, 0.70), uaR=(-1.52, 0.02, -0.60), faR=0.0, head=(-0.28, 0, -0.55), crouch=0.15,
                     spear=(0.0, -1, -0.04), slide=0.40, uaL=(0.82, -0.45, 0), faL=-0.55)),
            (8, dict(lunge(1.55, 0.30), chest=(0.30, 0, 0.50), uaR=(-1.35, 0.04, -0.45), faR=-0.15, head=(-0.20, 0, -0.40), crouch=0.10,
                     spear=(0.0, -1, -0.02), slide=0.24, uaL=(0.50, -0.40, 0.05), faL=-0.80)),
            (9.5, dict(lunge(1.00, 0.10), chest=(0.15, 0, 0.20), uaR=(-0.60, 0.18, -0.15), faR=-0.90, spear=(0.0, -1, 0.06), slide=0.02, **SHIELD)),
            (11, {})]),
        # overhand flask throw
        "bow1": (7, [
            (-1, dict(lunge(0.3, 0.3), chest=(-0.08, 0, 0.45), uaL=(-2.6, -0.3, 0.1), faL=-1.2, vial=1.0)),
            (0, dict(lunge(0.7, 0.0), chest=(0.06, 0, 0.05), uaL=(-2.25, -0.2, 0.0), faL=-0.6, vial=1.0)),
            (1, dict(lunge(0.9, -0.25), chest=(0.24, 0, -0.45), uaL=(-1.35, 0.0, 0.15), faL=-0.1)),
            (3, dict(lunge(0.8, -0.25), chest=(0.26, 0, -0.50), uaL=(-0.75, 0.0, -0.10), faL=-0.25)),
            (6, {})]),
        # buckler bash
        "bow2": (7, [
            (-1, dict(lunge(0.4, 0.3), chest=(0.05, 0, 0.50), uaL=(-0.25, -0.15, 0.2), faL=-1.9)),
            (0, dict(lunge(0.9, 0.0), chest=(0.14, 0, 0.0), uaL=(-1.05, -0.10, 0.35), faL=-1.35)),
            (1, dict(lunge(1.2, -0.3), chest=(0.22, 0, -0.55), uaL=(-1.45, 0.0, 0.85), faL=-0.95)),
            (3, dict(lunge(1.1, -0.28), chest=(0.20, 0, -0.50), uaL=(-1.35, 0.0, 0.80), faL=-1.05)),
            (6, {})]),
        # charged: raise and infuse the vial (frames 3-5 loop while held), then hurl it
        "bow3": (13, [
            (0, dict(lunge(0.3, 0.15), chest=(0.0, 0, 0.20), uaL=(-0.9, -0.2, 0.1), faL=-1.5, vial=1.0)),
            (3, dict(lunge(0.6, 0.3), chest=(-0.06, 0, 0.45), uaL=(-2.30, -0.25, 0.0), faL=-0.9, crouch=0.04, vial=1.0)),
            (5, dict(lunge(0.6, 0.3), chest=(-0.06, 0, 0.45), uaL=(-2.30, -0.25, 0.0), faL=-0.9, crouch=0.04, vial=1.0)),
            (6, dict(lunge(1.0, 0.0), chest=(0.14, 0, 0.0), uaL=(-1.95, -0.1, 0.0), faL=-0.4, vial=1.0)),
            (7, dict(lunge(1.3, -0.3), chest=(0.30, 0, -0.50), uaL=(-1.40, 0.0, 0.25), faL=0.0, crouch=0.05)),
            (9, dict(lunge(1.2, -0.3), chest=(0.28, 0, -0.50), uaL=(-1.20, 0.0, 0.15), faL=-0.1, crouch=0.05)),
            (12, {})]),
        # low rush behind the buckler, spear trailing
        "dash": (4, [
            (0, dict(hrot=(0.50, 0, 0), chest=(0.20, 0, -0.1), head=(-0.50, 0, 0), thL=(-0.80, -0.05, 0), shL=0.85, thR=(0.30, 0.05, 0), shR=0.5, spear=(-0.15, -1, 0.05), **RUSH)),
            (1, dict(hrot=(1.00, 0, 0), chest=(0.22, 0, -0.2), head=(-0.90, 0, 0.1), thL=(-0.45, -0.05, 0), shL=0.80, thR=(0.45, 0.05, 0), shR=0.10, spear=(-0.12, -1, -0.02), **RUSH)),
            (2, dict(hrot=(0.95, 0, 0), chest=(0.22, 0, -0.2), head=(-0.85, 0, 0.1), thL=(-0.20, -0.05, 0), shL=0.50, thR=(0.25, 0.05, 0), shR=0.55, spear=(-0.12, -1, -0.02), **RUSH)),
            (3, dict(hrot=(0.40, 0, 0), chest=(0.18, 0, -0.1), head=(-0.40, 0, 0), thL=(-0.60, -0.05, 0), shL=0.75, thR=(0.30, 0.05, 0), shR=0.4, spear=(-0.15, -1, 0.05), **RUSH))]),
    }
    TRAILS = {"sword2": SWING}
    BURSTS = {"sword1": {0: ("thrust", 0.55, 1.0), 1: ("thrust", 1.0, 1.0), 2: ("thrust", 0.8, 0.6), 3: ("thrust", 0.5, 0.3)},
              "sword3": {4: ("thrust", 1.0, 1.0), 5: ("thrust", 1.9, 1.0), 6: ("thrust", 1.6, 0.7), 7: ("thrust", 1.1, 0.4)},
              "bow2": {1: ("palm", 0.30, 1.0), 2: ("palm", 0.42, 0.66), 3: ("palm", 0.50, 0.33)},
              "bow3": {**{f: ("glint", 0.05 + 0.045 * f, 0.9) for f in range(1, 7)},
                       7: ("palm", 0.40, 1.0), 8: ("palm", 0.58, 0.66), 9: ("palm", 0.70, 0.33)}}
    TRAIL_WIDTH = {"sword2": 0.13}
    tips = spear_tip

# F (tactical) and E (ultimate) casts: body and weapon only, the smooth VFX play on top (render_smooth_vfx.py).
if CHAR == "kyle":
    CASTS = {
        # Aura Implosion: claw sweeps in across the chest, then both arms punch out wide
        "aura_implosion": (7, [
            (0, dict(lunge(0.7, 0.0), uaR=(-0.55, 0.20, 0.30), faR=-1.10, crouch=0.04, pow=1.2, stream=0.6, **GUARD)),
            (2, dict(lunge(0.9, 0.35), chest=(0.18, 0, 0.65), uaR=(-0.75, 0.30, 1.05), faR=-1.70, crouch=0.07, pow=1.5, stream=0.15,
                     uaL=(-0.40, -0.10, -0.60), faL=-1.60)),
            (3, dict(lunge(1.0, -0.05), chest=(0.10, 0, -0.10), uaR=(-1.45, 0.0, -0.55), faR=-0.05, crouch=0.04, pow=1.9, stream=1.9,
                     uaL=(-1.35, -0.10, 0.50), faL=-0.10)),
            (4, dict(lunge(1.0, -0.05), chest=(0.06, 0, -0.10), uaR=(-1.40, 0.0, -0.65), faR=-0.10, crouch=0.04, pow=1.8, stream=2.0,
                     uaL=(-1.30, -0.10, 0.60), faL=-0.15)),
            (6, {})]),
        # Sovereign Overdrive: low coil, then an upright roar with the claw raised high, bandages flaring
        "sovereign_overdrive": (8, [
            (0, dict(lunge(0.4, 0.0), crouch=0.05, pow=1.1, **GUARD)),
            (2, dict(lunge(0.6, -0.20), chest=(0.30, 0, -0.30), head=(-0.20, 0, 0.1), uaR=(0.70, 0.30, -0.20), faR=-0.50, crouch=0.12,
                     pow=1.3, stream=0.3, uaL=(0.10, -0.30, 0.20), faL=-1.70)),
            (3, dict(lunge(0.5, 0.0), chest=(-0.18, 0, 0.0), head=(0.25, 0, 0), uaR=(-2.70, 0.10, -0.20), faR=-0.10, pow=2.0, stream=2.4,
                     uaL=(0.45, -0.60, 0.0), faL=-0.40)),
            (5, dict(lunge(0.5, 0.0), chest=(-0.20, 0, 0.0), head=(0.28, 0, 0), uaR=(-2.80, 0.10, -0.25), faR=-0.05, pow=2.1, stream=2.6,
                     uaL=(0.50, -0.65, 0.0), faL=-0.35)),
            (6, dict(lunge(0.9, 0.0), chest=(0.22, 0, 0.0), uaR=(-1.10, 0.15, -0.10), faR=-0.45, crouch=0.06, pow=1.6, stream=1.4, **GUARD)),
            (7, dict(lunge(0.9, 0.0), chest=(0.24, 0, 0.0), uaR=(-0.90, 0.18, -0.10), faR=-0.55, crouch=0.06, pow=1.4, stream=1.0, **GUARD))]),
    }
else:
    CASTS = {
        # Catalyst Concoction: flask hauled overhead, spear and buckler tucked back, a full overhead whip throw
        "catalyst_concoction": (7, [
            (0, dict(lunge(0.4, 0.2), chest=(0.0, 0, 0.30), uaL=(-1.30, -0.30, 0.10), faL=-1.40, vial=1.0,
                     uaR=(0.65, 0.22, 0.0), faR=-0.25, spear=(-0.15, 0.9, 0.35), slide=0.0)),
            (2, dict(lunge(0.5, 0.40), chest=(-0.14, 0, 0.60), uaL=(-2.80, -0.35, 0.15), faL=-1.30, vial=1.0,
                     uaR=(0.80, 0.25, 0.0), faR=-0.20, spear=(-0.20, 0.9, 0.30), slide=-0.05)),
            (3, dict(lunge(1.0, 0.0), chest=(0.10, 0, 0.05), uaL=(-2.30, -0.20, 0.0), faL=-0.50, vial=1.0,
                     uaR=(0.70, 0.22, 0.0), faR=-0.25, spear=(-0.20, 0.9, 0.30), slide=-0.05)),
            (4, dict(lunge(1.35, -0.35), chest=(0.32, 0, -0.55), uaL=(-1.20, 0.0, 0.20), faL=0.0, crouch=0.05,
                     uaR=(0.60, 0.22, 0.0), faR=-0.30, spear=(-0.20, 0.9, 0.30), slide=-0.05)),
            (6, {})]),
        # Grand Transmutation Circle: spear butt driven into the floor, down on one knee with a palm on the stones, rise
        "transmutation_circle": (9, [
            (0, dict(lunge(0.3, 0.0), uaR=(-0.70, 0.30, -0.15), faR=-1.40, spear=(-0.05, -0.05, 1.0), slide=0.20, **SHIELD)),
            (2, dict(lunge(0.6, 0.0), chest=(0.10, 0, 0.0), uaR=(-0.45, 0.30, -0.15), faR=-0.70, crouch=0.04, spear=(-0.05, -0.05, 1.0), slide=-0.12, **SHIELD)),
            (4, dict(lunge(1.45, 0.0), chest=(0.50, 0, 0.10), head=(-0.20, 0, 0), uaR=(-0.35, 0.30, -0.15), faR=-0.85, crouch=0.24,
                     spear=(-0.05, -0.05, 1.0), slide=0.05, uaL=(-0.55, -0.10, 0.25), faL=-0.05)),
            (5, dict(lunge(1.50, 0.0), chest=(0.55, 0, 0.10), head=(-0.15, 0, 0), uaR=(-0.35, 0.30, -0.15), faR=-0.85, crouch=0.26,
                     spear=(-0.05, -0.05, 1.0), slide=0.05, uaL=(-0.50, -0.10, 0.25), faL=0.0)),
            (6, dict(lunge(1.45, 0.0), chest=(0.50, 0, 0.10), head=(-0.20, 0, 0), uaR=(-0.35, 0.30, -0.15), faR=-0.85, crouch=0.24,
                     spear=(-0.05, -0.05, 1.0), slide=0.05, uaL=(-0.55, -0.10, 0.25), faL=-0.05)),
            (8, {})]),
    }
KEYS.update(CASTS)


def at(anim, t):
    """Keyed pose at time t; a key only lists what differs from the ready stance."""
    rest = ready(); ks = []
    for kt, kv in KEYS[anim][1]:
        full = {**rest, **kv}
        if kv and "head" not in kv:                        # eyes stay on the target while the torso winds
            full["head"] = (-full["chest"][0] * 0.6, 0.0, -(full["chest"][2] + full["hrot"][2]) * 0.8)
        ks.append((kt, full))
    if t <= ks[0][0]: return ks[0][1]
    for (t0, a), (t1, b) in zip(ks, ks[1:]):
        if t <= t1: return blend(a, b, (t - t0) / (t1 - t0))
    return ks[-1][1]


def striding(P, phase):
    """The same upper body over running legs."""
    L = native_loco(phase % 8, True); P = dict(P)
    for k in LEGS: P[k] = L[k]
    P["hrot"] = (0.06 + L["hrot"][0], L["hrot"][1], L["hrot"][2] + P["hrot"][2] * 0.4); P["crouch"] = 0.0
    P["chest"] = (P["chest"][0] + 0.06, P["chest"][1], P["chest"][2])
    return P


PHASES = 4                              # CHARGE_PHASES in directional_sprite_sync.gd
ANIM = {"idle": 8, "walk": 8, "dash": KEYS["dash"][0]}
for a in ("sword1", "sword2", "sword3", "bow1", "bow2", "bow3"):
    ANIM[a] = KEYS[a][0]; ANIM[a + "_move"] = KEYS[a][0]
    if a in STRIKE: ANIM[a + "_charge"] = STRIKE[a] * PHASES
if "form_switch" in KEYS: ANIM["form_switch"] = KEYS["form_switch"][0]     # Kyle only
for a in CASTS: ANIM[a] = KEYS[a][0]


def resolve(anim, f):
    """(attack the frame belongs to, time within it, stride phase or None)"""
    if anim.endswith("_move"): return anim[:-5], f, 2 * f
    if anim.endswith("_charge"): return anim[:-7], f // PHASES, 2 * (f % PHASES)
    return anim, f, None


def pose_for(attack, t, phase):
    if attack == "idle": return ready(t)
    if attack == "walk": return running(t)
    P = at(attack, t)
    return P if phase is None else striding(P, phase)


# ---------- effects ----------
_paths = {}


def swing_path(attack, t0, t1, phase, steps=18):
    """Weapon-tip positions (facing south) through part of a swing, with the direction the trail widens in."""
    key = (attack, t0, t1, phase)
    if key not in _paths:
        out = []
        for i in range(steps + 1):
            P = pose_for(attack, t0 + (t1 - t0) * i / steps, phase); apply(P, 0)
            pivot = joint("UpperArm.R", 0.0)
            out.append([(p, (p - pivot).normalized()) for p in tips(P)])
        _paths[key] = out
    return _paths[key]


def spike(g, root, d, length, width, n):
    """Flat diamond facing the camera."""
    s = d.cross(TO_CAM); s = s.normalized() if s.length > 0.05 else d.orthogonal().normalized()
    belly = root + d * length * 0.35 + n
    g.ribbon([root + n, belly + s * width, root + d * length + n], [root + n, belly - s * width, root + d * length + n])


def draw_fx(P, attack, t, phase, turn):
    trail = TRAILS.get(attack, {}).get(t); burst = BURSTS.get(attack, {}).get(t)
    path = swing_path(attack, trail[0], trail[1], phase) if trail else None
    if path: apply(P, math.degrees(turn))             # swing_path moved the rig
    R = Matrix.Rotation(turn, 3, "Z"); fwd = world_dir((0, -1, 0)); side = world_dir((1, 0, 0)); up = Vector((0, 0, 1))
    for ob, w, off in fx_layers:
        g, n = Geo(), TO_CAM * off
        if path:
            for k in range(len(path[0])):
                pts = [(R @ q[k][0], R @ q[k][1]) for q in path]; last = len(pts) - 1
                wide = [TRAIL_WIDTH[attack] * w * (i / last) ** 0.8 * (1.0 if i < last else 0.4) * 0.5 for i in range(last + 1)]
                g.ribbon([p + r * (0.02 - h) + n for (p, r), h in zip(pts, wide)],
                         [p + r * (0.02 + h) + n for (p, r), h in zip(pts, wide)])
        if burst:
            kind, size, _ = burst; rng = random.Random(t * 31 + len(attack))
            if kind == "ground":                           # shards kicked up around the slam
                c = tips(P)[1]; c = Vector((c.x, c.y, 0.01))
                for i in range(13):
                    a = math.tau * (i + rng.random() * 0.5) / 13; d = side * math.cos(a) + fwd * math.sin(a)
                    spike(g, c + d * size * 0.45, (d + up * 0.45).normalized(), size * rng.uniform(0.35, 0.65) * (0.5 + 0.5 * w), 0.050 * w, n)
            elif kind == "palm":                           # petals opening around the line of fire
                if CHAR == "kyle":
                    o, ax, _, _ = claw_frame(P); c = o + ax * 0.42 * P["pow"]
                else:
                    c = joint("Hand.L", 0.5) + fwd * 0.16
                for i in range(9):
                    a = math.tau * (i + 0.5 * rng.random()) / 9; d = side * math.cos(a) + up * math.sin(a)
                    spike(g, c + d * size * 0.22, (d * 0.75 + fwd).normalized(), size * rng.uniform(0.6, 0.95) * (0.5 + 0.5 * w), 0.045 * w, n)
            elif kind == "thrust":                         # streaks blown back from the spear tip
                tip = tips(P)[0]; d = spear_line(P)[1]
                spike(g, tip + d * 0.10 * size, -d, 0.95 * size ** 0.5 * (0.6 + 0.4 * w), 0.050 * size * w, n)
                for s in (-1, 1):
                    spike(g, tip + d * 0.02, (-d + side * 0.42 * s).normalized(), 0.42 * size ** 0.5 * (0.5 + 0.5 * w), 0.032 * size * w, n)
            elif kind == "glint":                          # four-point star growing on the held vial
                c = joint("Hand.L", 0.95) + TO_CAM * 0.12; cam = sc.camera.matrix_world.to_3x3()
                for q, l in ((0, 1.0), (0.25, 0.7), (0.5, 1.0), (0.75, 0.7)):
                    spike(g, c, cam @ Vector((math.cos(math.tau * q), math.sin(math.tau * q), 0)), size * l * (0.5 + 0.5 * w), size * 0.17 * w, n)
        fill(ob, g)
    return max([x[2] for x in (trail, burst) if x], default=0.0)


# ---------- render ----------
if CHAR == "kyle":                      # the bandage tails keep the sway of the native loops
    params = lambda anim, f: native_idle(f) if anim == "idle" else native_loco(f, True)
    TAILS = {a: tail_track(a) for a in ("idle", "run")}
CUR = None
params = lambda anim, f: CUR            # the rig's pose() asks this for the pose to apply


def shoot(path, with_fx, ids):
    for ob, *_ in fx_layers: ob.hide_render = not with_fx
    vl = sc.view_layers[0]
    vl.material_override = bpy.data.materials[PFX + "ID"] if ids else None
    sc.eevee.taa_render_samples = 1 if ids else 8; sc.render.filter_size = 0.0 if ids else 1.0
    sc.render.filepath = path; bpy.ops.render.render(write_still=True, scene=sc.name)
    vl.material_override = None


SKIP_FX = "--skip-fx" in ARGS


def main():
    global CUR
    os.makedirs(RAW, exist_ok=True)
    meta = {}; dirs = opt("--dirs", list(DIRS)); anims = opt("--anims", list(ANIM))
    for anim in anims:
        for f in range(ANIM[anim]):
            attack, t, phase = resolve(anim, f)
            if anim.endswith("_move") and f < STRIKE.get(attack, 0): continue       # the charge sheet covers these
            CUR = pose_for(attack, t, phase)
            if CHAR == "kyle": _cache["pose"] = [TAILS["run" if phase is not None or anim in ("walk", "dash") else "idle"][(phase or f) % 8]]
            for d in dirs:
                pose("pose", 0, DIRS[d])
                key = f"{anim}_{d}_{f:02d}"; p = os.path.join(RAW, key)
                if SKIP_FX and os.path.exists(p + ".png") and os.path.exists(p + "_id.png"):
                    meta[key] = {"eyes": eyes(), "fx": 0.0}; continue
                draw_arm(CUR, f) if CHAR == "kyle" else draw_weapons(CUR)
                eye = eyes(); fade = 0.0 if SKIP_FX else draw_fx(CUR, attack, t, phase, math.radians(DIRS[d]))
                shoot(p + ".png", False, False); shoot(p + "_id.png", False, True)
                if fade: shoot(p + "_fx.png", True, False); shoot(p + "_fxid.png", True, True)
                meta[key] = {"eyes": eye, "fx": fade}
    json.dump(meta, open(os.path.join(RAW, f"meta_{'_'.join(dirs)}__{'_'.join(anims)[:60]}.json"), "w"))


main()
