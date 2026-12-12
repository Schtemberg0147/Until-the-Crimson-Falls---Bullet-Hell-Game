extends Node2D

@onready var player: CharacterBody2D = $Player
@onready var status_label: Label = $DebugHUD/StatusLabel

var _hp: float = 0.0
var _max_hp: float = 0.0
var _guard: float = 0.0
var _max_guard: float = 0.0
var _guard_broken: bool = false
var _parry_count: int = 0
var _player_dead: bool = false


func _ready() -> void:
	player.hp_changed.connect(_on_player_hp_changed)
	player.guard_changed.connect(_on_player_guard_changed)
	player.parry_succeeded.connect(_on_player_parry_succeeded)
	player.died.connect(_on_player_died)
	_refresh_label()


func _on_player_hp_changed(current: float, max_val: float) -> void:
	_hp = current
	_max_hp = max_val
	_refresh_label()


func _on_player_guard_changed(current: float, max_val: float, is_broken: bool) -> void:
	_guard = current
	_max_guard = max_val
	_guard_broken = is_broken
	_refresh_label()


func _on_player_parry_succeeded() -> void:
	_parry_count += 1
	_refresh_label()


func _on_player_died() -> void:
	_player_dead = true
	_refresh_label()


func _refresh_label() -> void:
	var guard_state: String = " [GUARD BROKEN]" if _guard_broken else ""
	var death_state: String = " [DEAD]" if _player_dead else ""
	status_label.text = (
		"Character: %s%s\n"
		+ "HP: %.0f / %.0f\n"
		+ "Guard: %.0f / %.0f%s\n"
		+ "Parries: %d\n"
		+ "Controls: WASD/Arrows Move | LMB Melee (Hold Charge) | RMB Ranged (Hold Charge) | Space Parry & Block"
	) % [
		GameState.selected_character,
		death_state,
		_hp,
		_max_hp,
		_guard,
		_max_guard,
		guard_state,
		_parry_count,
	]
