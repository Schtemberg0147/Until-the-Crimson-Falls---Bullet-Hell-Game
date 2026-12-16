"""Model Frey's four elemental swords and render each at every angle and tilt it can be held at.

Same base as vfx/source/build_weapons.py: the Rift Hound file only lends its camera, lights and toon materials.
Each sword lies in the camera plane pointing right with its guard on the pivot, and is turned about the pivot
(ANGLES steps in the plane) and tipped toward the camera (TILTS, the share of its length still showing).
element_swords.py pixelizes the raw 4x renders and fits them into Frey's frames.

usage: blender -b rift_hound.blend -P build_element_swords.py -- <out.blend> <raw_dir|-> [fire,wind,...]
"""
import math, os, sys
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "mobs", "source"))
from mob_parts import Geo, add, claim, toon

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, RAW = ARGS[0], ARGS[1]
ONLY = ARGS[2].split(",") if len(ARGS) > 2 else ["fire", "wind", "lightning", "ice"]
ANGLES = 32
TILTS = (1.0, 0.75, 0.5, 0.3)
CELL = 96                                                # px; the guard sits on the cell's centre
if os.environ.get("ES_PREVIEW"): ANGLES, TILTS = 1, (1.0,)   # one flat render per sword, to look at the design

sc = bpy.context.scene; rig = claim("RH_", "ES_")
rig.animation_data_clear(); rig.location = (0, 0, 0)
for o in list(bpy.data.objects):
    if o.type in ("MESH", "EMPTY"): bpy.data.objects.remove(o)
