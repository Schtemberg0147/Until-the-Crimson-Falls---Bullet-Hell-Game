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

@export var arena_half_size: Vector2 = Vector2(1160.0, 1160.0)
@export var spawn_margin: float = 80.0
@export var max_active_enemies: int = 145
@export var enemies_container_path: NodePath = NodePath("../EnemiesContainer")
@export var player_path: NodePath = NodePath("../Player")

var elapsed_time: float = 0.0
var is_run_finished: bool = false

var _spawn_timer: float = 0.5
var _last_emitted_minute: int = 0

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


func _ready() -> void:
	_enemies_container = get_node_or_null(enemies_container_path) as Node2D
	_player = get_node_or_null(player_path) as Node2D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D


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

	print("[WaveDirector] Jumped to %02d:%02d" % [int(elapsed_time) / 60, int(elapsed_time) % 60])


func get_active_bosses() -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	for entry in _active_bosses.values():
		var boss_node := entry.get("node") as EnemyBase
		if is_instance_valid(boss_node):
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
	# +25% HP scaling per 3-minute Endless cycle (15:00, 18:00, 21:00...)
	return pow(1.25, float(cycle))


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
	if mins <= 6.0:
		# Gentle +8% HP per minute from 00:00 to 06:00
		return 1.0 + 0.08 * mins
	if mins <= 15.0:
		# Escalate to +14% HP per minute from 06:00 to 15:00 (continuous at 6:00 = 1.48x)
		return 1.48 + 0.14 * (mins - 6.0)
	# Escalate to +18% HP per minute in Endless 15:00+ (continuous at 15:00 = 2.74x)
	return 2.74 + 0.18 * (mins - 15.0)


func get_current_active_cap(time_sec: float = -1.0) -> int:
	var t: float = elapsed_time if time_sec < 0.0 else time_sec
	if t < 180.0: # 00:00 - 03:00
		return 65
	if t < 300.0: # 03:00 - 05:00
		return 80
	if t < 480.0: # 05:00 - 08:00
		return 95
	if t < 660.0: # 08:00 - 11:00
		return 110
	if t < 900.0: # 11:00 - 15:00
		return 130
	return 145


func get_current_spawn_interval(time_sec: float = -1.0) -> float:
	var t: float = elapsed_time if time_sec < 0.0 else time_sec
	if t < 180.0: # 00:00 - 03:00: 1.35s -> 0.95s
		return lerpf(1.35, 0.95, t / 180.0)
	if t < 300.0: # 03:00 - 05:00: 0.95s -> 0.75s
		return lerpf(0.95, 0.75, (t - 180.0) / 120.0)
	if t < 480.0: # 05:00 - 08:00: 0.75s -> 0.58s
		return lerpf(0.75, 0.58, (t - 300.0) / 180.0)
	if t < 660.0: # 08:00 - 11:00: 0.58s -> 0.45s
		return lerpf(0.58, 0.45, (t - 480.0) / 180.0)
	if t < 900.0: # 11:00 - 15:00: 0.45s -> 0.30s
		return lerpf(0.45, 0.30, (t - 660.0) / 240.0)
	# 15:00+ Endless: smooth floor at 0.24s
	var endless_mins: float = (t - 900.0) / 60.0
	return maxf(0.24, lerpf(0.30, 0.24, clampf(endless_mins / 6.0, 0.0, 1.0)))


func get_current_batch_size(time_sec: float = -1.0) -> int:
	var t: float = elapsed_time if time_sec < 0.0 else time_sec
	if t < 180.0: # 00:00 - 03:00: 2 -> 4
		return int(round(lerpf(2.0, 4.0, t / 180.0)))
	if t < 300.0: # 03:00 - 05:00: 4 -> 6
		return int(round(lerpf(4.0, 6.0, (t - 180.0) / 120.0)))
	if t < 480.0: # 05:00 - 08:00: 5 -> 8
		return int(round(lerpf(5.0, 8.0, (t - 300.0) / 180.0)))
	if t < 660.0: # 08:00 - 11:00: 6 -> 10
		return int(round(lerpf(6.0, 10.0, (t - 480.0) / 180.0)))
	if t < 900.0: # 11:00 - 15:00: 8 -> 14
		return int(round(lerpf(8.0, 14.0, (t - 660.0) / 240.0)))
	# 15:00+ Endless: +2 batch size every 3:00
	var endless_steps: int = int(floor((t - 900.0) / 180.0))
	return 14 + endless_steps * 2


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
	if not is_instance_valid(_enemies_container):
		return

	var cap: int = mini(get_current_active_cap(), max_active_enemies)
	var current_count: int = _enemies_container.get_child_count()
	if current_count >= cap:
		return

	var batch: int = mini(get_current_batch_size(), cap - current_count)
	var t: float = elapsed_time
	var is_endless_phase: bool = t >= TIME_STANDARD_CLEAR

	for _i in range(batch):
		var mob_id: String = pick_regular_mob_id(t)
		var scene: PackedScene = _scene_for_mob_id(mob_id)
		var is_elite: bool = false
		if is_endless_phase:
			is_elite = randf() < 0.16
		elif t >= 180.0 and mob_id == "thrall":
			is_elite = randf() < 0.08
		elif t >= 480.0 and mob_id == "rift_hound":
			is_elite = randf() < 0.10
		_spawn_mob(scene, Vector2.INF, is_elite, is_endless_phase and is_elite)


