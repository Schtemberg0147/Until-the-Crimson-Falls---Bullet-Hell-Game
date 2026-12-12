extends EnemyBase

signal boss_hp_changed(current: float, max_hp: float, boss_name: String)
signal boss_defeated(boss: EnemyBase)

const PROJECTILE_SCENE: PackedScene = preload("res://core/projectiles/projectile.tscn")

enum PatternState {
	IDLE,
	SPIRAL_RING,
	CROSS_WAVES,
	AIMED_BURSTS,
}

@export var boss_name: String = "The Red-Eyed Villain"
@export var attack_interval: float = 2.4

@onready var aura_visual: Polygon2D = $AuraVisual

var _state: PatternState = PatternState.IDLE
var _attack_index: int = 0
var _cycle_timer: float = 1.4
var _sub_wave: int = 0
var _sub_timer: float = 0.0
var _spiral_angle_deg: float = 0.0
var _pulse_time: float = 0.0


func _ready() -> void:
	super._ready()
	call_deferred("_emit_boss_hp")


func _emit_boss_hp() -> void:
	boss_hp_changed.emit(current_hp, max_hp, boss_name)


func _update_ai(delta: float) -> void:
	_pulse_time += delta
	if is_instance_valid(aura_visual):
		var p: float = 0.5 + 0.5 * sin(_pulse_time * 3.8)
		aura_visual.scale = Vector2.ONE * (1.0 + 0.08 * p)

	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	var to_player: Vector2 = target_player.global_position - global_position
	var dist: float = to_player.length()
	var dir: Vector2 = to_player / dist if dist > 0.001 else Vector2.ZERO

	match _state:
		PatternState.IDLE:
			# Maintain imposing mid-distance pressure
			if dist > 220.0:
				_move_velocity = dir * move_speed
			else:
				_move_velocity = dir * (move_speed * 0.35)

			_cycle_timer -= delta * get_cooldown_rate()
			if _cycle_timer <= 0.0:
				_begin_next_pattern()

		PatternState.SPIRAL_RING:
			_move_velocity = dir * (move_speed * 0.25)
			_sub_timer -= delta * get_cooldown_rate()
			if _sub_timer <= 0.0:
				_fire_spiral_ring(_spiral_angle_deg)
				_spiral_angle_deg += 15.0
				_sub_wave += 1
				if _sub_wave >= 3:
					_finish_pattern()
				else:
					_sub_timer = 0.35

		PatternState.CROSS_WAVES:
			_move_velocity = Vector2.ZERO
			_sub_timer -= delta * get_cooldown_rate()
			if _sub_timer <= 0.0:
				var diagonal: bool = (_sub_wave % 2 == 1)
				_fire_cross_wave(diagonal)
				_sub_wave += 1
				if _sub_wave >= 4:
					_finish_pattern()
				else:
					_sub_timer = 0.26

		PatternState.AIMED_BURSTS:
			_move_velocity = dir * (move_speed * 0.35)
			_sub_timer -= delta * get_cooldown_rate()
			if _sub_timer <= 0.0:
				_fire_aimed_burst()
				_sub_wave += 1
				if _sub_wave >= 3:
					_finish_pattern()
				else:
					_sub_timer = 0.22


func _begin_next_pattern() -> void:
	var pattern: int = _attack_index % 3
	_attack_index += 1
	_sub_wave = 0
	_sub_timer = 0.0

	match pattern:
		0:
			_state = PatternState.SPIRAL_RING
		1:
			_state = PatternState.CROSS_WAVES
		_:
			_state = PatternState.AIMED_BURSTS


func _finish_pattern() -> void:
	_state = PatternState.IDLE
	_cycle_timer = attack_interval


func _fire_spiral_ring(offset_deg: float) -> void:
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	for i in range(12):
		var angle_rad: float = deg_to_rad(offset_deg + float(i) * 30.0)
		var shot_dir: Vector2 = Vector2.from_angle(angle_rad)
		_spawn_bullet(proj_parent, shot_dir, 195.0, 14.0)


func _fire_cross_wave(diagonal: bool) -> void:
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	var base_offset: float = 45.0 if diagonal else 0.0
	for i in range(4):
		var angle_rad: float = deg_to_rad(base_offset + float(i) * 90.0)
		var shot_dir: Vector2 = Vector2.from_angle(angle_rad)
		_spawn_bullet(proj_parent, shot_dir, 250.0, 14.0)


func _fire_aimed_burst() -> void:
	if not is_instance_valid(target_player):
		return
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	var base_dir: Vector2 = (target_player.global_position - global_position).normalized()
	if base_dir.length_squared() == 0.0:
		base_dir = Vector2.LEFT

	for deg in [-8.0, 0.0, 8.0]:
		_spawn_bullet(proj_parent, base_dir.rotated(deg_to_rad(deg)), 310.0, 16.0)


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


func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 120.0) -> void:
	super.take_damage(amount, knockback_dir, knockback_force)
	boss_hp_changed.emit(current_hp, max_hp, boss_name)


func on_parried(source_pos: Vector2, stun_duration: float = 1.0) -> void:
	super.on_parried(source_pos, minf(stun_duration, 0.6))


func _on_stunned() -> void:
	_state = PatternState.IDLE
	_cycle_timer = maxf(_cycle_timer, 1.0)


func _die() -> void:
	if _is_dead:
		return
	boss_hp_changed.emit(0.0, max_hp, boss_name)
	boss_defeated.emit(self)
	super._die()
