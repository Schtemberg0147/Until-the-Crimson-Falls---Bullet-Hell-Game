"""Write sprites/visuals/<scene>_visual.tscn for Kyle and Shirou from their combat strips.

Animation names are the slots directional_sprite_sync.gd plays: sword* is the primary (LMB), bow* the secondary (RMB).

usage: python bake_visual.py
"""
from pathlib import Path

from PIL import Image

SPRITES = Path(__file__).resolve().parents[2]
DIRS = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
CELL = 256
# First frame of each attack's hit; taps have no wind-up frames. Matches STRIKE in combat_render.py.
STRIKE = {"sword1": 0, "sword2": 0, "sword3": 4, "bow1": 0, "bow2": 0, "bow3": 6}
IDLE_FPS, RUN_FPS, ATTACK_FPS, DASH_FPS, FORM_FPS = 9.0, 16.0, 14.0, 22.0, 18.0
# F and E cast strips (combat_render.py CASTS); directional_sprite_sync.gd plays them when the skill fires.
CASTS = {"aura_implosion": 18.0, "sovereign_overdrive": 16.0, "catalyst_concoction": 18.0, "transmutation_circle": 16.0}


def bake(scene: str, node: str, folder: str) -> None:
    root = SPRITES / "characters" / folder / "combat"
    textures, atlases, animations, counts = [], [], [], {}

    def load(strip: str, sub: str = "combat") -> list[str]:
        """Register a strip's texture and atlas cells once; returns its cell ids in frame order."""
        if strip not in counts:
            w, h = Image.open(root.parent / sub / f"{strip}.png").size
            counts[strip] = (w // CELL) * (h // CELL)
            textures.append(f'[ext_resource type="Texture2D" path="res://sprites/characters/{folder}/{sub}/{strip}.png" id="{strip}"]')
            for i in range(counts[strip]):
                x, y = i % (w // CELL) * CELL, i // (w // CELL) * CELL
                atlases.append(f'[sub_resource type="AtlasTexture" id="{strip}_{i}"]\natlas = ExtResource("{strip}")\n'
                               f'region = Rect2({x}, {y}, {CELL}, {CELL})\n')
        return [f"{strip}_{i}" for i in range(counts[strip])]

    def add(name: str, cells: list[str], fps: float, loop: bool) -> None:
        frames = ", ".join(f'{{\n"duration": 1.0,\n"texture": SubResource("{c}")\n}}' for c in cells)
        animations.append(f'{{\n"frames": [{frames}],\n"loop": {str(loop).lower()},\n"name": &"{name}",\n"speed": {fps}\n}}')

    for d in DIRS:
        for mode in ("sword", "bow"):                   # both weapons are always out, so the stances are shared
            add(f"{mode}_idle_{d}", load(f"idle_{d}"), IDLE_FPS, True)
            add(f"{mode}_walk_{d}", load(f"walk_{d}"), RUN_FPS, True)
        add(f"dash_{d}", load(f"dash_{d}"), DASH_FPS, False)
        for attack, strike in STRIKE.items():
            still = load(f"{attack}_{d}")
            add(f"{attack}_{d}", still, ATTACK_FPS, False)
            add(f"{attack}_move_{d}", still[:strike] + load(f"{attack}_move_{d}"), ATTACK_FPS, False)
            if strike: add(f"{attack}_charge_{d}", load(f"{attack}_charge_{d}"), ATTACK_FPS, False)
        if (root.parent / "strips" / f"form_switch_{d}.png").exists():      # Kyle's morph between kit forms
            add(f"form_switch_{d}", load(f"form_switch_{d}", "strips"), FORM_FPS, False)
        for cast, fps in CASTS.items():
            if (root / f"{cast}_{d}.png").exists(): add(f"{cast}_{d}", load(f"{cast}_{d}"), fps, False)

    strikes = ", ".join(f'"{k}": {v}' for k, v in STRIKE.items())
    text = "\n".join([
        "[gd_scene format=3]\n",
        '[ext_resource type="Script" path="res://sprites/visuals/directional_sprite_sync.gd" id="sync"]',
        *textures, "", *atlases,
        '[sub_resource type="SpriteFrames" id="frames"]', f"animations = [{', '.join(animations)}]\n",
        f'[node name="{node}" type="Node2D"]', 'script = ExtResource("sync")', f"strike_frame = {{{strikes}}}\n",
        '[node name="Sprite" type="AnimatedSprite2D" parent="."]', "texture_filter = 1", "position = Vector2(0, 24)",
        'sprite_frames = SubResource("frames")', 'animation = &"sword_idle_s"', "offset = Vector2(0, -33)", ""])
    (SPRITES / "visuals" / f"{scene}_visual.tscn").write_text(text, encoding="utf-8", newline="\n")
    print(f"{scene}_visual.tscn: {len(animations)} animations")


bake("mentor", "MentorVisual", "mentor")
bake("shirou", "ShirouVisual", "shirou")
