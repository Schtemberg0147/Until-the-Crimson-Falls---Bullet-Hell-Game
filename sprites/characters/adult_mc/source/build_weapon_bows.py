"""Model Frey's three bows (one per secondary weapon) and render each at every angle, tilt and bend it can be held at.

The bow pairs with build_weapon_swords.py and shares its setup: Rift Hound camera, lights and toon materials.
It lies in the camera plane with its tips on the y axis, the string line through the pivot, the limbs bowing out
toward +x. It is turned about the pivot (ANGLES), tipped about its belly axis so `tilt` of the tip-to-tip length
shows (TILTS), and bent relaxed or drawn (BENDS). There is no string: Frey's own stays in her frames, so a pulled
string still meets the tips. weapon_sprites.py pixelizes the raw 4x renders and fits them into her frames.

usage: blender -b rift_hound.blend -P build_weapon_bows.py -- <out.blend> <raw_dir|-> [bow_galerecurve,...]
"""
import math, os, sys
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "mobs", "source"))
from mob_parts import Geo, add, claim, toon

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, RAW = ARGS[0], ARGS[1]
ONLY = ARGS[2].split(",") if len(ARGS) > 2 else None   # default: every bow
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


WEAPONS = ("bow_galerecurve", "bow_obsidianwarbow", "bow_splitbow")
# Glow parts are one flat grey: weapon_sprites.py turns them into key pixels that the game tints to the element.
GLOWKEY = toon("GlowKey", "Claw", [(180, 180, 180)] * 3)
SILVER = toon("Silver", "Horn", [(70, 78, 102), (150, 160, 184), (214, 222, 238), (252, 252, 255)])
BIRCH = toon("Birch", "Horn", [(82, 60, 40), (156, 120, 80), (212, 182, 132), (246, 230, 190)])
MOSS = toon("MossWrap", "Horn", [(28, 44, 40), (52, 84, 72), (90, 130, 108), (140, 180, 150)])
OBSIDIAN = toon("Obsidian", "Horn", [(14, 12, 20), (34, 30, 46), (66, 60, 86), (120, 112, 150)])
IRON = toon("Iron", "Horn", [(26, 24, 28), (58, 54, 60), (100, 94, 98), (150, 142, 140)])
LEATHER = toon("Leather", "Horn", [(34, 22, 22), (66, 42, 36), (104, 70, 56), (146, 104, 84)])
DARKWOOD = toon("Darkwood", "Horn", [(30, 20, 18), (64, 42, 32), (104, 72, 52), (150, 110, 80)])
BRASS = toon("Brass", "Horn", [(84, 56, 24), (168, 120, 40), (230, 186, 80), (255, 236, 160)])

