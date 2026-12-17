class_name BlessingCatalog
extends RefCounted

const ICON_ROOT: String = "res://assets/ui/blessings/"

static var _all_blessings: Dictionary = {} # id -> Dictionary
static var _trees: Dictionary = {} # tree_id -> Dictionary { "T1": id, "T2A": id, "T2B": id, "T3": id, "tree_name": ..., "character_lock": ... }
static var _synergy_ids: Array[String] = []
static var _mastery_ids: Array[String] = []
static var _built: bool = false


static func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_all_blessings.clear()
	_trees.clear()
	_synergy_ids.clear()
	_mastery_ids.clear()

	# =========================================================================
	# A. 12 BUFFED UNIVERSAL CORE TREES (48 Blessings)
	# =========================================================================

	# 1. Rapid Tempo
	_add_tree("rapid_tempo", "RAPID TEMPO", "",
		["quick_hands", "Quick Hands", "+30% Attack Speed and Bow Draw / Cast Speed.", "+30% Attack & Draw Speed"],
		["relentless_rhythm", "Relentless Rhythm", "+35% Attack Speed; sustained attacks ramp up to +30% extra speed.", "+35% Atk Spd | +30% Ramp"],
		["sleight_of_steel", "Sleight of Steel", "-35% attack recovery delay and -30% Dash / Guard cooldown.", "-35% Recovery | -30% Dash CD"],
		["fan_the_eclipse", "Fan the Eclipse", "+30% Attack Speed; every 4th attack fires a bonus volley (-18% Dmg, -15% Guard Regen).", "+30% Atk Spd | 4th Bonus Volley", "-18% Damage | -15% Guard Regen"]
	)

	# 2. Volley & Multi-Shot
	_add_tree("volley", "VOLLEY", "",
		["twin_volley", "Twin Volley", "+1 Projectile or Emitted Wave with +10° spread (-12% Proj Dmg).", "+1 Projectile | +10° Spread", "-12% Projectile Damage"],
		["split_fan", "Split Fan", "Adds +2 flanking bolts at ±25° (70% dmg) at -15% Attack Speed.", "+2 Flanking Bolts (70% Dmg)", "-15% Attack Speed"],
		["echo_barrage", "Echo Barrage", "Every 3rd attack echoes a delayed volley at 65% dmg (+18% recovery).", "3rd Hit Echo | 65% Volley Dmg", "+18% Attack Recovery"],
		["fusillade", "Fusillade", "+50% Volley Count (min +2, cap 6) at -25% bolt dmg & -15% Atk Spd.", "+50% Volley (Cap 6) | +15% Spd", "-25% Bolt Dmg | -15% Atk Spd"]
	)

	# 3. Heavy Impact
	_add_tree("heavy_impact", "HEAVY IMPACT", "",
		["power_impact", "Power Impact", "+35% Damage, +25% Projectile & Wave Size, and +50% Knockback.", "+35% Dmg | +25% Size | +50% KB"],
		["colossus_rounds", "Colossus Rounds", "+40% Size (cap 2.0x) and +35% Damage, at -20% Atk Spd & -18% Proj Spd.", "+40% Size | +35% Damage", "-20% Atk Spd | -18% Proj Spd"],
		["splinter_burst", "Splinter Burst", "Direct kills have a 35% chance to burst 4 piercing shards at 45% dmg (0.35s CD, no re-chain).", "35% Chance: 4 Death Shards | 45% Dmg", "-12% Direct Hit Damage"],
		["shattering_force", "Shattering Force", "+65% Knockback; knocked mobs bowl into foes for 100% AoE dmg; bosses take full 30% recoil + 40% posture break.", "+65% KB | Mob Bowling AoE"]
	)

	# 4. Blade & Reach Mastery
	_add_tree("blade_reach", "BLADE & REACH", "",
		["extended_reach", "Extended Reach", "+35% Melee Range & Cleave Arc and +25% Melee Damage.", "+35% Reach | +25% Melee Dmg"],
		["crescent_gale", "Crescent Gale", "Every LMB swing launches a wide piercing energy wave at 100% dmg scaling with Multi-Shot, Size & Pierce.", "LMB Wave 100% | Scales Volley"],
		["whirlwind_cleave", "Whirlwind Cleave", "+45% Cleave Arc up to 270°; slicing enemy bullets grants +15% Attack Speed for 2s.", "270° Arc | Slice +15% Atk Spd"],
		["sovereign_sweep", "Sovereign Sweep", "Every 2nd melee strike unleashes a 360° knockback & bullet-clearing shockwave.", "2nd Melee 360° Clear Nova"]
	)

	# 5. Projectile Effects
	_add_tree("projectile_fx", "PROJECTILE FX", "",
		["piercing_velocity", "Piercing Velocity", "+2 Pierce (cap +4), +30% Projectile Speed, and +20% Damage.", "+2 Pierce | +30% Spd | +20% Dmg"],
		["ricochet", "Ricochet", "Projectiles bounce +2 times (cap 3, -20% dmg/bounce) at -10% Proj Spd.", "+2 Ricochet Bounces (Cap 3)", "-10% Projectile Speed"],
		["veil_prism", "Veil Prism", "Orbiting lens splits primary shots into 2 (+20% Dmg, +25% Size, 0.18s CD).", "Orbit Prism | x2 Split +20% Dmg", "-15% Atk Spd | -15 Max Guard"],
		["reaper_refraction", "Reaper Refraction", "Up to 4 kill-pierces (+8% dmg/+10% spd each) + 2nd Prism (-20% Max HP & Base Shot Dmg).", "4 Kill-Pierces | 2nd Prism", "-20% Max HP | -20% Shot Dmg"]
	)

	# 6. Swiftness & Flow
	_add_tree("swiftness", "SWIFTNESS", "",
		["swift_stride", "Swift Stride", "+20% Move Speed and +35% Pickup Magnet Radius.", "+20% Move Spd | +35% Magnet"],
		["phantom_skirmisher", "Phantom Skirmisher", "Removes move slow while attacking or drawing; +25% Move Speed while attacking.", "No Atk Slow | +25% Atk Move"],
		["pinwheel_dash", "Pinwheel Dash", "Dashing emits a 10-bolt piercing radial burst at 85% dmg and +30% Move Speed for 2.5s.", "Dash 10-Bolt Burst | +30% Spd"],
		["eclipse_vortex", "Eclipse Vortex", "Spins a 4-arm spiral while attacking (0.36s, 50% dmg) at -20% Move Spd Firing & -20% Base Dmg.", "4-Arm Spiral While Attacking", "-20% Move Spd Firing | -20% Dmg"]
	)

	# 7. Sanctum Bulwark
	_add_tree("bulwark", "SANCTUM BULWARK", "",
		["iron_veil", "Iron Veil", "+35 Max HP, +35 Max Guard, and instant +40 HP heal.", "+35 Max HP/Guard | +40 Heal"],
		["veil_reprisal", "Veil Reprisal", "Perfect Parry reflects enemy bolts as a 5-bolt fan at 250% dmg and restores +30 Guard.", "5-Bolt 250% Reflect | +30 Guard"],
		["aegis_pulse_ward", "Aegis Pulse", "Every 9s gain a 1-hit barrier that blasts nearby mobs backward with 150% shockwave dmg.", "9s Barrier | 150% Blast Nova"],
		["unbroken_sanctum", "Unbroken Sanctum", "While Guard > 60%, gain +35% Damage, +25% Attack Speed, and +25% Fog Vision radius.", ">60% Guard: +35% Dmg | +25% Spd"]
	)

	# 8. Orbitals & Companions
	_add_tree("orbitals", "ORBITALS", "",
		["halo_blades_t1", "Halo Blades", "Summons 3 orbiting spectral blades that slice and knock back close mobs.", "3 Orbiting Spectral Blades"],
		["seraphim_volley", "Seraphim Volley", "Rescued Seraphims & Orbitals fire +3 piercing homing bolts and grant +20% Fog Vision.", "+3 Homing Bolts | +20% Vision"],
		["blade_storm", "Blade Storm", "+2 Halo Blades (max 5), +30% orbit speed, blades destroy incoming crimson bullets.", "+2 Blades | Destroys Bullets", "-12% Move Spd | -15% Guard Regen"],
		["celestial_choir", "Celestial Choir", "Every 3rd attack or Parry fires a 6-way orbital burst (55% dmg) at -15% Atk Spd.", "3rd Hit 6-Way Orbital Volley", "-15% Attack Speed"]
	)

	# 9. Crit & Execution
	_add_tree("crit_exec", "CRIT & EXECUTION", "",
		["keen_eye", "Keen Eye", "+20% Crit Chance and +40% Crit Damage.", "+20% Crit | +40% Crit Dmg"],
		["heartseeker", "Heartseeker", "+40% Crit Damage; direct crits fire 2 spark needles (35% dmg, 0.40s CD).", "+40% Crit Dmg | 2 Spark Needles", "-12% Non-Crit Damage"],
		["guillotine", "Guillotine", "Executes enemies below 18% HP (8% HP for bosses) at -10% Attack Speed.", "Execute <18% HP (<8% Boss)", "-10% Attack Speed"],
		["eclipse_judgment", "Eclipse Judgment", "Every 5th direct hit is a 200% Super-Crit with a 100px shockwave (-15% Max HP & Crit Dmg).", "5th Hit 200% Super-Crit Nova", "-15% Max HP | -15% Crit Dmg"]
	)

	# 10. Volatile Chain
	_add_tree("volatile_chain", "VOLATILE CHAIN", "",
		["unstable_mark", "Unstable Mark", "Hits apply a 4s Volatile Mark; marked foes take +20% increased damage.", "4s Mark | +20% Taken Dmg"],
		["chain_rupture", "Chain Rupture", "Marked foes explode on death in 95px for 65% dmg (0.30s CD, depth-1).", "95px Death Blast | 65% Dmg", "-15% Max Guard"],
		["elemental_contagion", "Elemental Contagion", "Death explosions trigger your active character kit burst.", "Death Blast Triggers Kit Burst"],
		["supernova_cascade", "Supernova Cascade", "+30% Chain Rupture radius; direct kills have a 12% chance to trigger a bullet-erasing detonation (1.5s CD, no re-chain).", "+30% Radius | 12% Kill Supernova", "-15% Max HP"]
	)

	# 11. Arcane Barrage
	_add_tree("arcane_barrage", "ARCANE BARRAGE", "",
		["seeker_wisps", "Seeker Wisps", "Every 3rd attack launches 2 unshaded homing Veil Bolts.", "3rd Hit: 2 Homing Veil Bolts"],
		["homing_salvo", "Homing Salvo", "+2 Seeker Wisps (cap 5), +20% wisp dmg, and +1 Pierce at -15% Direct Dmg.", "+2 Wisps | +20% Wisp Dmg | +1 Pierce", "-15% Direct Weapon Damage"],
		["starfall_calling", "Starfall Calling", "Every 3.2s while attacking, calls down 2 radiant spears at 110% AoE dmg.", "3.2s: 2 Radiant Spears 110%", "-12% Attack Speed"],
		["seraphim_barrage", "Seraphim Barrage", "Wisps every 2nd atk, +2 Starfall spears, 15% kill-wisp while attacking (0.60s CD).", "2nd Hit Wisps | +2 Spears", "-20% Direct Dmg | -15% Max Guard"]
	)

	# 12. Soul Harvest & Momentum
	_add_tree("soul_harvest", "SOUL HARVEST", "",
		["soul_harvester", "Soul Harvester", "+30% XP Gain and +40% Pickup Magnet Radius.", "+30% XP Gain | +40% Magnet"],
		["blood_momentum", "Blood Momentum", "Kills grant +3% Attack Speed & +1.5% Move Speed for 5s, stacking up to 15x.", "On Kill: +3% Atk / +1.5% Spd (15x)"],
		["veil_siphon", "Veil Siphon", "Every 20 kills restores +10 HP, +25 Guard, and pulses a 320px XP vacuum.", "20 Kills: +10 HP/+25 Guard/Vacuum"],
		["endless_ascendance", "Endless Ascendance", "+35% XP Gain; Level-Ups unleash a 360° bullet-clearing knockback nova & +30% dmg for 8s.", "+35% XP | Level-Up Clear Nova"]
	)

	# =========================================================================
	# B. 12 CHARACTER-EXCLUSIVE TREES (48 Blessings: 16 Frey / 16 Kyle / 16 Shirou)
	# =========================================================================

	# --- FREY (character_lock = "frey") ---
	_add_tree("frey_fire", "FREY · FIRE", "frey",
		["ember_blast", "Ember Blast", "Fire attacks detonate in a wider circular ember blast applying scorching Burn DOT.", "Fire Circle Blast | +Burn DOT"],
		["chain_ignition", "Chain Ignition", "Burning foes ignite adjacent enemies on death in a crimson fire ring.", "Burn Spreads + Ring Detonation"],
		["cinder_volley", "Cinder Volley", "Fire swings and shots launch 2 blazing cinder bolts that burst on impact.", "+2 Cinder Bolts | Splash Burn"],
		["eclipse_pyre", "Eclipse Pyre", "Every 3rd Fire hit ignites a massive blazing pyre dealing +75% Fire AoE damage.", "+75% Fire AoE | Eclipse Pyre"]
	)
	_add_tree("frey_ice", "FREY · ICE", "frey",
		["permafrost_circle", "Permafrost Circle", "Ice attacks project a chilling circular frost ring that slows and freezes foes.", "Frost Ring | +25% Chill Slow"],
		["shatter_burst", "Shatter Burst", "Frozen or chilled enemies shatter on death into 6 razor ice splinters.", "6 Ice Splinters on Shatter"],
		["glacial_wake", "Glacial Wake", "Moving and dashing leaves a freezing frost trail that slows pursuing swarms.", "Frost Trail | Heavy Slow Zone"],
		["absolute_zero", "Absolute Zero", "Ice blasts briefly deep-freeze mobs in place and increase Ice crit damage by +55%.", "Deep Freeze | +55% Ice Crit"]
	)
	_add_tree("frey_wind", "FREY · WIND", "frey",
		["gale_edge", "Gale Edge", "Wind attacks gain +25% projectile speed, +2 Pierce, and extended gale arcs.", "+25% Wind Speed | +2 Pierce"],
		["curving_sickles", "Curving Sickles", "Wind strikes release twin curving gale sickles that slice through enemy lines.", "+2 Curving Wind Sickles"],
		["tailwind_rush", "Tailwind Rush", "Wind hits grant +20% Move Speed and +20% Attack Speed bursts for 2.5s.", "+20% Move & Atk Speed Surge"],
		["hurricane_fan", "Hurricane Fan", "Every 3rd Wind attack unleashes a 4-blade piercing hurricane fan (-15% Wind dmg).", "3rd Hit: 4-Blade Hurricane", "-15% Wind Damage"]
	)
	_add_tree("frey_lightning", "FREY · LIGHTNING", "frey",
		["arc_conduit", "Arc Conduit", "Lightning attacks zap +2 extra nearby targets with rapid chain arcs.", "+2 Lightning Chains | Fast Zap"],
		["overload_fork", "Overload Fork", "Lightning chains fork twice and deal +40% bonus shock damage with brief micro-stun.", "Forking Arcs | +40% Shock Dmg"],
		["storm_stride", "Storm Stride", "Dashing or Perfect Parrying strikes 4 nearby foes with instant lightning bolts.", "Dash/Parry: 4 Lightning Bolts"],
		["tempest_call", "Tempest Call", "Every 3rd Lightning hit calls a towering thunderbolt clearing nearby bullets.", "3rd Hit Thunderbolt Clear"]
	)

	# --- KYLE (character_lock = "kyle") ---
	_add_tree("kyle_rend", "KYLE · REND", "kyle",
		["spectral_claws", "Spectral Claws", "Aura melee strikes project tearing azure claw slashes for +30% damage.", "+30% Claw Dmg | Aura Slash"],
		["azure_cleave", "Azure Cleave", "LMB attacks emit wide azure flame waves scaling with Multi-Shot, Size & Pierce.", "Emitted Azure Wave | Scales All"],
		["phantom_undertow", "Phantom Undertow", "Claw and wave hits pull distant stragglers slightly inward then slam outward.", "+35% Wave Dmg | +2 Pierce"],
		["nocturne_frenzy", "Nocturne Frenzy", "Rapid Azure Arm hits stack up to +55% Attack Speed and unleash double claw strikes.", "+55% Frenzy Spd | Double Claw"]
	)
	_add_tree("kyle_bulwark", "KYLE · BULWARK", "kyle",
		["iron_stance", "Iron Stance", "+40 Max Guard, +25% Guard recovery, and Aura hits restore +3 extra Guard.", "+40 Guard | +3 Guard On Hit"],
		["seismic_palm", "Seismic Palm", "Heavy strikes slam the ground with an azure shockwave knocking mobs backward.", "Heavy Slam Shockwave | +40% KB"],
		["veil_riposte", "Veil Riposte", "Blocking or Parrying unleashes an azure counter-wave that erases nearby bolts.", "Parry/Block Counter Wave"],
		["unbreakable_bastion", "Unbreakable Bastion", "Guard cannot break for 2s at 1 Guard and grants +45% Damage while Guard > 50%.", "Bastion Grace | +45% Guard Dmg"]
	)
	_add_tree("kyle_breaker", "KYLE · BREAKER", "kyle",
		["compressed_flame", "Compressed Flame", "RMB Aura Projections gain +35% Damage, +30% Speed, and +2 Pierce.", "+35% Proj Dmg | +2 Pierce"],
		["rift_piercer", "Rift Piercer", "Charged Aura Projections pierce infinitely and shred boss armor for +30% dmg.", "Infinite Charged Pierce | +30%"],
		["searing_trail", "Searing Trail", "Aura Projections leave burning azure embers along their path.", "Azure Ember Trail DOT"],
		["azure_rail", "Azure Rail", "Every 2nd RMB fires a hyper-velocity azure rail beam cutting through enemy projectiles.", "2nd RMB Hyper-Velocity Rail"]
	)
	_add_tree("kyle_overdrive", "KYLE · OVERDRIVE", "kyle",
		["surge_tempo", "Surge Tempo", "-30% form-morph delay between LMB and RMB plus +20% Attack Speed.", "-30% Morph Delay | +20% Atk Spd"],
		["swirling_embers", "Swirling Embers", "Switching LMB/RMB spawns 3 orbiting azure embers that launch at nearby foes.", "Form Swap: 3 Azure Embers"],
		["aura_overflow", "Aura Overflow", "Aura hits brighten Kyle's Fog-of-War light +40% and charge Ultimate +35% faster.", "+40% Vision | +35% Ult Charge"],
		["ashen_monarch", "Ashen Monarch", "Overdrive floods the arena with echoing spectral strikes at +25% power (-15% Max Guard).", "+25% Echo Strikes | Monarch Aura", "-15% Max Guard"]
	)

	# --- SHIROU (character_lock = "shirou") ---
	_add_tree("shirou_acid", "SHIROU · ALCHEMY", "shirou",
		["concentrated_vial", "Concentrated Vial", "Alchemical flasks deal +35% damage and cover +25% larger pool radius.", "+35% Flask Dmg | +25% Radius"],
		["cluster_flasks", "Cluster Flasks", "Thrown vials burst into 3 secondary mini-flasks splashing across the crowd.", "3 Cluster Mini-Flasks"],
		["melting_residue", "Melting Residue", "Foes standing in alchemical pools take +25% increased damage from all sources.", "Pools Apply +25% Vulnerability"],
		["alchemical_deluge", "Alchemical Deluge", "Flask pools last +4s, pulse radial acid bolts every 1.2s, and illuminate wide Fog.", "+4s Pools | Radial Acid Bolts"]
	)
	_add_tree("shirou_flare", "SHIROU · FLARE", "shirou",
		["blinding_flash", "Blinding Flash", "Alchemical and Spear crits ignite a radiant flare expanding Fog Vision by +30%.", "+30% Fog Vision | Flare Burst"],
		["solar_detonation", "Solar Detonation", "Every 3rd attack triggers a bright solar blast dealing 140% AoE damage.", "3rd Hit: 140% Solar AoE"],
		["lingering_lantern", "Lingering Lantern", "Deployables emit warm unshaded lantern beacons that slow nearby mobs by 30%.", "Lantern Beacons | 30% Slow"],
		["daybreak_catalyst", "Daybreak Catalyst", "All illuminated foes take +35% damage and explode in golden light on death.", "+35% Lit Dmg | Radiant Death"]
	)
	_add_tree("shirou_shrapnel", "SHIROU · SHRAPNEL", "shirou",
		["pressurized_shell", "Pressurized Shell", "Spear thrusts and flasks erupt with +35% knockback and +25% projectile speed.", "+35% KB | +25% Proj Speed"],
		["ricochet_needles", "Ricochet Needles", "Flask impacts launch 4 bouncing brass needles that ricochet between foes.", "4 Ricochet Brass Needles"],
		["barbed_scatter", "Barbed Scatter", "LMB Spear strikes emit a forward barbed needle fan scaling with Multi-Shot & Pierce.", "LMB Barbed Fan | Scales Volley"],
		["needle_storm", "Needle Storm", "+50% shrapnel needle count (capped at 12 max) at -25% shard dmg & +20% kit CD.", "+50% Shrapnel (Cap 12)", "-25% Shard Dmg | +20% Kit CD"]
	)
	_add_tree("shirou_ward", "SHIROU · WARD", "shirou",
		["inscribed_scroll", "Inscribed Scroll", "Wards gain +30% radius, +3s duration, and grant +15 Guard on deploy.", "+30% Ward Size | +15 Guard"],
		["twin_bolt_runes", "Twin-Bolt Runes", "Active Wards periodically fire twin emerald-gold homing bolts at enemies.", "Wards Fire Twin Homing Bolts"],
		["aegis_sanctuary", "Aegis Sanctuary", "Standing inside a Ward grants +25% Attack Speed and erases incoming crimson bullets.", "Inside Ward: +25% Spd & Clear"],
		["luminous_leylines", "Luminous Leylines", "Links all active Wards and Flasks with searing golden-emerald laser tethers.", "Searing Tether Leyline Array"]
	)

	# =========================================================================
	# C. 8 CROSS-TREE SYNERGIES (Auto-eligible once BOTH parent IDs are owned)
	# =========================================================================
	_add_synergy("prism_storm", "Prism Storm",
		["veil_prism", "twin_volley"],
		"Prism splits into 3 bolts (max 10 clones/s) at -25% refracted bolt dmg & -15 Max Guard.",
		"Synergy: Prism Splits -> 3 Bolts",
		"-25% Refracted Dmg | -15 Max Guard")
	_add_synergy("shrapnel_ricochet", "Shrapnel Ricochet",
		["splinter_burst", "ricochet"],
		"Splinter Burst death shards gain +1 Ricochet bounce (cap 2) and +20% speed.",
		"Synergy: Death Shards Ricochet +1x",
		"-15% Shard Damage")
	_add_synergy("tempest_reach", "Tempest Reach",
		["crescent_gale", "quick_hands"],
		"Crescent Gale waves launch +35% faster and leave a razor wind wake.",
		"Synergy: +35% Wave Speed & Double Gale")
	_add_synergy("vortex_choir", "Vortex Choir",
		["halo_blades_t1", "pinwheel_dash"],
		"Dashing supercharges Halo Blades for 3s, firing a 12-bolt radial chorus.",
		"Synergy: Dash Triggers 12-Bolt Blade Chorus")
	_add_synergy("chain_supernova", "Chain Supernova",
		["chain_rupture", "splinter_burst"],
		"Chain Rupture fires 4 piercing shards (0.35s CD, no re-chain) at -15% Move Spd Attacking.",
		"Synergy: Rupture Fires 4 Shards",
		"-15% Move Speed Attacking")
	_add_synergy("starfall_fusillade", "Starfall Fusillade",
		["starfall_calling", "fusillade"],
		"Each Starfall spear splits into 4 outward radiant bolts on ground impact.",
		"Synergy: Starfall Bursts 4 Bolts Each")
	_add_synergy("executioners_gale", "Executioner's Gale",
		["guillotine", "blood_momentum"],
		"Executions instantly grant +3 Blood Momentum stacks and +15% Dash refund.",
		"Synergy: Execute -> +3 Momentum & Dash CDR")
	_add_synergy("homing_prism", "Homing Prism",
		["seeker_wisps", "veil_prism"],
		"Seeker Wisps steer through your Veil Prism to double, grow, and pierce +2 foes.",
		"Synergy: Wisps Split +20% Dmg via Prism")

	# =========================================================================
	# D. 6 INFINITE MASTERY FALLBACK CARDS (Diminishing Stacks)
	# =========================================================================
	_add_mastery("mastery_might", "Mastery: Might",
		"+15% Base Damage across all attacks and skills (diminishing infinite stacks).",
		"+15% Base Damage (∞)")
	_add_mastery("mastery_velocity", "Mastery: Velocity",
		"+14% Attack Speed and Draw/Cast Speed (diminishing infinite stacks, capped).",
		"+14% Attack & Draw Speed (∞)")
	_add_mastery("mastery_force", "Mastery: Force",
		"+20% Knockback and +10% AoE / Projectile Size (diminishing stacks, capped).",
		"+20% Knockback | +10% Size (∞)")
	_add_mastery("mastery_barrage", "Mastery: Barrage",
		"+1 Seeker Wisp (up to 5 max, then +8% wisp dmg) and +8% Projectile Speed (∞).",
		"+1 Seeker Wisp (Cap 5) | +8% Spd (∞)")
	_add_mastery("mastery_reach", "Mastery: Reach",
		"+18% Pickup Magnet Radius and +6% Move Speed (diminishing stacks, capped).",
		"+18% Magnet | +6% Move Spd (∞)")
	_add_mastery("mastery_vitality", "Mastery: Vitality",
		"+25 Max HP and Instant +35 HP Heal (stackable infinitely).",
		"+25 Max HP | +35 Instant Heal (∞)")


