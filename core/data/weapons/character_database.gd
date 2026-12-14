class_name CharacterDatabase
extends RefCounted

const BASE_MOVE_SPEED: float = 210.0

const CHARACTERS: Dictionary = {
	"frey": {
		"id": "frey",
		"name": "Frey",
		"title": "Sovereign of the Shattered Veil",
		"max_hp": 100.0,
		"max_guard": 100.0,
		"speed_percent": 1.00,
		"move_speed": 210.0,
		"damage": 16.0,
		"attack_speed": 1.35,
		"parry_window": 0.26,
		"dash_cd": 2.5,
		"default_primary": "sword_dawnblade",
		"default_secondary": "bow_galerecurve",
		"primary_ids": ["sword_dawnblade", "sword_cinderfang", "sword_veilrapier"],
		"secondary_ids": ["bow_galerecurve", "bow_obsidianwarbow", "bow_splitbow"],
		"visual_ids": ["frey", "adult_mc"],
		"body_color": Color(0.28, 0.56, 0.90, 1.0),
		"passive_name": "Seraphim Riposte",
		"passive_desc": "Perfect Parry fires a short shockwave and grants +20% attack speed for 3s.",
	},
	"kyle": {
		"id": "kyle",
		"name": "Kyle",
		"title": "Ashen Monarch",
		"max_hp": 130.0,
		"max_guard": 120.0,
		"speed_percent": 0.90,
		"move_speed": 189.0,
		"damage": 24.0,
		"attack_speed": 0.95,
		"parry_window": 0.22,
		"dash_cd": 3.0,
		"default_primary": "aura_nocturneclaw",
		"default_secondary": "proj_riftgrasp",
		"primary_ids": ["aura_nocturneclaw", "aura_greatsword", "aura_phantompalm"],
		"secondary_ids": ["proj_riftgrasp", "proj_veillash", "proj_soullance"],
		"visual_ids": ["kyle", "mentor"],
		"body_color": Color(0.56, 0.22, 0.42, 1.0),
		"passive_name": "Kindled Aura Arm",
		"passive_desc": "Aura Arm hits restore +4 Guard and briefly brighten Kyle's Fog-of-War light radius.",
	},
	"shirou": {
		"id": "shirou",
		"name": "Shirou",
		"title": "Warden of the Luminous Formula",
		"max_hp": 110.0,
		"max_guard": 110.0,
		"speed_percent": 0.95,
		"move_speed": 199.5,
		"damage": 20.0,
		"attack_speed": 1.15,
		"parry_window": 0.24,
		"dash_cd": 2.7,
		"default_primary": "spear_vanguardpike",
		"default_secondary": "kit_volatileflask",
		"primary_ids": ["spear_vanguardpike", "spear_halberd", "spear_javelin"],
		"secondary_ids": ["kit_volatileflask", "kit_aegisbuckler", "kit_wardscroll"],
		"visual_ids": ["shirou"],
		"body_color": Color(0.24, 0.68, 0.62, 1.0),
		"passive_name": "Lanterns of the Sanctum",
		"passive_desc": "Alchemical pools and Scrolls of Warding attach a warm PointLight2D to illuminate Fog of War.",
	},
}

const CHARACTER_ORDER: Array[String] = ["frey", "kyle", "shirou"]


static func resolve_id(raw_id: String) -> String:
	match raw_id:
		"adult_mc":
			return "frey"
		"mentor":
			return "kyle"
		_:
			return raw_id if CHARACTERS.has(raw_id) else "frey"


static func get_character(raw_id: String) -> Dictionary:
	var cid: String = resolve_id(raw_id)
	return CHARACTERS[cid].duplicate(true)


static func get_all_characters() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cid in CHARACTER_ORDER:
		result.append(CHARACTERS[cid].duplicate(true))
	return result