# Object-ID groups for the pixel pass: 1 grip, 2 tips, 3 limbs, 4 limb details, 5 glow.
for bend, (R, D) in BENDS.items():
    S = steps(0, 1, 16)

    # ---------- Gale Recurve: slim birch limbs whose tips curl forward, a glowing inlay ----------
    # ---------- down each, silver tip caps, a moss-wrapped grip with an arrow rest. ----------
    key = f"bow_galerecurve_{bend}"; PIVOT[key] = bpy.data.objects.new(f"EB_{key}_Pivot", None); sc.collection.objects.link(PIVOT[key])
    def gale(sg):
        pts = [arc(R, D, s * sg) for s in S]
        x, y = pts[-1]; pts += [(x + 1.4, y + 1.6 * sg), (x + 3.0, y + 2.2 * sg)]    # the recurve
        g = Geo(); ribbon(g, pts, [2.0 - 1.1 * s for s in S] + [0.8, 0.45], 0.9); put(key, f"Limb{sg}", g, BIRCH, 3)
        g = Geo(); curve(g, [arc(R, D - 0.3, s * sg) for s in steps(0.12, 0.75, 8)], [0.42] * 8 + [0.25], 0.9); put(key, f"Inlay{sg}", g, GLOWKEY, 5)
        g = Geo(); spike(g, *pts[-1], 30 * sg, 1.8, 0.8, 0.6); put(key, f"Cap{sg}", g, SILVER, 2)
    mirror(gale)
    g = Geo(); curve(g, [(D + 0.2, -3.4), (D + 0.6, 0), (D + 0.2, 3.4)], [1.3, 1.4, 1.3]); put(key, "Grip", g, MOSS, 1, True)
    g = Geo(); spike(g, D + 1.0, 0.8, 0, 1.6, 0.8, 0.6); put(key, "Rest", g, SILVER, 4)

    # ---------- Obsidian Warbow: long, thick black glass limbs with shards off their backs, ----------
    # ---------- iron bands and caps, glowing cracks through the glass. ----------
    key = f"bow_obsidianwarbow_{bend}"; PIVOT[key] = bpy.data.objects.new(f"EB_{key}_Pivot", None); sc.collection.objects.link(PIVOT[key])
    def warbow(sg):
        pts = [arc(R + 1.0, D, s * sg) for s in S]
        g = Geo(); ribbon(g, pts, [3.2 - 1.6 * s for s in S], 1.4); put(key, f"Limb{sg}", g, OBSIDIAN, 3)
        g = Geo()
        for s in (0.25, 0.5, 0.75):
            x, y = arc(R + 1.0, D, s * sg); spike(g, x + 2.4, y, 20 * sg, 3.8 - 1.6 * s, 1.6, 1.0)
        put(key, f"Shards{sg}", g, OBSIDIAN, 4)
        g = Geo()
        for s in (0.38, 0.62):
            x, y = arc(R + 1.0, D, s * sg); curve(g, [(x - 2.8, y), (x + 2.8, y)], [0.6, 0.6])
        put(key, f"Bands{sg}", g, IRON, 4)
        crack = [(arc(R + 1.0, D, s * sg)[0] + j, arc(R + 1.0, D, s * sg)[1]) for s, j in zip(steps(0.1, 0.85, 6), (0, 0.6, -0.5, 0.5, -0.4, 0.3, 0))]
        g = Geo(); curve(g, crack, [0.45] * 6 + [0.25], 1.4); put(key, f"Crack{sg}", g, GLOWKEY, 5)
        x, y = arc(R + 1.0, D, sg)
        g = Geo(); spike(g, x, y, (90 + 20) * sg, 4.0, 1.4, 1.0); put(key, f"Tip{sg}", g, IRON, 2)
    mirror(warbow)
    g = Geo(); curve(g, [(D + 0.2, -4.0), (D + 1.0, 0), (D + 0.2, 4.0)], [1.8, 1.9, 1.8]); put(key, "Grip", g, LEATHER, 1, True)
    g = Geo(); spike(g, D + 1.8, 0, 0, 2.6, 1.4, 1.0); put(key, "Spur", g, IRON, 2)

    # ---------- Splitbow: dark wood limbs that fork near the tips into three prongs a side, ----------
    # ---------- one per string, brass prongs and a glowing sight orb at the grip. ----------
    key = f"bow_splitbow_{bend}"; PIVOT[key] = bpy.data.objects.new(f"EB_{key}_Pivot", None); sc.collection.objects.link(PIVOT[key])
    def split(sg):
        pts = [arc(R, D, s * sg) for s in S]
        g = Geo(); ribbon(g, pts, [2.4 - 1.2 * s for s in S], 1.0); put(key, f"Limb{sg}", g, DARKWOOD, 3)
        g = Geo()
        for off in (2.6, 5.0):     # the extra prongs branch forward off the limb
            prong = [(arc(R, D, s * sg)[0] + off * ((s - 0.55) / 0.45) ** 0.8, arc(R, D, s * sg)[1]) for s in steps(0.55, 1.0, 6)]
            curve(g, prong, [0.9, 0.85, 0.75, 0.65, 0.55, 0.45, 0.35])
        put(key, f"Prongs{sg}", g, BRASS, 4)
        g = Geo()
        for off in (0.0, 2.6, 5.0):
            x, y = arc(R, D, sg); spike(g, x + off, y, 90 * sg, 1.6, 0.6, 0.5)
        put(key, f"Tips{sg}", g, BRASS, 2)
        g = Geo(); curve(g, [arc(R, D - 0.2, s * sg) for s in steps(0.1, 0.5, 5)], [0.4] * 5 + [0.25], 1.0); put(key, f"Inlay{sg}", g, GLOWKEY, 5)
    mirror(split)
    g = Geo(); curve(g, [(D + 0.2, -3.6), (D + 0.8, 0), (D + 0.2, 3.6)], [1.5, 1.6, 1.5]); put(key, "Grip", g, LEATHER, 1, True)
    g = Geo(); ball(g, D + 2.0, 0, 1.3, 1.2, 6); put(key, "Sight", g, GLOWKEY, 5, True)


def turn(key, ang, tilt):
    phi = math.acos(tilt)
    local = Matrix.Rotation(math.radians(ang), 4, "Z") @ Matrix.Rotation(phi, 4, "X")
    PIVOT[key].matrix_world = Matrix.Translation(MID) @ BASIS.to_4x4() @ local @ BASIS.to_4x4().transposed()


if RAW != "-":
    sc.render.resolution_x = sc.render.resolution_y = CELL * 4; sc.camera.data.ortho_scale = ORTHO * CELL / 128
    for el in ONLY or WEAPONS:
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
for i, el in enumerate(WEAPONS):        # saved relaxed, side by side
    for j, bend in enumerate(BENDS):
        PIVOT[f"{el}_{bend}"].matrix_world = Matrix.Translation(MID + RIGHT * U * (-45 + 26 * i) + TO_CAM * U * (-60 * j))
if OUT != "-":
    bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
