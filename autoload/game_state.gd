extends Node

const SAVE_PATH: String = "user://save_data.cfg"
const SAVE_SECTION: String = "progress"

const CHARACTER_DATA: Dictionary = {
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

var selected_character: String = "adult_mc"
var is_endless: bool = false
var endless_unlocked: bool = false

# Active run stats
var max_hp: float = 100.0
var current_hp: float = 100.0
var move_speed: float = 210.0
var damage: float = 16.0
var attack_speed: float = 1.35
var parry_window: float = 0.26
var max_guard: float = 100.0
var current_guard: float = 100.0
var score: int = 0
var kills: int = 0
var elapsed_time: float = 0.0


func _ready() -> void:
	load_save_data()
	reset_run_stats()


func get_active_character_stats() -> Dictionary:
	if CHARACTER_DATA.has(selected_character):
		return CHARACTER_DATA[selected_character].duplicate()
	return CHARACTER_DATA["adult_mc"].duplicate()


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
	kills = 0
	elapsed_time = 0.0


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
