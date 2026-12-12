extends EnemyBase

signal boss_hp_changed(current: float, max_hp: float, boss_name: String)
signal boss_defeated(boss: EnemyBase)

const PROJECTILE_SCENE: PackedScene = preload("res://core/projectiles/projectile.tscn")
const BOSS_CHEST_SCENE: PackedScene = preload("res://core/projectiles/boss_chest.tscn")

enum AttackState {
	IDLE,
	DASH_TELEGRAPH,
	DASH_ACTIVE,
	FAN_TELEGRAPH,
	LASER_TELEGRAPH,
	LASER_SWEEP,
}

@export var boss_name: String = "Crimson Lieutenant"
@export var attack_interval: float = 2.8
@export var dash_speed: float = 540.0
@export var dash_duration: float = 0.5
@export var laser_damage: float = 16.0
@export var laser_sweep_deg: float = 84.0
@export var laser_sweep_duration: float = 0.9

@onready var dash_telegraph: Line2D = $DashTelegraph
@onready var third_eye: Polygon2D = $ThirdEye
@onready var laser_pivot: Node2D = $LaserPivot
@onready var laser_warning_line: Line2D = $LaserPivot/LaserWarningLine
@onready var laser_beam_line: Line2D = $LaserPivot/LaserBeamLine
@onready var laser_area: Area2D = $LaserPivot/LaserArea
@onready var laser_collision: CollisionShape2D = $LaserPivot/LaserArea/LaserCollision

var _state: AttackState = AttackState.IDLE
var _attack_index: int = 0
var _cycle_timer: float = 1.6
var _state_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _laser_start_angle: float = 0.0
var _laser_end_angle: float = 0.0
var _laser_hit_cooldown: float = 0.0


func _ready() -> void:
	super._ready()
	dash_telegraph.visible = false
	laser_warning_line.visible = false
	laser_beam_line.visible = false
	laser_collision.disabled = true
	call_deferred("_emit_boss_hp")


func _emit_boss_hp() -> void:
	boss_hp_changed.emit(current_hp, max_hp, boss_name)


func _update_ai(delta: float) -> void:
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	if _laser_hit_cooldown > 0.0:
		_laser_hit_cooldown = maxf(0.0, _laser_hit_cooldown - delta)

	match _state:
		AttackState.IDLE:
			var dir: Vector2 = (target_player.global_position - global_position).normalized()
			_move_velocity = dir * move_speed
			_cycle_timer -= delta * get_cooldown_rate()
			if _cycle_timer <= 0.0:
				_begin_next_attack()

		AttackState.DASH_TELEGRAPH:
			_move_velocity = Vector2.ZERO
			_state_timer -= delta * get_cooldown_rate()
			if _state_timer <= 0.0:
				dash_telegraph.visible = false
				_state = AttackState.DASH_ACTIVE
				_state_timer = dash_duration

		AttackState.DASH_ACTIVE:
			_move_velocity = _dash_dir * dash_speed
			_state_timer -= delta
			if _state_timer <= 0.0:
				_finish_attack()

		AttackState.FAN_TELEGRAPH:
			_move_velocity = Vector2.ZERO
			_state_timer -= delta * get_cooldown_rate()
			if is_instance_valid(third_eye):
				third_eye.scale = Vector2.ONE * (1.2 + 0.4 * sin(_state_timer * 32.0))
			if _state_timer <= 0.0:
				if is_instance_valid(third_eye):
					third_eye.scale = Vector2.ONE
				_fire_five_orb_fan()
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


func _begin_next_attack() -> void:
	var pattern: int = _attack_index % 3
	_attack_index += 1

	var aim_dir: Vector2 = (target_player.global_position - global_position).normalized()
	if aim_dir.length_squared() == 0.0:
		aim_dir = Vector2.LEFT

	match pattern:
		0: # Predatory Dash-Slash
			_dash_dir = aim_dir
			dash_telegraph.points = PackedVector2Array([Vector2.ZERO, _dash_dir * (dash_speed * dash_duration)])
			dash_telegraph.visible = true
			_state = AttackState.DASH_TELEGRAPH
			_state_timer = 0.65
		1: # 5-Orb Fan Volley
			_state = AttackState.FAN_TELEGRAPH
			_state_timer = 0.35
		_: # Third-Eye Crimson Laser Sweep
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
			_state_timer = 0.75


func _fire_five_orb_fan() -> void:
	if not is_instance_valid(target_player):
		return
	var base_dir: Vector2 = (target_player.global_position - global_position).normalized()
	if base_dir.length_squared() == 0.0:
		base_dir = Vector2.LEFT

	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	var offsets_deg: Array[float] = [-28.0, -14.0, 0.0, 14.0, 28.0]
	for deg in offsets_deg:
		var proj := PROJECTILE_SCENE.instantiate() as Projectile
		if proj == null:
			continue
		var shot_dir: Vector2 = base_dir.rotated(deg_to_rad(deg))
		proj.global_position = global_position + shot_dir * 34.0
		proj.direction = shot_dir
		proj.speed = 260.0
		proj.damage = 14.0
		proj_parent.add_child(proj)


func _check_laser_hit() -> void:
	if _laser_hit_cooldown > 0.0:
		return

	for body in laser_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(laser_damage, self, false) # Non-reflectable: dodge or block!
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


func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 120.0) -> void:
	super.take_damage(amount, knockback_dir, knockback_force)
	boss_hp_changed.emit(current_hp, max_hp, boss_name)


func on_parried(source_pos: Vector2, stun_duration: float = 1.0) -> void:
	if _is_dead:
		return
	var was_dashing: bool = (_state == AttackState.DASH_ACTIVE)
	_cancel_all_attacks()
	if was_dashing:
		super.on_parried(source_pos, 1.2)
		print("[LieutenantBoss] Dash-Slash parried! 60 stagger dmg + 1.2s stun!")
		take_damage(60.0, Vector2.ZERO, 0.0)
	else:
		super.on_parried(source_pos, minf(stun_duration, 0.7))


func _on_stunned() -> void:
	_cancel_all_attacks()


func _cancel_all_attacks() -> void:
	dash_telegraph.visible = false
	_stop_laser()
	_state = AttackState.IDLE
	_cycle_timer = maxf(_cycle_timer, 1.2)


func _die() -> void:
	if _is_dead:
		return
	_cancel_all_attacks()
	_spawn_boss_chest()
	boss_hp_changed.emit(0.0, max_hp, boss_name)
	boss_defeated.emit(self)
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
