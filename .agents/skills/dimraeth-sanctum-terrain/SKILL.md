---
name: dimraeth-sanctum-terrain
description: Godot 4.8 top-down 2D terrain builder targeting a Dimraeth-inspired Gothic Villain Sanctum arena with crystal cover obstacles, destructible healing crystals, Y-sorting, and HD 2D atmospheric lighting.
---

# Dimraeth Sanctum Terrain Skill (Godot 4.8)

## Strict Workspace & Zero-Conflict Boundaries
- **ONLY** create or edit files inside `res://terrain/` (`terrain/arena_map.tscn`, `terrain/scripts/`, `terrain/props/`, `terrain/shaders/`, `terrain/assets/`).
- **NEVER** modify `project.godot`, `autoload/`, `core/`, `sprites/`, or `screens/`.
- Use strict lowercase `snake_case` for every filename and folder (Android case-sensitivity safety).
- Arena root scene MUST be `res://terrain/arena_map.tscn`, centered at `(0, 0)`, covering a playable `2400x2400` bounds (`-1200` to `+1200` on X and Y).

## Dimraeth Visual Direction & Readability Rules
1. **Low-Contrast Floor, High-Contrast Combat:**
   - Walkable flagstones must stay dark, desaturated, and low-noise (`#14161c` to `#252834`) with subtle tonal variation and cracks so crimson enemy bullets, gold parries, and elemental VFX pop with zero visual clutter.
   - Blend worn stone paths, the torn crimson throne carpet (`#54101e`), and the central engraved gold-jade ritual circle (`#7a7248`, ~25% opacity) softly into the floor.
2. **Crisp Props + Smooth HD 2D Lighting (The Dimraeth Trick):**
   - Keep `texture_filter = NEAREST` on pixel/hand-styled floor tiles and crystal geometry, but set `texture_filter = LINEAR` on glow halos, shadows, light shafts, and particles.
   - Use a cool dark `CanvasModulate` (`#8a869e` to `#a29db8` — dark enough for mood, never pitch black) paired with soft radial `PointLight2D` nodes (`GradientTexture2D` radial fill) on crystals, braziers, and the throne dais.
   - Add 3–4 subtle diagonal translucent volumetric light shafts (god rays) drifting slowly over the arena on a foreground `CanvasLayer` or high `z_index` (`Blend Mode: Add`, very low alpha `0.06–0.10`), plus sparse drifting ash/ember `GPUParticles2D`.
3. **3/4 Top-Down Grounding & Y-Sorting:**
   - Every crystal cluster, ruined pillar, and thorny briar mound MUST have a soft dark elliptical contact shadow underneath (`z_index = -1`, alpha `0.45–0.60`).
   - Place all tall obstacles inside a `PropsYSort` (`Node2D` with `y_sort_enabled = true`) and place each obstacle's `CollisionShape2D` tightly around its **base footprint** (bottom 35% of the visual) so characters can walk naturally behind tall crystal tips without getting snagged.

## Gameplay & Collision Architecture
- **Physics Layer 1 (`world`):** Outer arena perimeter walls and all solid blocking crystals MUST use `StaticBody2D` on **Collision Layer 1** (`collision_layer = 1`, `collision_mask = 0`) so both player/enemies and projectiles collide cleanly with cover.
- **Playable Flow & Spacing Rules:**
  - Keep a **260px clear spawn radius** around `(0, 0)` (the central ritual circle) so the player never spawns trapped inside a gem.
  - Keep generous **180px–260px kiting lanes** between crystal formations so swarms and the Lieutenant/Villain bosses do not get permanently stuck.
  - Frame the perimeter (`±1200`) with gothic stone walls, thorny black briars, massive background teal crystal clusters, and the **Villain's Jagged Obsidian Throne + Crimson Drape** built into the north wall (`y = -1120`) as the visual centerpiece.
- **Destructible Healing Crystals (Zero-Core-Edit Integration):**
  - Implement healing crystals via a dedicated scene (`terrain/props/healing_crystal.tscn`) with a `StaticBody2D` on **Collision Layer 1 + Layer 3** (`collision_layer = 5`, bit 1 `world` + bit 3 `enemies`) — **DO NOT** add it to the `"enemies"` group (so homing skills/ultimates still prioritize actual enemies).
  - Expose `take_damage(amount: float, _knockback_dir: Vector2 = Vector2.ZERO, _knockback_force: float = 0.0)` so the player's existing sword slashes and arrows automatically damage and shatter it without editing `core/`.
  - When broken (e.g., 35 HP / 2–3 hits): disable collision, swap visual to a cracked depleted crystal stump, spawn rose-gold shatter particles, heal the player node via `get_tree().get_first_node_in_group("player")` (safely updating `current_hp` clamped to `max_hp` and emitting `hp_changed` if present, or calling `heal()` if defined), and regrow cleanly after a configurable respawn timer (`60.0s`).