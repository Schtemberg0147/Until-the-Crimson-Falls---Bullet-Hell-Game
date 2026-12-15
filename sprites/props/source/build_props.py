"""Model and render the Sanctum Crystal (intact, shattered) and the Seraphim Pod (cage, freed wisp).

Uses the Rift Hound file only for its camera, lights and toon materials. props_pixelize.py finishes the raw 4x renders.

usage: blender -b rift_hound.blend -P build_props.py -- <out.blend> <raw_dir>
"""
import math, os, random, sys
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "mobs", "source"))
from mob_parts import Geo, add, claim, toon

OUT, RAW = sys.argv[sys.argv.index("--") + 1:]
sc = bpy.context.scene; rig = claim("RH_", "PR_")
rig.animation_data_clear(); rig.location = (0, 0, 0)
for o in list(bpy.data.objects):
    if o.type in ("MESH", "EMPTY"): bpy.data.objects.remove(o)
tau = math.tau
V = Vector

STONE = toon("Stone", "Horn", [(20, 20, 32), (40, 42, 60), (70, 74, 98), (118, 124, 150)])
CRACK = toon("Crack", "Claw", [(10, 10, 18)] * 3)
CRYSTAL = toon("Crystal", "Horn", [(8, 78, 84), (18, 142, 130), (56, 212, 172), (206, 255, 236)])
SPENT = toon("Spent", "Horn", [(12, 42, 50), (22, 76, 82), (44, 122, 116), (116, 192, 170)])     # the light has gone out
GOLD = toon("Gold", "Horn", [(72, 44, 26), (142, 96, 40), (214, 164, 72), (255, 236, 168)])
GLOWS = [toon(f"Glow{i}", "Claw", [c] * 3) for i, c in enumerate(((112, 72, 30), (190, 130, 48), (248, 200, 98), (255, 250, 226)))]
FEATHER = toon("Feather", "Claw", [(204, 156, 88), (246, 218, 150), (255, 250, 228)])
shots = {}
LIFT = 0.17015      # the crystal's base is wide, so it is drawn 7 px higher in its cell (see the offset in props_pixelize.py)


def put(shot, name, geo, mat, group, smooth=False):
    shots.setdefault(shot, []).append(add(f"{shot}_{name}", geo, mat, group, None, smooth))


def circle(c, r, seg=8, turn=0.5, right=V((1, 0, 0)), up=V((0, 1, 0))):
    return [c + (right * math.cos(tau * (k + turn) / seg) + up * math.sin(tau * (k + turn) / seg)) * r for k in range(seg)]


def stack(geo, outline, seg=8, turn=0.5):
    """Solid turned around the vertical axis from (height, radius) pairs."""
    geo.rings([circle(V((0, 0, h)), r, seg, turn) for h, r in outline])


# ---------- Sanctum Crystal: 1 plinth, 2 gold inlay, 3 rubble, 4 cracks, 5-13 one crystal each, the front ones highest ----------
# (base x, y), direction, length, radius; sorted back to front
CLUSTER = sorted((((0.00, 0.04), (0.03, 0.02, 1), 1.80, 0.25), ((-0.27, 0.02), (-0.28, -0.04, 1), 1.34, 0.18),
                  ((0.28, 0.05), (0.31, 0.00, 1), 1.12, 0.17), ((-0.12, -0.25), (-0.16, -0.26, 1), 0.80, 0.14),
                  ((0.17, -0.23), (0.22, -0.24, 1), 0.62, 0.13), ((-0.17, 0.24), (-0.17, 0.18, 1), 1.48, 0.16),
                  ((0.19, 0.26), (0.20, 0.16, 1), 1.24, 0.15), ((-0.42, -0.15), (-0.60, -0.20, 1), 0.44, 0.09),
                  ((0.43, -0.11), (0.62, -0.15, 1), 0.40, 0.085)), key=lambda c: -c[0][1])
TOP = 0.24