V = Vector
CAM = sc.camera.matrix_world.to_3x3(); RIGHT, UP, TO_CAM = (CAM @ V(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
BASIS = Matrix((RIGHT, UP, TO_CAM)).transposed()         # sprite axes -> world
MID = V((0, 0, 0.80))                                    # the middle of the camera's view
ORTHO = sc.camera.data.ortho_scale                       # 128 px cell at 512 px
U = ORTHO / 128                                          # one sprite pixel in Blender units


def P(x, y, z=0.0):
    """Point in sprite pixels around the pivot: x along the blade, y across it, z towards the camera."""
    return (RIGHT * x + UP * y + TO_CAM * z) * U


def lerp(xs, ys, x):
    for i in range(len(xs) - 1):
        if xs[i] <= x <= xs[i + 1]:
            t = (x - xs[i]) / (xs[i + 1] - xs[i]); return ys[i] + (ys[i + 1] - ys[i]) * t
    return ys[-1] if x > xs[-1] else ys[0]


def slab(geo, xs, top, bot, mid, thick):
    """Blade along x: an edge on each side, a ridge down the middle; top/bot/mid/thick are functions of x."""
    geo.rings([[P(x, top(x)), P(x, mid(x), thick(x)), P(x, bot(x)), P(x, mid(x), -thick(x))] for x in xs])


def spike(geo, x, y, ang, length, w, th, z=0.0):
    """Four-sided spike rising from (x, y) at ang degrees, as crystal shards, prongs and flame horns are."""
    a = math.radians(ang); d = (math.cos(a), math.sin(a)); n = (-d[1], d[0])
    base = [P(x + n[0] * w, y + n[1] * w, z), P(x, y, z + th), P(x - n[0] * w, y - n[1] * w, z), P(x, y, z - th)]
    tx, ty = x + d[0] * length, y + d[1] * length
    tip = [P(tx + n[0] * 0.05, ty + n[1] * 0.05, z), P(tx, ty, z + 0.05), P(tx - n[0] * 0.05, ty - n[1] * 0.05, z), P(tx, ty, z - 0.05)]
    geo.rings([base, tip])


def curve(geo, pts, radii, z=0.0, seg=6):
    geo.tube([P(x, y, z) for x, y in pts], [r * U for r in radii], seg)


def ball(geo, x, y, r, z=0.0, seg=8):
    geo.rings([[P(x + r * math.sin(a) * math.cos(math.tau * k / seg), y + r * math.sin(a) * math.sin(math.tau * k / seg), z + r * math.cos(a)) for k in range(seg)]
               for a in (0.15, 0.6, 1.2, math.pi / 2, 1.95, 2.55, math.pi - 0.15)])


def steps(a, b, n): return [a + (b - a) * i / n for i in range(n + 1)]


swords = {}


def put(sword, name, geo, mat, group, smooth=False):
    ob = add(f"{sword}_{name}", geo, mat, group, None, smooth); ob.parent = PIVOT[sword]
    swords.setdefault(sword, []).append(ob)


PIVOT = {}
for s in ("fire", "wind", "lightning", "ice"):
    e = bpy.data.objects.new(f"ES_{s}_Pivot", None); sc.collection.objects.link(e); PIVOT[s] = e

# Object-ID groups for the pixel pass: 1 grip, 2 pommel, 3 blade, 4 guard, 5 glow, 6 blade details.

# ---------- Fire: a volcanic flamberge. Flame tongues lick toward the point along both edges, ----------
# ---------- glowing magma cracks run through a basalt blade, the guard flares up in two horns. ----------
BASALT = toon("Basalt", "Horn", [(34, 14, 16), (78, 28, 24), (132, 46, 30), (196, 92, 50)])
MAGMA = toon("Magma", "Claw", [(255, 150, 60)] * 3)
EMBER = toon("Ember", "Claw", [(255, 214, 120)] * 3)
SCORCH = toon("Scorch", "Horn", [(120, 30, 20), (206, 66, 30), (250, 128, 48), (255, 200, 110)])
CHAR = toon("Char", "Horn", [(24, 12, 14), (48, 20, 20), (78, 30, 26), (112, 46, 36)])
L = 38.0


def flame(x, period, height, phase):
    """Saw of flame tongues, each rising slowly and breaking off sharply on the side toward the point."""
    if x < 3: return 0.0
    u = ((x - 3 + phase) / period) % 1.0
    return height * u ** 1.6 * (1 - x / (L + 4)) ** 0.5


fire_mid = lambda x: 1.2 * (x / L) ** 2
fire_w = lambda x: 3.8 * (1 - (x / L) ** 1.7) + 0.05
fire_top = lambda x: fire_mid(x) + fire_w(x) + flame(x, 7.5, 4.2, 0.0)
fire_bot = lambda x: fire_mid(x) - fire_w(x) * 0.85 - flame(x, 6.5, 2.8, 3.5)
g = Geo(); slab(g, steps(0, L, 160), fire_top, fire_bot, fire_mid, lambda x: 1.1 * (1 - x / L) + 0.05)
put("fire", "Blade", g, BASALT, 3)
# The tongues themselves are white-hot metal, so the edge reads as flame against the basalt.
g = Geo(); slab(g, steps(3, L - 2, 140), fire_top, lambda x: fire_top(x) - min(1.6, 0.4 + flame(x, 7.5, 4.2, 0.0) * 0.5), lambda x: fire_top(x) - 0.6, lambda x: 0.5)
slab(g, steps(3, L - 2, 140), lambda x: fire_bot(x) + min(1.3, 0.4 + flame(x, 6.5, 2.8, 3.5) * 0.5), fire_bot, lambda x: fire_bot(x) + 0.5, lambda x: 0.45)
put("fire", "Tongues", g, SCORCH, 6)
# Magma crack: a jagged vein down the ridge with two forks out to the flame roots.
crack = [(1.5, 0.0), (6, 0.9), (10, -0.6), (15, 0.8), (20, -0.4), (25, 0.7), (30, 0.1), (34, 0.9)]
g = Geo(); curve(g, [(x, y + fire_mid(x)) for x, y in crack], [0.62, 0.66, 0.6, 0.58, 0.52, 0.46, 0.4, 0.3], 1.2)
curve(g, [(10, -0.6), (12.5, -1.9)], [0.45, 0.3], 1.0); curve(g, [(20, -0.4), (22.5, 1.9)], [0.42, 0.28], 1.0)
put("fire", "Crack", g, MAGMA, 5)
g = Geo()
for x, y in ((9.0, 7.6), (24.0, 6.4), (17.0, -5.6), (31.0, 4.4)): ball(g, x, y + fire_mid(x), 0.8, 0.4, 6)
put("fire", "Embers", g, EMBER, 5, True)
g = Geo(); spike(g, -0.6, 2.4, 60, 6.6, 1.5, 1.2); spike(g, -0.6, -2.4, -52, 5.4, 1.4, 1.1)
curve(g, [(-1.2, -4.0), (-1.2, 0), (-1.2, 4.0)], [1.5, 1.8, 1.5], 0.0, 6); put("fire", "Guard", g, SCORCH, 4)
g = Geo(); curve(g, [(-2.2, 0), (-6.5, 0), (-10.5, 0)], [1.35, 1.45, 1.35]); put("fire", "Grip", g, CHAR, 1, True)
g = Geo(); spike(g, -10.8, 0, 180, 3.2, 1.6, 1.4); put("fire", "Pommel", g, SCORCH, 2)
g = Geo(); ball(g, -1.2, 0, 1.15, 1.6, 6); put("fire", "Core", g, EMBER, 5, True)

# ---------- Wind: a slender saber that curves up like a gust, a feathered vane sweeping off its spine ----------
# ---------- and swept-back wing guards; pale jade steel with a thin glowing edge. ----------
JADE = toon("Jade", "Horn", [(48, 84, 92), (104, 164, 164), (184, 230, 218), (244, 255, 250)])
GALE = toon("Gale", "Claw", [(130, 255, 205)] * 3)
FEATHER = toon("Feather", "Horn", [(56, 92, 100), (120, 184, 176), (204, 244, 232), (250, 255, 252)])
WRAP = toon("Wrap", "Horn", [(30, 58, 64), (56, 110, 110), (96, 170, 156), (150, 220, 200)])
L = 40.0
wind_mid = lambda x: 4.2 * (x / L) ** 2
wind_w = lambda x: 1.9 * (1 - (x / L) ** 2.2) + 0.05


def vane(x):
    """Feathered wing off the spine near the guard: rises fast, then trails out in two feather steps."""
    if x < 1 or x > 17: return 0.0
    rise = min(1.0, (x - 1) / 2.5)
    fall = (17 - x) / 14
    notch = 0.45 if 7.0 < x < 8.4 or 12.0 < x < 13.2 else 1.0
    return 5.0 * rise * fall ** 0.8 * notch


g = Geo(); slab(g, steps(0, L, 120), lambda x: wind_mid(x) + wind_w(x) + vane(x), lambda x: wind_mid(x) - wind_w(x),
                lambda x: wind_mid(x) + vane(x) * 0.35, lambda x: 0.75 * (1 - x / L) + 0.05)
put("wind", "Blade", g, JADE, 3)
g = Geo(); curve(g, [(x, wind_mid(x) - wind_w(x) * 0.45) for x in steps(2, 35, 12)], [0.5] * 12 + [0.25], 0.8)
put("wind", "Edge", g, GALE, 5)
g = Geo()
# Swept-back wings: the upper one long and curling, the lower one short.
curve(g, [(0.2, 1.0), (-1.2, 4.0), (-3.8, 6.6), (-7.0, 7.6)], [1.3, 1.1, 0.8, 0.15])
curve(g, [(0.2, -1.0), (-1.0, -3.4), (-3.2, -4.8), (-5.4, -5.0)], [1.2, 1.0, 0.7, 0.15])
curve(g, [(0.0, -2.2), (0.0, 0), (0.0, 2.2)], [1.2, 1.4, 1.2]); put("wind", "Guard", g, FEATHER, 4, True)
g = Geo(); curve(g, [(-1.2, 0), (-5, 0), (-9.5, 0)], [1.0, 1.05, 1.0]); put("wind", "Grip", g, WRAP, 1, True)
g = Geo(); curve(g, [(-9.5, 0), (-11.6, 1.4), (-12.6, 0), (-11.6, -1.4), (-10.2, -1.0)], [0.8, 0.7, 0.65, 0.6, 0.4])
put("wind", "Pommel", g, FEATHER, 2, True)

# ---------- Lightning: the blade is a bolt -- a zig-zag spine with forked prongs breaking off it, ----------
# ---------- asymmetric, dark storm-steel split by branching glowing veins. ----------
STORM = toon("Storm", "Horn", [(34, 30, 62), (70, 64, 118), (124, 116, 190), (198, 194, 246)])
VOLT = toon("Volt", "Claw", [(255, 236, 110)] * 3)
ARC = toon("ArcVein", "Claw", [(246, 250, 255)] * 3)
GILD = toon("Gild", "Horn", [(60, 42, 30), (130, 96, 40), (206, 162, 60), (255, 230, 140)])
BIND = toon("Bind", "Horn", [(20, 18, 32), (40, 36, 62), (70, 64, 104), (110, 104, 156)])
L = 38.0
KX, KY = (0, 7, 13, 21, 27, 33, L), (0, 2.8, -1.6, 2.4, -1.2, 0.9, 0.4)    # the bolt's knees
bolt_mid = lambda x: lerp(KX, KY, x)
bolt_w = lambda x: 2.7 * (1 - (x / L) ** 1.5) + 0.05
g = Geo(); slab(g, steps(0, L, 140), lambda x: bolt_mid(x) + bolt_w(x), lambda x: bolt_mid(x) - bolt_w(x) * 0.8, bolt_mid,
                lambda x: 1.0 * (1 - x / L) + 0.05)
put("lightning", "Blade", g, STORM, 3)
g = Geo()   # forks break off the knees, alternating sides and leaning to the point
spike(g, 6.5, bolt_mid(6.5) + 2.0, 48, 7.0, 1.2, 0.8); spike(g, 13, bolt_mid(13) - 1.8, -42, 6.0, 1.1, 0.7)
spike(g, 20.5, bolt_mid(20.5) + 1.6, 40, 5.0, 1.0, 0.6); spike(g, 2.5, bolt_mid(2.5) - 2.2, -65, 4.0, 1.0, 0.7)
spike(g, 26.5, bolt_mid(26.5) - 1.2, -35, 3.4, 0.8, 0.5)
put("lightning", "Forks", g, STORM, 6)
g = Geo(); curve(g, [(x, bolt_mid(x)) for x in (0.5, 7, 13, 21, 27, 32)], [0.6, 0.58, 0.55, 0.5, 0.42, 0.3], 1.1)
curve(g, [(7, bolt_mid(7)), (10.0, bolt_mid(7) + 4.4)], [0.45, 0.25], 0.9)
curve(g, [(13, bolt_mid(13)), (16.0, bolt_mid(13) - 3.8)], [0.42, 0.25], 0.9)
curve(g, [(21, bolt_mid(21)), (23.0, bolt_mid(21) + 2.2)], [0.38, 0.22], 0.9)
put("lightning", "Veins", g, VOLT, 5)
g = Geo(); ball(g, 1.2, 0.2, 0.7, 1.5, 6); put("lightning", "Spark", g, ARC, 5, True)
g = Geo()   # asymmetric guard: a long prong thrown forward on one side, a stub on the other
spike(g, -0.8, 1.4, 70, 6.0, 1.2, 1.0); spike(g, -0.8, -1.4, -120, 2.6, 1.1, 0.9)
curve(g, [(-1.0, -2.4), (-1.0, 0), (-1.0, 2.4)], [1.3, 1.5, 1.3]); put("lightning", "Guard", g, GILD, 4)
g = Geo(); curve(g, [(-2.0, 0), (-6, 0.4), (-10, -0.2)], [1.1, 1.15, 1.1]); put("lightning", "Grip", g, BIND, 1, True)
g = Geo(); spike(g, -10.2, -0.2, 160, 3.4, 1.3, 1.1); put("lightning", "Pommel", g, GILD, 2)

# ---------- Ice: a crystal forged into a blade -- flat facets, shards growing off it in layers, ----------
# ---------- a glowing frozen core, and a guard that is a cluster of crystals. ----------
FROST = toon("Frost", "Horn", [(58, 96, 156), (112, 172, 222), (186, 228, 250), (244, 252, 255)])
RIME = toon("Rime", "Horn", [(72, 120, 176), (138, 198, 238), (210, 242, 255), (252, 255, 255)])
CORE = toon("FrostCore", "Claw", [(176, 242, 255)] * 3)
DEEP = toon("DeepIce", "Horn", [(30, 44, 86), (54, 84, 140), (92, 134, 190), (140, 184, 226)])
L = 39.0
TX, TT, TB = (0, 7, 14, 21, 28, 34, L), (3.0, 4.4, 3.0, 3.6, 2.0, 1.2, 0.0), (-3.0, -2.4, -3.8, -2.2, -2.6, -0.8, 0.0)   # few stations: flat facets
g = Geo(); slab(g, TX, lambda x: lerp(TX, TT, x), lambda x: lerp(TX, TB, x), lambda x: 0.0, lambda x: 1.3 * (1 - x / L) + 0.05)
put("ice", "Blade", g, FROST, 3)
g = Geo()   # layered shards off both edges, biggest near the guard
spike(g, 3.0, 3.2, 62, 7.6, 1.5, 1.0); spike(g, 6.0, 4.0, 38, 5.2, 1.1, 0.8); spike(g, 12.5, -3.4, -48, 6.4, 1.3, 0.9)
spike(g, 20.0, 3.4, 34, 4.8, 1.0, 0.7); spike(g, 26.0, -2.4, -30, 3.8, 0.9, 0.6); spike(g, 8.5, -2.6, -70, 3.4, 0.9, 0.7)
put("ice", "Shards", g, RIME, 6)
g = Geo(); slab(g, steps(1.0, 31.0, 6), lambda x: 0.75 * (1 - x / 34), lambda x: -0.75 * (1 - x / 34), lambda x: 0.0, lambda x: 1.45 * (1 - x / 34))
put("ice", "Core", g, CORE, 5)
g = Geo()
for ang, length in ((95, 4.6), (-95, 4.6), (135, 3.0), (-135, 3.0), (70, 2.6), (-70, 2.6)):
    spike(g, -0.8, 0.0, ang, length, 1.1, 1.0)
put("ice", "Guard", g, RIME, 4)
g = Geo(); curve(g, [(-1.8, 0), (-6, 0), (-10, 0)], [1.1, 1.1, 1.1]); put("ice", "Grip", g, DEEP, 1, True)
g = Geo(); spike(g, -10.2, 0, 180, 2.8, 1.5, 1.4); spike(g, -10.2, 0, 0, 1.0, 1.5, 1.4); put("ice", "Pommel", g, RIME, 2)


def turn(sword, ang, tilt):
    """Turn the sword ang degrees in the camera plane and tip it so `tilt` of its length still shows."""
    phi = math.acos(tilt)
    local = Matrix.Rotation(math.radians(ang), 4, "Z") @ Matrix.Rotation(-phi, 4, "Y")
    PIVOT[sword].matrix_world = Matrix.Translation(MID) @ BASIS.to_4x4() @ local @ BASIS.to_4x4().transposed()


# ---------- render ----------
if RAW != "-":
    sc.render.resolution_x = sc.render.resolution_y = CELL * 4; sc.camera.data.ortho_scale = ORTHO * CELL / 128
    for sword in ONLY:
        out = os.path.join(RAW, sword); os.makedirs(out, exist_ok=True)
        for s, obs in swords.items():
            for ob in obs: ob.hide_render = s != sword
        for ai in range(ANGLES):
            for ti, tilt in enumerate(TILTS):
                turn(sword, 360.0 * ai / ANGLES, tilt); bpy.context.view_layer.update()
                for ids in (False, True):
                    sc.view_layers[0].material_override = bpy.data.materials["ES_ID"] if ids else None
                    sc.eevee.taa_render_samples = 1 if ids else 8; sc.render.filter_size = 0.0 if ids else 1.0
                    sc.render.filepath = os.path.join(out, f"a{ai:02d}_t{ti}" + ("_id.png" if ids else ".png"))
                    bpy.ops.render.render(write_still=True)
    sc.view_layers[0].material_override = None
# Saved laid out side by side, flat, for looking at in the editor.
sc.camera.data.ortho_scale = ORTHO; sc.render.resolution_x = sc.render.resolution_y = 512
for i, s in enumerate(("fire", "wind", "lightning", "ice")):
    PIVOT[s].matrix_world = Matrix.Translation(MID + UP * U * (30 - 20 * i) + RIGHT * U * -10)
    for ob in swords[s]: ob.hide_render = ob.hide_viewport = False
if OUT != "-":
    bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
