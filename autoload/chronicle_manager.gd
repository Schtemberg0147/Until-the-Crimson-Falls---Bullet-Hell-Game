extends Node

const SAVE_PATH: String = "user://chronicles.json"

const CHRONICLE_ORDER: Array[String] = [
	"frey_1", "frey_2", "frey_3",
	"kyle_1", "kyle_2", "kyle_3",
	"shirou_1", "shirou_2", "shirou_3",
	"world_1", "world_2", "world_3",
]

const CHRONICLES: Dictionary = {
	"frey_1": {
		"id": "frey_1",
		"title": "Shattered Veil",
		"category": "Frey",
		"character_id": "frey",
		"condition_text": "Survive past 6:00 as Frey",
		"lore_text": "When the sanctuary sky tore open in crimson light, Frey refused to lower his blade. Six minutes into the storm, the first cracks in the Veil revealed that the horde was not marching blindly: it was hunting.",
	},
	"frey_2": {
		"id": "frey_2",
		"title": "Sovereign's Edge",
		"category": "Frey",
		"character_id": "frey",
		"condition_text": "Complete Frey's 3/3 Signature Set",
		"lore_text": "Steel, bowstring, and tempered grace converged into a single rhythm. Each parried bolt answered with golden fire, proving that Frey had inherited more than a name: he had forged a sovereign stance.",
	},
	"frey_3": {
		"id": "frey_3",
		"title": "Dawn Breaker",
		"category": "Frey",
		"character_id": "frey",
		"condition_text": "Clear 15:00 as Frey",
		"lore_text": "At the fifteenth chime, the crimson tide broke against an unbroken shield. Standing amid fallen embers, Frey cut the final seal and forced the horizon to remember the color of dawn.",
	},
	"kyle_1": {
		"id": "kyle_1",
		"title": "The Price of the Breach",
		"category": "Kyle",
		"character_id": "kyle",
		"condition_text": "Survive past 6:00 as Kyle",
		"lore_text": "Kyle knew every fissure in the Sanctum floor because he had bled to seal them once before. Holding the line past the sixth minute reopened old scars, and older oaths.",
	},
	"kyle_2": {
		"id": "kyle_2",
		"title": "Ashen Monarch",
		"category": "Kyle",
		"character_id": "kyle",
		"condition_text": "Complete Kyle's 3/3 Signature Set",
		"lore_text": "With his full war-art awakened, every cleave carried the weight of a collapsing citadel. The enemy learned why the veterans never spoke of Kyle's wrath above a whisper.",
	},
	"kyle_3": {
		"id": "kyle_3",
		"title": "Last Lesson",
		"category": "Kyle",
		"character_id": "kyle",
		"condition_text": "Clear 15:00 as Kyle",
		"lore_text": "Not through reckless speed, but through immovable resolve, Kyle outlasted the Eclipse. A mentor's final lesson is written not in ink, but in the ground he refuses to surrender.",
	},
	"shirou_1": {
		"id": "shirou_1",
		"title": "Lanterns in the Dark",
		"category": "Shirou",
		"character_id": "shirou",
		"condition_text": "Survive past 6:00 as Shirou",
		"lore_text": "Where others saw only encroaching shadow, Shirou mapped vectors of light and resonance. Six minutes into the siege, his wards burned like lanterns across the fog.",
	},
	"shirou_2": {
		"id": "shirou_2",
		"title": "The Luminous Formula",
		"category": "Shirou",
		"character_id": "shirou",
		"condition_text": "Complete Shirou's 3/3 Signature Set",
		"lore_text": "Three sigils aligned into a self-sustaining equation of radiance. Every deflected strike fed the next theorem until the battlefield itself obeyed Shirou's cadence.",
	},
	"shirou_3": {
		"id": "shirou_3",
		"title": "Unwritten Margin",
		"category": "Shirou",
		"character_id": "shirou",
		"condition_text": "Clear 15:00 as Shirou",
		"lore_text": "The ancient grimoires predicted total collapse before the fifteenth hour. Shirou closed the tome with a calm smile and wrote a brighter ending in the margin.",
	},
	"world_1": {
		"id": "world_1",
		"title": "Heralds of the Eclipse",
		"category": "World",
		"character_id": "",
		"condition_text": "Defeat all 3 Mini-Bosses in one run",
		"lore_text": "Three champions of the Crimson Court descended to test the Sanctum's last defender. By felling all three heralds in a single siege, you shattered the Eclipse's vanguard.",
	},
	"world_2": {
		"id": "world_2",
		"title": "Light in the Fog",
		"category": "World",
		"character_id": "",
		"condition_text": "Rescue 3 Captive Seraphims in one run",
		"lore_text": "Bound in obsidian crystal, three Seraphims awaited extinction in the mist. Freed by steel and resolve, their wings kindled a chorus that pushed back the dark.",
	},
	"world_3": {
		"id": "world_3",
		"title": "Into the Crimson Abyss",
		"category": "World",
		"character_id": "",
		"condition_text": "Survive to 18:00 in Endless Mode",
		"lore_text": "Beyond the fifteenth minute lies a realm the chronicles refuse to measure. Surviving to the eighteenth chime in Endless Mode proves your will endures even in the abyss.",
	},
}

