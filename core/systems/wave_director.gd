class_name WaveDirector
extends Node

signal boss_spawned(boss: EnemyBase)
signal victory_achieved(first_endless_unlock: bool)

const TIME_MINI_BOSS_1: float = 180.0 # 03:00 — Briar Stalker
const TIME_HOUNDS_UNLOCK: float = 300.0 # 05:00 — Rift Hounds enter (25% -> 60%)
const TIME_MINI_BOSS_2: float = 360.0 # 06:00 — Censer Warden
const TIME_THRALLS_RETIRE: float = 480.0 # 08:00 — Thralls stop spawning completely; Rift Hounds only
const TIME_MINI_BOSS_3: float = 540.0 # 09:00 — The Hollow Lieutenant
const TIME_ACOLYTES_UNLOCK: float = 660.0 # 11:00 — Rift Hounds + Acolytes
const TIME_FINAL_BOSS: float = 720.0 # 12:00 — The Red-Eyed Architect + Weavers unlock
const TIME_STANDARD_CLEAR: float = 900.0 # 15:00 — Standard Mode clear / Endless start
const ENDLESS_BOSS_INTERVAL: float = 180.0 # Every 3 minutes (15:00, 18:00, 21:00...)

const COLOR_ELITE_THRALL: Color = Color(0.55, 0.08, 0.14, 1.0)
const COLOR_BRIAR_STALKER: Color = Color(0.52, 0.09, 0.22, 1.0)
const COLOR_CENSER_WARDEN: Color = Color(0.36, 0.08, 0.42, 1.0)
const COLOR_CORRUPTED_TINT: Color = Color(0.78, 0.12, 0.34, 1.0)

const ENDLESS_DUAL_PAIRS: Array = [
	["briar_stalker", "censer_warden"],
	["censer_warden", "hollow_lieutenant"],
	["hollow_lieutenant", "briar_stalker"],
]

@export var thrall_scene: PackedScene = preload("res://core/enemies/thrall.tscn")
@export var acolyte_scene: PackedScene = preload("res://core/enemies/acolyte.tscn")
@export var weaver_scene: PackedScene = preload("res://core/enemies/weaver.tscn")
@export var rift_hound_scene: PackedScene = preload("res://core/enemies/rift_hound.tscn")
@export var lieutenant_boss_scene: PackedScene = preload("res://core/enemies/lieutenant_boss.tscn")
@export var villain_boss_scene: PackedScene = preload("res://core/enemies/villain_boss.tscn")
@export var relic_chest_scene: PackedScene = preload("res://core/pickups/relic_chest.tscn")
@export var projectile_scene: PackedScene = preload("res://core/projectiles/projectile.tscn")

const MAX_SPAWNS_PER_FRAME: int = 1
const MAX_POOLED_SPAWNS_PER_FRAME: int = 4
const MAX_POOL_PER_MOB: int = 48
const MAX_SPAWN_QUEUE: int = 40

@export var arena_half_size: Vector2 = Vector2(1160.0, 1160.0)
@export var spawn_margin: float = 80.0
@export var max_active_enemies: int = 75
@export var enemies_container_path: NodePath = NodePath("../EnemiesContainer")
@export var player_path: NodePath = NodePath("../Player")

var elapsed_time: float = 0.0
var is_run_finished: bool = false

var _spawn_timer: float = 0.5
var _encirclement_timer: float = 28.0
var _recycle_timer: float = 0.6
var _sep_grid: Dictionary = {}
var _sep_mobs: Array[EnemyBase] = []
var _sep_cursor: int = 0
var _sep_bucket_pool: Array[Array] = []
var _sep_bucket_used: int = 0
var _last_emitted_minute: int = 0
var _spawn_queue: Array[Dictionary] = []
var _mob_pools: Dictionary = {}

var _briar_spawned: bool = false
var _censer_spawned: bool = false
var _lieutenant_spawned: bool = false
var _architect_spawned: bool = false
var _architect_defeated: bool = false

var _next_endless_boss_time: float = TIME_STANDARD_CLEAR # 15:00, 18:00, 21:00...
var _endless_cycle: int = 0

var _enemies_container: Node2D = null
var _player: Node2D = null

# Active boss behavior trackers keyed by instance_id -> Dictionary
var _active_bosses: Dictionary = {}
# Original crystal PointLight2D energies dimmed by Censer Wardens (light_instance_id -> float)
var _dimmed_crystal_lights: Dictionary = {}

static var _shared_rim_mat: CanvasItemMaterial = null


static func _get_shared_rim_mat() -> CanvasItemMaterial:
	if _shared_rim_mat == null:
		_shared_rim_mat = CanvasItemMaterial.new()
		_shared_rim_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _shared_rim_mat


func _ready() -> void:
	_enemies_container = get_node_or_null(enemies_container_path) as Node2D
	_player = get_node_or_null(player_path) as Node2D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D
	EnemyBase.prewarm_visual_scenes(["thrall", "rift_hound", "acolyte", "weaver"])
	PickupManager.ensure_xp_pool(get_tree())
	Projectile._ensure_pool(get_tree())


func _process(delta: float) -> void:
	if is_run_finished or not is_instance_valid(_player) or _player.get("is_dead") == true:
		return

	elapsed_time += delta
	GameState.run_time_sec = elapsed_time

	_check_minute_milestones()
	_check_scheduled_bosses()
	_update_active_boss_behaviors(delta)

	if not GameState.is_endless and _architect_defeated and elapsed_time >= TIME_FINAL_BOSS:
		_trigger_victory()
		return

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_wave_entry()
		_spawn_timer = get_current_spawn_interval()

	_update_encirclement_rings(delta)
	_drain_spawn_queue()
	_recycle_timer -= delta
	if _recycle_timer <= 0.0:
		_recycle_timer = 0.6
		_recycle_distant_mobs()


func _physics_process(_delta: float) -> void:
	if is_run_finished or not is_instance_valid(_player) or _player.get("is_dead") == true:
		return
	if (Engine.get_physics_frames() & 1) == 0:
		_update_crowd_separation()


func skip_seconds(amount: float) -> void:
	if is_run_finished:
		return
	elapsed_time = maxf(0.0, elapsed_time + amount)
	GameState.run_time_sec = elapsed_time
	_spawn_timer = minf(_spawn_timer, 0.25)
	print("[WaveDirector] Skipped +%.0fs -> %02d:%02d" % [amount, int(elapsed_time) / 60, int(elapsed_time) % 60])