func _spawn_mob(scene: PackedScene, explicit_pos: Vector2 = Vector2.INF, is_elite_variant: bool = false, is_corrupted_elite: bool = false) -> void:
	if scene == null or not is_instance_valid(_enemies_container):
		return

	var enemy := scene.instantiate() as EnemyBase
	if enemy == null:
		return

	# Assign explicit canonical visual_id before add_child()
	if scene == thrall_scene:
		enemy.visual_id = "thrall"
	elif scene == acolyte_scene:
		enemy.visual_id = "acolyte"
	elif scene == weaver_scene:
		enemy.visual_id = "weaver"
	elif scene == rift_hound_scene:
		enemy.visual_id = "rift_hound"

	var hp_mult: float = get_time_hp_multiplier()
	if is_elite_variant:
		enemy.scale *= Vector2(1.28, 1.28)
		enemy.max_hp *= 3.5 if is_corrupted_elite else 3.0
		enemy.xp_drop = 45 if is_corrupted_elite else 35
		enemy.knockback_resistance = maxf(enemy.knockback_resistance, 0.45)
		enemy.knockback_multiplier = minf(enemy.knockback_multiplier, 0.75)
		enemy.set_meta("is_elite", true)
		var body_poly := enemy.get_node_or_null("BodyVisual") as Polygon2D
		if body_poly != null:
			body_poly.color = COLOR_CORRUPTED_TINT if is_corrupted_elite else COLOR_ELITE_THRALL
		enemy.enemy_died.connect(_on_elite_died)

	# Apply Endless bullet density scaling to radial casters
	var density_bonus: int = _get_endless_bullet_density_bonus()
	if density_bonus > 0 and "ring_projectile_count" in enemy:
		enemy.ring_projectile_count += density_bonus

	enemy.max_hp *= hp_mult
	var spawn_pos: Vector2 = explicit_pos if explicit_pos != Vector2.INF else _pick_spawn_position()
	enemy.global_position = spawn_pos.clamp(-arena_half_size, arena_half_size)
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
				boss.max_hp = 520.0 * hp_mult
				boss.move_speed = 165.0
				boss.contact_damage = 16.0
				boss.knockback_resistance = 0.65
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
					boss.parry_stagger_damage = 70.0
				if "parry_lunge_stun" in boss:
					boss.parry_lunge_stun = 1.6
				_tint_boss_body(boss, COLOR_CORRUPTED_TINT if is_corrupted else COLOR_BRIAR_STALKER)

		"censer_warden":
			boss = weaver_scene.instantiate() as EnemyBase
			display_name = "Corrupted Censer Warden" if is_corrupted else "Censer Warden"
			subtitle = "Mini-Boss II — Keeper of the Dimming Thurible"
			if boss != null:
				boss.visual_id = "censer_warden"
				boss.is_boss = true
				boss.boss_name = display_name
				boss.scale = Vector2(1.38, 1.38) if is_corrupted else Vector2(1.30, 1.30)
				boss.max_hp = 880.0 * hp_mult
				boss.move_speed = 74.0
				boss.contact_damage = 16.0
				boss.knockback_resistance = 0.70
				boss.xp_drop = 0
				if "ring_interval" in boss:
					boss.ring_interval = maxf(1.05, 1.85 * cd_scale)
				if "telegraph_duration" in boss:
					boss.telegraph_duration = 0.35
				if "ring_projectile_count" in boss:
					boss.ring_projectile_count = 12 + density_bonus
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
				boss.set_meta("suppress_legacy_chest", true)
				boss.max_hp = 1450.0 * hp_mult
				boss.xp_drop = 0
				if "attack_interval" in boss:
					boss.attack_interval = maxf(1.35, 2.40 * cd_scale)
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
		"special_timer": 2.4,
		"reinforce_timer": 5.5,
		"spiral_angle": 0.0,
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
	boss.scale = Vector2(1.20, 1.20)
	boss.max_hp = 2600.0
	boss.move_speed = 105.0
	boss.contact_damage = 20.0
	boss.xp_drop = 0
	if "attack_interval" in boss:
		boss.attack_interval = 2.10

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
		"phase": 1,
		"crystal_timer": 6.5,
		"rush_timer": 5.0,
		"rush_active": 0.0,
		"rush_dir": Vector2.RIGHT,
	}

	boss.enemy_died.connect(_on_tracked_boss_died.bind(iid))
	if boss.has_signal("boss_defeated"):
		boss.boss_defeated.connect(_on_final_architect_defeated)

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
		var boss := entry.get("node") as EnemyBase
		if not is_instance_valid(boss) or boss.current_hp <= 0.0:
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

	# Rotating counter-spiral crimson burst
	var timer: float = float(entry.get("special_timer", 2.4)) - delta * boss.get_cooldown_rate()
	if timer <= 0.0:
		var angle_deg: float = float(entry.get("spiral_angle", 0.0))
		var count: int = 8 + int(entry.get("density_bonus", 0))
		_fire_radial_spiral(boss.global_position, count, angle_deg, 185.0, 12.0)
		entry["spiral_angle"] = fmod(angle_deg + 22.5, 360.0)
		timer = maxf(1.35, 2.6 * float(entry.get("cd_scale", 1.0)))
	entry["special_timer"] = timer