var unlocked_ids: Array[String] = []
var _defeated_mini_bosses_in_run: Array[String] = []


func _ready() -> void:
	load_chronicles()
	_connect_event_bus()


func _connect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	bus.minute_reached.connect(_on_minute_reached)
	bus.mini_boss_defeated.connect(_on_mini_boss_defeated)
	bus.signature_set_completed.connect(_on_signature_set_completed)
	bus.seraphim_rescued.connect(_on_seraphim_rescued)
	bus.run_ended.connect(_on_run_ended)


func reset_run_trackers() -> void:
	_defeated_mini_bosses_in_run.clear()


func is_unlocked(chronicle_id: String) -> bool:
	return chronicle_id in unlocked_ids


func get_chronicle(chronicle_id: String) -> Dictionary:
	if CHRONICLES.has(chronicle_id):
		return CHRONICLES[chronicle_id].duplicate()
	return {}


func get_all_chronicles() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cid in CHRONICLE_ORDER:
		var entry: Dictionary = CHRONICLES[cid].duplicate()
		entry["unlocked"] = is_unlocked(cid)
		result.append(entry)
	return result


func get_unlocked_count() -> int:
	return unlocked_ids.size()


func get_total_count() -> int:
	return CHRONICLE_ORDER.size()


func unlock_chronicle(chronicle_id: String) -> bool:
	if not CHRONICLES.has(chronicle_id):
		push_warning("ChronicleManager: Unknown chronicle_id '%s'" % chronicle_id)
		return false
	if chronicle_id in unlocked_ids:
		return false

	unlocked_ids.append(chronicle_id)
	save_chronicles()

	if not (chronicle_id in GameState.newly_unlocked_chronicles):
		GameState.newly_unlocked_chronicles.append(chronicle_id)

	var title: String = String(CHRONICLES[chronicle_id]["title"])
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null:
		bus.chronicle_unlocked.emit(chronicle_id, title)
	print("[ChronicleManager] Unlocked Chronicle '%s' (%s)" % [title, chronicle_id])
	return true


func load_chronicles() -> void:
	unlocked_ids.clear()
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary and parsed.has("unlocked") and parsed["unlocked"] is Array:
		for item in parsed["unlocked"]:
			var cid: String = String(item)
			if CHRONICLES.has(cid) and not (cid in unlocked_ids):
				unlocked_ids.append(cid)
	elif parsed is Array:
		for item in parsed:
			var cid: String = String(item)
			if CHRONICLES.has(cid) and not (cid in unlocked_ids):
				unlocked_ids.append(cid)


func save_chronicles() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("ChronicleManager: Failed to open %s for writing" % SAVE_PATH)
		return
	var payload: Dictionary = {"unlocked": unlocked_ids}
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func _on_minute_reached(minute: int, is_endless: bool) -> void:
	var char_id: String = GameState.get_canonical_character_id()
	if minute >= 6:
		var c1: String = "%s_1" % char_id
		if CHRONICLES.has(c1):
			unlock_chronicle(c1)

	if is_endless and minute >= 18:
		unlock_chronicle("world_3")


func _on_signature_set_completed(character_id: String) -> void:
	var char_id: String = GameState.get_canonical_character_id(character_id)
	var c2: String = "%s_2" % char_id
	if CHRONICLES.has(c2):
		unlock_chronicle(c2)


func _on_mini_boss_defeated(boss_id: String, _drop_pos: Vector2) -> void:
	var key: String = boss_id if not boss_id.is_empty() else "boss_%d" % (_defeated_mini_bosses_in_run.size() + 1)
	if not (key in _defeated_mini_bosses_in_run):
		_defeated_mini_bosses_in_run.append(key)
	if _defeated_mini_bosses_in_run.size() >= 3:
		unlock_chronicle("world_1")


func _on_seraphim_rescued(total_rescued_in_run: int) -> void:
	if total_rescued_in_run >= 3:
		unlock_chronicle("world_2")


func _on_run_ended(is_victory: bool) -> void:
	if is_victory:
		var char_id: String = GameState.get_canonical_character_id()
		var c3: String = "%s_3" % char_id
		if CHRONICLES.has(c3):
			unlock_chronicle(c3)
