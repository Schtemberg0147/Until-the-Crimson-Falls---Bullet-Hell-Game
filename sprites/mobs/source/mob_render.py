"""Raw 4x colour and object-ID renders of a mob rig's baked idle and walk; mob_pixelize.py finishes them.

usage: blender -b <mob>.blend -P mob_render.py -- <raw_dir> <dirs, e.g. N,NE>
"""
import json, math, os, sys
import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

RAW, DIRS = sys.argv[sys.argv.index("--") + 1:]
TURN = {"N": 180, "NE": 135, "E": 90, "SE": 45, "S": 0, "SW": -45, "W": -90, "NW": -135}
sc = bpy.context.scene; O = bpy.data.objects
# Frames of the rig's action; a build script can store its own list on the scene.
ANIMS = json.loads(sc["anims"]) if "anims" in sc else {"idle": range(1, 7), "walk": range(11, 19)}
P = sc.camera.name[:3]; rig = O[P + "Rig"]
TO_CAM = sc.camera.matrix_world.to_3x3() @ Vector((0, 0, 1))


def eye(name):
    """Cell position (0-1, y down) and how much the eye faces the camera."""
    p = O[name].matrix_world.translation; v = world_to_camera_view(sc, sc.camera, p)
    return v.x, 1 - v.y, (p - O[P + "HeadCenter"].matrix_world.translation).normalized().dot(TO_CAM)


def shoot(path, ids):
    sc.view_layers[0].material_override = bpy.data.materials[P + "ID"] if ids else None
    sc.eevee.taa_render_samples = 1 if ids else 8; sc.render.filter_size = 0.0 if ids else 1.0
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)


eyes = {}
for d in DIRS.split(","):
    rig.rotation_euler.z = math.radians(TURN[d])
    for anim, frames in ANIMS.items():
        for i, f in enumerate(frames):
            sc.frame_set(f)
            key = f"{anim}_{d.lower()}_{i}"; path = os.path.join(RAW, key)
            eyes[key] = [eye(P + n) for n in ("EyeLoc.L", "EyeLoc.R", "Sigil", "Mouth") if P + n in O]
            shoot(path + ".png", False); shoot(path + "_id.png", True)
json.dump(eyes, open(os.path.join(RAW, f"eyes_{DIRS.replace(',', '_')}.json"), "w"))
