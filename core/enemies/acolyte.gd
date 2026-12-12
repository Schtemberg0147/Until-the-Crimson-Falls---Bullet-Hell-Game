extends EnemyBase

const COLOR_TELEGRAPH: Color = Color(1.0, 0.18, 0.32, 1.0)

@export var preferred_range: float = 260.0
@export var telegraph_duration: float = 0.45
@export var fire_cooldown: float = 2.4
@export var spread_angle_deg: float = 18.0
@export var projectile_scene: PackedScene = preload("res://core/projectiles/projectile.tscn")

var _is_telegraphing: bool = false
var _telegraph_timer: float = 0.0
var _attack_cooldown: float = 0.6


func _ready() -> void:
	max_hp = 45.0
	move_speed = 80.0
	xp_drop = 20
	super._ready()


func _update_ai(delta: float) -> void:
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	if _is_telegraphing:
		_move_velocity = Vector2.ZERO
		_telegraph_timer -= delta
		# Pulse bright crimson telegraph
		if is_instance_valid(body_visual):
			var pulse: float = 0.5 + 0.5 * sin(_telegraph_timer * 32.0)
			body_visual.color = _default_body_color.lerp(COLOR_TELEGRAPH, 0.55 + 0.45 * pulse)
		if _telegraph_timer <= 0.0:
			_finish_telegraph_and_fire()
		return

	var to_player: Vector2 = target_player.global_position - global_position
	var dist: float = to_player.length()

	if dist > preferred_range:
		_move_velocity = (to_player / dist) * move_speed
	else:
		_move_velocity = Vector2.ZERO
		if _attack_cooldown <= 0.0:
			_start_telegraph()


func _start_telegraph() -> void:
	_is_telegraphing = true
	_telegraph_timer = telegraph_duration
	if is_instance_valid(body_visual):
		body_visual.color = COLOR_TELEGRAPH


func _finish_telegraph_and_fire() -> void:
	_is_telegraphing = false
	if is_instance_valid(body_visual):
		body_visual.color = _default_body_color

	_fire_spread()
	_attack_cooldown = fire_cooldown


func _fire_spread() -> void:
	if not is_instance_valid(target_player) or projectile_scene == null:
		return

	var base_dir: Vector2 = (target_player.global_position - global_position).normalized()
	if base_dir.length_squared() == 0.0:
		base_dir = Vector2.RIGHT

	var projectiles_parent: Node = get_tree().get_first_node_in_group("projectiles_container")
	if projectiles_parent == null:
		projectiles_parent = get_parent()
	if projectiles_parent == null:
		return

	var offsets_deg: Array[float] = [-spread_angle_deg, 0.0, spread_angle_deg]
	for deg in offsets_deg:
		var proj := projectile_scene.instantiate() as Projectile
		if proj == null:
			continue
		var shot_dir: Vector2 = base_dir.rotated(deg_to_rad(deg))
		proj.global_position = global_position + shot_dir * 20.0
		proj.direction = shot_dir
		projectiles_parent.add_child(proj)


func _on_stunned() -> void:
	_is_telegraphing = false
	_telegraph_timer = 0.0
	_attack_cooldown = maxf(_attack_cooldown, 0.8)
