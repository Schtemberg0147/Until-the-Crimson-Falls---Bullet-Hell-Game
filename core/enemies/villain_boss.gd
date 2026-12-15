extends EnemyBase

signal singularity_elites_requested(center: Vector2, count: int)

const PROJECTILE_SCENE: PackedScene = preload("res://core/projectiles/projectile.tscn")
const ARENA_BOUND: float = 1120.0

enum PatternState {
	IDLE,
	CRIMSON_ASTROLABE,
	ECLIPSE_CROSS_GRID,
	HUNTER_LANCE,
	SOVEREIGN_SINGULARITY,
	CRIMSON_COLLAPSE,
}

@export var attack_interval: float = 2.1

@onready var aura_visual: Polygon2D = $AuraVisual

var current_phase: int = 1
var _state: PatternState = PatternState.IDLE
var _attack_index: int = 0
var _cycle_timer: float = 1.4
var _sub_wave: int = 0
var _sub_timer: float = 0.0
var _spiral_cw_deg: float = 0.0
var _spiral_ccw_deg: float = 18.0
var _cross_diagonal: bool = false
var _lance_prefer_crystal: bool = false
var _singularity_cooldown: float = 0.0
var _singularity_pending_waves: int = 0
var _singularity_wave_timer: float = 0.0
var _collapse_step: int = 0
var _pulse_time: float = 0.0


func _ready() -> void:
	is_boss = true
	if boss_name.is_empty():
		boss_name = "The Red-Eyed Architect"
	boss_phase_thresholds = [0.65, 0.30]
	super._ready()


func _needs_full_rate_ai() -> bool:
	return true


func _update_ai(delta: float) -> void:
	_pulse_time += delta
	if is_instance_valid(aura_visual):
		var p: float = 0.5 + 0.5 * sin(_pulse_time * (3.8 + float(current_phase) * 1.4))
		aura_visual.scale = Vector2.ONE * (1.0 + 0.09 * p)

	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	_check_phase_transition()

	if _singularity_cooldown > 0.0:
		_singularity_cooldown = maxf(0.0, _singularity_cooldown - delta * get_cooldown_rate())

	if _singularity_pending_waves > 0:
		_singularity_wave_timer -= delta
		if _singularity_wave_timer <= 0.0:
			_fire_hexagonal_curtain_wave(_singularity_pending_waves)
			_singularity_pending_waves -= 1
			_singularity_wave_timer = 0.28

	var to_player: Vector2 = target_player.global_position - global_position
	var dist: float = to_player.length()
	var dir: Vector2 = to_player / dist if dist > 0.001 else Vector2.ZERO

	match _state:
		PatternState.IDLE:
			if dist > 260.0:
				_move_velocity = dir * move_speed
			elif dist < 170.0:
				_move_velocity = -dir * (move_speed * 0.45)
			else:
				_move_velocity = Vector2(-dir.y, dir.x) * (move_speed * 0.50)

			_cycle_timer -= delta * get_cooldown_rate()
			if _cycle_timer <= 0.0:
				_begin_next_pattern()

		PatternState.CRIMSON_ASTROLABE:
			_move_velocity = dir * (move_speed * 0.25)
			_sub_timer -= delta * get_cooldown_rate()
			if _sub_timer <= 0.0:
				_fire_astrolabe_wave()
				_spiral_cw_deg += 16.0
				_spiral_ccw_deg -= 16.0
				_sub_wave += 1
				if _sub_wave >= 3:
					_finish_pattern()
				else:
					_sub_timer = 0.38

		PatternState.ECLIPSE_CROSS_GRID:
			_move_velocity = Vector2.ZERO
			_sub_timer -= delta * get_cooldown_rate()
			if _sub_timer <= 0.0:
				BossHazards.spawn_eclipse_cross_grid(_get_projectiles_parent(), target_player.global_position, _cross_diagonal, 0.80, 20.0)
				_cross_diagonal = not _cross_diagonal
				_sub_wave += 1
				if _sub_wave >= (2 if current_phase >= 2 else 1):
					_finish_pattern()
				else:
					_sub_timer = 0.55

		PatternState.HUNTER_LANCE:
			_move_velocity = dir * (move_speed * 0.30)
			_sub_timer -= delta * get_cooldown_rate()
			if _sub_timer <= 0.0:
				_fire_hunter_lance_attack()
				_sub_wave += 1
				if _sub_wave >= (2 if current_phase >= 2 else 1):
					_finish_pattern()
				else:
					_sub_timer = 0.42

		PatternState.SOVEREIGN_SINGULARITY:
			_move_velocity = Vector2.ZERO
			_sub_timer -= delta
			if _sub_timer <= 0.0:
				_finish_pattern()

		PatternState.CRIMSON_COLLAPSE:
			_move_velocity = Vector2.ZERO
			_sub_timer -= delta * get_cooldown_rate()
			if _sub_timer <= 0.0:
				_step_crimson_collapse()


