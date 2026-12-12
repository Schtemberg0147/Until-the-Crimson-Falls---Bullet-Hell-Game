extends Node2D

@onready var player: CharacterBody2D = $Player
@onready var wave_spawner: Node = $WaveSpawner
@onready var status_label: Label = $DebugHUD/StatusLabel

var _hp: float = 0.0
var _max_hp: float = 0.0
var _guard: float = 0.0
var _max_guard: float = 0.0
var _guard_broken: bool = false
var _xp: int = 0
var _xp_next: int = 50
var _level: int = 1
var _player_dead: bool = false


func _ready() -> void:
	GameState.reset_run_stats()
	player.hp_changed.connect(_on_hp_changed)
	player.guard_changed.connect(_on_guard_changed)
	player.xp_changed.connect(_on_xp_changed)
	player.died.connect(_on_player_died)
	_refresh_hud()


func _process(_delta: float) -> void:
	_refresh_hud()


func _on_hp_changed(current: float, max_val: float) -> void:
	_hp = current
	_max_hp = max_val


func _on_guard_changed(current: float, max_val: float, is_broken: bool) -> void:
	_guard = current
	_max_guard = max_val
	_guard_broken = is_broken


func _on_xp_changed(current_xp: int, xp_to_next: int, level: int) -> void:
	_xp = current_xp
	_xp_next = xp_to_next
	_level = level


func _on_player_died() -> void:
	_player_dead = true


func _refresh_hud() -> void:
	var total_sec: int = int(wave_spawner.elapsed_time)
	var mins: int = total_sec / 60
	var secs: int = total_sec % 60
	var guard_tag: String = " [BROKEN]" if _guard_broken else ""
	var dead_tag: String = " [DEAD]" if _player_dead else ""

	status_label.text = (
		"Time: %02d:%02d%s\n"
		+ "Character: %s\n"
		+ "HP: %.0f / %.0f\n"
		+ "Guard: %.0f / %.0f%s\n"
		+ "Level: %d  |  XP: %d / %d"
	) % [
		mins,
		secs,
		dead_tag,
		GameState.selected_character,
		_hp,
		_max_hp,
		_guard,
		_max_guard,
		guard_tag,
		_level,
		_xp,
		_xp_next,
	]
