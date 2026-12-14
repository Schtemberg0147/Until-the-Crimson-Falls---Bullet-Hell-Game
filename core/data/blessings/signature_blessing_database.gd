class_name SignatureBlessingDatabase
extends RefCounted

const SETS: Dictionary = {
	"frey": {
		"set_id": "sovereign_shattered_veil",
		"set_name": "Sovereign of the Shattered Veil",
		"character_id": "frey",
		"piece_ids": ["veil_edged_shard", "quiver_of_echoes", "eclipse_step"],
		"awakening_title": "Sovereign of the Shattered Veil (3/3)",
		"awakening_desc": "Perfect Parry or Dash-Through fires a free 3-arrow Phantom Volley, widens vision ring for 5s, +25% move speed, and +30% attack speed.",
	},
	"kyle": {
		"set_id": "ashen_monarchs_grasp",
		"set_name": "Ashen Monarch's Grasp",
		"character_id": "kyle",
		"piece_ids": ["kindled_bandage", "spectral_undertow", "unbroken_vow"],
		"awakening_title": "Ashen Monarch's Grasp (3/3)",
		"awakening_desc": "Spawns a hovering Spectral Echo mimicking Kyle's LMB and RMB attacks at 70% power, plus +35% Guard recovery.",
	},
	"shirou": {
		"set_id": "grand_sanctum_array",
		"set_name": "Grand Sanctum Array",
		"character_id": "shirou",
		"piece_ids": ["phosphor_reagent", "inscribed_pike", "aegis_resonance"],
		"awakening_title": "Grand Sanctum Array (3/3)",
		"awakening_desc": "Links active flasks and wards with golden-emerald tethers that burn crossing foes, erase bullets inside the polygon, and clear fog inside the perimeter.",
	},
}

const BLESSINGS: Dictionary = {
	# Frey — Sovereign of the Shattered Veil
	"veil_edged_shard": {
		"id": "veil_edged_shard",
		"name": "Veil-Edged Shard",
		"category": "Signature",
		"character_id": "frey",
		"set_id": "sovereign_shattered_veil",
		"max_rank": 1,
		"description": "[Frey Set 1/3] +18% melee damage and +15% slash reach.",
	},
	"quiver_of_echoes": {
		"id": "quiver_of_echoes",
		"name": "Quiver of Echoes",
		"category": "Signature",
		"character_id": "frey",
		"set_id": "sovereign_shattered_veil",
		"max_rank": 1,
		"description": "[Frey Set 2/3] Bow shots fire +1 extra arrow and charge 20% faster.",
	},
	"eclipse_step": {
		"id": "eclipse_step",
		"name": "Eclipse Step",
		"category": "Signature",
		"character_id": "frey",
		"set_id": "sovereign_shattered_veil",
		"max_rank": 1,
		"description": "[Frey Set 3/3] Dash cooldown -20%; dashing through foes deals 1.4x damage and restores +10 Guard.",
	},

	# Kyle — Ashen Monarch's Grasp
	"kindled_bandage": {
		"id": "kindled_bandage",
		"name": "Kindled Bandage",
		"category": "Signature",
		"character_id": "kyle",
		"set_id": "ashen_monarchs_grasp",
		"max_rank": 1,
		"description": "[Kyle Set 1/3] Aura Arm hits restore +3 bonus Guard (+7 total) and mend +1 HP every 5th hit.",
	},
	"spectral_undertow": {
		"id": "spectral_undertow",
		"name": "Spectral Undertow",
		"category": "Signature",
		"character_id": "kyle",
		"set_id": "ashen_monarchs_grasp",
		"max_rank": 1,
		"description": "[Kyle Set 2/3] RMB Projections gain +2 pierce and +20% damage.",
	},
	"unbroken_vow": {
		"id": "unbroken_vow",
		"name": "Unbroken Vow",
		"category": "Signature",
		"character_id": "kyle",
		"set_id": "ashen_monarchs_grasp",
		"max_rank": 1,
		"description": "[Kyle Set 3/3] +30 Max Guard; blocking reduces damage by 85% with 25% less Guard drain.",
	},

	# Shirou — Grand Sanctum Array
	"phosphor_reagent": {
		"id": "phosphor_reagent",
		"name": "Phosphor Reagent",
		"category": "Signature",
		"character_id": "shirou",
		"set_id": "grand_sanctum_array",
		"max_rank": 1,
		"description": "[Shirou Set 1/3] Flasks and Wards gain +25% radius, +2s duration, and brighter Fog-of-War light.",
	},
	"inscribed_pike": {
		"id": "inscribed_pike",
		"name": "Inscribed Pike",
		"category": "Signature",
		"character_id": "shirou",
		"set_id": "grand_sanctum_array",
		"max_rank": 1,
		"description": "[Shirou Set 2/3] Spear attacks deal +22% damage and empower active deployables.",
	},
	"aegis_resonance": {
		"id": "aegis_resonance",
		"name": "Aegis Resonance",
		"category": "Signature",
		"character_id": "shirou",
		"set_id": "grand_sanctum_array",
		"max_rank": 1,
		"description": "[Shirou Set 3/3] Casting Tactical Kits restores +12 Guard and grants +15% attack speed for 4s.",
	},
}


static func is_signature_blessing(blessing_id: String) -> bool:
	return BLESSINGS.has(blessing_id)


static func get_blessing(blessing_id: String) -> Dictionary:
	if BLESSINGS.has(blessing_id):
		return BLESSINGS[blessing_id].duplicate(true)
	return {}


static func get_set_for_character(raw_char_id: String) -> Dictionary:
	var cid: String = CharacterDatabase.resolve_id(raw_char_id)
	return SETS[cid].duplicate(true)


static func get_unowned_pieces(raw_char_id: String, owned_ranks: Dictionary) -> Array[Dictionary]:
	var set_data: Dictionary = get_set_for_character(raw_char_id)
	var result: Array[Dictionary] = []
	for pid in set_data["piece_ids"]:
		if int(owned_ranks.get(pid, 0)) < 1:
			result.append(BLESSINGS[pid].duplicate(true))
	return result


static func get_owned_count(raw_char_id: String, owned_ranks: Dictionary) -> int:
	var set_data: Dictionary = get_set_for_character(raw_char_id)
	var count: int = 0
	for pid in set_data["piece_ids"]:
		if int(owned_ranks.get(pid, 0)) >= 1:
			count += 1
	return count


static func is_set_complete(raw_char_id: String, owned_ranks: Dictionary) -> bool:
	return get_owned_count(raw_char_id, owned_ranks) >= 3


static func get_guaranteed_relic_choice(raw_char_id: String, owned_ranks: Dictionary) -> Dictionary:
	var unowned: Array[Dictionary] = get_unowned_pieces(raw_char_id, owned_ranks)
	if unowned.is_empty():
		return {}
	return unowned[randi() % unowned.size()]
