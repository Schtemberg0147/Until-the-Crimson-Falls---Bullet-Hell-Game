extends Node

signal boss_spawned(boss: EnemyBase)
signal victory_achieved(first_endless_unlock: bool)

const ELITE_THRALL_COLOR: Color = Color(0.55, 0.08, 0.14, 1.0)

@export var thrall_scene: PackedScene = preload("res://core/enemies/thrall.tscn")
@export var acolyte_scene: PackedScene = preload("res://core/enemies/acolyte.tscn")
@export var weaver_scene: PackedScene = preload("res://core/enemies/weaver.tscn")
@export var rift_hound_scene: PackedScene = preload("res://core/enemies/rift_hound.tscn")
@export var lieutenant_boss_scene: PackedScene = preload("res://core/enemies/lieutenant_boss.tscn")
@export var villain_boss_scene: PackedScene = preload("res://core/enemies/villain_boss.tscn")

@export var arena_half_size: Vector2 = Vector2(1160.0, 1160.0)
@export var spawn_margin: float = 80.0
@export var max_active_enemies: int = 90
@export var enemies_container_path: NodePath = NodePath("../EnemiesContainer")
@export var player_path: NodePath = NodePath("../Player")

var elapsed_time: float = 0.0
var is_run_finished: bool = false

var _spawn_timer: float = 0.5
var _lieutenant_spawned: bool = false
var _villain_spawned: bool = false
var _villain_defeated: bool = false
var _next_endless_boss_time: float = 1080.0 # 18:00 (3 min past 15:00)
var _endless_boss_toggle: int = 0

var _enemies_container: Node2D = null
var _player: Node2D = null


func _ready() -> void:
	_enemies_container = get_node_or_null(enemies_container_path) as Node2D
	_player = get_node_or_null(player_path) as Node2D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D


func _process(delta: float) -> void:
	if is_run_finished or not is_instance_valid(_player) or _player.get("is_dead") == true:
		return

	elapsed_time += delta
	GameState.elapsed_time = elapsed_time

	_check_scheduled_bosses()

	if not GameState.is_endless and _villain_defeated and elapsed_time >= 720.0:
		_trigger_victory()
		return

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_wave_entry()
		_spawn_timer = _get_current_spawn_interval()


func skip_seconds(amount: float) -> void:
	if is_run_finished:
		return
	elapsed_time = maxf(0.0, elapsed_time + amount)
	GameState.elapsed_time = elapsed_time
	_spawn_timer = minf(_spawn_timer, 0.25)
	print("[WaveSpawner] Skipped +%.0fs -> %02d:%02d" % [amount, int(elapsed_time) / 60, int(elapsed_time) % 60])


func jump_to_time(target_seconds: float) -> void:
	if is_run_finished:
		return
	elapsed_time = maxf(0.0, target_seconds)
	GameState.elapsed_time = elapsed_time
	_spawn_timer = 0.25

	# Prevent earlier bosses from double-spawning when jumping straight to later timestamps
	_lieutenant_spawned = elapsed_time >= 450.0
	_villain_spawned = elapsed_time >= 720.0
	if elapsed_time > 900.0:
		var steps: int = int(floor((elapsed_time - 900.0) / 180.0)) + 1
		_next_endless_boss_time = 900.0 + float(steps) * 180.0
	else:
		_next_endless_boss_time = 1080.0

	print("[WaveSpawner] Jumped to %02d:%02d" % [int(elapsed_time) / 60, int(elapsed_time) % 60])


func _check_scheduled_bosses() -> void:
	if not _lieutenant_spawned and elapsed_time >= 450.0: # 7:30
		_lieutenant_spawned = true
		_spawn_boss(lieutenant_boss_scene, false)

	if not _villain_spawned and elapsed_time >= 720.0: # 12:00
		_villain_spawned = true
		_spawn_boss(villain_boss_scene, true)

	if GameState.is_endless and elapsed_time >= _next_endless_boss_time:
		_next_endless_boss_time += 180.0 # Every 3 minutes past 15:00
		var scene: PackedScene = lieutenant_boss_scene if (_endless_boss_toggle % 2 == 0) else villain_boss_scene
		_endless_boss_toggle += 1
		_spawn_boss(scene, false, true)


func _get_endless_minutes() -> int:
	if not GameState.is_endless or elapsed_time < 900.0:
		return 0
	return int(floor((elapsed_time - 900.0) / 60.0))


func _get_endless_hp_multiplier() -> float:
	var mins: int = _get_endless_minutes()
	if mins <= 0:
		return 1.0
	return pow(1.20, float(mins))


func _get_current_spawn_interval() -> float:
	var t: float = elapsed_time
	if t < 150.0: # 0:00 - 2:30
		return lerpf(1.2, 0.9, t / 150.0)
	if t < 300.0: # 2:30 - 5:00
		return 0.95
	if t < 450.0: # 5:00 - 7:30
		return 0.90
	if t < 570.0: # 7:30 - 9:30 (Lieutenant Boss + light Thrall support)
		return 1.60
	if t < 720.0: # 9:30 - 12:00 (Rift Hounds + mixed formations)
		return 0.85
	if t < 900.0 or not GameState.is_endless: # 12:00 - 15:00 (Villain + minion pressure)
		return 1.25

	# Endless Mode past 15:00: tighten spawn interval by 12% every 60s
	var mins: int = _get_endless_minutes()
	return maxf(0.35, 0.85 * pow(0.88, float(mins)))