static func _add_tree(tree_id: String, tree_name: String, char_lock: String, t1: Array, t2a: Array, t2b: Array, t3: Array) -> void:
	var id1: String = String(t1[0])
	var id2a: String = String(t2a[0])
	var id2b: String = String(t2b[0])
	var id3: String = String(t3[0])

	_trees[tree_id] = {
		"tree_id": tree_id,
		"tree_name": tree_name,
		"character_lock": char_lock,
		"T1": id1,
		"T2A": id2a,
		"T2B": id2b,
		"T3": id3,
	}

	_register_entry(id1, tree_id, tree_name, "T1", char_lock, String(t1[1]), String(t1[2]), String(t1[3]), [], String(t1[4]) if t1.size() > 4 else "")
	_register_entry(id2a, tree_id, tree_name, "T2A", char_lock, String(t2a[1]), String(t2a[2]), String(t2a[3]), [id1], String(t2a[4]) if t2a.size() > 4 else "")
	_register_entry(id2b, tree_id, tree_name, "T2B", char_lock, String(t2b[1]), String(t2b[2]), String(t2b[3]), [id1], String(t2b[4]) if t2b.size() > 4 else "")
	# T3 requires T1 AND (T2A or T2B) — requires_ids lists [T1, T2A, T2B] for clear metadata inspection
	_register_entry(id3, tree_id, tree_name, "T3", char_lock, String(t3[1]), String(t3[2]), String(t3[3]), [id1, id2a, id2b], String(t3[4]) if t3.size() > 4 else "")


