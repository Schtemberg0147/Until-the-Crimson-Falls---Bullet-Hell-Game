extends EnemyBase

const PROJECTILE_SCENE: PackedScene = preload("res://core/projectiles/projectile.tscn")
const BOSS_CHEST_SCENE: PackedScene = preload("res://core/projectiles/boss_chest.tscn")

enum AttackState {
	IDLE,
	MIRAGE_TELEGRAPH,
	MIRAGE_DASH,
	CRESCENT_BARRAGE,
	LASER_TELEGRAPH,
	LASER_SWEEP,
}

@export var attack_interval: float = 2.4
@export var dash_speed: float = 620.0
@export var mirage_leg_duration: float = 0.24
@export var laser_damage: float = 18.0
@export var laser_sweep_deg: float = 140.0
@export var laser_sweep_duration: float = 1.05

@onready var dash_telegraph: Line2D = $DashTelegraph
@onready var third_eye: Polygon2D = $ThirdEye
@onready var laser_pivot: Node2D = $LaserPivot
@onready var laser_warning_line: Line2D = $LaserPivot/LaserWarningLine
@onready var laser_beam_line: Line2D = $LaserPivot/LaserBeamLine
@onready var laser_area: Area2D = $LaserPivot/LaserArea
@onready var laser_collision: CollisionShape2D = $LaserPivot/LaserArea/LaserCollision

var current_phase: int = 1
var _state: AttackState = AttackState.IDLE
var _attack_index: int = 0
var _cycle_timer: float = 1.5
var _state_timer: float = 0.0

# Attack 1: Phantom Mirage Charge (3-leg Z-path + delayed afterimage slashes)
var _mirage_waypoints: Array[Vector2] = []
var _mirage_leg: int = 0
var _mirage_dir: Vector2 = Vector2.RIGHT

# Attack 3: Shattered Crescent Barrage (2 staggered fans: 7 then 9)
var _crescent_wave: int = 0
var _crescent_base_dir: Vector2 = Vector2.LEFT

# Attack 2: Third-Eye Sweeping Judgment (140 deg)
var _laser_start_angle: float = 0.0
var _laser_end_angle: float = 0.0
var _laser_hit_cooldown: float = 0.0

var _abyssal_cage_cooldown: float = 0.0


func _ready() -> void:
	is_boss = true
	if boss_name.is_empty():
		boss_name = "The Hollow Lieutenant"
	boss_phase_thresholds = [0.50]
	super._ready()

	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	if is_instance_valid(dash_telegraph):
		dash_telegraph.material = unshaded
		dash_telegraph.visible = false
	if is_instance_valid(laser_warning_line):
		laser_warning_line.material = unshaded
		laser_warning_line.visible = false
	if is_instance_valid(laser_beam_line):
		laser_beam_line.material = unshaded
		laser_beam_line.visible = false
	if is_instance_valid(third_eye):
		third_eye.material = unshaded
	if is_instance_valid(laser_collision):
		laser_collision.disabled = true


func _needs_full_rate_ai() -> bool:
	return true


func _update_ai(delta: float) -> void:
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	_check_phase_transition()

	if _laser_hit_cooldown > 0.0:
		_laser_hit_cooldown = maxf(0.0, _laser_hit_cooldown - delta)
	if _abyssal_cage_cooldown > 0.0:
		_abyssal_cage_cooldown = maxf(0.0, _abyssal_cage_cooldown - delta * get_cooldown_rate())

	match _state:
		AttackState.IDLE:
			var dir: Vector2 = (target_player.global_position - global_position).normalized()
			_move_velocity = dir * move_speed
			_cycle_timer -= delta * get_cooldown_rate()
			if _cycle_timer <= 0.0:
				_begin_next_attack()

		AttackState.MIRAGE_TELEGRAPH:
			_move_velocity = Vector2.ZERO
			_state_timer -= delta * get_cooldown_rate()
			if _state_timer <= 0.0:
				if is_instance_valid(dash_telegraph):
					dash_telegraph.visible = false
				_start_mirage_leg(0)

		AttackState.MIRAGE_DASH:
			_move_velocity = _mirage_dir * dash_speed
			_state_timer -= delta
			if _state_timer <= 0.0:
				BossHazards.spawn_mirage_afterimage_slash(_get_projectiles_parent(), global_position, _mirage_dir, 0.52, 68.0, 18.0)
				_mirage_leg += 1
				if _mirage_leg < _mirage_waypoints.size() - 1:
					_start_mirage_leg(_mirage_leg)
				else:
					_finish_attack()

		AttackState.CRESCENT_BARRAGE:
			_move_velocity = Vector2.ZERO
			_state_timer -= delta * get_cooldown_rate()
			if is_instance_valid(third_eye):
				third_eye.scale = Vector2.ONE * (1.2 + 0.35 * sin(_state_timer * 28.0))
			if _state_timer <= 0.0:
				if _crescent_wave == 0:
					_fire_crescent_fan(7, 84.0, 260.0, 14.0)
					_crescent_wave = 1
					_state_timer = 0.38
				else:
					_fire_crescent_fan(9, 104.0, 280.0, 15.0)
					if is_instance_valid(third_eye):
						third_eye.scale = Vector2.ONE
					_finish_attack()

		AttackState.LASER_TELEGRAPH:
			_move_velocity = Vector2.ZERO
			_state_timer -= delta * get_cooldown_rate()
			if is_instance_valid(third_eye):
				third_eye.scale = Vector2.ONE * (1.4 + 0.4 * sin(_state_timer * 38.0))
			if _state_timer <= 0.0:
				laser_warning_line.visible = false
				laser_beam_line.visible = true
				laser_collision.disabled = false
				_state = AttackState.LASER_SWEEP
				_state_timer = laser_sweep_duration

		AttackState.LASER_SWEEP:
			_move_velocity = Vector2.ZERO
			_state_timer -= delta
			var progress: float = clampf(1.0 - (_state_timer / maxf(laser_sweep_duration, 0.01)), 0.0, 1.0)
			laser_pivot.rotation = lerpf(_laser_start_angle, _laser_end_angle, progress)
			_check_laser_hit()
			if _state_timer <= 0.0:
				_stop_laser()
				_finish_attack()


