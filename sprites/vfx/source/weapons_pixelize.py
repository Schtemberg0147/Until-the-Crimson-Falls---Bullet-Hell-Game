"""Raw weapon and shard renders -> finished sprites in vfx/, and their scenes in visuals/.

usage: python weapons_pixelize.py <raw_dir>
"""
import os, sys
from pathlib import Path

import numpy as np
from PIL import Image

SPRITES = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(SPRITES / "mobs" / "source"))
from pixel_art import OUTLINE, finish, priorities

RAW = sys.argv[1]


def cell(shot, prio, glowing=(), outline=OUTLINE, tint=(0, 0, 0)): return finish(os.path.join(RAW, shot), priorities(prio), list(glowing), outline, tint)


def save(path, img):
    (SPRITES / "vfx" / path).parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(img).save(SPRITES / "vfx" / path, optimize=True)


def scene(name, node, texture, offset, script=None, hframes=1):
    lines = ["[gd_scene format=3]\n"]
    if script: lines.append(f'[ext_resource type="Script" path="res://sprites/visuals/{script}" id="script"]')
    lines += [f'[ext_resource type="Texture2D" path="res://sprites/vfx/{texture}" id="texture"]\n', f'[node name="{node}" type="Node2D"]']
    if script: lines.append('script = ExtResource("script")')
    lines += ["", '[node name="Sprite" type="Sprite2D" parent="."]', "texture_filter = 1", 'texture = ExtResource("texture")', f"offset = Vector2{offset}"]
    if hframes > 1: lines.append(f"hframes = {hframes}")
    (SPRITES / "visuals" / f"{name}_visual.tscn").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


save("weapons/weapon_sword.png", cell("sword", {1: 1, 2: 2, 3: 2, 4: 3, 5: 4}))
save("weapons/weapon_bow.png", cell("bow", {1: 1, 2: 2, 3: 3, 4: 3}))
save("weapons/weapon_greatsword.png", cell("greatsword", {1: 1, 2: 2, 3: 2, 4: 3, 5: 3, 6: 4}, (5, 6), (90, 10, 34), (255, 91, 122)))
SHARD_OUTLINES = {"small": (8, 48, 60), "medium": (70, 36, 10), "large": (70, 10, 30)}
save("pickups/xp_shard.png", np.concatenate([cell(f"shard_{t}", {1: 1}, (1,), o) for t, o in SHARD_OUTLINES.items()], 1))

# Hilts sit near the hand, so the swords are pushed out along the aim; the bow and shard are centred.
scene("weapon_sword", "WeaponSwordVisual", "weapons/weapon_sword.png", (8, 0), "weapon_visual.gd")
scene("weapon_bow", "WeaponBowVisual", "weapons/weapon_bow.png", (0, 0), "weapon_visual.gd")
scene("weapon_greatsword", "WeaponGreatswordVisual", "weapons/weapon_greatsword.png", (24, 0))
scene("xp_shard", "XpShardVisual", "pickups/xp_shard.png", (0, 0), hframes=3)
print("weapons: 4 sprites, 4 scenes")
