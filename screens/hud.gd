extends CanvasLayer

## Flip this to true in the Inspector once your custom HUD layout is ready.
## While false, GameArena keeps DebugHUD visible so gameplay remains testable.
@export var use_custom_hud: bool = false

var _player: Node = null
var _wave_spawner: Node = null


func setup(player: Node, wave_spawner: Node) -> void:
	_player = player
	_wave_spawner = wave_spawner

	if is_instance_valid(_player):
		if _player.has_signal("hp_changed"):
			_player.hp_changed.connect(_on_hp_changed)
		if _player.has_signal("guard_changed"):
			_player.guard_changed.connect(_on_guard_changed)
		if _player.has_signal("xp_changed"):
			_player.xp_changed.connect(_on_xp_changed)
		if _player.has_signal("element_changed"):
			_player.element_changed.connect(_on_element_changed)
		if _player.has_signal("skills_updated"):
			_player.skills_updated.connect(_on_skills_updated)

	if is_instance_valid(_wave_spawner) and _wave_spawner.has_signal("boss_spawned"):
		_wave_spawner.boss_spawned.connect(_on_boss_spawned)


func _on_hp_changed(_current: float, _max_hp: float) -> void:
	# Update custom HP bar here
	pass


func _on_guard_changed(_current: float, _max_guard: float, _is_broken: bool) -> void:
	# Update custom Guard bar / guard-broken state here
	pass


func _on_xp_changed(_current_xp: int, _xp_to_next_level: int, _level: int) -> void:
	# Update custom XP bar & level label here
	pass


func _on_element_changed(_active_element: String, _previous_element: String) -> void:
	# Update custom 4-element indicator (fire, ice, wind, lightning) here
	pass


func _on_skills_updated(
	_dash_cd: float,
	_dash_max: float,
	_parry_cd: float,
	_q_cd: float,
	_q_max: float,
	_ult_energy: float,
	_ult_active_left: float
) -> void:
	# Update custom Shift / Space / F / E skill cooldown & overdrive visuals here
	pass


func _on_boss_spawned(boss: Node) -> void:
	if is_instance_valid(boss) and boss.has_signal("boss_hp_changed"):
		boss.boss_hp_changed.connect(_on_boss_hp_changed)


func _on_boss_hp_changed(_current: float, _max_hp: float, _boss_name: String) -> void:
	# Update custom top-center Boss HP bar here (hide when _current <= 0.0)
	pass