func _tick_hollow_lieutenant(boss: EnemyBase, entry: Dictionary, delta: float) -> void:
	if not is_instance_valid(_player):
		return

	# Wide shockwave cleave arc
	var cleave_timer: float = float(entry.get("special_timer", 4.5)) - delta * boss.get_cooldown_rate()
	if cleave_timer <= 0.0:
		var aim: Vector2 = (_player.global_position - boss.global_position).normalized()
		if aim.length_squared() < 0.001:
			aim = Vector2.LEFT
		var arc_count: int = 7 + int(entry.get("density_bonus", 0))
		_fire_shockwave_cleave(boss.global_position, aim, arc_count, 96.0, 290.0, 15.0)
		cleave_timer = maxf(3.0, 5.2 * float(entry.get("cd_scale", 1.0)))
	entry["special_timer"] = cleave_timer

	# Reinforcements (respect Thrall retirement at 08:00 -> Rift Hounds at 09:00+)
	var reinforce_timer: float = float(entry.get("reinforce_timer", 7.0)) - delta
	if reinforce_timer <= 0.0:
		var cap: int = mini(get_current_active_cap(), max_active_enemies)
		if is_instance_valid(_enemies_container) and _enemies_container.get_child_count() < cap:
			var escort_scene: PackedScene = rift_hound_scene if elapsed_time >= TIME_THRALLS_RETIRE else thrall_scene
			for i in range(3):
				var angle: float = TAU * float(i) / 3.0 + randf_range(-0.25, 0.25)
				var pos: Vector2 = boss.global_position + Vector2.from_angle(angle) * 110.0
				_spawn_mob(escort_scene, pos)
		reinforce_timer = maxf(5.0, 7.5 * float(entry.get("cd_scale", 1.0)))
	entry["reinforce_timer"] = reinforce_timer


func _tick_red_eyed_architect(boss: EnemyBase, entry: Dictionary, delta: float) -> void:
	if not is_instance_valid(_player):
		return

	var hp_ratio: float = boss.current_hp / maxf(boss.max_hp, 1.0)
	var phase: int = int(entry.get("phase", 1))

	if phase == 1 and hp_ratio <= 0.65:
		phase = 2
		entry["phase"] = 2
		boss.move_speed = 135.0
		if "attack_interval" in boss:
			boss.attack_interval = 1.65
		EventBus.mini_boss_spawned.emit("The Red-Eyed Architect", "Phase II — Shattering the Sanctum")
	elif phase == 2 and hp_ratio <= 0.35:
		phase = 3
		entry["phase"] = 3
		boss.move_speed = 155.0
		if "attack_interval" in boss:
			boss.attack_interval = 1.30
		EventBus.mini_boss_spawned.emit("The Red-Eyed Architect", "Phase III — Crimson Eclipse Unleashed")

	# Phase 2 & 3 melee rush pressure
	if phase >= 2:
		var rush_active: float = float(entry.get("rush_active", 0.0))
		if rush_active > 0.0:
			var rush_dir: Vector2 = entry.get("rush_dir", Vector2.RIGHT)
			boss.global_position = (boss.global_position + rush_dir * 380.0 * delta).clamp(-arena_half_size, arena_half_size)
			entry["rush_active"] = maxf(0.0, rush_active - delta)
		else:
			var rush_timer: float = float(entry.get("rush_timer", 5.0)) - delta * boss.get_cooldown_rate()
			if rush_timer <= 0.0:
				var dir: Vector2 = (_player.global_position - boss.global_position).normalized()
				if dir.length_squared() > 0.001:
					entry["rush_dir"] = dir
					entry["rush_active"] = 0.42
					_fire_shockwave_cleave(boss.global_position, dir, 5 if phase == 2 else 7, 70.0, 270.0, 16.0)
				rush_timer = 5.0 if phase == 2 else 3.6
			entry["rush_timer"] = rush_timer

	# Target remaining Sanctum crystals with crimson bolts
	var crystal_timer: float = float(entry.get("crystal_timer", 6.5)) - delta * boss.get_cooldown_rate()
	if crystal_timer <= 0.0:
		_fire_at_nearest_sanctum_crystal(boss.global_position, phase)
		crystal_timer = 7.5 if phase == 1 else (5.5 if phase == 2 else 4.2)
	entry["crystal_timer"] = crystal_timer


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
		var light := info.get("node") as PointLight2D
		if is_instance_valid(light):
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