func jump_to_time(target_seconds: float) -> void:
	if is_run_finished:
		return
	elapsed_time = maxf(0.0, target_seconds)
	GameState.run_time_sec = elapsed_time
	_last_emitted_minute = int(floor(elapsed_time / 60.0))
	_spawn_timer = 0.25

	# Mark earlier boss milestones as already passed so jumping doesn't pile up old bosses
	_briar_spawned = elapsed_time >= TIME_MINI_BOSS_1
	_censer_spawned = elapsed_time >= TIME_MINI_BOSS_2
	_lieutenant_spawned = elapsed_time >= TIME_MINI_BOSS_3
	_architect_spawned = elapsed_time >= TIME_FINAL_BOSS

	if elapsed_time >= TIME_STANDARD_CLEAR:
		var passed_cycles: int = int(floor((elapsed_time - TIME_STANDARD_CLEAR) / ENDLESS_BOSS_INTERVAL)) + 1
		_endless_cycle = passed_cycles
		_next_endless_boss_time = TIME_STANDARD_CLEAR + float(passed_cycles) * ENDLESS_BOSS_INTERVAL
	else:
		_endless_cycle = 0
		_next_endless_boss_time = TIME_STANDARD_CLEAR

	_encirclement_timer = 1.5
	print("[WaveDirector] Jumped to %02d:%02d" % [int(elapsed_time) / 60, int(elapsed_time) % 60])


func get_active_bosses() -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	for iid in _active_bosses.keys():
		var entry: Dictionary = _active_bosses[iid]
		var boss_raw: Variant = entry.get("node")
		if not is_instance_valid(boss_raw):
			_active_bosses.erase(iid)
			continue
		var boss_node := boss_raw as EnemyBase
		if boss_node != null:
			result.append(boss_node)
	return result


func get_current_phase_label() -> String:
	if elapsed_time < TIME_MINI_BOSS_1:
		return "00:00 - 03:00 | Approaching Briar Stalker"
	if elapsed_time < TIME_MINI_BOSS_2:
		return "03:00 - 06:00 | Briar Stalker & Swarm"
	if elapsed_time < TIME_MINI_BOSS_3:
		return "06:00 - 09:00 | Censer Warden & Dusk"
	if elapsed_time < TIME_FINAL_BOSS:
		return "09:00 - 12:00 | The Hollow Lieutenant"
	if elapsed_time < TIME_STANDARD_CLEAR or not GameState.is_endless:
		return "12:00 - 15:00 | The Red-Eyed Architect"
	return "15:00+ | Endless Crimson Abyss (Cycle %d)" % maxi(1, _endless_cycle)


func _check_minute_milestones() -> void:
	var current_minute: int = int(floor(elapsed_time / 60.0))
	while _last_emitted_minute < current_minute:
		_last_emitted_minute += 1
		EventBus.minute_reached.emit(_last_emitted_minute, GameState.is_endless)


func _check_scheduled_bosses() -> void:
	if not _briar_spawned and elapsed_time >= TIME_MINI_BOSS_1:
		_briar_spawned = true
		_spawn_mini_boss("briar_stalker", false, 0, true)

	if not _censer_spawned and elapsed_time >= TIME_MINI_BOSS_2:
		_censer_spawned = true
		_spawn_mini_boss("censer_warden", false, 0, true)

	if not _lieutenant_spawned and elapsed_time >= TIME_MINI_BOSS_3:
		_lieutenant_spawned = true
		_spawn_mini_boss("hollow_lieutenant", false, 0, true)

	if not _architect_spawned and elapsed_time >= TIME_FINAL_BOSS:
		_architect_spawned = true
		_spawn_final_architect()

	if GameState.is_endless and elapsed_time >= _next_endless_boss_time:
		_endless_cycle += 1
		_next_endless_boss_time += ENDLESS_BOSS_INTERVAL
		_spawn_endless_dual_mini_bosses(_endless_cycle)


func _get_endless_cycle_count() -> int:
	if not GameState.is_endless or elapsed_time < TIME_STANDARD_CLEAR:
		return 0
	return int(floor((elapsed_time - TIME_STANDARD_CLEAR) / ENDLESS_BOSS_INTERVAL)) + 1


func _get_endless_hp_multiplier(cycle_override: int = -1) -> float:
	var cycle: int = cycle_override if cycle_override >= 0 else _get_endless_cycle_count()
	if cycle <= 0:
		return 1.0
	# x1.45 HP scaling per 3-minute Endless cycle (15:00, 18:00, 21:00...)
	return pow(1.45, float(cycle))


func _get_endless_bullet_density_bonus(cycle_override: int = -1) -> int:
	var cycle: int = cycle_override if cycle_override >= 0 else _get_endless_cycle_count()
	return maxi(0, cycle * 2)


func _get_endless_cooldown_scale(cycle_override: int = -1) -> float:
	var cycle: int = cycle_override if cycle_override >= 0 else _get_endless_cycle_count()
	if cycle <= 0:
		return 1.0
	return maxf(0.55, pow(0.90, float(cycle)))


func get_time_hp_multiplier(time_sec: float = -1.0) -> float:
	var t: float = elapsed_time if time_sec < 0.0 else time_sec
	var mins: float = maxf(0.0, t / 60.0)
	if mins <= 3.0: # 00:00 -> 03:00: 1.0x -> 1.35x
		return lerpf(1.0, 1.35, mins / 3.0)
	if mins <= 5.0: # 03:00 -> 05:00: 1.35x -> 2.0x
		return lerpf(1.35, 2.0, (mins - 3.0) / 2.0)
	if mins <= 8.0: # 05:00 -> 08:00: 2.0x -> 3.8x
		return lerpf(2.0, 3.8, (mins - 5.0) / 3.0)
	if mins <= 11.0: # 08:00 -> 11:00: 3.8x -> 6.8x
		return lerpf(3.8, 6.8, (mins - 8.0) / 3.0)
	if mins <= 12.0: # 11:00 -> 12:00: 6.8x -> 8.5x
		return lerpf(6.8, 8.5, mins - 11.0)
	if mins <= 15.0: # 12:00 -> 15:00: 8.5x -> 14.0x
		return lerpf(8.5, 14.0, (mins - 12.0) / 3.0)
	# 15:00+ Endless: 14.0 * 1.30^(minutes_past_15)
	return 14.0 * pow(1.30, mins - 15.0)


func get_current_active_cap(time_sec: float = -1.0) -> int:
	var t: float = elapsed_time if time_sec < 0.0 else time_sec
	if t < 180.0: # 00:00 - 03:00
		return 36
	if t < 300.0: # 03:00 - 05:00
		return 45
	if t < 480.0: # 05:00 - 08:00
		return 55
	if t < 660.0: # 08:00 - 11:00
		return 65
	if t < 720.0: # 11:00 - 12:00
		return 70
	return 75


func get_current_spawn_interval(time_sec: float = -1.0) -> float:
	var t: float = elapsed_time if time_sec < 0.0 else time_sec
	if t < 180.0: # 00:00 - 03:00: 1.20s -> 0.80s
		return lerpf(1.20, 0.80, t / 180.0)
	if t < 300.0: # 03:00 - 05:00: 0.80s -> 0.55s
		return lerpf(0.80, 0.55, (t - 180.0) / 120.0)
	if t < 480.0: # 05:00 - 08:00: 0.55s -> 0.38s
		return lerpf(0.55, 0.38, (t - 300.0) / 180.0)
	if t < 660.0: # 08:00 - 11:00: 0.38s -> 0.28s
		return lerpf(0.38, 0.28, (t - 480.0) / 180.0)
	if t < 720.0: # 11:00 - 12:00: 0.28s -> 0.22s
		return lerpf(0.28, 0.22, (t - 660.0) / 60.0)
	if t < 900.0: # 12:00 - 15:00: 0.22s -> 0.16s
		return lerpf(0.22, 0.16, (t - 720.0) / 180.0)
	# 15:00+ Endless: floor at 0.15s
	var endless_mins: float = (t - 900.0) / 60.0
	return maxf(0.15, lerpf(0.16, 0.15, clampf(endless_mins / 3.0, 0.0, 1.0)))