def plinth(shot, arc):
    g = Geo(); stack(g, ((0.0, 0.68), (0.10, 0.65), (0.115, 0.57), (TOP, 0.54))); put(shot, "Plinth", g, STONE, 1)
    g = Geo()
    for start, end in arc:
        n = max(2, round((end - start) * 24))
        pts = [V((math.cos(tau * a), math.sin(tau * a), 0.0)) * 0.600 + V((0, 0, 0.122)) for a in (start + (end - start) * i / n for i in range(n + 1))]
        g.tube(pts, [0.016] * len(pts), 6)
    put(shot, "Inlay", g, GOLD, 2, True)


def rock(geo, p, r, rng):
    """Rough angular lump sitting on the ground at p."""
    turn = rng.random()
    rings = [circle(p + V((0, 0, h * r)), r * w, 6, turn) for h, w in ((0.0, 0.9), (0.45, 1.0), (0.95, 0.5))]
    geo.rings([[v + V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.4, 0.4) if i else 0.0)) * r * 0.16 for v in ring] for i, ring in enumerate(rings)])


plinth("intact", ((0.0, 1.0),))
rng = random.Random(4)
for i, ((x, y), d, length, r) in enumerate(CLUSTER):
    d = V(d).normalized(); side = d.orthogonal().normalized(); base = V((x, y, TOP - 0.06)); g = Geo()
    lean = side * r * rng.uniform(-0.35, 0.35)
    g.tube([base, base + d * length * 0.62, base + d * length * 0.84 + lean * 0.6, base + d * length + lean], [r * 0.78, r, r * 0.62, 0.002], 6)
    put("intact", f"Crystal{i}", g, CRYSTAL, 5 + i)
g = Geo()
for a, dist, r in ((0.60, 0.74, 0.085), (0.67, 0.80, 0.055), (0.86, 0.76, 0.075), (0.05, 0.78, 0.060), (0.45, 0.77, 0.070)):
    rock(g, V((math.cos(tau * a) * dist, math.sin(tau * a) * dist, 0)), r, rng)
put("intact", "Rubble", g, STONE, 3)

plinth("shattered", ((0.03, 0.30), (0.36, 0.58), (0.70, 0.86)))
rng = random.Random(11)
for i, ((x, y), d, length, r) in enumerate(CLUSTER):     # snapped stumps where the crystals stood
    d = V(d).normalized(); base = V((x, y, TOP - 0.06)); h = 0.14 + 0.24 * length / 1.80 * rng.uniform(0.7, 1.4)
    a = d.orthogonal().normalized(); b = d.cross(a); g = Geo()
    foot, rim = circle(base, r * 0.80, 6, 0.5, a, b), circle(base + d * h, r * 0.95, 6, 0.5, a, b)
    g.rings([foot, [v + d * rng.uniform(-0.45, 0.75) * h for v in rim]])
    put("shattered", f"Stump{i}", g, SPENT, 5 + i)
pieces = [Geo() for _ in range(9)]
for i in range(20):                                      # broken lengths lying around it
    a = tau * (i + rng.uniform(0.1, 0.9)) / 20; dist = rng.uniform(0.66, 0.96); r = rng.uniform(0.035, 0.085); length = r * rng.uniform(2.4, 4.2)
    way = rng.uniform(0, tau); d = V((math.cos(way), math.sin(way), rng.uniform(0.0, 0.35))).normalized()
    p = V((math.cos(a) * dist, max(math.sin(a) * dist * 0.92, -0.72), r * 0.75))
    pieces[i % 9].tube([p - d * length * 0.5, p + d * length * 0.15, p + d * length * 0.5], [r * 0.75, r, 0.004], 5)
for i in range(6):                                       # and on the plinth itself
    a = tau * (i + 0.5) / 6; p = V((math.cos(a) * 0.46, math.sin(a) * 0.46, TOP + 0.03)); d = V((math.sin(a * 3), math.cos(a * 2), 0.25)).normalized()
    pieces[(i + 4) % 9].tube([p - d * 0.09, p + d * 0.03, p + d * 0.10], [0.035, 0.045, 0.004], 5)