func _check_phase_transition() -> void:
	if current_phase == 1 and (current_hp / maxf(max_hp, 1.0)) <= 0.50:
		current_phase = 2
		set_meta("boss_phase", 2)
		move_speed = maxf(move_speed, 132.0)
		attack_interval *= 0.82
		EventBus.mini_boss_spawned.emit(_get_effective_boss_name(), "Phase II — Abyssal Cage Unleashed")
		trigger_abyssal_cage()


func trigger_abyssal_cage() -> void:
	if not is_instance_valid(target_player):
		return
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return
	var center: Vector2 = target_player.global_position
	var radius: float = 340.0
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		var spear_pos: Vector2 = center + Vector2.from_angle(a) * radius
		BossHazards.spawn_abyssal_spear(proj_parent, spear_pos, center, 0.65, 420.0, 16.0)
	_abyssal_cage_cooldown = 7.5
	# Immediately follow Abyssal Cage with Phantom Mirage Charge if idle
	if _state == AttackState.IDLE:
		_begin_mirage_charge()


func _begin_next_attack() -> void:
	if current_phase >= 2 and _abyssal_cage_cooldown <= 0.0:
		trigger_abyssal_cage()
		return

	var pattern: int = _attack_index % 3
	_attack_index += 1

	match pattern:
		0:
			_begin_mirage_charge()
		1:
			_begin_laser_sweep()
		_:
			_begin_crescent_barrage()


func _begin_mirage_charge() -> void:
	if not is_instance_valid(target_player):
		return
	var to_player: Vector2 = target_player.global_position - global_position
	var fwd: Vector2 = to_player.normalized() if to_player.length_squared() > 1.0 else Vector2.LEFT
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var leg_len: float = clampf(dash_speed * mirage_leg_duration, 130.0, 180.0)

	# Build 3-leg Z-path points in global space, then convert to local for DashTelegraph
	var p0: Vector2 = global_position
	var p1: Vector2 = p0 + (fwd * 0.82 + side * 0.58).normalized() * leg_len
	var p2: Vector2 = p1 + (fwd * 0.72 - side * 0.70).normalized() * leg_len
	var p3: Vector2 = p2 + (fwd * 0.85 + side * 0.52).normalized() * leg_len
	_mirage_waypoints = [p0, p1, p2, p3]
	_mirage_leg = 0

	if is_instance_valid(dash_telegraph):
		var local_pts := PackedVector2Array()
		for wp in _mirage_waypoints:
			local_pts.append(to_local(wp))
		dash_telegraph.points = local_pts
		dash_telegraph.default_color = Color(1.0, 0.16, 0.30, 0.90)
		dash_telegraph.visible = true

	_state = AttackState.MIRAGE_TELEGRAPH
	_state_timer = 0.55


func _start_mirage_leg(leg_index: int) -> void:
	if leg_index >= _mirage_waypoints.size() - 1:
		_finish_attack()
		return
	var start_wp: Vector2 = _mirage_waypoints[leg_index]
	var end_wp: Vector2 = _mirage_waypoints[leg_index + 1]
	var delta_v: Vector2 = end_wp - start_wp
	_mirage_dir = delta_v.normalized() if delta_v.length_squared() > 1.0 else Vector2.LEFT
	BossHazards.spawn_mirage_afterimage_slash(_get_projectiles_parent(), global_position, _mirage_dir, 0.55, 68.0, 18.0)
	_state = AttackState.MIRAGE_DASH
	_state_timer = mirage_leg_duration