func get_current_batch_size(time_sec: float = -1.0) -> int:
	var t: float = elapsed_time if time_sec < 0.0 else time_sec
	if t < 180.0: # 00:00 - 03:00: 3 -> 5
		return int(round(lerpf(3.0, 5.0, t / 180.0)))
	if t < 300.0: # 03:00 - 05:00: 5 -> 8
		return int(round(lerpf(5.0, 8.0, (t - 180.0) / 120.0)))
	if t < 480.0: # 05:00 - 08:00: 7 -> 11
		return int(round(lerpf(7.0, 11.0, (t - 300.0) / 180.0)))
	if t < 660.0: # 08:00 - 11:00: 9 -> 14
		return int(round(lerpf(9.0, 14.0, (t - 480.0) / 180.0)))
	if t < 720.0: # 11:00 - 12:00: 12 -> 16
		return int(round(lerpf(12.0, 16.0, (t - 660.0) / 60.0)))
	if t < 900.0: # 12:00 - 15:00: 14 -> 20
		return int(round(lerpf(14.0, 20.0, (t - 720.0) / 180.0)))
	# 15:00+ Endless: +3 batch size every 3:00
	var endless_steps: int = int(floor((t - 900.0) / 180.0))
	return 20 + endless_steps * 3


func _get_current_spawn_interval() -> float:
	return get_current_spawn_interval()


func pick_regular_mob_id(time_sec: float = -1.0, roll: float = -1.0) -> String:
	var t: float = elapsed_time if time_sec < 0.0 else time_sec
	var r: float = randf() if roll < 0.0 else roll

	if t < TIME_HOUNDS_UNLOCK:
		# 00:00 - 04:59: Thralls ONLY
		return "thrall"
	if t < TIME_THRALLS_RETIRE:
		# 05:00 - 07:59: Thralls + Rift Hounds (Rift Hounds ramp 25% -> 60%)
		var hound_chance: float = lerpf(0.25, 0.60, (t - TIME_HOUNDS_UNLOCK) / (TIME_THRALLS_RETIRE - TIME_HOUNDS_UNLOCK))
		return "rift_hound" if r < hound_chance else "thrall"
	if t < TIME_ACOLYTES_UNLOCK:
		# 08:00 - 10:59: Rift Hounds ONLY (Thralls completely retired at 08:00)
		return "rift_hound"
	if t < TIME_FINAL_BOSS:
		# 11:00 - 11:59: Rift Hounds + Acolytes
		return "acolyte" if r < 0.42 else "rift_hound"
	# 12:00 - 14:59 & 15:00+ Endless: Full late-game roster (Rift Hounds + Acolytes + Weavers)
	if r < 0.42:
		return "rift_hound"
	if r < 0.76:
		return "acolyte"
	return "weaver"


func _scene_for_mob_id(mob_id: String) -> PackedScene:
	match mob_id:
		"thrall":
			return thrall_scene
		"rift_hound":
			return rift_hound_scene
		"acolyte":
			return acolyte_scene
		"weaver":
			return weaver_scene
		_:
			return thrall_scene


func _spawn_wave_entry() -> void:
	if not is_instance_valid(_enemies_container) or not is_instance_valid(_player):
		return

	var cap: int = mini(get_current_active_cap(), max_active_enemies)
	var current_count: int = _get_active_enemy_count() + _spawn_queue.size()
	if current_count >= cap or _spawn_queue.size() >= MAX_SPAWN_QUEUE:
		return

	var batch: int = mini(get_current_batch_size(), cap - current_count)
	var t: float = elapsed_time
	var is_endless_phase: bool = t >= TIME_STANDARD_CLEAR

	# Distribute spawn positions by phase:
	# - 00:00..04:59: Clustered arcs outside Fog-of-War vision ring
	# - 05:00..07:59: Wider clustered arcs outside vision ring
	# - 08:00..10:59: Flank pincers (+90 / -90 deg relative to player movement)
	# - 11:00..11:59: Dense perimeter walls around Fog-of-War edge
	# - 12:00+: Continuous 360-degree finale encirclement pressure
	var arc_center_rad: float = randf() * TAU
	var move_vec: Vector2 = _player.get("velocity") if _player.get("velocity") is Vector2 else Vector2.ZERO
	if move_vec.length_squared() > 16.0:
		arc_center_rad = move_vec.angle()

	for i in range(batch):
		var mob_id: String = pick_regular_mob_id(t)
		var scene: PackedScene = _scene_for_mob_id(mob_id)
		var is_elite: bool = false
		if is_endless_phase:
			is_elite = randf() < 0.16
		elif t >= 180.0 and mob_id == "thrall":
			is_elite = randf() < 0.08
		elif t >= 480.0 and mob_id == "rift_hound":
			is_elite = randf() < 0.10

		var angle: float
		if t >= TIME_FINAL_BOSS:
			# 12:00+ Finale Surge: continuous 360° pressure around vision ring
			angle = (TAU * float(i) / float(maxi(1, batch))) + randf_range(-0.18, 0.18)
		elif t >= TIME_ACOLYTES_UNLOCK:
			# 11:00..11:59: dense perimeter wall arcs
			var wall_dir: float = arc_center_rad + (0.0 if (i % 2 == 0) else PI)
			angle = wall_dir + randf_range(-0.85, 0.85)
		elif t >= TIME_THRALLS_RETIRE:
			# 08:00..10:59: flank pincers (+90° / -90° from player heading)
			var flank_sign: float = 1.0 if (i % 2 == 0) else -1.0
			angle = arc_center_rad + flank_sign * (PI * 0.5) + randf_range(-0.42, 0.42)
		else:
			# 00:00..07:59: clustered arcs around the Fog-of-War perimeter
			angle = arc_center_rad + randf_range(-0.75, 0.75)

		var pos: Vector2 = _pick_vision_perimeter_position(angle)
		_enqueue_mob(scene, pos, is_elite, is_endless_phase and is_elite)


