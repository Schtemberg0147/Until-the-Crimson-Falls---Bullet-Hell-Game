---
name: hld-menu-character-art
description: Hyper Light Drifter style lineless low-res pixel-art characters for the main menu diorama: style grammar, castle/camera dual poses, 4-frame idle sheets, swappable weapon sockets, and the chroma-key to quantized-PNG pipeline. Use when generating, revising or adding menu heroes (Frey, Kyle, Shirou, future characters). Not for in-arena gameplay sprites or UI layout.
---

# HLD Menu Character Art

Reproduce the look of the reference Drifter sprites (indigo/teal cloaked figure, magenta cape with cyan sword) for the menu heroes in `screens/main_menu_diorama.tscn`.

## Style grammar (derived from the references)

1. **Lineless.** No black or dark outline. Shapes separate by value and hue blocks only. A dark rim is allowed only where a shadow plane naturally meets the background.
2. **Chunky low-res grid.** Native sprite canvas `96x140`, hero about 116-124 px tall, feet anchored at `(48, 134)`. Rendered 1:1 inside the 480x270 `PixelViewport` with `TEXTURE_FILTER_NEAREST`. Never scale by a non-integer factor.
3. **Flat 2-3 tone shading.** One base, one shadow, one highlight per material. No gradients, no airbrush, no anti-aliasing, no pillow shading.
4. **Angular, elongated proportions.** Broad draped shoulders or cloak tapering to slim legs and angular boots. Head small and geometric.
5. **Minimal faces.** Keep facial features chunky and minimal (1-3 bright eye pixels or a 2 px white glasses glint; no nose, mouth, or anime lineart). For unmasked human heroes (Frey, Kyle, Shirou), use warm natural/pale skin color blocks lit from the left so the head separates cleanly from the dark storm cliff — reserve dark void/shadowed faces strictly for masked or helmeted characters.
6. **Shredded hems.** Cloaks, coats, bandages and hair end in vertical 1-2 px fringes with scattered spark pixels, always blowing right (wind direction of the diorama).
7. **Muted base, electric accents.** Base garments: deep indigo, slate, charcoal, dusty crimson, olive. Accents are unshaded neon: cyan `#64f8ff`, amber `#ffb84d`, emerald `#7cf586`, magenta `#e85ad0`. Detached 1x2 or 2x2 motes float off weapons and flames.

## Canonical Hero Designs (Never Deviate)

| Hero | Head & Face | Silhouette & Outfit | Unique Rig Rule |
|---|---|---|---|
| **Frey** | Pale porcelain skin, **violet eyes**, long **high silver-white ponytail** with dark tie + feather hairpin | Fitted double-breasted **slate-navy military coat** with crisp light-silver trim & brass buttons, dark charcoal neck cowl, **single silver plate pauldron on right shoulder**, crossed brown chest strap + double waist belts, brown/silver vambraces, dark gloves, slim charcoal trousers & boots | Split coat tails and long high ponytail whip right in the storm wind. No tattered wizard hood/cloak. |
| **Kyle** | Warm tanned bronze skin, **short spiky ash-grey crop hair**, **vertical scar closing left eye** (open sharp right eye) | **Sleeveless battered steel breastplate + layered steel pauldrons**, crossed brown leather chest straps, **bare muscular tanned arms** (brown bracer & fingerless glove on left arm), brown pouch belt, dark charcoal trousers & boots. **NO red waist sash, NO sleeves.** | **Missing right arm** amputated below the bicep, wrapped in **white cloth bandages** with trailing bandage strips. His Primary (`LMB`) weapon socket shapes a **live glowing azure-cyan spectral aura arm** directly out of the bandaged stump (`Nocturne Claw`, `Aura Greatsword`, `Phantom Palm`). |
| **Shirou** | Fair skin, **neat parted dark-brown hair**, **round wire-frame glasses** with bright glint | **Sleeveless quilted olive-green tunic** (dark grey collar trim) over **cream-beige pleated long sleeves**, diagonal leather sling, brown belt packed with **amber & emerald glass vials + rolled parchment scrolls** in right hip pouch, **tan-khaki trousers**, **brown laced leather boots**. **NO dark trench coat.** | Holds spear cleanly in right hand (`Vanguard Pike`, `Sanctum Halberd`, `Luminous Javelin`); `Aegis Buckler` straps to his left forearm, `Volatile Flask` / `Scroll of Warding` accentuate his alchemical belt/hip. |

## Dual poses

Every hero ships two poses with the same silhouette height and feet anchor:

| Pose | Used when | View |
|---|---|---|
| `castle` | Title menu | 3/4 rear view, facing left toward the citadel |
| `camera` | Loadout screen | 3/4 front view facing the viewer, like the reference sprites |

Heroes are generated **weaponless**. Weapons are separate sprites aligned to the same 96x140 canvas so sockets need no offset math: `PrimaryHandSocket` (front hand) and `SecondaryBackSocket` (back).

## Idle animation contract

Sheet `384x140` = 4 frames of 96x140, played at about 6 FPS (`hframes = 4`).

| Frame | Upper body (y < 102) | Trailing cloth/hair | Sparks |
|---|---|---|---|
| 0 | neutral | neutral | pattern A |
| 1 | +1 px down | +1 px right | pattern B |
| 2 | +1 px down | +1 px right, -1 px up | pattern C |
| 3 | neutral | settles +1 px down | pattern D |

Boots stay locked at y = 134 on every frame. A parallel `*_glow_sheet.png` holds the unshaded emissive layer (eyes, vials, flame arm, sparks) rendered with an unshaded `CanvasItemMaterial`.

## Prompt template for the image tool

```
Hyper Light Drifter style lineless pixel art, full body head to boots, [POSE],
chunky low resolution look, flat 2-3 tone color blocks, NO black outlines,
minimal face with [EYE ACCENT], [GARMENT], shredded vertical pixel fringes
blowing right, [ACCENT COLORS] unshaded neon accents, detached floating pixel
sparks, EMPTY hands (no weapon), generous margin, NO ground, NO text,
solid flat #00ff00 background.
```

Use `#ff00ff` when the character contains green. Poses: `3/4 rear view facing left toward a distant castle` or `3/4 front view facing the camera`.

## Pipeline

1. Generate keyframes on a flat chroma background.
2. Flood-fill key from the borders, clear enclosed pockets, then strict despill (green: `g > max(r,b)`; magenta: `min(r,b) > g`) after every resize.
3. Tight-crop, downscale to the 96x140 grid with nearest or bilinear, snap alpha at 0.45, quantize RGB to stepped levels.
4. Build the 4-frame sheet and glow sheet.
5. QA: sheet `384x140`, weapons `96x140`, more than 15 percent transparent pixels, no green or magenta fringe on a dark background.

## Review checklist

- Reads as lineless at 1x on the storm background.
- `castle` sprites clearly face away; `camera` sprites clearly face the viewer.
- Feet land on the cliff ledge on all 4 frames.
- Glow sheet flickers without moving the silhouette.