func _check_phase_transition() -> void:
	var hp_ratio: float = current_hp / maxf(max_hp, 1.0)
	if current_phase == 1 and hp_ratio <= 0.65:
		current_phase = 2
		set_meta("boss_phase", 2)
		move_speed = maxf(move_speed, 120.0)
		attack_interval = 1.75
		EventBus.mini_boss_spawned.emit(_get_effective_boss_name(), "Phase II — Sovereign Singularity")
		trigger_sovereign_singularity()
	elif current_phase == 2 and hp_ratio <= 0.30:
		current_phase = 3
		set_meta("boss_phase", 3)
		move_speed = maxf(move_speed, 140.0)
		attack_interval = 1.35
		EventBus.mini_boss_spawned.emit(_get_effective_boss_name(), "Phase III — Crimson Collapse")
		_begin_crimson_collapse()


func _begin_next_pattern() -> void:
	if current_phase == 3:
		if _attack_index % 2 == 0:
			_attack_index += 1
			_begin_crimson_collapse()
			return
	elif current_phase == 2 and _singularity_cooldown <= 0.0:
		trigger_sovereign_singularity()
		return

	var pattern: int = _attack_index % 3
	_attack_index += 1
	_sub_wave = 0
	_sub_timer = 0.0

	match pattern:
		0:
			_state = PatternState.CRIMSON_ASTROLABE
		1:
			_state = PatternState.ECLIPSE_CROSS_GRID
		_:
			_state = PatternState.HUNTER_LANCE


func _finish_pattern() -> void:
	_state = PatternState.IDLE
	_cycle_timer = attack_interval


# -----------------------------------------------------------------------------
# Attack 1 — Crimson Astrolabe (Dual counter-rotating 10-arm spirals + 2 Key Orbs)
# -----------------------------------------------------------------------------
func _fire_astrolabe_wave() -> void:
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	const ARMS: int = 10
	for i in range(ARMS):
		var cw_angle: float = deg_to_rad(_spiral_cw_deg + float(i) * (360.0 / float(ARMS)))
		var cw_dir: Vector2 = Vector2.from_angle(cw_angle)
		if i == 0 or i == 5:
			BossHazards.spawn_astrolabe_key_orb(proj_parent, global_position + cw_dir * 34.0, cw_dir, 205.0, 16.0, self)
		else:
			_spawn_bullet(proj_parent, cw_dir, 185.0, 14.0)

		var ccw_angle: float = deg_to_rad(_spiral_ccw_deg + float(i) * (360.0 / float(ARMS)))
		var ccw_dir: Vector2 = Vector2.from_angle(ccw_angle)
		_spawn_bullet(proj_parent, ccw_dir, 235.0, 14.0)


# -----------------------------------------------------------------------------
# Attack 3 — Sanctum Hunter Lance (Targets player or nearest intact crystal)
# -----------------------------------------------------------------------------
func _fire_hunter_lance_attack() -> void:
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return
	var chosen: Node2D = target_player
	if _lance_prefer_crystal:
		var crystal: Node2D = _find_nearest_intact_crystal()
		if crystal != null:
			chosen = crystal
	_lance_prefer_crystal = not _lance_prefer_crystal
	BossHazards.spawn_sanctum_hunter_lance(proj_parent, global_position, chosen, 0.60, 340.0, 22.0, self)


func _find_nearest_intact_crystal() -> Node2D:
	var best: Node2D = null
	var best_dist: float = 720.0
	for grp in ["sanctum_crystals", "healing_crystals", "crystals"]:
		for c in get_tree().get_nodes_in_group(grp):
			var c2d := c as Node2D
			if c2d == null or not is_instance_valid(c2d) or not c2d.visible or c2d.get("is_shattered") == true:
				continue
			var d: float = global_position.distance_to(c2d.global_position)
			if d < best_dist:
				best_dist = d
				best = c2d
	return best