func _update_encirclement_rings(delta: float) -> void:
	if elapsed_time < TIME_HOUNDS_UNLOCK or not is_instance_valid(_enemies_container):
		return
	_encirclement_timer -= delta
	if _encirclement_timer > 0.0:
		return

	if elapsed_time < TIME_THRALLS_RETIRE:
		_encirclement_timer = 35.0
	elif elapsed_time < TIME_ACOLYTES_UNLOCK:
		_encirclement_timer = 28.0
	else:
		_encirclement_timer = 22.0

	var cap: int = mini(get_current_active_cap(), max_active_enemies)
	var available: int = cap - (_get_active_enemy_count() + _spawn_queue.size())
	if available <= 2 or _spawn_queue.size() >= MAX_SPAWN_QUEUE:
		return

	var ring_count: int = mini(available, mini(16, MAX_SPAWN_QUEUE - _spawn_queue.size()))
	var is_endless_phase: bool = elapsed_time >= TIME_STANDARD_CLEAR
	var base_rot: float = randf() * TAU
	for i in range(ring_count):
		var angle: float = base_rot + TAU * float(i) / float(ring_count)
		var mob_id: String = pick_regular_mob_id(elapsed_time)
		var scene: PackedScene = _scene_for_mob_id(mob_id)
		var pos: Vector2 = _pick_vision_perimeter_position(angle)
		_enqueue_mob(scene, pos, false, is_endless_phase)


func _enqueue_mob(scene: PackedScene, pos: Vector2, is_elite: bool, is_corrupted: bool) -> void:
	if _spawn_queue.size() >= MAX_SPAWN_QUEUE:
		return
	_spawn_queue.append({
		"scene": scene,
		"pos": pos,
		"is_elite": is_elite,
		"is_corrupted": is_corrupted,
	})


func _get_active_enemy_count() -> int:
	return get_tree().get_nodes_in_group("enemies").size()


func _mob_id_for_scene(scene: PackedScene) -> String:
	if scene == thrall_scene:
		return "thrall"
	if scene == acolyte_scene:
		return "acolyte"
	if scene == weaver_scene:
		return "weaver"
	if scene == rift_hound_scene:
		return "rift_hound"
	return ""


func return_pooled_mob(mob_id: String, enemy: EnemyBase) -> void:
	if mob_id.is_empty() or not is_instance_valid(enemy):
		return
	if mob_id == "thrall" and elapsed_time >= TIME_THRALLS_RETIRE:
		enemy.queue_free()
		return
	var bucket: Array
	if _mob_pools.has(mob_id):
		bucket = _mob_pools[mob_id] as Array
	else:
		bucket = []
		_mob_pools[mob_id] = bucket
	if bucket.size() < MAX_POOL_PER_MOB:
		bucket.append(enemy)
	else:
		enemy.queue_free()


func _drain_spawn_queue() -> void:
	if _spawn_queue.is_empty() or not is_instance_valid(_enemies_container):
		return
	var cap: int = mini(get_current_active_cap(), max_active_enemies)
	var active_cnt: int = _get_active_enemy_count()
	if active_cnt >= cap:
		_spawn_queue.clear()
		return
	var new_instantiates: int = 0
	var pooled_spawns: int = 0
	while not _spawn_queue.is_empty() and pooled_spawns < MAX_POOLED_SPAWNS_PER_FRAME and active_cnt < cap:
		var spec: Dictionary = _spawn_queue[0]
		var scene := spec["scene"] as PackedScene
		var is_elite: bool = bool(spec["is_elite"])
		var mob_id: String = _mob_id_for_scene(scene)
		var has_pooled: bool = (not is_elite) and (not mob_id.is_empty()) and _mob_pools.has(mob_id) and not (_mob_pools[mob_id] as Array).is_empty()
		if not has_pooled and new_instantiates >= MAX_SPAWNS_PER_FRAME:
			break
		_spawn_queue.pop_front()
		_spawn_mob(scene, spec["pos"] as Vector2, is_elite, bool(spec["is_corrupted"]))
		active_cnt += 1
		if has_pooled:
			pooled_spawns += 1
		else:
			new_instantiates += 1


func _update_crowd_separation() -> void:
	if not is_instance_valid(_enemies_container):
		return
	const INV_CELL: float = 1.0 / 48.0
	const SEP_RADIUS: float = 28.0
	const SEP_RADIUS_SQ: float = SEP_RADIUS * SEP_RADIUS
	const MAX_SEP_SPEED: float = 65.0
	const BATCH_SIZE: int = 32

	# Rebuild spatial hash using pooled bucket arrays (zero-allocation grid clear)
	if _sep_cursor == 0 or _sep_cursor >= _sep_mobs.size():
		_sep_bucket_used = 0
		_sep_grid.clear()
		_sep_mobs.clear()
		_sep_cursor = 0
		for child in _enemies_container.get_children():
			var e := child as EnemyBase
			if e == null or e.is_boss or e._is_dead:
				continue
			_sep_mobs.append(e)
			var p: Vector2 = e.position
			var cx: int = int(floor(p.x * INV_CELL))
			var cy: int = int(floor(p.y * INV_CELL))
			var key: int = (cx << 16) ^ (cy & 0xFFFF)
			if _sep_grid.has(key):
				(_sep_grid[key] as Array).append(e)
			else:
				var bucket: Array
				if _sep_bucket_used < _sep_bucket_pool.size():
					bucket = _sep_bucket_pool[_sep_bucket_used]
					bucket.clear()
				else:
					bucket = []
					_sep_bucket_pool.append(bucket)
				_sep_bucket_used += 1
				_sep_grid[key] = bucket
				bucket.append(e)

	if _sep_mobs.is_empty():
		return

	# Spread separation updates in slices (~42 mobs/frame) to prevent frame spikes at 220 mobs
	var end_idx: int = mini(_sep_cursor + BATCH_SIZE, _sep_mobs.size())
	for idx in range(_sep_cursor, end_idx):
		var e: EnemyBase = _sep_mobs[idx]
		if not is_instance_valid(e) or e._is_dead:
			continue
		var pos: Vector2 = e.position
		var cx: int = int(floor(pos.x * INV_CELL))
		var cy: int = int(floor(pos.y * INV_CELL))
		var push := Vector2.ZERO
		var neighbors_checked: int = 0
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var key: int = ((cx + dx) << 16) ^ ((cy + dy) & 0xFFFF)
				if not _sep_grid.has(key):
					continue
				var bucket: Array = _sep_grid[key]
				for other_var in bucket:
					var other := other_var as EnemyBase
					if other == e or not is_instance_valid(other):
						continue
					var diff: Vector2 = pos - other.position
					var d_sq: float = diff.length_squared()
					if d_sq > 0.01 and d_sq < SEP_RADIUS_SQ:
						var d: float = sqrt(d_sq)
						push += (diff / d) * ((SEP_RADIUS - d) / SEP_RADIUS) * MAX_SEP_SPEED
						neighbors_checked += 1
						if neighbors_checked >= 3:
							break
				if neighbors_checked >= 3:
					break
			if neighbors_checked >= 3:
				break
		e._soft_separation = push.limit_length(MAX_SEP_SPEED)

	_sep_cursor = 0 if end_idx >= _sep_mobs.size() else end_idx


func _recycle_distant_mobs() -> void:
	if not is_instance_valid(_enemies_container) or not is_instance_valid(_player):
		return
	const RECYCLE_DIST_SQ: float = 1100.0 * 1100.0
	var p_pos: Vector2 = _player.global_position
	var heading: Vector2 = _player.get("velocity") if _player.get("velocity") is Vector2 else Vector2.ZERO
	var base_angle: float = heading.angle() if heading.length_squared() > 16.0 else randf() * TAU

	for child in _enemies_container.get_children():
		var e := child as EnemyBase
		if e == null or e.is_boss or e._is_dead:
			continue
		if e.global_position.distance_squared_to(p_pos) > RECYCLE_DIST_SQ:
			var angle: float = base_angle + randf_range(-1.35, 1.35)
			e.global_position = _pick_vision_perimeter_position(angle)


