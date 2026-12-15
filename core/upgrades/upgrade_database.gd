class_name UpgradeDatabase
extends RefCounted

const UPGRADES: Dictionary = {
	# Elemental
	"seraphim_flame": {
		"id": "seraphim_flame",
		"name": "Seraphim Flame",
		"category": "Elemental",
		"max_rank": 5,
		"description": "Amplifies Fire weapon enchantment (+6/10/15/21/28 Burn DOT & stronger splash) and adds flame burn to all hits.",
	},
	"frost_sigil": {
		"id": "frost_sigil",
		"name": "Frost Sigil",
		"category": "Elemental",
		"max_rank": 5,
		"description": "Amplifies Ice weapon enchantment (scaling slow up to 65% for 2.5s) and adds frost chill to all hits.",
	},
	"storm_conduit": {
		"id": "storm_conduit",
		"name": "Storm Conduit",
		"category": "Elemental",
		"max_rank": 5,
		"description": "Amplifies Lightning weapon enchantment (+1 chain & +5% arc dmg per rank) and arcs lightning on 3rd swings & charged shots.",
	},
	"soul_siphon": {
		"id": "soul_siphon",
		"name": "Soul Siphon",
		"category": "Elemental",
		"max_rank": 3,
		"description": "6%/10%/15% chance on enemy kill to restore 4 HP and 15 Guard.",
	},
	# Weapon
	"echo_crescent": {
		"id": "echo_crescent",
		"name": "Echo Crescent",
		"category": "Weapon",
		"max_rank": 5,
		"description": "Every 2nd swing launches a piercing crescent wave forward (damage & size scale per rank).",
	},
	"titan_cleave": {
		"id": "titan_cleave",
		"name": "Titan Cleave",
		"category": "Weapon",
		"max_rank": 5,
		"description": "+18% weapon & slash hitbox scale and +20% knockback per rank.",
	},
	"relentless_tempo": {
		"id": "relentless_tempo",
		"name": "Relentless Tempo",
		"category": "Weapon",
		"max_rank": 5,
		"description": "+16% attack speed and +6% move speed per rank.",
	},
	# Parry
	"prism_reflect": {
		"id": "prism_reflect",
		"name": "Prism Reflect",
		"category": "Parry",
		"max_rank": 3,
		"description": "Perfect-parried bullets split into 3/4/5 reflected projectiles in a forward fan cone.",
	},
	"aegis_pulse": {
		"id": "aegis_pulse",
		"name": "Aegis Pulse",
		"category": "Parry",
		"max_rank": 3,
		"description": "Perfect Parries emit an expanding ring (140/200/260px) deleting enemy bullets & stunning mobs.",
	},
	"vengeful_edge": {
		"id": "vengeful_edge",
		"name": "Vengeful Edge",
		"category": "Parry",
		"max_rank": 3,
		"description": "After a Perfect Parry, next 3 attacks gain +40% size, gold tint, and 2.0x/2.5x/3.0x crit damage.",
	},
	"unbreakable_ward": {
		"id": "unbreakable_ward",
		"name": "Unbreakable Ward",
		"category": "Parry",
		"max_rank": 3,
		"description": "+40 Max Guard, +40% Guard regen per rank, and reduced block movement penalty.",
	},
	# Companion
	"seraphim_wisp": {
		"id": "seraphim_wisp",
		"name": "Seraphim Wisp",
		"category": "Companion",
		"max_rank": 3,
		"description": "Summons 1/2/3 floating Seraphim Wisps that auto-fire homing bolts every 1.1s/0.9s/0.75s.",
	},
	"halo_blades": {
		"id": "halo_blades",
		"name": "Halo Blades",
		"category": "Companion",
		"max_rank": 3,
		"description": "Summons 2/3/4 spectral blades orbiting at 95px radius that slice through nearby enemies.",
	},
	"phantom_feathers": {
		"id": "phantom_feathers",
		"name": "Phantom Feathers",
		"category": "Companion",
		"max_rank": 3,
		"description": "Every 2nd melee swing or arrow shot fires 2/3/4 homing spectral feather-daggers.",
	},
	"skyward_smite": {
		"id": "skyward_smite",
		"name": "Skyward Smite",
		"category": "Companion",
		"max_rank": 3,
		"description": "Every 3.5s/2.7s/2.0s, strikes a nearby enemy with a radiant 75px AoE pillar (1.8x/2.3x/2.8x dmg).",
	},
}

# Infinitely stackable Eclipse Mastery fallback cards (fill any slot when finite pool < 3)
const MASTERY_UPGRADES: Dictionary = {
	"mastery_might": {
		"id": "mastery_might",
		"name": "Mastery: Might",
		"category": "Eclipse Mastery",
		"max_rank": -1,
		"is_infinite": true,
		"description": "+15% Base Damage (stackable infinitely).",
	},
	"mastery_velocity": {
		"id": "mastery_velocity",
		"name": "Mastery: Velocity",
		"category": "Eclipse Mastery",
		"max_rank": -1,
		"is_infinite": true,
		"description": "+12% Attack Speed & Draw Speed (stackable infinitely).",
	},
	"mastery_force": {
		"id": "mastery_force",
		"name": "Mastery: Force",
		"category": "Eclipse Mastery",
		"max_rank": -1,
		"is_infinite": true,
		"description": "+25% Knockback & +10% AoE/Projectile Size (stackable infinitely).",
	},
	"mastery_reach": {
		"id": "mastery_reach",
		"name": "Mastery: Reach",
		"category": "Eclipse Mastery",
		"max_rank": -1,
		"is_infinite": true,
		"description": "+20% Pickup Radius & +6% Move Speed (stackable infinitely).",
	},
	"mastery_vitality": {
		"id": "mastery_vitality",
		"name": "Mastery: Vitality",
		"category": "Eclipse Mastery",
		"max_rank": -1,
		"is_infinite": true,
		"description": "+20 Max HP & Instant Heal 25 HP (stackable infinitely).",
	},
}


static func get_upgrade(upgrade_id: String) -> Dictionary:
	if UPGRADES.has(upgrade_id):
		return UPGRADES[upgrade_id]
	if MASTERY_UPGRADES.has(upgrade_id):
		return MASTERY_UPGRADES[upgrade_id]
	return {}


static func is_mastery(upgrade_id: String) -> bool:
	return MASTERY_UPGRADES.has(upgrade_id)


static func get_mastery_choices(count: int = 3, exclude_ids: Array = []) -> Array:
	var pool: Array = []
	for mid in MASTERY_UPGRADES.keys():
		if not (mid in exclude_ids):
			pool.append(MASTERY_UPGRADES[mid])
	pool.shuffle()
	if pool.size() > count:
		pool.resize(count)
	return pool


static func get_finite_choices(current_ranks: Dictionary) -> Array:
	var pool: Array = []
	for upgrade_id in UPGRADES.keys():
		var data: Dictionary = UPGRADES[upgrade_id]
		var rank: int = int(current_ranks.get(upgrade_id, 0))
		if rank < int(data["max_rank"]):
			pool.append(data)
	return pool


static func get_random_choices(current_ranks: Dictionary, count: int = 3, allow_mastery_fallback: bool = true) -> Array:
	var pool: Array = get_finite_choices(current_ranks)
	pool.shuffle()
	if pool.size() > count:
		pool.resize(count)
	if allow_mastery_fallback and pool.size() < count:
		var used: Array = []
		for item in pool:
			used.append(String(item["id"]))
		var extras: Array = get_mastery_choices(count - pool.size(), used)
		for ex in extras:
			pool.append(ex)
	return pool
