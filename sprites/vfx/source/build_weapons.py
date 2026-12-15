"""Model and render the sword, bow, greatsword and the three XP shard tiers.

Uses the Rift Hound file only for its camera, lights and toon materials. weapons_pixelize.py finishes the raw 4x renders.
The weapons lie flat in the camera plane pointing right (+x in Godot), because the player's WeaponPivot turns them to aim.

usage: blender -b rift_hound.blend -P build_weapons.py -- <out.blend> <raw_dir>
"""
import math, os, sys
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "mobs", "source"))
from mob_parts import Geo, add, claim, toon

OUT, RAW = sys.argv[sys.argv.index("--") + 1:]
sc = bpy.context.scene; rig = claim("RH_", "WP_")
rig.animation_data_clear(); rig.location = (0, 0, 0)
for o in list(bpy.data.objects):
    if o.type in ("MESH", "EMPTY"): bpy.data.objects.remove(o)
tau = math.tau
V = Vector
CAM = sc.camera.matrix_world.to_3x3(); RIGHT, UP, TO_CAM = (CAM @ V(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
MID = V((0, 0, 0.80))                                    # the middle of the camera's view
ORTHO = sc.camera.data.ortho_scale                       # 128 px cell at 512 px
U = ORTHO / 128                                          # one sprite pixel in Blender units

STEEL = toon("Steel", "Horn", [(38, 42, 60), (92, 100, 128), (168, 176, 200), (236, 240, 250)])
GOLD = toon("Gold", "Horn", [(72, 44, 26), (142, 96, 40), (214, 164, 72), (255, 236, 168)])
LEATHER = toon("Leather", "Horn", [(34, 14, 20), (70, 26, 34), (112, 42, 50), (160, 74, 74)])
RUBY = toon("Ruby", "Horn", [(70, 8, 24), (150, 20, 46), (226, 52, 78), (255, 180, 190)])
IVORY = toon("Ivory", "Horn", [(84, 64, 50), (168, 140, 104), (222, 202, 160), (252, 244, 220)])
STRING = toon("String", "Claw", [(214, 206, 226)] * 3)
OBSIDIAN = toon("Obsidian", "Horn", [(16, 14, 24), (34, 30, 46), (62, 56, 80), (110, 102, 136)])
SPECTRAL = toon("Spectral", "Horn", [(110, 18, 42), (196, 46, 82), (255, 91, 122), (255, 196, 208)])
AURA = toon("Aura", "Claw", [(255, 210, 220)] * 3)
SHARD = {"small": [(28, 150, 160), (56, 219, 224), (140, 240, 244), (210, 255, 255)],    # xp_gem.gd's tier colours, kept bright to read on the dark floor
         "medium": [(190, 124, 30), (245, 184, 56), (255, 222, 130), (255, 248, 210)],
         "large": [(190, 34, 70), (250, 56, 92), (255, 140, 120), (255, 222, 110)]}
shots, cells = {}, {}


def put(shot, name, geo, mat, group, smooth=False):
    shots.setdefault(shot, []).append(add(f"{shot}_{name}", geo, mat, group, None, smooth))


def P(x, y, z=0.0):
    """Point in sprite pixels: x right, y up, z towards the camera."""
    return MID + (RIGHT * x + UP * y + TO_CAM * z) * U


def blade(geo, xs, widths, thick):
    """Diamond cross-section blade along x."""
    geo.rings([[P(x, w), P(x, 0, thick), P(x, -w), P(x, 0, -thick)] for x, w in zip(xs, widths)])


def bar(geo, x0, x1, ys, widths, thick, sweep=0.0):
    """Crossguard along y between x0 and x1; sweep bends its ends towards the point."""
    rings = []
    for y, w in zip(ys, widths):
        bend = sweep * (y / max(abs(v) for v in ys)) ** 2; mid = (x0 + x1) / 2 + bend
        rings.append([P(mid - w, y), P(mid, y, thick), P(mid + w, y), P(mid, y, -thick)])
    geo.rings(rings)


def ball(geo, x, y, r, z=0.0, seg=8):
    """Ball made of rings in the camera plane."""
    geo.rings([[P(x + r * math.sin(a) * math.cos(tau * k / seg), y + r * math.sin(a) * math.sin(tau * k / seg), z + r * math.cos(a)) for k in range(seg)]
               for a in (0.15, 0.6, 1.2, math.pi / 2, 1.95, 2.55, math.pi - 0.15)])


def rod(geo, x0, x1, r, y=0.0, z=0.0, seg=8):
    geo.tube([P(x0, y, z), P((x0 + x1) / 2, y, z), P(x1, y, z)], [r * U] * 3, seg)


# ---------- sword, 64 px: 1 grip, 2 pommel, 3 blade, 4 guard, 5 gem ----------
cells["sword"] = 64
g = Geo(); blade(g, (-10, 6, 18, 23, 26.5), (3.0, 2.8, 2.5, 1.6, 0.05), 1.0); put("sword", "Blade", g, STEEL, 3)
g = Geo(); rod(g, -22, -11, 1.6); put("sword", "Grip", g, LEATHER, 1, True)
g = Geo(); ball(g, -24, 0, 2.4); put("sword", "Pommel", g, GOLD, 2, True)
g = Geo(); bar(g, -12, -9, (-7.5, -6.5, 0, 6.5, 7.5), (0.6, 1.5, 1.6, 1.5, 0.6), 1.5, 1.5); put("sword", "Guard", g, GOLD, 4)
g = Geo(); ball(g, -10.5, 0, 1.3, 1.6, 6); put("sword", "Gem", g, RUBY, 5, True)

# ---------- bow, 64 px: 1 string, 2 limbs, 3 grip, 4 tips ----------
cells["bow"] = 64
n = 16; ss = [-1 + 2 * i / n for i in range(n + 1)]
limb = [P(10 * (1 - s * s) - 5 + 2.2 * max(0, abs(s) - 0.8) / 0.2, 23 * s) for s in ss]     # the tips curl a little forwards
g = Geo(); g.tube(limb, [(1.0 + 1.1 * (1 - abs(s)) ** 0.7) * U for s in ss], 6); put("bow", "Limbs", g, IVORY, 2, True)
g = Geo(); g.tube([P(-3.2, 22.4, -0.6), P(-3.6, 0, -0.6), P(-3.2, -22.4, -0.6)], [0.65 * U] * 3, 5); put("bow", "String", g, STRING, 1)
g = Geo(); g.tube([P(10 * (1 - s * s) - 5, 23 * s, 0.2) for s in (-0.16, -0.08, 0, 0.08, 0.16)], [2.7 * U] * 5, 8); put("bow", "Grip", g, LEATHER, 3, True)
g = Geo(); ball(g, -2.8, 22.8, 1.7); ball(g, -2.8, -22.8, 1.7); put("bow", "Tips", g, GOLD, 4, True)

# ---------- greatsword, 128 px: Kyle's spectral claymore. 1 grip, 2 pommel, 3 blade, 4 guard, 5 fuller glow, 6 gems ----------
cells["greatsword"] = 128
g = Geo(); blade(g, (-28, 20, 44, 52, 57, 60), (7.0, 6.6, 6.0, 4.2, 2.0, 0.05), 1.6); put("greatsword", "Blade", g, SPECTRAL, 3)
g = Geo(); g.tube([P(x, 0, 1.4) for x in (-26, 0, 30, 46)], [r * U for r in (1.1, 1.1, 0.9, 0.05)], 6); put("greatsword", "Fuller", g, AURA, 5)
g = Geo(); rod(g, -52, -32, 2.4); put("greatsword", "Grip", g, LEATHER, 1, True)
g = Geo(); ball(g, -55, 0, 3.8); put("greatsword", "Pommel", g, OBSIDIAN, 2, True)
g = Geo(); bar(g, -35, -29, (-16, -14, -7, 0, 7, 14, 16), (0.8, 2.0, 2.6, 3.0, 2.6, 2.0, 0.8), 2.2, 4.0); put("greatsword", "Guard", g, OBSIDIAN, 4)
g = Geo(); ball(g, -32, 0, 2.4, 2.4, 6); ball(g, -55, 0, 1.6, 3.6, 6); put("greatsword", "Gems", g, AURA, 6, True)

# ---------- XP shards, 32 px each: an upright crystal seen from the game camera. 1 shard ----------
for tier, bands in SHARD.items():
    shot = f"shard_{tier}"; cells[shot] = 32; mat = toon(f"Shard_{tier}", "Horn", bands)
    h = 8.5 * U / math.cos(math.pi / 4); r = 5.0 * U; c = MID; z = V((0, 0, 1))
    ring = lambda height, rad, turn=0.0: [c + z * height + V((math.cos(tau * (k + turn) / 6), math.sin(tau * (k + turn) / 6), 0)) * rad for k in range(6)]
    g = Geo(); g.rings([ring(-h, 0.0005), ring(-h * 0.15, r, 0.5), ring(h * 0.25, r * 0.92, 0.5), ring(h, 0.0005)]); put(shot, "Shard", g, mat, 1)

# ---------- render ----------
os.makedirs(RAW, exist_ok=True)
for shot, size in cells.items():
    sc.render.resolution_x = sc.render.resolution_y = size * 4; sc.camera.data.ortho_scale = ORTHO * size / 128
    for s, obs in shots.items():
        for ob in obs: ob.hide_render = s != shot
    for ids in (False, True):
        sc.view_layers[0].material_override = bpy.data.materials["WP_ID"] if ids else None
        sc.eevee.taa_render_samples = 1 if ids else 8; sc.render.filter_size = 0.0 if ids else 1.0
        sc.render.filepath = os.path.join(RAW, shot + ("_id.png" if ids else ".png")); bpy.ops.render.render(write_still=True)
sc.view_layers[0].material_override = None; sc.camera.data.ortho_scale = ORTHO; sc.render.resolution_x = sc.render.resolution_y = 512
for s, obs in shots.items():                             # opens on the sword
    for ob in obs: ob.hide_viewport = ob.hide_render = s != "sword"
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
