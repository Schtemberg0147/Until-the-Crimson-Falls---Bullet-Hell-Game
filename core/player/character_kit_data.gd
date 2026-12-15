class_name CharacterKitData
extends RefCounted

# Character-exclusive 4-slot kits bound to keys 1, 2, 3, 4 (+ Q quick-switch)
const HERO_KITS: Dictionary = {
	"frey": [
		{
			"index": 1,
			"id": "fire",
			"label": "FIRE",
			"accent_color": Color("#ff6b2b"),
			"icon_path": "res://assets/ui/blessings/ember_blast.png",
		},
		{
			"index": 2,
			"id": "ice",
			"label": "ICE",
			"accent_color": Color("#5ce1ff"),
			"icon_path": "res://assets/ui/blessings/permafrost_circle.png",
		},
		{
			"index": 3,
			"id": "wind",
			"label": "WIND",
			"accent_color": Color("#6effb8"),
			"icon_path": "res://assets/ui/blessings/gale_edge.png",
		},
		{
			"index": 4,
			"id": "lightning",
			"label": "LIGHTNING",
			"accent_color": Color("#ffe853"),
			"icon_path": "res://assets/ui/blessings/arc_conduit.png",
		},
	],
	"kyle": [
		{
			"index": 1,
			"id": "rend",
			"label": "REND",
			"accent_color": Color("#38b6ff"),
			"icon_path": "res://assets/ui/blessings/spectral_claws.png",
		},
		{
			"index": 2,
			"id": "bulwark",
			"label": "BULWARK",
			"accent_color": Color("#78c8ff"),
			"icon_path": "res://assets/ui/blessings/iron_stance.png",
		},
		{
			"index": 3,
			"id": "breaker",
			"label": "BREAKER",
			"accent_color": Color("#4f8cff"),
			"icon_path": "res://assets/ui/blessings/compressed_flame.png",
		},
		{
			"index": 4,
			"id": "overdrive",
			"label": "OVERDRIVE",
			"accent_color": Color("#5ce8ff"),
			"icon_path": "res://assets/ui/blessings/surge_tempo.png",
		},
	],
	# Shirou keeps his kit ids (acid / flare / shrapnel / ward) for the mechanics; each is shown and drawn as its element.
	"shirou": [
		{
			"index": 1,
			"id": "acid",
			"label": "FIRE",
			"accent_color": Color("#ff6b2b"),
			"icon_path": "res://assets/ui/blessings/ember_blast.png",
		},
		{
			"index": 2,
			"id": "flare",
			"label": "ICE",
			"accent_color": Color("#5ce1ff"),
			"icon_path": "res://assets/ui/blessings/permafrost_circle.png",
		},
		{
			"index": 3,
			"id": "shrapnel",
			"label": "WIND",
			"accent_color": Color("#6effb8"),
			"icon_path": "res://assets/ui/blessings/gale_edge.png",
		},
		{
			"index": 4,
			"id": "ward",
			"label": "LIGHTNING",
			"accent_color": Color("#ffe853"),
			"icon_path": "res://assets/ui/blessings/arc_conduit.png",
		},
	],
}


static func get_slots_for_character(character_id: String) -> Array[Dictionary]:
	var canonical: String = CharacterDatabase.resolve_id(character_id)
	var raw: Array = HERO_KITS.get(canonical, HERO_KITS["frey"])
	var out: Array[Dictionary] = []
	for item in raw:
		out.append((item as Dictionary).duplicate())
	return out


static func get_slot(character_id: String, slot_index: int) -> Dictionary:
	var slots: Array[Dictionary] = get_slots_for_character(character_id)
	var idx: int = clampi(slot_index - 1, 0, slots.size() - 1)
	return slots[idx]