func _spawn_mob(scene: PackedScene, explicit_pos: Vector2 = Vector2.INF, is_elite_variant: bool = false, is_corrupted_elite: bool = false) -> void:
	if scene == null or not is_instance_valid(_enemies_container):
		return

	var mob_id: String = _mob_id_for_scene(scene)
	var hp_mult: float = get_time_hp_multiplier()
	var density_bonus: int = _get_endless_bullet_density_bonus()
	var spawn_pos: Vector2 = explicit_pos if explicit_pos != Vector2.INF else _pick_spawn_position()
	var clamped_pos: Vector2 = spawn_pos.clamp(-arena_half_size, arena_half_size)

	if not is_elite_variant and not mob_id.is_empty() and _mob_pools.has(mob_id):
		var pool_arr: Array = _mob_pools[mob_id] as Array
		while not pool_arr.is_empty():
			var pooled_enemy := pool_arr.pop_back() as EnemyBase
			if is_instance_valid(pooled_enemy) and not pooled_enemy.is_queued_for_deletion():
				pooled_enemy.reactivate_from_pool(clamped_pos, hp_mult, density_bonus)
				return

	var enemy := scene.instantiate() as EnemyBase
	if enemy == null:
		return

	# Assign explicit canonical visual_id before add_child()
	if not mob_id.is_empty():
		enemy.visual_id = mob_id

	if is_elite_variant:
		enemy.scale *= Vector2(1.28, 1.28)
		enemy.max_hp *= 3.5 if is_corrupted_elite else 3.0
		enemy.xp_drop = 45 if is_corrupted_elite else 35
		enemy.knockback_resistance = maxf(enemy.knockback_resistance, 0.45)
		enemy.knockback_multiplier = minf(enemy.knockback_multiplier, 0.75)
		enemy.set_meta("is_elite", true)
		if is_corrupted_elite:
			enemy.set_meta("base_tint", Color(1.0, 0.68, 0.74, 1.0))
			var rim := Line2D.new()
			rim.material = _get_shared_rim_mat()
			rim.closed = true
			rim.width = 2.0
			rim.default_color = Color(0.95, 0.14, 0.34, 0.68)
			var rpts := PackedVector2Array()
			for ri in range(14):
				rpts.append(Vector2.from_angle(TAU * float(ri) / 14.0) * 18.0)
			rim.points = rpts
			enemy.add_child(rim)
		var body_poly := enemy.get_node_or_null("BodyVisual") as Polygon2D
		if body_poly != null:
			body_poly.color = COLOR_CORRUPTED_TINT if is_corrupted_elite else COLOR_ELITE_THRALL
		enemy.enemy_died.connect(_on_elite_died)
	elif not mob_id.is_empty():
		enemy._is_pooled_mob = true
		enemy._pool_mob_id = mob_id
		enemy._pool_owner = self
		enemy._base_max_hp = enemy.max_hp

	# Apply Endless bullet density scaling to radial casters
	if density_bonus > 0 and "ring_projectile_count" in enemy:
		enemy.ring_projectile_count += density_bonus

	enemy.max_hp *= hp_mult
	enemy.global_position = clamped_pos
	_enemies_container.add_child(enemy)


func _spawn_mini_boss(
	boss_id: String,
	is_corrupted: bool,
	endless_cycle: int,
	emit_banner: bool,
	spawn_offset: Vector2 = Vector2.ZERO
) -> EnemyBase:
	if not is_instance_valid(_enemies_container):
		return null

	var hp_mult: float = _get_endless_hp_multiplier(endless_cycle) if is_corrupted else 1.0
	var density_bonus: int = _get_endless_bullet_density_bonus(endless_cycle) if is_corrupted else 0
	var cd_scale: float = _get_endless_cooldown_scale(endless_cycle) if is_corrupted else 1.0

	var boss: EnemyBase = null
	var display_name: String = ""
	var subtitle: String = ""

	match boss_id:
		"briar_stalker":
			boss = rift_hound_scene.instantiate() as EnemyBase
			display_name = "Corrupted Briar Stalker" if is_corrupted else "Briar Stalker"
			subtitle = "Mini-Boss I — Hound of the Shattered Briar"
			if boss != null:
				boss.visual_id = "briar_stalker"
				boss.is_boss = true
				boss.boss_name = display_name
				boss.scale = Vector2(1.26, 1.26) if is_corrupted else Vector2(1.18, 1.18)
				boss.max_hp = 4500.0 * hp_mult
				boss.move_speed = 165.0
				boss.contact_damage = 16.0
				boss.knockback_resistance = 0.70
				boss.xp_drop = 0
				if "lunge_trigger_range" in boss:
					boss.lunge_trigger_range = 370.0
				if "telegraph_duration" in boss:
					boss.telegraph_duration = maxf(0.36, 0.55 * cd_scale)
				if "lunge_speed" in boss:
					boss.lunge_speed = 540.0 + float(endless_cycle) * 20.0
				if "lunge_duration" in boss:
					boss.lunge_duration = 0.58
				if "lunge_cooldown" in boss:
					boss.lunge_cooldown = maxf(0.65, 1.05 * cd_scale)
				if "parry_stagger_damage" in boss:
					boss.parry_stagger_damage = 160.0
				if "parry_lunge_stun" in boss:
					boss.parry_lunge_stun = 1.0
				_tint_boss_body(boss, COLOR_CORRUPTED_TINT if is_corrupted else COLOR_BRIAR_STALKER)

		"censer_warden":
			boss = weaver_scene.instantiate() as EnemyBase
			display_name = "Corrupted Censer Warden" if is_corrupted else "Censer Warden"
			subtitle = "Mini-Boss II — Keeper of the Dimming Thurible"
			if boss != null:
				boss.visual_id = "censer_warden"
				boss.is_boss = true
				boss.boss_name = display_name
				boss.boss_phase_thresholds = [0.50]
				boss.scale = Vector2(1.38, 1.38) if is_corrupted else Vector2(1.30, 1.30)
				boss.max_hp = 14000.0 * hp_mult
				boss.move_speed = 74.0
				boss.contact_damage = 16.0
				boss.knockback_resistance = 0.75
				boss.xp_drop = 0
				if "ring_interval" in boss:
					boss.ring_interval = maxf(1.25, 2.20 * cd_scale)
				if "telegraph_duration" in boss:
					boss.telegraph_duration = 0.42
				if "ring_projectile_count" in boss:
					boss.ring_projectile_count = 10 + density_bonus
				if "ring_projectile_speed" in boss:
					boss.ring_projectile_speed = 195.0 + float(endless_cycle) * 10.0
				_tint_boss_body(boss, COLOR_CORRUPTED_TINT if is_corrupted else COLOR_CENSER_WARDEN)

		"hollow_lieutenant":
			boss = lieutenant_boss_scene.instantiate() as EnemyBase
			display_name = "Corrupted Hollow Lieutenant" if is_corrupted else "The Hollow Lieutenant"
			subtitle = "Mini-Boss III — Herald of the Crimson Court"
			if boss != null:
				boss.visual_id = "hollow_lieutenant"
				boss.is_boss = true
				boss.boss_name = display_name
				boss.boss_phase_thresholds = [0.50]
				boss.set_meta("suppress_legacy_chest", true)
				boss.max_hp = 42000.0 * hp_mult
				boss.xp_drop = 0
				if "attack_interval" in boss:
					boss.attack_interval = maxf(1.35, 2.30 * cd_scale)
				boss.scale = Vector2(1.42, 1.42) if is_corrupted else Vector2(1.32, 1.32)
				if is_corrupted:
					_tint_boss_body(boss, COLOR_CORRUPTED_TINT)

		_:
			return null

	if boss == null:
		return null

	boss.knockback_multiplier = 0.30
	boss.knockback_stagger_duration = 0.0
	boss.max_knockback_speed = 140.0
	boss.set_meta("boss_id", boss_id)
	boss.set_meta("boss_name", display_name)
	boss.set_meta("is_corrupted", is_corrupted)

	var spawn_pos: Vector2 = (_pick_spawn_position() + spawn_offset).clamp(-arena_half_size, arena_half_size)
	boss.global_position = spawn_pos
	_enemies_container.add_child(boss)

	var iid: int = boss.get_instance_id()
	_active_bosses[iid] = {
		"node": boss,
		"boss_id": boss_id,
		"boss_name": display_name,
		"is_mini_boss": true,
		"is_corrupted": is_corrupted,
		"endless_cycle": endless_cycle,
		"density_bonus": density_bonus,
		"cd_scale": cd_scale,
		"special_timer": 2.2,
		"well_timer": 3.4,
		"reinforce_timer": 5.5,
		"spiral_angle": 0.0,
		"spiral_sign": 1.0,
		"orbit_sign": 1.0 if (randi() % 2 == 0) else -1.0,
	}

	boss.enemy_died.connect(_on_tracked_boss_died.bind(iid))

	if emit_banner:
		EventBus.mini_boss_spawned.emit(display_name, subtitle)
	boss_spawned.emit(boss)
	print("[WaveDirector] MINI-BOSS SPAWNED: %s (HP: %.0f)" % [display_name, boss.max_hp])
	return boss


