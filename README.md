<img width="992" height="992" alt="Game cover" src="https://github.com/user-attachments/assets/c140b4eb-850e-4423-b036-fff62d3fc81b" />
# Until the Crimson Falls

A top-down dark fantasy bullet-hell action game built in Godot 4.8. Pick one of three fighters, pair a primary and secondary weapon before dropping into the Obsidian Sanctum, and survive a 15-minute assault (or push into Endless Mode once you clear your first run).

![Until the Crimson Falls title screen showing Frey standing on an obsidian cliff overlooking the distant gothic citadel, cascading chasm waterfall, and glowing emerald ground crystals](docs/media/menu_title.png)

## Playable characters

Each fighter brings a distinct stat profile, passive, active skill (`F`), ultimate (`E`), and six swappable weapons (three primary on `LMB`, three secondary on `RMB`).

### Frey, Sovereign of the Shattered Veil
Balanced duelist (`100 HP`, `100 Guard`, `100% Speed`) built around parrying and elemental switching.
- Primary swords (`LMB`): Dawnblade (balanced sweeps), Cinderfang (heavy ember arcs with burn), Veil Rapier (rapid narrow thrusts).
- Secondary bows (`RMB`): Gale Recurve (fast high-velocity arrows), Obsidian Warbow (heavy piercing shots), Splitbow (three-arrow fan spread).
- Skills: Seraphim Riposte grants +20% attack speed for 3 seconds on a Perfect Parry; Starfall Volley (`F`) drops an element-reactive starlight barrage at the cursor; Elemental Convergence (`E`) clears nearby bullets and cycles prismatic waves for 8 seconds.

![Loadout screen showing Frey facing forward with Dawnblade equipped and weapon selection tiles on the left](docs/media/loadout_frey.png)

### Kyle, Ashen Monarch
Heavy frontline bruiser (`130 HP`, `120 Guard`, `90% Speed`) who lost his right arm and shapes an azure aura limb in its place.
- Primary aura forms (`LMB`): Nocturne Claw (fast slashes that restore Guard), Aura Greatsword (wide-arc claymore cleaves), Phantom Palm (high-knockback concussive strikes).
- Secondary projections (`RMB`): Rift Grasp (spectral wave that pulls enemies inward), Veil Lash (twin sweeping aura tendrils), Soul Lance (high-velocity piercing spear).
- Skills: Kindled Aura Arm restores +4 Guard on hit and widens Kyle's light radius in Fog of War; Aura Implosion (`F`) pulls enemies into a bullet-erasing vortex; Sovereign Overdrive (`E`) adds +25% speed and attack speed with Guard regen for 6 seconds.

![Loadout screen showing Kyle with his bandaged right arm forming a glowing blue Aura Greatsword](docs/media/loadout_kyle.png)

### Shirou, Warden of the Luminous Formula
Tactical spearman and alchemist (`110 HP`, `110 Guard`, `95% Speed`) who controls space and lights up the dark arena.
- Primary spears (`LMB`): Vanguard Pike (extended-reach thrusts), Sanctum Halberd (broad defensive sweeps), Luminous Javelin (fast skirmish thrusts with a bonus bolt on Heavy Cleaves).
- Secondary tactical kit (`RMB`): Volatile Flask (burning alchemical pool that illuminates Fog of War), Aegis Buckler (shield-bash wave that restores +10 Guard), Scroll of Warding (slowing sigil that erases bullets when charged).
- Skills: Lanterns of the Sanctum attaches warm lights to flasks and ward scrolls; Catalyst Concoction (`F`) triggers a reaction matching your active `1-4` formula; Grand Transmutation Circle (`E`) opens a 7.5-second illuminated domain that clears Fog of War and vaporizes incoming bullets.

![Loadout screen showing Shirou with Vanguard Pike and Volatile Flask equipped](docs/media/loadout_shirou.png)

## Modes

- Standard run: survive 15 minutes inside the Obsidian Sanctum against escalating waves and bullet patterns.
- Endless Mode: unlocks after clearing a 15-minute run. (For local testing, press `F9` or `Ctrl+Shift+E` on the title menu to toggle a temporary unlock.)

![Endless Mode loadout screen shifted into a deep blood-crimson sky, lightning flash, and glowing red crystals](docs/media/endless_mode.png)

## Controls

| Action | Default input |
| --- | --- |
| Move | `W A S D` or Arrow keys |
| Primary attack | Left Mouse Button (`LMB`) |
| Secondary attack | Right Mouse Button (`RMB`) |
| Parry | `Space` |
| Dash | `Shift` |
| Active skill | `F` |
| Ultimate | `E` |
| Switch element / formula | `1` Fire, `2` Ice, `3` Wind, `4` Lightning, `Q` previous |

Menus support mouse, keyboard (`WASD` / Arrows, `Enter`, `Esc`), and gamepad navigation.

## Run from source

Requires Godot 4.8 (GL Compatibility renderer).

```bash
git clone https://github.com/Schtemberg0147/Until-the-Crimson-Falls---Bullet-Hell-Game.git
cd Until-the-Crimson-Falls---Bullet-Hell-Game
```

Open `project.godot` in Godot 4.8 and press `F5` to play.

## Deploy to itch.io

This repository ships with `export_presets.cfg` (Web HTML5 and Windows Desktop) and a GitHub Actions workflow at `.github/workflows/deploy-itch.yml` that exports both builds and uploads them via itch.io's `butler` CLI.

1. Create your game page at [itch.io/game/new](https://itch.io/game/new). Set **Kind of project** to `HTML` and keep visibility on `Draft` until your first upload is tested.
2. Generate a `wharf` API key at [itch.io/user/settings/api-keys](https://itch.io/user/settings/api-keys).
3. In your GitHub repository under **Settings > Secrets and variables > Actions**:
   - Add a **Repository secret** named `BUTLER_API_KEY` with that key.
   - Add a **Repository variable** named `ITCH_TARGET` with your lowercase itch.io slug (for example, `schtemberg0147/until-the-crimson-falls`).
4. Push a version tag (`git tag v0.1.0 && git push origin v0.1.0`) or run **Deploy to itch.io** manually from the **Actions** tab.
5. On your itch.io **Edit game** page, check **This file will be played in the browser** on the `html5` channel, confirm platform tags, complete the AI disclosure if applicable, and publish.

Ready-to-paste itch.io store page copy lives in [docs/itch-page.md](docs/itch-page.md).
