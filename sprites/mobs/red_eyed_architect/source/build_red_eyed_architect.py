"""Build red_eyed_architect.blend from the villain rig: same body, camera, lights, idle (two lines) and walk, under a
tall mantle of obsidian blades. The villain's third eye, hanging sleeves and long hair are gone; mob_pixelize.py paints the eyes crimson.

usage: blender -b villain.blend -P build_red_eyed_architect.py -- <out.blend>
"""
import math, os, sys
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "source"))
from mob_parts import Geo, add, bake, big_boss_layout, claim, surface, toon

OUT = sys.argv[sys.argv.index("--") + 1]
MANTLE, SILVER, GLOWING = 16, 8, 14     # object-ID groups, shared with mob_pixelize.py
sc = bpy.context.scene; O = bpy.data.objects

bake("vl_pose.py", {"idle": 1, "conjure": 11, "walk": 21})
for n in ("ThirdEyeGem", "HairBack", "HangSleeveL", "HangSleeveR", "HangCuffL", "HangCuffR", "HangCuffTrimL", "HangCuffTrimR"):
    O.remove(O["VL_" + n])
claim("VL_", "RA_")
O["RA_Brooch"].color[0] = SILVER / 16.0     # keeps its ruby colour but not the glow, so the eyes stay the brightest thing
OBSIDIAN = toon("Obsidian", "Silver", [(10, 9, 18), (25, 22, 40), (54, 48, 86), (172, 166, 216)])
SEAM = toon("Seam", "Ruby", [(176, 14, 40), (236, 36, 60), (255, 104, 116)])
COAT = toon("Over2", "Over", [(12, 11, 20), (28, 25, 44), (58, 52, 88)])
O["RA_Overcoat"].data.materials[0] = COAT


def blade(geo, base, tip, side, width, thick, belly=0.4):
    """Obsidian slab with a ridge down each face, widest at belly and ending in a point."""
    d = (tip - base).normalized(); side = (side - d * side.dot(d)).normalized(); n = d.cross(side)
    geo.rings([[p + side * width * w, p + n * thick * w, p - side * width * w, p - n * thick * w]
               for p, w in ((base, 0.80), (base.lerp(tip, belly), 1.0), (tip, 0.015))])


# Fan of blades standing behind the head: (degrees from the spine, tip height, half width)
g, seams = Geo(), Geo()
for deg, height, width in ((0, 2.04, 0.080), (27, 1.88, 0.072), (54, 1.80, 0.070), (80, 1.60, 0.062), (104, 1.48, 0.050)):
    for s in ((1,) if deg == 0 else (1, -1)):
        a = math.radians(deg * s); out = Vector((math.sin(a), math.cos(a), 0))
        base = Vector((0.185 * out.x, 0.03 + 0.160 * out.y, 1.32)); tip = Vector((0.34 * out.x, 0.03 + 0.31 * out.y, height))
        blade(g, base, tip, Vector((out.y, -out.x, 0)), width, 0.024)
        if deg < 40:                                # crimson seams on the outer faces only, behind the head
            seams.tube([base.lerp(tip, t) + out * 0.026 * w for t, w in ((0.14, 0.9), (0.40, 1.0), (0.74, 0.6))], [0.010, 0.010, 0.004], 6)
# Three stepped spires on each shoulder.
for x in (1, -1):
    for base, tip, width in (((0.20, 0.03, 1.31), (0.49, 0.07, 1.80), 0.085), ((0.23, 0.02, 1.29), (0.57, 0.03, 1.55), 0.080), ((0.24, 0.00, 1.25), (0.53, -0.01, 1.29), 0.070)):
        blade(g, Vector((base[0] * x, *base[1:])), Vector((tip[0] * x, *tip[1:])), Vector((0, 1, 0)), width, 0.030)
add("Mantle", g, OBSIDIAN, MANTLE, "Chest", False); add("MantleSeams", seams, SEAM, GLOWING, "Chest", True)

# Long plates hanging over the overcoat, each moving with the cloak bone under it.
coat = surface("Overcoat")


def plate(geo, start, d, top, bottom, side, width):
    """Plate lying on the coat between two heights, found by looking along d from outside."""
    ends = []
    for z in (top, bottom):
        hit = coat.ray_cast(Vector((*start, z)), d, 2.0)[0]
        assert hit, f"no coat under the plate at {start}, {z}"
        ends.append(hit - d * 0.028)
    blade(geo, ends[0], ends[1], side, width, 0.020, 0.25)


g = Geo()
for x, bottom, width in ((-0.16, 0.80, 0.070), (0.0, 0.66, 0.080), (0.16, 0.80, 0.070)):
    plate(g, (x, 1.0), Vector((0, -1, 0)), 1.22, bottom, Vector((1, 0, 0)), width)
add("MantleBack", g, OBSIDIAN, MANTLE, "Cloak.B.01", False)
for s, x in (("L", 1), ("R", -1)):
    g = Geo(); plate(g, (x, 0.05), Vector((-x, 0, 0)), 1.18, 0.72, Vector((0, 1, 0)), 0.075)
    add("MantleSide" + s, g, OBSIDIAN, MANTLE, f"Cloak.{s}.01", False)

big_boss_layout(sc)
sc.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
