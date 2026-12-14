"""Build briar_stalker.blend from the Rift Hound rig: same body, camera, lights and idle/walk action, with the
ruby back blades and horns replaced by emerald shards, thorny vines and briar horns.

usage: blender -b rift_hound.blend -P build_briar_stalker.py -- <out.blend>
"""
import math, os, random, sys
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "source"))
from mob_parts import Geo, add, claim, rest_verts, surface, toon

OUT = sys.argv[sys.argv.index("--") + 1]
VINE, SHARD = 6, 14     # object-ID groups, shared with mob_pixelize.py
P = "BS_"
rig = claim("RH_", P)
O, BONES = bpy.data.objects, rig.data.bones
rng = random.Random(7)


# ---------- materials ----------
BRIAR = toon("Briar", "Horn", [(26, 24, 24), (56, 52, 40), (88, 86, 58), (124, 124, 84)])
THORN = toon("Thorn", "Claw", [(58, 48, 42), (112, 98, 72), (164, 150, 112)])
EMERALD = toon("Emerald", "Ruby", [(8, 132, 100), (32, 216, 148), (176, 255, 218)])


# ---------- rest-pose helpers: all geometry below is in the rig's rest space ----------
def thorn(geo, p, d, length, radius):
    """Hooked thorn: leans upward towards its tip."""
    geo.tube([p - d * radius, p + d * length * 0.5, p + d * length + Vector((0, 0, length * 0.18))],
             [radius, radius * 0.62, 0.001], 6)


# ---------- briars ----------
def vine(name, bone, skin, a, b, turns, phase, r, spike, every=4):
    """Vine wound around the a-b axis, resting on the given surface, with a thorn every few steps."""
    a, b = Vector(a), Vector(b); axis = (b - a).normalized()
    u = axis.orthogonal().normalized(); w = axis.cross(u)
    path, n = [], max(12, int(26 * turns))
    for i in range(n + 1):
        t = i / n; ang = phase + math.tau * turns * t
        out = u * math.cos(ang) + w * math.sin(ang); c = a.lerp(b, t)
        hit = skin.ray_cast(c + out * 0.5, -out, 0.5)[0]
        if hit: path.append((hit + out * r * 0.5, out))
    assert len(path) > 6, f"{name}: the vine misses the body"
    pts = [p for p, _ in path]
    pts = [pts[0]] + [(pts[i - 1] + pts[i] * 2 + pts[i + 1]) / 4 for i in range(1, len(pts) - 1)] + [pts[-1]]
    last = len(pts) - 1
    stem, thorns = Geo(), Geo()
    stem.tube(pts, [r * (0.45 if i in (0, last) else 1.0) for i in range(last + 1)], 8)
    for i in range(2, last, every):
        along = (pts[i + 1] - pts[i - 1]).normalized() * rng.choice((-0.45, 0.45))
        thorn(thorns, pts[i], (path[i][1] + along).normalized(), spike * rng.uniform(0.8, 1.2), r * 0.95)
    add(name, stem, BRIAR, VINE, bone, True); add(name + "_Thorns", thorns, THORN, VINE, bone, True)


torso = surface("Barrel", "Withers", "Loin", "BackPlate0", "BackPlate1")
croup = surface("Croup", "BackPlate2")
neck = surface("Neck")
vine("Briar_Chest", "Chest", torso, (0, -0.27, 0.86), (0, 0.15, 0.85), 1.9, 0.4, 0.019, 0.085)
vine("Briar_Chest2", "Chest", torso, (0, 0.14, 0.85), (0, -0.24, 0.86), 1.3, 2.6, 0.016, 0.075)
vine("Briar_Hips", "Hips", croup, (0, 0.24, 0.84), (0, 0.46, 0.84), 1.4, 1.2, 0.018, 0.080)
vine("Briar_Neck", "Neck", neck, BONES["Neck"].head_local, BONES["Neck"].tail_local, 1.4, 0.0, 0.016, 0.075)
vine("Briar_Tail", "Tail.01", surface("Tail1"), BONES["Tail.01"].head_local, BONES["Tail.01"].tail_local, 1.5, 0.8, 0.013, 0.060)
for s, phase in (("L", 0.5), ("R", 3.4)):
    for leg, parts in (("FThigh", ("FThigh", "ShoulderPlate")), ("FShin", ("FShin",)), ("RThigh", ("RThigh", "Haunch")), ("RShin", ("RShin",))):
        b = BONES[f"{leg}.{s}"]; thick = leg.endswith("Thigh")
        vine(f"Briar_{leg}{s}", b.name, surface(*[x + s for x in parts]), b.head_local.lerp(b.tail_local, 0.30 if thick else 0.12),
             b.head_local.lerp(b.tail_local, 0.92), 1.3, phase, 0.015 if thick else 0.012, 0.065 if thick else 0.052, 5)