func _begin_laser_sweep() -> void:
	var aim_dir: Vector2 = (target_player.global_position - global_position).normalized()
	if aim_dir.length_squared() == 0.0:
		aim_dir = Vector2.LEFT
	var base_angle: float = aim_dir.angle()
	var half_rad: float = deg_to_rad(laser_sweep_deg * 0.5)
	var sweep_dir: float = 1.0 if (_attack_index % 2 == 0) else -1.0
	_laser_start_angle = base_angle - half_rad * sweep_dir
	_laser_end_angle = base_angle + half_rad * sweep_dir
	laser_pivot.rotation = _laser_start_angle
	laser_warning_line.visible = true
	laser_beam_line.visible = false
	laser_collision.disabled = true
	_state = AttackState.LASER_TELEGRAPH
	_state_timer = 0.85


func _begin_crescent_barrage() -> void:
	var dir: Vector2 = (target_player.global_position - global_position).normalized()
	_crescent_base_dir = dir if dir.length_squared() > 0.001 else Vector2.LEFT
	_crescent_wave = 0
	_state = AttackState.CRESCENT_BARRAGE
	_state_timer = 0.30


func _fire_crescent_fan(count: int, total_arc_deg: float, spd: float, dmg: float) -> void:
	if is_instance_valid(target_player):
		var refreshed: Vector2 = (target_player.global_position - global_position).normalized()
		if refreshed.length_squared() > 0.001:
			_crescent_base_dir = refreshed
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	var half_arc: float = total_arc_deg * 0.5
	for i in range(count):
		var t: float = 0.5 if count == 1 else float(i) / float(count - 1)
		var deg: float = lerpf(-half_arc, half_arc, t)
		var shot_dir: Vector2 = _crescent_base_dir.rotated(deg_to_rad(deg))
		var proj := PROJECTILE_SCENE.instantiate() as Projectile
		if proj == null:
			continue
		proj.global_position = global_position + shot_dir * 34.0
		proj.direction = shot_dir
		proj.speed = spd
		proj.damage = dmg
		proj.scale = Vector2(1.45, 1.05) # Wide crescent silhouette
		proj_parent.add_child(proj)


func _check_laser_hit() -> void:
	if _laser_hit_cooldown > 0.0:
		return

	for body in laser_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(laser_damage, self, false)
			_laser_hit_cooldown = 0.22
			return

	for area in laser_area.get_overlapping_areas():
		if area.name == "Hurtbox" and area.get_parent() and area.get_parent().is_in_group("player"):
			var p: Node = area.get_parent()
			if p.has_method("take_damage"):
				p.take_damage(laser_damage, self, false)
				_laser_hit_cooldown = 0.22
				return


func _stop_laser() -> void:
	laser_warning_line.visible = false
	laser_beam_line.visible = false
	laser_collision.set_deferred("disabled", true)
	if is_instance_valid(third_eye):
		third_eye.scale = Vector2.ONE


func _finish_attack() -> void:
	_state = AttackState.IDLE
	_move_velocity = Vector2.ZERO
	_cycle_timer = attack_interval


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
	if _is_dead:
		return
	var was_dashing: bool = (_state == AttackState.MIRAGE_DASH)
	_cancel_all_attacks()
	if was_dashing:
		super.on_parried(source_pos, 1.2)
		print("[LieutenantBoss] Phantom Mirage Charge parried! 220 stagger dmg + 1.2s stun!")
		take_damage(220.0, (global_position - source_pos).normalized(), 0.0, true)
	else:
		super.on_parried(source_pos, minf(stun_duration, 0.7))


func _on_stunned() -> void:
	_cancel_all_attacks()


func _cancel_all_attacks() -> void:
	if is_instance_valid(dash_telegraph):
		dash_telegraph.visible = false
	_mirage_waypoints.clear()
	_mirage_leg = 0
	_stop_laser()
	_state = AttackState.IDLE
	_cycle_timer = maxf(_cycle_timer, 1.2)


func _die() -> void:
	if _is_dead:
		return
	_cancel_all_attacks()
	if not has_meta("suppress_legacy_chest"):
		_spawn_boss_chest()
	super._die()


func _spawn_boss_chest() -> void:
	var chest := BOSS_CHEST_SCENE.instantiate() as BossChest
	if chest == null:
		return
	chest.global_position = global_position
	chest.bonus_levels = 2
	var pickups_parent: Node = get_tree().get_first_node_in_group("pickups_container")
	if pickups_parent == null:
		pickups_parent = get_parent()
	if pickups_parent != null:
		pickups_parent.call_deferred("add_child", chest)
