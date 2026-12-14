"""Raw prop renders -> finished sprites in props/, and their scenes in visuals/.

usage: python props_pixelize.py <raw_dir>
"""
import os, sys
from pathlib import Path

import numpy as np
from PIL import Image

SPRITES = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(SPRITES / "mobs" / "source"))
from pixel_art import OUTLINE, finish, priorities

RAW = sys.argv[1]
CRYSTALS = {g: g for g in range(5, 14)}              # group numbers already run back to front


def cell(shot, prio, glowing, outline, tint): return finish(os.path.join(RAW, shot), priorities(prio), glowing, outline, tint)


def save(path, img):
    Image.fromarray(img).save(SPRITES / "props" / path, optimize=True)


def scene(name, node, offset, anims):
    """anims: (animation, texture path in props/, cell size, frames, fps)"""
    textures, atlases, entries = [], [], []
    for anim, path, size, count, fps in anims:
        textures.append(f'[ext_resource type="Texture2D" path="res://sprites/props/{path}" id="{anim}"]')
        frames = []
        for i in range(count):
            atlases.append(f'[sub_resource type="AtlasTexture" id="{anim}_{i}"]\natlas = ExtResource("{anim}")\nregion = Rect2({i * size}, 0, {size}, {size})\n')
            frames.append(f'{{\n"duration": 1.0,\n"texture": SubResource("{anim}_{i}")\n}}')
        entries.append(f'{{\n"frames": [{", ".join(frames)}],\n"loop": true,\n"name": &"{anim}",\n"speed": {fps}\n}}')
    first = anims[0][0]
    (SPRITES / "visuals" / f"{name}_visual.tscn").write_text("\n".join([
        "[gd_scene format=3]\n", *textures, "", *atlases,
        '[sub_resource type="SpriteFrames" id="frames"]', f"animations = [{', '.join(entries)}]\n",
        f'[node name="{node}" type="Node2D"]\n', '[node name="Sprite" type="AnimatedSprite2D" parent="."]', "texture_filter = 1",
        'sprite_frames = SubResource("frames")', f'animation = &"{first}"', f'autoplay = "{first}"', f"offset = Vector2(0, {offset})", ""]),
        encoding="utf-8", newline="\n")


STONEWORK = {1: 1, 2: 2, 3: 14, **CRYSTALS}
save("sanctum_crystal/sanctum_crystal_intact.png", cell("intact", STONEWORK, [*CRYSTALS], (6, 62, 66), (28, 150, 128)))
save("sanctum_crystal/sanctum_crystal_shattered.png", cell("shattered", STONEWORK, [], OUTLINE, (0, 0, 0)))
GOLD = ((98, 60, 30), (255, 214, 120))
save("seraphim_pod/seraphim_pod_cage.png", cell("cage", {2: 1, 1: 2, 3: 4, 4: 5}, [10, 11], *GOLD))
# The wisp is drawn in the middle of the 128 px cell; 64 px holds its full wingspan.
wisp = [cell(f"wisp{f}", {5: 1, 6: 2, 7: 3, 8: 4}, range(5, 13), *GOLD) for f in range(8)]
for f, w in enumerate(wisp): assert w[33:95, 33:95, 3].sum() == w[..., 3].sum(), f"wisp frame {f} is wider than its 64 px cell"
save("seraphim_pod/seraphim_wisp.png", np.concatenate([w[32:96, 32:96] for w in wisp], 1))

# The crystal and pod stand on the scene's origin; the wisp hovers around it.
scene("sanctum_crystal", "SanctumCrystalVisual", -26, [("intact", "sanctum_crystal/sanctum_crystal_intact.png", 128, 1, 5.0), ("shattered", "sanctum_crystal/sanctum_crystal_shattered.png", 128, 1, 5.0)])
scene("seraphim_pod", "SeraphimPodVisual", -33, [("caged", "seraphim_pod/seraphim_pod_cage.png", 128, 1, 5.0)])
scene("seraphim_wisp", "SeraphimWispVisual", 0, [("idle", "seraphim_pod/seraphim_wisp.png", 64, 8, 10.0)])
print("props: 4 sprites, 3 scenes")