# Thorns down the whip of the tail.
g = Geo(); a, b = BONES["Tail.02"].head_local, BONES["Tail.02"].tail_local
for i, t in enumerate((0.15, 0.35, 0.55, 0.75)):
    side = Vector((0.8 if i % 2 else -0.8, 0.35, 0.6)).normalized()
    thorn(g, a.lerp(b, t), side, 0.075 - 0.030 * t, 0.015)
add("Tail_Thorns", g, THORN, VINE, "Tail.02", True)

# Briar horns grow where the hound's horns were.
skull = rest_verts(O[P + "Cranium"]); skull = sum(skull, Vector()) / len(skull)
for s, x in (("L", 1), ("R", -1)):
    v = sorted(rest_verts(O[P + "Horn" + s]), key=lambda p: (p - skull).length)
    root, tip = sum(v[:10], Vector()) / 10, sum(v[-10:], Vector()) / 10
    tip += Vector((0.06 * x, 0.0, 0.07))
    pts = [root, root.lerp(tip, 0.35) + Vector((0.035 * x, 0, 0.025)), root.lerp(tip, 0.7) + Vector((0.005 * x, 0, 0.0)), tip]
    stem, thorns = Geo(), Geo()
    stem.tube(pts, [0.026, 0.021, 0.015, 0.002], 8)
    for q, d, l in ((pts[1], (0.75 * x, 0.1, 0.8), 0.085), (pts[2], (-0.35 * x, 0.2, 1.0), 0.075), (pts[2], (0.9 * x, 0.5, 0.1), 0.060)):
        thorn(thorns, q, Vector(d).normalized(), l, 0.014)
    add("BriarHorn" + s, stem, BRIAR, VINE, "Head", True); add("BriarHorn_Thorns" + s, thorns, THORN, VINE, "Head", True)


# ---------- emerald shards ----------
def shard(geo, base, d, length, width):
    """Five-sided crystal sunk into the body, widest past its middle, with an off-centre point."""
    d = d.normalized(); lean = d.orthogonal().normalized() * width * 0.35
    geo.tube([base - d * 0.035, base + d * length * 0.55, base + d * length + lean], [width * 0.65, width, 0.0015], 5)


def drop(skin, origin, d):
    hit = skin.ray_cast(Vector(origin), Vector(d).normalized(), 1.5)[0]
    assert hit, f"no surface under shard at {origin}"
    return hit


for bone, skin, rows in (("Chest", torso, ((-0.22, 0.25, 0.034), (-0.09, 0.35, 0.044), (0.06, 0.31, 0.041))),
                         ("Hips", croup, ((0.27, 0.27, 0.039), (0.39, 0.19, 0.031)))):
    g = Geo()
    for y, length, width in rows:
        shard(g, drop(skin, (0, y, 1.6), (0, 0, -1)), Vector((0, 0.55, 0.85)), length, width)
        for x in (-1, 1):
            shard(g, drop(skin, (0.065 * x, y + 0.03, 1.6), (0, 0, -1)), Vector((0.62 * x, 0.45, 0.75)), length * rng.uniform(0.48, 0.62), width * 0.75)
    add("Shards_" + bone, g, EMERALD, SHARD, bone, False)
for s, x in (("L", 1), ("R", -1)):
    for leg, plate, spots in (("FThigh", "ShoulderPlate", ((0.02, -0.04, 0.17, 0.030), (0.06, -0.11, 0.11, 0.024))),
                              ("RThigh", "Haunch", ((0.0, -0.06, 0.15, 0.027),))):
        skin = surface(plate + s, leg + s); h = BONES[f"{leg}.{s}"].head_local; g = Geo()
        for dy, dz, length, width in spots:
            shard(g, drop(skin, (0.7 * x, h.y + dy, h.z + dz), (-x, 0, 0)), Vector((0.8 * x, 0.6, 0.75)), length, width)
        add(f"Shards_{leg}{s}", g, EMERALD, SHARD, f"{leg}.{s}", False)

for n in ("Spine0", "Spine1", "Spine2", "HornL", "HornR"): bpy.data.objects.remove(O[P + n])
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
