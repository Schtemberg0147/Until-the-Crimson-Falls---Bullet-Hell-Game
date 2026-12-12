extends Node

@export var thrall_scene: PackedScene = preload("res://core/enemies/thrall.tscn")
@export var acolyte_scene: PackedScene = preload("res://core/enemies/acolyte.tscn")
@export var arena_half_size: Vector2 = Vector2(1160.0, 1160.0)
@export var spawn_margin: float = 80.0
@export var max_active_enemies: int = 80
@export var phase_two_time: float = 45.0
@export var phase_one_interval: float = 1.2
@export var phase_two_interval: float = 1.1
@export var acolyte_spawn_chance: float = 0.35
@export var enemies_container_path: NodePath = NodePath("../EnemiesContainer")
@export var player_path: NodePath = NodePath("../Player")

var elapsed_time: float = 0.0

var _spawn_timer: float = 0.4
var _enemies_container: Node2D = null
var _player: Node2D = null


func _ready() -> void:
	_enemies_container = get_node_or_null(enemies_container_path) as Node2D
	_player = get_node_or_null(player_path) as Node2D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D


func _process(delta: float) -> void:
	if not is_instance_valid(_player) or _player.get("is_dead") == true:
		return

	elapsed_time += delta
	GameState.elapsed_time = elapsed_time

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_enemy()
		_spawn_timer = _get_current_spawn_interval()


func _get_current_spawn_interval() -> float:
	if elapsed_time < phase_two_time:
		return phase_one_interval
	var minutes_past_phase_two: float = (elapsed_time - phase_two_time) / 60.0
	return maxf(0.7, phase_two_interval - minutes_past_phase_two * 0.15)


func _spawn_enemy() -> void:
	if not is_instance_valid(_enemies_container):
		return
	if _enemies_container.get_child_count() >= max_active_enemies:
		return

	var scene_to_spawn: PackedScene = thrall_scene
	if elapsed_time >= phase_two_time and randf() < acolyte_spawn_chance:
		scene_to_spawn = acolyte_scene

	if scene_to_spawn == null:
		return

	var enemy := scene_to_spawn.instantiate() as Node2D
	if enemy == null:
		return

	enemy.global_position = _pick_spawn_position()
	_enemies_container.add_child(enemy)


func _pick_spawn_position() -> Vector2:
	var center: Vector2 = _player.global_position
	var view_half: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var half_x: float = view_half.x + spawn_margin
	var half_y: float = view_half.y + spawn_margin

	var fallback_pos: Vector2 = center + Vector2(half_x, 0.0)
	for _attempt in range(12):
		var edge: int = randi() % 4
		var candidate: Vector2
		match edge:
			0: # Top
				candidate = center + Vector2(randf_range(-half_x, half_x), -half_y)
			1: # Bottom
				candidate = center + Vector2(randf_range(-half_x, half_x), half_y)
			2: # Left
				candidate = center + Vector2(-half_x, randf_range(-half_y, half_y))
			_: # Right
				candidate = center + Vector2(half_x, randf_range(-half_y, half_y))

		candidate.x = clampf(candidate.x, -arena_half_size.x, arena_half_size.x)
		candidate.y = clampf(candidate.y, -arena_half_size.y, arena_half_size.y)
		fallback_pos = candidate

		if candidate.distance_to(center) >= 280.0:
			return candidate

	return fallback_pos.clamp(-arena_half_size, arena_half_size)
