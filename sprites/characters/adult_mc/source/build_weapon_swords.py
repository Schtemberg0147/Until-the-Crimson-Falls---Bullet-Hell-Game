"""Model Frey's three swords (one per primary weapon) and render each at every angle and tilt it can be held at.

Same base as vfx/source/build_weapons.py: the Rift Hound file only lends its camera, lights and toon materials.
Each sword lies in the camera plane pointing right with its guard on the pivot, and is turned about the pivot
(ANGLES steps in the plane) and tipped toward the camera (TILTS, the share of its length still showing).
weapon_sprites.py pixelizes the raw 4x renders and fits them into Frey's frames.

usage: blender -b rift_hound.blend -P build_weapon_swords.py -- <out.blend> <raw_dir|-> [sword_dawnblade,...]
"""
import math, os, sys
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "mobs", "source"))
from mob_parts import Geo, add, claim, toon

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, RAW = ARGS[0], ARGS[1]
ONLY = ARGS[2].split(",") if len(ARGS) > 2 else None   # default: every sword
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


WEAPONS = ("sword_dawnblade", "sword_cinderfang", "sword_veilrapier")
PIVOT = {}
for s in WEAPONS:
    e = bpy.data.objects.new(f"ES_{s}_Pivot", None); sc.collection.objects.link(e); PIVOT[s] = e

# Object-ID groups for the pixel pass: 1 grip, 2 pommel, 3 blade, 4 guard, 5 glow, 6 blade details.
# Glow parts are one flat grey: weapon_sprites.py turns them into key pixels that the game tints to the element.
GLOWKEY = toon("GlowKey", "Claw", [(180, 180, 180)] * 3)
SILVER = toon("Silver", "Horn", [(70, 78, 102), (150, 160, 184), (214, 222, 238), (252, 252, 255)])
GOLD = toon("Gold", "Horn", [(84, 56, 24), (168, 120, 40), (230, 186, 80), (255, 236, 160)])
LEATHER = toon("Leather", "Horn", [(34, 22, 22), (66, 42, 36), (104, 70, 56), (146, 104, 84)])
IRON = toon("Iron", "Horn", [(26, 24, 28), (58, 54, 60), (100, 94, 98), (150, 142, 140)])
BRONZE = toon("Bronze", "Horn", [(60, 30, 18), (120, 66, 32), (184, 112, 56), (236, 170, 100)])
VEIL = toon("VeilSteel", "Horn", [(60, 58, 90), (132, 128, 172), (200, 198, 232), (246, 244, 255)])
NIGHT = toon("Night", "Horn", [(22, 18, 34), (44, 36, 66), (74, 62, 104), (112, 98, 150)])

# ---------- Dawnblade: a seraphic longsword -- straight silver blade with a glowing fuller, ----------
# ---------- feathered gold wings for a guard and a glowing gem where they meet. ----------
K = "sword_dawnblade"; L = 38.0
dawn_w = lambda x: 2.5 if x < L - 9 else 2.5 * (L - x) / 9 + 0.05     # parallel edges, then a long point
g = Geo(); slab(g, steps(0, L, 60), dawn_w, lambda x: -dawn_w(x), lambda x: 0.0, lambda x: 0.9 * (1 - x / L) + 0.05)
put(K, "Blade", g, SILVER, 3)
g = Geo(); curve(g, [(x, 0) for x in steps(2, 27, 6)], [0.6] * 6 + [0.3], 0.9); put(K, "Fuller", g, GLOWKEY, 5)
g = Geo()   # three feathers a side, opening forward like wings
for sg in (1, -1):
    for x, y, ang, ln in ((-0.4, 1.4, 55, 6.2), (-0.9, 2.0, 80, 7.0), (-1.4, 2.4, 105, 5.4)):
        spike(g, x, y * sg, ang * sg, ln, 1.0, 0.7)
curve(g, [(-0.8, -3.0), (-0.8, 0), (-0.8, 3.0)], [1.2, 1.4, 1.2]); put(K, "Guard", g, GOLD, 4)
g = Geo(); ball(g, -0.8, 0, 1.1, 1.5, 6); put(K, "Gem", g, GLOWKEY, 5, True)
g = Geo(); curve(g, [(-2.0, 0), (-6, 0), (-10, 0)], [1.1, 1.15, 1.1]); put(K, "Grip", g, LEATHER, 1, True)
g = Geo(); ball(g, -11.2, 0, 1.6, 0, 8); put(K, "Pommel", g, GOLD, 2, True)

# ---------- Cinderfang: a heavy serrated falchion -- dark iron, a saw-toothed spine, a bellied edge ----------
# ---------- hooking up into a fang point, a glowing vein through it and a blocky bronze guard. ----------
K = "sword_cinderfang"; L = 35.0
BX, BY = (0, 8, 18, 26, 31, L), (-2.6, -3.6, -4.6, -4.8, -3.4, 1.4)    # the bellied edge, rising into the point
SX, SY = (0, 26, 31, L), (2.6, 2.6, 2.8, 1.4)                            # the spine