static func _add_synergy(id: String, title: String, parents: Array, short_desc: String, delta_text: String, penalty_text: String = "") -> void:
	var reqs: Array[String] = []
	for p in parents:
		reqs.append(String(p))
	_register_entry(id, "synergy", "SYNERGY", "SYNERGY", "", title, short_desc, delta_text, reqs, penalty_text)
	_synergy_ids.append(id)


static func _add_mastery(id: String, title: String, short_desc: String, delta_text: String) -> void:
	_register_entry(id, "mastery", "ECLIPSE MASTERY", "MASTERY", "", title, short_desc, delta_text, [])
	_mastery_ids.append(id)


static func _register_entry(
	id: String,
	tree_id: String,
	tree_name: String,
	node_slot: String,
	char_lock: String,
	title: String,
	short_desc: String,
	stat_delta_text: String,
	requires_ids: Array,
	penalty_text: String = ""
) -> void:
	var req_typed: Array[String] = []
	for r in requires_ids:
		req_typed.append(String(r))
	var is_inf: bool = (node_slot == "MASTERY")
	_all_blessings[id] = {
		"id": id,
		"tree_id": tree_id,
		"tree_name": tree_name,
		"node_slot": node_slot,
		"character_lock": char_lock,
		"title": title,
		"short_desc": short_desc,
		"stat_delta_text": stat_delta_text,
		"penalty_text": penalty_text,
		"icon_path": ICON_ROOT + id + ".png",
		"requires_ids": req_typed,
		# Backwards-compatible aliases for legacy UI consumers
		"name": title,
		"category": tree_name,
		"description": short_desc,
		"max_rank": -1 if is_inf else 1,
		"is_infinite": is_inf,
	}


