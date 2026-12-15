extends Node

const SAVE_PATH: String = "user://save_data.cfg"
const SAVE_SECTION: String = "progress"

const CHARACTER_DATA: Dictionary = {
	"frey": {
		"max_hp": 100,
		"move_speed": 210.0,
		"damage": 16.0,
		"attack_speed": 1.35,
		"parry_window": 0.26,
		"max_guard": 100.0,
	},
	"kyle": {
		"max_hp": 140,
		"move_speed": 175.0,
		"damage": 28.0,
		"attack_speed": 0.85,
		"parry_window": 0.20,
		"max_guard": 150.0,
	},
	"shirou": {
		"max_hp": 110,
		"move_speed": 200.0,
		"damage": 20.0,
		"attack_speed": 1.15,
		"parry_window": 0.24,
		"max_guard": 115.0,
	},
	# Legacy aliases for backwards compatibility with earlier scenes
	"adult_mc": {
		"max_hp": 100,
		"move_speed": 210.0,
		"damage": 16.0,
		"attack_speed": 1.35,
		"parry_window": 0.26,
		"max_guard": 100.0,
	},
	"mentor": {
		"max_hp": 140,
		"move_speed": 175.0,
		"damage": 28.0,
		"attack_speed": 0.85,
		"parry_window": 0.20,
		"max_guard": 150.0,
	},
}

const LEGACY_CHARACTER_MAP: Dictionary = {
	"adult_mc": "frey",
	"mentor": "kyle",
}

# Run configuration
@export var selected_character: String = "frey"           # "frey" | "kyle" | "shirou"
@export var selected_primary: String = "sword_dawnblade"  # LMB weapon/form ID
@export var selected_secondary: String = "bow_galerecurve"# RMB weapon/kit ID
@export var is_endless: bool = false

var endless_unlocked: bool = false

# Run summary stats for Victory / Game Over screens
var run_time_sec: float = 0.0
var foes_vanquished: int = 0
var current_level: int = 1
var slain_by: String = ""
var awakening_progress: String = "0/3"
var newly_unlocked_chronicles: Array[String] = []

# Active combat stats
var max_hp: float = 100.0
var current_hp: float = 100.0
var move_speed: float = 210.0
var damage: float = 16.0
var attack_speed: float = 1.35
var parry_window: float = 0.26
var max_guard: float = 100.0
var current_guard: float = 100.0
var score: int = 0

# Legacy stat aliases synced directly to run summary fields
var kills: int:
	get:
		return foes_vanquished
	set(value):
		foes_vanquished = value

var elapsed_time: float:
	get:
		return run_time_sec
	set(value):
		run_time_sec = value


func _ready() -> void:
	load_save_data()
	reset_run_stats()


func get_canonical_character_id(char_id: String = "") -> String:
	var id: String = selected_character if char_id.is_empty() else char_id
	return String(LEGACY_CHARACTER_MAP.get(id, id))


func get_active_character_stats() -> Dictionary:
	if CHARACTER_DATA.has(selected_character):
		return CHARACTER_DATA[selected_character].duplicate()
	var canonical: String = get_canonical_character_id()
	if CHARACTER_DATA.has(canonical):
		return CHARACTER_DATA[canonical].duplicate()
	return CHARACTER_DATA["frey"].duplicate()


func reset_run_stats() -> void:
	var stats: Dictionary = get_active_character_stats()
	max_hp = float(stats["max_hp"])
	current_hp = max_hp
	move_speed = float(stats["move_speed"])
	damage = float(stats["damage"])
	attack_speed = float(stats["attack_speed"])
	parry_window = float(stats["parry_window"])
	max_guard = float(stats["max_guard"])
	current_guard = max_guard
	score = 0

	run_time_sec = 0.0
	foes_vanquished = 0
	current_level = 1
	slain_by = ""
	awakening_progress = "0/3"
	newly_unlocked_chronicles.clear()

	var cm: Node = get_node_or_null("/root/ChronicleManager")
	if cm != null and cm.has_method("reset_run_trackers"):
		cm.reset_run_trackers()


func load_save_data() -> void:
	var config := ConfigFile.new()
	var err: Error = config.load(SAVE_PATH)
	if err != OK:
		endless_unlocked = false
		return
	endless_unlocked = bool(config.get_value(SAVE_SECTION, "endless_unlocked", false))


func save_data() -> void:
	var config := ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value(SAVE_SECTION, "endless_unlocked", endless_unlocked)
	var err: Error = config.save(SAVE_PATH)
	if err != OK:
		push_error("GameState: Failed to save data to %s (error %d)" % [SAVE_PATH, err])


func unlock_endless() -> void:
	if endless_unlocked:
		return
	endless_unlocked = true
	save_data()