# -----------------------------------------------------------------------------
# Phase 2 (< 65% HP) — Sovereign Singularity
# -----------------------------------------------------------------------------
func trigger_sovereign_singularity() -> void:
	_state = PatternState.SOVEREIGN_SINGULARITY
	_sub_timer = 1.35
	_singularity_cooldown = 10.5
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return
	BossHazards.spawn_sovereign_singularity(
		proj_parent,
		global_position,
		240.0,
		1.0,
		165.0,
		_on_singularity_detonate
	)


func _on_singularity_detonate() -> void:
	if _is_dead:
		return
	_singularity_pending_waves = 3
	_singularity_wave_timer = 0.0
	singularity_elites_requested.emit(global_position, 4)


func _fire_hexagonal_curtain_wave(wave_idx: int) -> void:
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return
	const SIDES: int = 6
	const PER_SIDE: int = 3
	var rot_offset: float = float(wave_idx) * 0.16
	var base_spd: float = 190.0 + float(3 - wave_idx) * 30.0
	for s in range(SIDES):
		var v0: Vector2 = Vector2.from_angle(rot_offset + TAU * float(s) / float(SIDES))
		var v1: Vector2 = Vector2.from_angle(rot_offset + TAU * float((s + 1) % SIDES) / float(SIDES))
		for k in range(PER_SIDE):
			var frac: float = float(k) / float(PER_SIDE)
			var edge_vec: Vector2 = v0.lerp(v1, frac)
			var dir: Vector2 = edge_vec.normalized()
			# Corners travel slightly faster than mid-edges to preserve hexagonal curtain silhouette
			_spawn_bullet(proj_parent, dir, base_spd * edge_vec.length(), 15.0)


# -----------------------------------------------------------------------------
# Phase 3 (< 30% HP) — Crimson Collapse (Cardinal Blinks + Astrolabe + Cross-Grid)
# -----------------------------------------------------------------------------
func _begin_crimson_collapse() -> void:
	_state = PatternState.CRIMSON_COLLAPSE
	_collapse_step = 0
	_sub_timer = 0.05


func _step_crimson_collapse() -> void:
	if not is_instance_valid(target_player):
		_finish_pattern()
		return
	if _collapse_step >= 4:
		_finish_pattern()
		return

	const CARDINAL_OFFSETS: Array[Vector2] = [
		Vector2(0.0, -260.0),
		Vector2(260.0, 0.0),
		Vector2(0.0, 260.0),
		Vector2(-260.0, 0.0),
	]
	var blink_target: Vector2 = target_player.global_position + CARDINAL_OFFSETS[_collapse_step % 4]
	global_position = blink_target.clamp(Vector2(-ARENA_BOUND, -ARENA_BOUND), Vector2(ARENA_BOUND, ARENA_BOUND))
	_flash_white()

	# Chain overlapping Astrolabe Spiral (with Key Orbs) + Cross-Grid line
	_fire_astrolabe_wave()
	_spiral_cw_deg += 24.0
	_spiral_ccw_deg -= 24.0
	if _collapse_step % 2 == 0:
		BossHazards.spawn_eclipse_cross_grid(_get_projectiles_parent(), target_player.global_position, (_collapse_step == 2), 0.80, 20.0)

	_collapse_step += 1
	_sub_timer = 0.62


func _spawn_bullet(parent_node: Node, dir: Vector2, spd: float, dmg: float) -> void:
	var proj := PROJECTILE_SCENE.instantiate() as Projectile
	if proj == null:
		return
	proj.global_position = global_position + dir * 32.0
	proj.direction = dir
	proj.speed = spd
	proj.damage = dmg
	parent_node.add_child(proj)


func _get_projectiles_parent() -> Node:
	var container: Node = get_tree().get_first_node_in_group("projectiles_container")
	if container != null:
		return container
	return get_parent()


func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 120.0, is_crit: bool = false, is_dot: bool = false) -> void:
	super.take_damage(amount, knockback_dir, knockback_force, is_crit, is_dot)
	if not _is_dead:
		_check_phase_transition()


func on_parried(source_pos: Vector2, stun_duration: float = 1.0) -> void:
	super.on_parried(source_pos, minf(stun_duration, 0.6))


func _on_stunned() -> void:
	_state = PatternState.IDLE
	_cycle_timer = maxf(_cycle_timer, 1.0)


func _die() -> void:
	if _is_dead:
		return
	super._die()