for i, g in enumerate(pieces): put("shattered", f"Shards{i}", g, SPENT, 5 + i)
g = Geo()
for a, dist, r in ((0.60, 0.76, 0.11), (0.66, 0.84, 0.07), (0.88, 0.78, 0.10), (0.04, 0.80, 0.08), (0.45, 0.79, 0.09), (0.76, 0.80, 0.085), (0.30, 0.78, 0.08)):
    rock(g, V((math.cos(tau * a) * dist, math.sin(tau * a) * dist, 0)), r, rng)
put("shattered", "Rubble", g, STONE, 3)
g = Geo()                                                # splits running down the front of the plinth
for x, way in ((-0.24, 1), (0.10, -1), (0.36, 1)):
    g.tube([V((x, -math.sqrt(0.52 ** 2 - x * x) + 0.05, TOP + 0.004)), V((x + 0.05 * way, -0.50, TOP * 0.8)), V((x - 0.02 * way, -0.585, 0.115)), V((x + 0.04 * way, -0.635, 0.01))],
           [0.010, 0.016, 0.016, 0.010], 5)
put("shattered", "Cracks", g, CRACK, 4)

# ---------- Seraphim Pod: 1 base, 2 far ribs, 3 near ribs, 4 rings and dome cap, 10 glow, 11 the captive ----------
CAM = sc.camera.matrix_world.to_3x3(); RIGHT, UP, TO_CAM = (CAM @ V(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
heart = V((0, 0, 0.72))
g = Geo(); stack(g, ((0.0, 0.58), (0.07, 0.57), (0.085, 0.49), (0.15, 0.51), (0.19, 0.45))); put("cage", "Base", g, GOLD, 1)
CURVE = ((0.17, 0.43), (0.40, 0.485), (0.72, 0.500), (1.00, 0.455), (1.20, 0.330), (1.34, 0.170), (1.44, 0.060))      # rib profile: (height, radius)
far, close = Geo(), Geo()
for k in range(8):
    a = tau * (k + 0.5) / 8; out = V((math.cos(a), math.sin(a), 0))
    (close if out.y < 0 else far).tube([out * r + V((0, 0, h)) for h, r in CURVE], [0.026, 0.024, 0.023, 0.024, 0.026, 0.028, 0.026], 6)
put("cage", "RibsFar", far, GOLD, 2, True); put("cage", "RibsNear", close, GOLD, 3, True)
g = Geo()
for h, r, thick in ((0.215, 0.445, 0.030), (1.02, 0.452, 0.026)):
    loop = [p for p in circle(V((0, 0, h)), r, 24)]; g.tube(loop + loop[:1], [thick] * 25, 6)
stack(g, ((1.38, 0.150), (1.43, 0.165), (1.50, 0.085), (1.55, 0.040), (1.585, 0.062), (1.62, 0.040), (1.76, 0.003)), 8)
put("cage", "Crown", g, GOLD, 4, True)


def disc(shot, name, centre, r, mat, group, lift):
    c = centre + TO_CAM * lift; g = Geo()
    g.rings([circle(c, r, 28, 0, RIGHT, UP), circle(c + TO_CAM * 0.002, r, 28, 0, RIGHT, UP)]); put(shot, name, g, mat, group)


def plume(geo, root, angle, length, width, lift):
    """One feather in the camera plane: angle 0 points right, a quarter turn points up."""
    d = RIGHT * math.cos(angle) + UP * math.sin(angle); s = UP * math.cos(angle) - RIGHT * math.sin(angle); n = TO_CAM
    root = root + n * lift
    geo.rings([[p + s * w, p - n * 0.006, p - s * w, p + n * 0.010] for p, w in ((root, width * 0.5), (root + d * length * 0.55, width), (root + d * length, 0.002))])


disc("cage", "Halo0", heart, 0.40, GLOWS[0], 10, 0.00); disc("cage", "Halo1", heart, 0.31, GLOWS[1], 10, 0.02); disc("cage", "Halo2", heart, 0.21, GLOWS[2], 10, 0.04)
g = Geo()                                                # the captive, wings folded down around itself
for x in (1, -1):
    for ang, length, width in ((-0.95, 0.26, 0.050), (-1.25, 0.24, 0.045)):
        plume(g, heart + RIGHT * 0.045 * x + UP * 0.10, ang if x > 0 else math.pi - ang, length, width, 0.06)
put("cage", "FoldedWings", g, GLOWS[3], 11)
disc("cage", "Captive", heart + UP * 0.10, 0.075, GLOWS[3], 11, 0.09)

# ---------- freed wisp, 8 looping frames: 5-8 feathers, 9 trail, 10 body glow, 11 heart, 12 halo ----------
for f in range(8):
    a = tau * f / 8; shot = f"wisp{f}"; c = V((0, 0, 0.80)) + UP * 0.035 * math.sin(a)     # this height is the middle of the cell
    flap = math.sin(a + 0.6); follow = math.sin(a - 0.5)
    feathers = {5: Geo(), 6: Geo(), 7: Geo(), 8: Geo()}
    for x in (1, -1):
        for base, swing, reach, root, groups, lift in ((0.62, 0.50 * flap, 0.40, UP * 0.045, (7, 8), 0.02), (-0.30, 0.34 * follow, 0.27, -UP * 0.010, (5, 6), 0.0)):
            for i in range(4):                           # each feather lags the one above it a little
                ang = base + swing - i * (0.23 + 0.05 * flap)
                plume(feathers[groups[i % 2]], c + RIGHT * 0.05 * x + root, ang if x > 0 else math.pi - ang, reach * (1 - 0.15 * i), 0.042, lift - 0.004 * i)
    for group, g in feathers.items(): put(shot, f"Feathers{group}", g, FEATHER, group)
    g = Geo()
    for k, spread in ((0, 0.0), (1, 0.055), (2, -0.055)):      # light trailing from the hem of its body
        n = 10; pts = [c - UP * (0.06 + (0.30 if k == 0 else 0.21) * s) + RIGHT * (spread * (1 + s) + 0.035 * s * math.sin(tau * (s * 0.9 - f / 8) + k * 2.0)) + TO_CAM * 0.03 for s in (i / n for i in range(n + 1))]
        g.tube(pts, [0.002 + 0.034 * (1 - i / n) ** 0.8 * (1.0 if k == 0 else 0.7) for i in range(n + 1)], 6)
    put(shot, "Trail", g, GLOWS[2], 9, True)
    disc(shot, "Body", c, 0.105, GLOWS[2], 10, 0.05); disc(shot, "Heart", c + UP * 0.008, 0.070, GLOWS[3], 11, 0.07)
    g = Geo(); loop = [c + UP * 0.165 + RIGHT * 0.085 * math.cos(tau * i / 16) + (UP * 0.35 + TO_CAM * 0.9) * 0.085 * math.sin(tau * i / 16) + TO_CAM * 0.10 for i in range(17)]
    g.tube(loop, [0.011] * 17, 6); put(shot, "Halo", g, GLOWS[2], 12, True)

# ---------- render ----------
os.makedirs(RAW, exist_ok=True)
for shot in shots:
    rig.location.y = LIFT if shot in ("intact", "shattered") else 0.0
    for s, obs in shots.items():
        for ob in obs: ob.hide_render = s != shot
    for ids in (False, True):
        sc.view_layers[0].material_override = bpy.data.materials["PR_ID"] if ids else None
        sc.eevee.taa_render_samples = 1 if ids else 8; sc.render.filter_size = 0.0 if ids else 1.0
        sc.render.filepath = os.path.join(RAW, shot + ("_id.png" if ids else ".png")); bpy.ops.render.render(write_still=True)
sc.view_layers[0].material_override = None
for s, obs in shots.items():                             # opens on the intact crystal
    for ob in obs: ob.hide_viewport = ob.hide_render = s != "intact"
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