func _spawn_final_architect() -> void:
	if villain_boss_scene == null or not is_instance_valid(_enemies_container):
		return

	var boss := villain_boss_scene.instantiate() as EnemyBase
	if boss == null:
		return

	var display_name: String = "The Red-Eyed Architect"
	var subtitle: String = "Final Boss — Weaver of the Crimson Eclipse"
	boss.visual_id = "red_eyed_architect"
	boss.is_boss = true
	boss.boss_name = display_name
	boss.boss_phase_thresholds = [0.65, 0.30]
	boss.scale = Vector2(1.24, 1.24)
	boss.max_hp = 110000.0
	boss.move_speed = 105.0
	boss.contact_damage = 22.0
	boss.xp_drop = 0
	if "attack_interval" in boss:
		boss.attack_interval = 2.00

	boss.knockback_multiplier = 0.30
	boss.knockback_stagger_duration = 0.0
	boss.max_knockback_speed = 140.0
	boss.set_meta("boss_id", "red_eyed_architect")
	boss.set_meta("boss_name", display_name)

	boss.global_position = _pick_spawn_position()
	_enemies_container.add_child(boss)

	var iid: int = boss.get_instance_id()
	_active_bosses[iid] = {
		"node": boss,
		"boss_id": "red_eyed_architect",
		"boss_name": display_name,
		"is_mini_boss": false,
		"is_corrupted": false,
		"endless_cycle": 0,
		"density_bonus": 0,
		"cd_scale": 1.0,
	}

	boss.enemy_died.connect(_on_tracked_boss_died.bind(iid))
	if boss.has_signal("boss_defeated"):
		boss.boss_defeated.connect(_on_final_architect_defeated)
	if boss.has_signal("singularity_elites_requested"):
		boss.singularity_elites_requested.connect(_on_architect_singularity_elites)

	EventBus.mini_boss_spawned.emit(display_name, subtitle)
	boss_spawned.emit(boss)
	print("[WaveDirector] FINAL BOSS SPAWNED: %s (HP: %.0f)" % [display_name, boss.max_hp])


func _spawn_endless_dual_mini_bosses(cycle: int) -> void:
	var pair: Array = ENDLESS_DUAL_PAIRS[(cycle - 1) % ENDLESS_DUAL_PAIRS.size()]
	var id_a: String = String(pair[0])
	var id_b: String = String(pair[1])

	var boss_a: EnemyBase = _spawn_mini_boss(id_a, true, cycle, false, Vector2(-90.0, -40.0))
	var boss_b: EnemyBase = _spawn_mini_boss(id_b, true, cycle, false, Vector2(90.0, 40.0))

	var name_a: String = String(boss_a.get_meta("boss_name", id_a)) if boss_a != null else id_a
	var name_b: String = String(boss_b.get_meta("boss_name", id_b)) if boss_b != null else id_b
	var banner_subtitle: String = "Endless Cycle %d (+%d%% HP) — %s & %s" % [
		cycle,
		int(round((_get_endless_hp_multiplier(cycle) - 1.0) * 100.0)),
		name_a,
		name_b,
	]
	EventBus.mini_boss_spawned.emit("Corrupted Twin Heralds", banner_subtitle)
	print("[WaveDirector] ENDLESS DUAL MINI-BOSSES (Cycle %d): %s & %s" % [cycle, name_a, name_b])


func _update_active_boss_behaviors(delta: float) -> void:
	var has_censer_warden: bool = false
	var censer_positions: Array[Vector2] = []

	for iid in _active_bosses.keys():
		var entry: Dictionary = _active_bosses[iid]
		var boss_raw: Variant = entry.get("node")
		if not is_instance_valid(boss_raw):
			_active_bosses.erase(iid)
			continue
		var boss := boss_raw as EnemyBase
		if boss == null or boss.current_hp <= 0.0:
			continue

		var boss_id: String = String(entry.get("boss_id", ""))
		match boss_id:
			"censer_warden":
				has_censer_warden = true
				censer_positions.append(boss.global_position)
				_tick_censer_warden(boss, entry, delta)
			"hollow_lieutenant":
				_tick_hollow_lieutenant(boss, entry, delta)
			"red_eyed_architect":
				_tick_red_eyed_architect(boss, entry, delta)

	_update_crystal_dimming(has_censer_warden, censer_positions)