func _spawn_wave_entry() -> void:
	if not is_instance_valid(_enemies_container):
		return
	if _enemies_container.get_child_count() >= max_active_enemies:
		return

	var t: float = elapsed_time
	var roll: float = randf()

	if t < 90.0:
		# 0:00 - 1:30: Obsidian Thralls ramp
		_spawn_mob(thrall_scene)
	elif t < 150.0:
		# 1:30 - 2:30: Thralls + Acolytes begin
		if roll < 0.25:
			_spawn_mob(acolyte_scene)
		else:
			_spawn_mob(thrall_scene)
	elif t < 300.0:
		# 2:30 - 5:00: Thralls + Acolyte squads
		if roll < 0.14:
			var squad_pos: Vector2 = _pick_spawn_position()
			_spawn_mob(acolyte_scene, squad_pos + Vector2(-24, 0))
			_spawn_mob(acolyte_scene, squad_pos + Vector2(24, 0))
		elif roll < 0.40:
			_spawn_mob(acolyte_scene)
		else:
			_spawn_mob(thrall_scene)
	elif t < 450.0:
		# 5:00 - 7:30: Chitin Weavers + occasional Elite Thralls
		if roll < 0.20:
			_spawn_mob(weaver_scene)
		elif roll < 0.45:
			_spawn_mob(acolyte_scene)
		else:
			var is_elite: bool = randf() < 0.15
			_spawn_mob(thrall_scene, Vector2.INF, is_elite)
	elif t < 570.0:
		# 7:30 - 9:30: Light Thrall support during Lieutenant phase
		_spawn_mob(thrall_scene)
	elif t < 720.0:
		# 9:30 - 12:00: Rift Hounds + mixed Acolyte/Weaver formations
		if roll < 0.30:
			_spawn_mob(rift_hound_scene)
		elif roll < 0.55:
			_spawn_mob(acolyte_scene)
		elif roll < 0.75:
			_spawn_mob(weaver_scene)
		else:
			var is_elite: bool = randf() < 0.18
			_spawn_mob(thrall_scene, Vector2.INF, is_elite)
	else:
		# 12:00 - 15:00+ (Villain pressure & Endless Mode)
		if roll < 0.28:
			_spawn_mob(rift_hound_scene)
		elif roll < 0.52:
			_spawn_mob(acolyte_scene)
		elif roll < 0.70:
			_spawn_mob(weaver_scene)
		else:
			var is_elite: bool = randf() < 0.20
			_spawn_mob(thrall_scene, Vector2.INF, is_elite)


func _spawn_mob(scene: PackedScene, explicit_pos: Vector2 = Vector2.INF, is_elite_thrall: bool = false) -> void:
	if scene == null or not is_instance_valid(_enemies_container):
		return

	var enemy := scene.instantiate() as EnemyBase
	if enemy == null:
		return

	var hp_mult: float = _get_endless_hp_multiplier()
	if is_elite_thrall:
		enemy.scale = Vector2(1.6, 1.6)
		enemy.max_hp *= 6.0
		enemy.xp_drop = 45
		enemy.knockback_resistance = 0.5
		var body_poly: Polygon2D = enemy.get_node_or_null("BodyVisual") as Polygon2D
		if body_poly != null:
			body_poly.color = ELITE_THRALL_COLOR

	enemy.max_hp *= hp_mult
	var spawn_pos: Vector2 = explicit_pos if explicit_pos != Vector2.INF else _pick_spawn_position()
	enemy.global_position = spawn_pos.clamp(-arena_half_size, arena_half_size)
	_enemies_container.add_child(enemy)


func _spawn_boss(scene: PackedScene, is_final_villain: bool, is_endless_elite: bool = false) -> void:
	if scene == null or not is_instance_valid(_enemies_container):
		return

	var boss := scene.instantiate() as EnemyBase
	if boss == null:
		return

	var hp_mult: float = _get_endless_hp_multiplier()
	if is_endless_elite:
		hp_mult *= 1.35
		if "boss_name" in boss:
			boss.boss_name = "Elite " + String(boss.boss_name)
		boss.scale = Vector2(1.15, 1.15)

	boss.max_hp *= hp_mult
	boss.global_position = _pick_spawn_position()
	_enemies_container.add_child(boss)

	if is_final_villain and boss.has_signal("boss_defeated"):
		boss.boss_defeated.connect(_on_final_villain_defeated)

	print("[WaveSpawner] BOSS SPAWNED: %s (HP: %.0f)" % [boss.get("boss_name"), boss.max_hp])
	boss_spawned.emit(boss)


func _on_final_villain_defeated(_boss: EnemyBase) -> void:
	_villain_defeated = true
	if not GameState.is_endless:
		_trigger_victory()


func _trigger_victory() -> void:
	if is_run_finished:
		return
	is_run_finished = true
	var first_unlock: bool = not GameState.endless_unlocked
	GameState.unlock_endless()
	print("[WaveSpawner] VICTORY! Endless Mode unlocked: %s" % str(GameState.endless_unlocked))
	victory_achieved.emit(first_unlock)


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