static func get_all_blessings() -> Dictionary:
	_ensure_built()
	return _all_blessings


static func get_blessing(blessing_id: String) -> Dictionary:
	_ensure_built()
	if _all_blessings.has(blessing_id):
		return (_all_blessings[blessing_id] as Dictionary).duplicate(true)
	return {}


static func has_blessing(blessing_id: String) -> bool:
	_ensure_built()
	return _all_blessings.has(blessing_id)


static func get_all_trees() -> Dictionary:
	_ensure_built()
	return _trees


static func get_tree(tree_id: String) -> Dictionary:
	_ensure_built()
	return _trees.get(tree_id, {})


static func get_synergy_ids() -> Array[String]:
	_ensure_built()
	return _synergy_ids.duplicate()


static func get_mastery_ids() -> Array[String]:
	_ensure_built()
	return _mastery_ids.duplicate()


static func get_counts() -> Dictionary:
	_ensure_built()
	var univ: int = 0
	var char_ex: int = 0
	for b in _all_blessings.values():
		var slot: String = String(b["node_slot"])
		if slot in ["T1", "T2A", "T2B", "T3"]:
			if String(b["character_lock"]).is_empty():
				univ += 1
			else:
				char_ex += 1
	return {
		"universal": univ,
		"character_exclusive": char_ex,
		"synergies": _synergy_ids.size(),
		"mastery": _mastery_ids.size(),
		"total": _all_blessings.size(),
	}