func _tick_censer_warden(boss: EnemyBase, entry: Dictionary, delta: float) -> void:
	if not is_instance_valid(_player):
		return

	# Orbiting caster drift around mid-range
	var to_boss: Vector2 = boss.global_position - _player.global_position
	var dist: float = to_boss.length()
	if dist > 160.0 and dist < 380.0:
		var tangent: Vector2 = Vector2(-to_boss.y, to_boss.x).normalized() * float(entry.get("orbit_sign", 1.0))
		boss.global_position = (boss.global_position + tangent * 64.0 * delta).clamp(-arena_half_size, arena_half_size)

	# 1. Swinging Censer Spiral: alternating offset 10-orb crimson spirals
	var timer: float = float(entry.get("special_timer", 2.2)) - delta * boss.get_cooldown_rate()
	if timer <= 0.0:
		var angle_deg: float = float(entry.get("spiral_angle", 0.0))
		var swing_sign: float = float(entry.get("spiral_sign", 1.0))
		var count: int = 10 + int(entry.get("density_bonus", 0))
		_fire_radial_spiral(boss.global_position, count, angle_deg, 185.0, 12.0)
		entry["spiral_angle"] = fmod(angle_deg + 18.0 * swing_sign, 360.0)
		entry["spiral_sign"] = -swing_sign
		timer = maxf(1.25, 2.3 * float(entry.get("cd_scale", 1.0)))
	entry["special_timer"] = timer

	# 2. Gravity Tether Well: 0.75s crimson floor circle gently pulling player inward before exploding
	var well_timer: float = float(entry.get("well_timer", 3.4)) - delta * boss.get_cooldown_rate()
	if well_timer <= 0.0:
		var proj_parent: Node = get_tree().get_first_node_in_group("projectiles_container")
		if proj_parent == null:
			proj_parent = _enemies_container
		var lead_pos: Vector2 = _player.global_position + (_player.get("velocity") * 0.18 if _player.get("velocity") is Vector2 else Vector2.ZERO)
		BossHazards.spawn_gravity_tether_well(proj_parent, lead_pos.clamp(-arena_half_size, arena_half_size), 115.0, 0.75, 135.0, 18.0)
		well_timer = maxf(2.8, 4.6 * float(entry.get("cd_scale", 1.0)))
	entry["well_timer"] = well_timer

	# 3. Cultist Call (< 50% HP): summons a tight flank squad
	if boss.current_hp <= boss.max_hp * 0.50:
		boss.set_meta("boss_phase", 2)
		var call_timer: float = float(entry.get("reinforce_timer", 4.5)) - delta * boss.get_cooldown_rate()
		if call_timer <= 0.0:
			var cap: int = mini(get_current_active_cap(), max_active_enemies)
			if is_instance_valid(_enemies_container) and _get_active_enemy_count() < cap:
				var squad_scene: PackedScene = rift_hound_scene if elapsed_time >= TIME_THRALLS_RETIRE else thrall_scene
				var base_a: float = (_player.global_position - boss.global_position).angle()
				for s_off in [-0.7, -0.25, 0.25, 0.7]:
					var s_pos: Vector2 = _player.global_position + Vector2.from_angle(base_a + PI + float(s_off)) * 220.0
					_spawn_mob(squad_scene, s_pos)
			call_timer = maxf(4.2, 6.5 * float(entry.get("cd_scale", 1.0)))
		entry["reinforce_timer"] = call_timer


func _tick_hollow_lieutenant(boss: EnemyBase, entry: Dictionary, delta: float) -> void:
	if not is_instance_valid(_player):
		return

	# Light escort reinforcements respecting Thrall retirement at 08:00 (lieutenant_boss.gd drives all 3 boss attacks + Phase 2 Abyssal Cage)
	var reinforce_timer: float = float(entry.get("reinforce_timer", 7.5)) - delta
	if reinforce_timer <= 0.0:
		var cap: int = mini(get_current_active_cap(), max_active_enemies)
		if is_instance_valid(_enemies_container) and _get_active_enemy_count() < cap:
			var escort_scene: PackedScene = rift_hound_scene if elapsed_time >= TIME_THRALLS_RETIRE else thrall_scene
			for i in range(3):
				var angle: float = TAU * float(i) / 3.0 + randf_range(-0.25, 0.25)
				var pos: Vector2 = boss.global_position + Vector2.from_angle(angle) * 115.0
				_spawn_mob(escort_scene, pos)
		reinforce_timer = maxf(5.5, 8.0 * float(entry.get("cd_scale", 1.0)))
	entry["reinforce_timer"] = reinforce_timer


func _tick_red_eyed_architect(_boss: EnemyBase, _entry: Dictionary, _delta: float) -> void:
	# villain_boss.gd handles all 3 phases (Crimson Astrolabe + Key Orbs, Eclipse Cross-Grid,
	# Sanctum Hunter Lance, Sovereign Singularity, and Crimson Collapse).
	pass


func _on_architect_singularity_elites(center: Vector2, count: int) -> void:
	if not is_instance_valid(_enemies_container):
		return
	var cap: int = mini(get_current_active_cap(), max_active_enemies)
	var room: int = maxi(0, cap - _get_active_enemy_count())
	var n_spawn: int = mini(count, room)
	for i in range(n_spawn):
		var a: float = TAU * float(i) / float(maxi(1, n_spawn))
		var pos: Vector2 = center + Vector2.from_angle(a) * 170.0
		var scene: PackedScene = acolyte_scene if (i % 2 == 0) else rift_hound_scene
		_spawn_mob(scene, pos, true, elapsed_time >= TIME_STANDARD_CLEAR)


func _update_crystal_dimming(has_censer_warden: bool, censer_positions: Array[Vector2]) -> void:
	var crystals: Array[Node] = _find_sanctum_crystals()
	var active_dimmed_ids: Dictionary = {}

	if has_censer_warden:
		for crystal in crystals:
			var crystal_2d := crystal as Node2D
			if crystal_2d == null:
				continue
			var is_near: bool = false
			for pos in censer_positions:
				if crystal_2d.global_position.distance_to(pos) <= 380.0:
					is_near = true
					break
			if not is_near:
				continue

			for light in _get_crystal_lights(crystal_2d):
				var lid: int = light.get_instance_id()
				active_dimmed_ids[lid] = true
				if not _dimmed_crystal_lights.has(lid):
					_dimmed_crystal_lights[lid] = {
						"node": light,
						"orig_energy": light.energy,
					}
				var orig_e: float = float(_dimmed_crystal_lights[lid]["orig_energy"])
				light.energy = lerpf(light.energy, orig_e * 0.28, 0.12)

	# Restore any crystal lights no longer near a living Censer Warden
	for lid in _dimmed_crystal_lights.keys():
		if active_dimmed_ids.has(lid):
			continue
		var info: Dictionary = _dimmed_crystal_lights[lid]
		var light_raw: Variant = info.get("node")
		if is_instance_valid(light_raw):
			var light := light_raw as PointLight2D
			if light != null:
				light.energy = float(info.get("orig_energy", 1.0))
		_dimmed_crystal_lights.erase(lid)


func _find_sanctum_crystals() -> Array[Node]:
	var found: Array[Node] = []
	var seen: Dictionary = {}
	for grp in ["sanctum_crystals", "healing_crystals", "crystals"]:
		for n in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(n) and not seen.has(n.get_instance_id()):
				seen[n.get_instance_id()] = true
				found.append(n)
	return found


