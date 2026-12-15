"""Shared Blender helpers for the mini-boss build scripts: new materials and meshes on an existing mob rig."""
import json, math
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

P, rig = "", None


def claim(old, new):
    """Rename everything in the open rig from prefix old to new; returns the rig."""
    global P, rig
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.cameras, bpy.data.lights,
                 bpy.data.armatures, bpy.data.actions, bpy.data.worlds, bpy.data.scenes):
        for x in list(coll):
            if x.name.startswith(old): x.name = new + x.name[len(old):]
    P, rig = new, bpy.data.objects[new + "Rig"]
    return rig


def lin(c):
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def toon(name, src, bands):
    """Copy of a rig material (same light response) with other colours, dark to light."""
    m = bpy.data.materials[P + src].copy(); m.name = P + name
    e = next(n for n in m.node_tree.nodes if n.type == "VALTORGB").color_ramp.elements
    if len(e) != len(bands):
        while len(e) < len(bands): e.new(0.95)
        while len(e) > len(bands): e.remove(e[-1])
        for x, at in zip(e, (0.0, 0.2, 0.55) if len(bands) == 3 else (0.0, 0.18, 0.45, 0.82)): x.position = at
    for x, c in zip(e, bands): x.color = (*[lin(v) for v in c], 1.0)
    return m


def bone_rest(bone):
    b = rig.data.bones[bone]
    return b.matrix_local @ Matrix.Translation((0, b.length, 0))


def rest_verts(ob):
    m = (bone_rest(ob.parent_bone) if ob.parent_type == "BONE" else Matrix()) @ ob.matrix_parent_inverse @ ob.matrix_basis
    return [m @ v.co for v in ob.data.vertices]


def surface(*names):
    """Ray-castable skin of the named parts in the rig's rest space."""
    v, f = [], []
    for n in names:
        ob = bpy.data.objects[P + n]; first = len(v); v += rest_verts(ob)
        f += [[first + i for i in p.vertices] for p in ob.data.polygons]
    return BVHTree.FromPolygons(v, f)


def bake(text, anims, each=None):
    """Key a rig's own pose script into an action: anims maps an 8-frame pose loop to its first action frame.

    Call it before claim(), because the script looks its objects up by name. each(rig, f, frame) can key extra objects.
    """
    script = bpy.data.texts[text]; ns = {}
    exec(compile(script.as_string(), text, "exec"), ns)
    for anim, first in anims.items():
        for f in range(8):
            ns["pose"](anim, f, 0); ns["arm"].keyframe_insert("location", frame=first + f)
            for pb in ns["arm"].pose.bones:
                pb.rotation_mode = "QUATERNION"
                pb.keyframe_insert("rotation_quaternion", frame=first + f); pb.keyframe_insert("location", frame=first + f)
            if each: each(ns["arm"], f, first + f)
    bpy.data.texts.remove(script)                    # baked, and about to point at names that no longer exist


def big_boss_layout(sc):
    """Frames and cells shared by the two big bosses: a two-line idle, a walk, and 256 px cells at the usual scale."""
    sc["anims"] = json.dumps({"idle": [*range(1, 9), *range(11, 19)], "walk": [*range(21, 29)]})
    sc.render.resolution_x = sc.render.resolution_y = 1024; sc.camera.data.ortho_scale *= 2


class Geo:
    def __init__(self): self.v, self.f = [], []

    def rings(self, rings):
        """Skin a list of equal-length vertex rings, closed at both ends."""
        first, seg = len(self.v), len(rings[0])
        for r in rings: self.v += r
        for i in range(len(rings) - 1):
            for k in range(seg):
                n = (k + 1) % seg
                self.f.append((first + i * seg + k, first + i * seg + n, first + (i + 1) * seg + n, first + (i + 1) * seg + k))
        self.f.append(tuple(reversed(range(first, first + seg))))
        self.f.append(tuple(range(len(self.v) - seg, len(self.v))))

    def tube(self, pts, radii, seg):
        """Tapered tube through pts."""
        rings, a = [], None
        for i, (p, r) in enumerate(zip(pts, radii)):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = t.orthogonal() if a is None else a - t * a.dot(t)      # carried along, so the tube never twists
            a = a.normalized(); b = t.cross(a)
            rings.append([p + (a * math.cos(math.tau * k / seg) + b * math.sin(math.tau * k / seg)) * r for k in range(seg)])
        self.rings(rings)


def add(name, geo, mat, group, bone, smooth):
    """New object in an object-ID group. Geometry is in the rig's rest space; bone None follows the rig itself."""
    me = bpy.data.meshes.new(P + name); me.from_pydata([tuple(v) for v in geo.v], [], geo.f)
    me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons)); me.materials.append(mat)
    ob = bpy.data.objects.new(P + name, me); ob.color = (group / 16.0, 0.2, 0.2, 1.0)
    bpy.context.scene.collection.objects.link(ob); ob.parent = rig
    if bone:
        ob.parent_type, ob.parent_bone = "BONE", bone
        ob.matrix_parent_inverse = bone_rest(bone).inverted()
    return ob
