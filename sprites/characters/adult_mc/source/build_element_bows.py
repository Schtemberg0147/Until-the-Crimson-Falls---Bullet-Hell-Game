"""Model Frey's four elemental bows and render each at every angle, tilt and bend it can be held at.

The bow pairs with build_element_swords.py and shares its setup: Rift Hound camera, lights and toon materials.
It lies in the camera plane with its tips on the y axis, the string line through the pivot, the limbs bowing out
toward +x. It is turned about the pivot (ANGLES), tipped about its belly axis so `tilt` of the tip-to-tip length
shows (TILTS), and bent relaxed or drawn (BENDS). There is no string: Frey's own stays in her frames, so a pulled
string still meets the tips. element_swords.py pixelizes the raw 4x renders and fits them into her frames.

usage: blender -b rift_hound.blend -P build_element_bows.py -- <out.blend> <raw_dir|-> [fire,wind,...]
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
BENDS = {"relaxed": (26.5, 3.6), "drawn": (26.0, 6.2)}  # half the tip-to-tip length, how far the grip stands out: Frey's own bow
CELL = 96
if os.environ.get("ES_PREVIEW"): ANGLES, TILTS = 1, (1.0,)

sc = bpy.context.scene; rig = claim("RH_", "EB_")
rig.animation_data_clear(); rig.location = (0, 0, 0)
for o in list(bpy.data.objects):
    if o.type in ("MESH", "EMPTY"): bpy.data.objects.remove(o)
V = Vector
CAM = sc.camera.matrix_world.to_3x3(); RIGHT, UP, TO_CAM = (CAM @ V(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
BASIS = Matrix((RIGHT, UP, TO_CAM)).transposed()
MID = V((0, 0, 0.80))
ORTHO = sc.camera.data.ortho_scale
U = ORTHO / 128


def P(x, y, z=0.0): return (RIGHT * x + UP * y + TO_CAM * z) * U


def ribbon(geo, pts, widths, thick):
    """Flat limb along a path of (x, y) points: edges either side in the plane, a ridge front and back."""
    rings = []
    for i, ((x, y), w) in enumerate(zip(pts, widths)):
        (x0, y0), (x1, y1) = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        l = math.hypot(x1 - x0, y1 - y0) or 1.0; nx, ny = -(y1 - y0) / l, (x1 - x0) / l
        t = thick * (0.4 + 0.6 * w / max(widths))
        rings.append([P(x + nx * w, y + ny * w), P(x, y, t), P(x - nx * w, y - ny * w), P(x, y, -t)])
    geo.rings(rings)


def spike(geo, x, y, ang, length, w, th, z=0.0):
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


def arc(R, D, s):
    """Point on the bowed limb at s in [-1, 1] (tip to tip): the grip D out from the string, the tips on it."""
    return D * (1 - s * s), R * s


bows, PIVOT = {}, {}


def put(key, name, geo, mat, group, smooth=False):
    ob = add(f"{key}_{name}", geo, mat, group, None, smooth); ob.parent = PIVOT[key]
    bows.setdefault(key, []).append(ob)


def mirror(fn):
    """Build both limbs from one: fn(sign) draws the limb toward y * sign."""
    for sg in (1, -1): fn(sg)


# Materials: the swords' palettes, so the bow and sword of one element read as a set.
BASALT = toon("Basalt", "Horn", [(34, 14, 16), (78, 28, 24), (132, 46, 30), (196, 92, 50)])
SCORCH = toon("Scorch", "Horn", [(120, 30, 20), (206, 66, 30), (250, 128, 48), (255, 200, 110)])
MAGMA = toon("Magma", "Claw", [(255, 150, 60)] * 3)
EMBER = toon("Ember", "Claw", [(255, 214, 120)] * 3)
CHAR = toon("Char", "Horn", [(24, 12, 14), (48, 20, 20), (78, 30, 26), (112, 46, 36)])
JADE = toon("Jade", "Horn", [(48, 84, 92), (104, 164, 164), (184, 230, 218), (244, 255, 250)])
FEATHER = toon("Feather", "Horn", [(56, 92, 100), (120, 184, 176), (204, 244, 232), (250, 255, 252)])
GALE = toon("Gale", "Claw", [(130, 255, 205)] * 3)
WRAP = toon("Wrap", "Horn", [(30, 58, 64), (56, 110, 110), (96, 170, 156), (150, 220, 200)])
STORM = toon("Storm", "Horn", [(34, 30, 62), (70, 64, 118), (124, 116, 190), (198, 194, 246)])
VOLT = toon("Volt", "Claw", [(255, 236, 110)] * 3)
GILD = toon("Gild", "Horn", [(60, 42, 30), (130, 96, 40), (206, 162, 60), (255, 230, 140)])
BIND = toon("Bind", "Horn", [(20, 18, 32), (40, 36, 62), (70, 64, 104), (110, 104, 156)])
FROST = toon("Frost", "Horn", [(58, 96, 156), (112, 172, 222), (186, 228, 250), (244, 252, 255)])
RIME = toon("Rime", "Horn", [(72, 120, 176), (138, 198, 238), (210, 242, 255), (252, 255, 255)])
CORE = toon("FrostCore", "Claw", [(176, 242, 255)] * 3)
DEEP = toon("DeepIce", "Horn", [(30, 44, 86), (54, 84, 140), (92, 134, 190), (140, 184, 226)])

# Object-ID groups for the pixel pass: 1 grip, 2 tips, 3 limbs, 4 limb details, 5 glow.
for bend, (R, D) in BENDS.items():
    S = steps(0, 1, 16)

    # ---------- Fire: a basalt recurve, flame tongues licking off the back of the limbs, ----------
    # ---------- magma down the middle, the tips flaring into flame horns. ----------
    key = f"fire_{bend}"; PIVOT[key] = bpy.data.objects.new(f"EB_{key}_Pivot", None); sc.collection.objects.link(PIVOT[key])
    def fire(sg):
        pts = [arc(R, D, s * sg) for s in S]
        g = Geo(); ribbon(g, pts, [2.6 - 1.3 * s for s in S], 1.1); put(key, f"Limb{sg}", g, BASALT, 3)
        g = Geo()   # tongues off the back, leaning toward the tip
        for s in (0.18, 0.38, 0.58, 0.78):
            x, y = arc(R, D, s * sg); spike(g, x + 1.8, y, 30 * sg, 5.6 - 2.4 * s, 1.5, 0.9)
        put(key, f"Tongues{sg}", g, SCORCH, 4)
        g = Geo(); curve(g, [arc(R, D - 0.2, s * sg) for s in steps(0.08, 0.8, 8)], [0.42] * 8 + [0.25], 1.1); put(key, f"Vein{sg}", g, MAGMA, 5)
        x, y = arc(R, D, sg)
        g = Geo(); spike(g, x, y, 90 * sg + 50 * sg, 6.4, 1.7, 1.1); spike(g, x, y, 90 * sg - 25 * sg, 4.2, 1.3, 0.9); put(key, f"Horn{sg}", g, SCORCH, 2)
    mirror(fire)
    g = Geo(); curve(g, [(D + 0.2, -3.6), (D + 0.8, 0), (D + 0.2, 3.6)], [1.6, 1.8, 1.6]); put(key, "Grip", g, CHAR, 1, True)
    g = Geo(); ball(g, D + 1.6, 0, 1.2, 1.2, 6); put(key, "Ember", g, EMBER, 5, True)

    # ---------- Wind: long limbs shaped like a bird's wings -- stepped feather vanes along the back, ----------
    # ---------- a thin glowing line down each, the tips sweeping back into points. ----------
    key = f"wind_{bend}"; PIVOT[key] = bpy.data.objects.new(f"EB_{key}_Pivot", None); sc.collection.objects.link(PIVOT[key])
    def wind(sg):
        pts = [arc(R + 1.5, D, s * sg) for s in S]
        g = Geo(); ribbon(g, pts, [1.6 - 0.9 * s for s in S], 0.8); put(key, f"Limb{sg}", g, JADE, 3)
        g = Geo()   # feathers: each a blade off the back of the limb, the outer ones longer, swept toward the tip
        for k, s in enumerate((0.12, 0.26, 0.4, 0.54, 0.68, 0.82)):    # a wing: primaries grow toward the tip
            x, y = arc(R + 1.5, D, s * sg); spike(g, x + 0.8, y, (55 - 7 * k) * sg, 3.4 + 1.1 * k - 0.25 * k * k, 1.3, 0.5)
        put(key, f"Feathers{sg}", g, FEATHER, 4)
        g = Geo(); curve(g, [arc(R + 1.5, D - 0.4, s * sg) for s in steps(0.1, 0.92, 8)], [0.45] * 8 + [0.2], 0.7); put(key, f"Edge{sg}", g, GALE, 5)
        x, y = arc(R + 1.5, D, sg)
        g = Geo(); spike(g, x, y, (90 + 70) * sg, 4.6, 1.1, 0.6); put(key, f"Tip{sg}", g, FEATHER, 2)
    mirror(wind)
    g = Geo(); curve(g, [(D + 0.2, -3.4), (D + 0.6, 0), (D + 0.2, 3.4)], [1.25, 1.35, 1.25]); put(key, "Grip", g, WRAP, 1, True)

    # ---------- Lightning: each limb a bolt -- three straight runs with sharp kinks, ----------
    # ---------- forked tips, storm steel split by a glowing vein. Asymmetric: the upper limb kinks harder. ----------
    key = f"lightning_{bend}"; PIVOT[key] = bpy.data.objects.new(f"EB_{key}_Pivot", None); sc.collection.objects.link(PIVOT[key])
    def lightning(sg):
        kick = 2.4 if sg > 0 else 1.6
        knees = [(0.0, 0.0), (0.34, kick), (0.62, -kick * 0.8), (1.0, 0.0)]
        pts = []
        for (s0, k0), (s1, k1) in zip(knees, knees[1:]):
            for s in steps(s0, s1, 4)[:-1]:
                t = (s - s0) / (s1 - s0); x, y = arc(R, D, s * sg); pts.append((x + k0 + (k1 - k0) * t, y))
        pts.append(arc(R, D, sg))
        g = Geo(); ribbon(g, pts, [2.5 - 1.3 * abs(y) / R for _, y in pts], 1.1); put(key, f"Limb{sg}", g, STORM, 3)
        g = Geo(); curve(g, pts[1:-1], [0.4] * (len(pts) - 2), 1.1); put(key, f"Vein{sg}", g, VOLT, 5)
        g = Geo()   # a fork thrown off each knee, outward
        for i in (4, 8):
            x, y = pts[i]; spike(g, x + 1.0, y, (35 if i == 4 else 60) * sg, 6.0 if i == 4 else 4.6, 1.2, 0.6)
        put(key, f"Forks{sg}", g, STORM, 4)
        x, y = arc(R, D, sg)
        g = Geo(); spike(g, x, y, (90 + 25) * sg, 4.0, 1.0, 0.7); spike(g, x, y, (90 - 35) * sg, 3.0, 0.9, 0.6); put(key, f"Tip{sg}", g, GILD, 2)
    mirror(lightning)
    g = Geo(); curve(g, [(D + 0.2, -3.4), (D + 0.8, 0.3), (D + 0.2, 3.4)], [1.4, 1.55, 1.4]); put(key, "Grip", g, BIND, 1, True)
    g = Geo(); spike(g, D + 1.4, 0, 0, 2.6, 1.3, 0.9); put(key, "Spur", g, GILD, 2)

    # ---------- Ice: limbs of flat crystal facets, shards jutting off them in layers, ----------
    # ---------- a frozen glowing core, long crystal spikes for tips. ----------
    key = f"ice_{bend}"; PIVOT[key] = bpy.data.objects.new(f"EB_{key}_Pivot", None); sc.collection.objects.link(PIVOT[key])
    def ice(sg):
        pts = [arc(R, D, s * sg) for s in (0, 0.3, 0.6, 0.85, 1.0)]       # few stations: straight facets
        g = Geo(); ribbon(g, pts, [2.9, 2.5, 2.0, 1.3, 0.4], 1.3); put(key, f"Limb{sg}", g, FROST, 3)
        g = Geo(); curve(g, [arc(R, D - 0.1, s * sg) for s in (0.05, 0.3, 0.6, 0.8)], [0.6, 0.55, 0.45, 0.3], 1.2); put(key, f"Core{sg}", g, CORE, 5)
        g = Geo()
        for s, ang, ln in ((0.15, 30, 6.8), (0.3, 58, 4.4), (0.5, 38, 5.8), (0.72, 24, 4.6)):
            x, y = arc(R, D, s * sg); spike(g, x + 1.4, y, ang * sg, ln, 1.4, 0.9)
        x, y = arc(R, D, 0.4 * sg); spike(g, x - 1.0, y, (180 - 30) * sg if sg > 0 else -150, 2.4, 0.8, 0.6)
        put(key, f"Shards{sg}", g, RIME, 4)
        x, y = arc(R, D, sg)
        g = Geo(); spike(g, x, y, (90 + 30) * sg, 5.4, 1.2, 0.9); put(key, f"Tip{sg}", g, RIME, 2)
    mirror(ice)
    g = Geo(); curve(g, [(D + 0.2, -3.6), (D + 0.8, 0), (D + 0.2, 3.6)], [1.5, 1.6, 1.5]); put(key, "Grip", g, DEEP, 1, True)
    g = Geo(); spike(g, D + 1.4, 0, 0, 2.8, 1.4, 1.1); spike(g, D + 1.4, 0, 180, 1.0, 1.4, 1.1); put(key, "Crystal", g, RIME, 2)


def turn(key, ang, tilt):
    phi = math.acos(tilt)
    local = Matrix.Rotation(math.radians(ang), 4, "Z") @ Matrix.Rotation(phi, 4, "X")
    PIVOT[key].matrix_world = Matrix.Translation(MID) @ BASIS.to_4x4() @ local @ BASIS.to_4x4().transposed()


if RAW != "-":
    sc.render.resolution_x = sc.render.resolution_y = CELL * 4; sc.camera.data.ortho_scale = ORTHO * CELL / 128
    for el in ONLY:
        out = os.path.join(RAW, el); os.makedirs(out, exist_ok=True)
        for bend in BENDS:
            key = f"{el}_{bend}"
            for k, obs in bows.items():
                for ob in obs: ob.hide_render = k != key
            for ai in range(ANGLES):
                for ti, tilt in enumerate(TILTS):
                    turn(key, 360.0 * ai / ANGLES, tilt); bpy.context.view_layer.update()
                    for ids in (False, True):
                        sc.view_layers[0].material_override = bpy.data.materials["EB_ID"] if ids else None
                        sc.eevee.taa_render_samples = 1 if ids else 8; sc.render.filter_size = 0.0 if ids else 1.0
                        sc.render.filepath = os.path.join(out, f"{bend}_a{ai:02d}_t{ti}" + ("_id.png" if ids else ".png"))
                        bpy.ops.render.render(write_still=True)
    sc.view_layers[0].material_override = None
sc.camera.data.ortho_scale = ORTHO; sc.render.resolution_x = sc.render.resolution_y = 512
for i, el in enumerate(("fire", "wind", "lightning", "ice")):        # saved relaxed, side by side
    for j, bend in enumerate(BENDS):
        PIVOT[f"{el}_{bend}"].matrix_world = Matrix.Translation(MID + RIGHT * U * (-45 + 26 * i) + TO_CAM * U * (-60 * j))
if OUT != "-":
    bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