func _get_crystal_lights(crystal: Node) -> Array[PointLight2D]:
	var lights: Array[PointLight2D] = []
	if crystal is PointLight2D:
		lights.append(crystal as PointLight2D)
	for child in crystal.find_children("*", "PointLight2D", true, false):
		if child is PointLight2D:
			lights.append(child as PointLight2D)
	return lights


func _fire_at_nearest_sanctum_crystal(origin: Vector2, phase: int) -> void:
	var crystals: Array[Node] = _find_sanctum_crystals()
	var best: Node2D = null
	var best_dist: float = INF
	for c in crystals:
		var c2d := c as Node2D
		if c2d == null or not c2d.visible:
			continue
		if c2d.get("is_shattered") == true:
			continue
		var d: float = origin.distance_to(c2d.global_position)
		if d < best_dist:
			best_dist = d
			best = c2d

	if best == null:
		return

	var dir: Vector2 = (best.global_position - origin).normalized()
	if dir.length_squared() < 0.001:
		return

	var volley: int = 1 if phase == 1 else (2 if phase == 2 else 3)
	for i in range(volley):
		var spread: float = (float(i) - float(volley - 1) * 0.5) * 8.0
		_spawn_enemy_projectile(origin + dir * 32.0, dir.rotated(deg_to_rad(spread)), 290.0, 16.0)

	# Direct sanctum pressure if crystal supports damage API
	if best_dist <= 520.0:
		if best.has_method("take_damage"):
			best.take_damage(15.0 * float(phase))
		elif best.has_method("damage_crystal"):
			best.damage_crystal(15.0 * float(phase))


func _fire_radial_spiral(origin: Vector2, count: int, angle_offset_deg: float, speed: float, damage: float) -> void:
	if count <= 0:
		return
	var step: float = TAU / float(count)
	var base_rad: float = deg_to_rad(angle_offset_deg)
	for i in range(count):
		var dir: Vector2 = Vector2.from_angle(base_rad + step * float(i))
		_spawn_enemy_projectile(origin + dir * 28.0, dir, speed, damage)


func _fire_shockwave_cleave(origin: Vector2, aim_dir: Vector2, count: int, arc_deg: float, speed: float, damage: float) -> void:
	if count <= 0:
		return
	var half_arc: float = arc_deg * 0.5
	for i in range(count):
		var t: float = 0.5 if count == 1 else float(i) / float(count - 1)
		var deg: float = lerpf(-half_arc, half_arc, t)
		var dir: Vector2 = aim_dir.rotated(deg_to_rad(deg))
		_spawn_enemy_projectile(origin + dir * 34.0, dir, speed, damage)


func _spawn_enemy_projectile(pos: Vector2, dir: Vector2, speed: float, damage: float) -> void:
	if projectile_scene == null:
		return
	var parent_node: Node = get_tree().get_first_node_in_group("projectiles_container")
	if parent_node == null:
		parent_node = _enemies_container
	if parent_node == null:
		return

	var proj := projectile_scene.instantiate() as Projectile
	if proj == null:
		return
	proj.global_position = pos
	proj.direction = dir.normalized()
	proj.speed = speed
	proj.damage = damage
	parent_node.add_child(proj)


func _on_tracked_boss_died(boss: EnemyBase, iid: int) -> void:
	var entry: Dictionary = _active_bosses.get(iid, {})
	_active_bosses.erase(iid)

	var boss_id: String = String(entry.get("boss_id", boss.get_meta("boss_id", "mini_boss")))
	var is_mini_boss: bool = bool(entry.get("is_mini_boss", true))
	var drop_pos: Vector2 = boss.global_position if is_instance_valid(boss) else Vector2.ZERO

	if is_mini_boss:
		EventBus.mini_boss_defeated.emit(boss_id, drop_pos)
		_drop_relic_chest(drop_pos, boss_id)
		PickupManager.spawn_magnet_orb(get_tree(), (drop_pos + Vector2(38.0, 0.0)).clamp(-arena_half_size, arena_half_size))
		print("[WaveDirector] MINI-BOSS DEFEATED: %s -> Dropped Sanctum Relic Chest + Veil Magnet Orb" % boss_id)
	elif boss_id == "red_eyed_architect":
		_on_final_architect_defeated(boss)


func _on_elite_died(enemy: EnemyBase) -> void:
	if not is_instance_valid(enemy):
		return
	var pos: Vector2 = enemy.global_position.clamp(-arena_half_size, arena_half_size)
	var roll: float = randf()
	if roll < 0.22:
		PickupManager.spawn_magnet_orb(get_tree(), pos)
	elif roll < 0.57:
		PickupManager.spawn_sustain_shard(get_tree(), pos, "auto")


func _drop_relic_chest(pos: Vector2, source_boss_id: String) -> void:
	if relic_chest_scene == null:
		return
	var chest := relic_chest_scene.instantiate() as RelicChest
	if chest == null:
		return
	chest.global_position = pos.clamp(-arena_half_size, arena_half_size)
	chest.source_boss_id = source_boss_id

	var pickups_parent: Node = get_tree().get_first_node_in_group("pickups_container")
	if pickups_parent == null:
		pickups_parent = get_parent()
	if pickups_parent != null:
		pickups_parent.call_deferred("add_child", chest)


func _on_final_architect_defeated(_boss: EnemyBase) -> void:
	if _architect_defeated:
		return
	_architect_defeated = true
	if not GameState.is_endless:
		_trigger_victory()


func _trigger_victory() -> void:
	if is_run_finished:
		return
	is_run_finished = true
	var first_unlock: bool = not GameState.endless_unlocked
	GameState.unlock_endless()
	EventBus.run_ended.emit(true)
	print("[WaveDirector] VICTORY! Endless Mode unlocked: %s" % str(GameState.endless_unlocked))
	victory_achieved.emit(first_unlock)


func _tint_boss_body(boss: EnemyBase, tint: Color) -> void:
	var body_poly := boss.get_node_or_null("BodyVisual") as Polygon2D
	if body_poly != null:
		body_poly.color = tint


func _pick_vision_perimeter_position(angle_rad: float) -> Vector2:
	if not is_instance_valid(_player):
		return Vector2.ZERO
	var center: Vector2 = _player.global_position
	var radius: float = randf_range(470.0, 560.0)
	var vision_light := _player.get_node_or_null("VisionLight") as PointLight2D
	if vision_light != null:
		radius = maxf(radius, vision_light.texture_scale * 220.0 + 45.0)
	var candidate: Vector2 = center + Vector2.from_angle(angle_rad) * radius
	candidate.x = clampf(candidate.x, -arena_half_size.x, arena_half_size.x)
	candidate.y = clampf(candidate.y, -arena_half_size.y, arena_half_size.y)
	# If clamped right near a corner wall close to the player, nudge along tangent inside bounds
	if candidate.distance_to(center) < 300.0:
		candidate = (center - Vector2.from_angle(angle_rad) * radius).clamp(-arena_half_size, arena_half_size)
	return candidate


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