def saw(x):
    """Teeth along the spine: each rises slowly toward the point and breaks off sharply."""
    return 1.5 * (((x - 2) / 3.2) % 1.0) if 2 < x < 27 else 0.0


cin_mid = lambda x: (lerp(SX, SY, x) + lerp(BX, BY, x)) / 2
g = Geo(); slab(g, steps(0, L, 140), lambda x: lerp(SX, SY, x) + saw(x), lambda x: lerp(BX, BY, x), cin_mid,
                lambda x: 1.3 * (1 - x / L) + 0.1)
put(K, "Blade", g, IRON, 3)
g = Geo(); slab(g, steps(2, 27, 100), lambda x: lerp(SX, SY, x) + saw(x), lambda x: lerp(SX, SY, x) - 0.5, lambda x: lerp(SX, SY, x) + 0.2, lambda x: 0.5)
put(K, "Teeth", g, BRONZE, 6)
vein = [(1.5, 0.0), (6, 0.8), (11, -0.6), (16, 0.6), (21, -0.5), (26, 0.5), (30, 0.4)]
g = Geo(); curve(g, [(x, y + cin_mid(x)) for x, y in vein], [0.62, 0.62, 0.58, 0.54, 0.5, 0.42, 0.3], 1.3); put(K, "Vein", g, GLOWKEY, 5)
g = Geo(); curve(g, [(-1.0, -4.6), (-1.0, 0), (-1.0, 4.0)], [1.8, 2.0, 1.8]); spike(g, -1.0, -4.6, -60, 3.0, 1.2, 1.0)
put(K, "Guard", g, BRONZE, 4)
g = Geo(); curve(g, [(-2.4, 0), (-6.5, 0), (-10.5, 0)], [1.5, 1.6, 1.5]); put(K, "Grip", g, LEATHER, 1, True)
g = Geo(); spike(g, -10.8, 0, 180, 3.0, 1.8, 1.5); put(K, "Pommel", g, BRONZE, 2)

# ---------- Veil Rapier: a long needle of pale violet steel with a swept hilt -- knuckle bow, ----------
# ---------- curled quillons and a cup -- a glowing ricasso and a gem in the pommel. ----------
K = "sword_veilrapier"; L = 43.0
rap_w = lambda x: (1.05 - 0.35 * x / L) if x < L - 4 else 0.68 * (L - x) / 4 + 0.05
g = Geo(); slab(g, steps(0, L, 50), rap_w, lambda x: -rap_w(x), lambda x: 0.0, lambda x: 0.55); put(K, "Blade", g, VEIL, 3)
g = Geo(); curve(g, [(1.0, 0), (6, 0), (11, 0)], [0.6, 0.55, 0.35], 0.6); put(K, "Ricasso", g, GLOWKEY, 5)
g = Geo()
curve(g, [(0.5, -1.2), (-1.5, -4.6), (-5.5, -5.6), (-9.5, -3.4), (-11.0, -1.0)], [0.55] * 5)        # knuckle bow
curve(g, [(-0.6, -3.6), (-0.6, 0), (-0.6, 3.6), (-1.8, 5.2), (-3.2, 4.9)], [0.6, 0.85, 0.6, 0.5, 0.35])   # quillons
ball(g, -0.4, 0, 1.9, -0.3, 8)                                                                    # cup
put(K, "Guard", g, SILVER, 4, True)
g = Geo(); curve(g, [(-2.0, 0), (-6, 0), (-10, 0)], [0.95, 1.0, 0.95]); put(K, "Grip", g, NIGHT, 1, True)
g = Geo(); ball(g, -11.2, 0, 1.3, 0, 8); put(K, "Pommel", g, SILVER, 2, True)
g = Geo(); ball(g, -11.2, 0, 0.7, 1.0, 6); put(K, "Gem", g, GLOWKEY, 5, True)


def turn(sword, ang, tilt):
    """Turn the sword ang degrees in the camera plane and tip it so `tilt` of its length still shows."""
    phi = math.acos(tilt)
    local = Matrix.Rotation(math.radians(ang), 4, "Z") @ Matrix.Rotation(-phi, 4, "Y")
    PIVOT[sword].matrix_world = Matrix.Translation(MID) @ BASIS.to_4x4() @ local @ BASIS.to_4x4().transposed()


# ---------- render ----------
if RAW != "-":
    sc.render.resolution_x = sc.render.resolution_y = CELL * 4; sc.camera.data.ortho_scale = ORTHO * CELL / 128
    for sword in ONLY or WEAPONS:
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
for i, s in enumerate(WEAPONS):
    PIVOT[s].matrix_world = Matrix.Translation(MID + UP * U * (30 - 20 * i) + RIGHT * U * -10)
    for ob in swords[s]: ob.hide_render = ob.hide_viewport = False
if OUT != "-":
    bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
