extends EnemyBase

const COLOR_TELEGRAPH: Color = Color(1.0, 0.18, 0.32, 1.0)

@export var preferred_range: float = 260.0
@export var telegraph_duration: float = 0.55
@export var fire_cooldown: float = 2.4
@export var spread_angle_deg: float = 20.0
@export var bolt_speed: float = 192.0 # ~20% slower than default 240 px/s for fair Fog-of-War weaving/parrying
@export var projectile_scene: PackedScene = preload("res://core/projectiles/projectile.tscn")

var _is_telegraphing: bool = false
var _telegraph_timer: float = 0.0
var _attack_cooldown: float = 0.6

var _telegraph_root: Node2D = null
var _telegraph_orb: Polygon2D = null
var _telegraph_ring: Line2D = null


func _ready() -> void:
	super._ready()
	_build_unshaded_telegraph()


func _build_unshaded_telegraph() -> void:
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_telegraph_root = Node2D.new()
	_telegraph_root.name = "CastTelegraph"
	_telegraph_root.z_index = 6
	_telegraph_root.visible = false
	add_child(_telegraph_root)

	_telegraph_ring = Line2D.new()
	_telegraph_ring.material = mat
	_telegraph_ring.closed = true
	_telegraph_ring.width = 2.6
	_telegraph_ring.default_color = Color(1.0, 0.24, 0.38, 0.92)
	var ring_pts := PackedVector2Array()
	for i in range(18):
		ring_pts.append(Vector2.from_angle(TAU * float(i) / 18.0) * 18.0)
	_telegraph_ring.points = ring_pts
	_telegraph_root.add_child(_telegraph_ring)

	_telegraph_orb = Polygon2D.new()
	_telegraph_orb.material = mat
	_telegraph_orb.color = Color(1.0, 0.42, 0.52, 0.96)
	var orb_pts := PackedVector2Array()
	for i in range(12):
		orb_pts.append(Vector2.from_angle(TAU * float(i) / 12.0) * 6.5)
	_telegraph_orb.polygon = orb_pts
	_telegraph_root.add_child(_telegraph_orb)


func _needs_full_rate_ai() -> bool:
	return _is_telegraphing or is_boss


func _update_ai(delta: float) -> void:
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta * get_cooldown_rate())

	if _is_telegraphing:
		_move_velocity = Vector2.ZERO
		_telegraph_timer -= delta * get_cooldown_rate()
		var progress: float = clampf(1.0 - (_telegraph_timer / maxf(telegraph_duration, 0.01)), 0.0, 1.0)
		_update_telegraph_visual(progress)
		if is_instance_valid(body_visual):
			var pulse: float = 0.5 + 0.5 * sin(_telegraph_timer * 32.0)
			body_visual.color = _get_status_body_color().lerp(COLOR_TELEGRAPH, 0.55 + 0.45 * pulse)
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


func _update_telegraph_visual(progress: float) -> void:
	if not is_instance_valid(_telegraph_root):
		return
	var aim_offset: Vector2 = Vector2(0.0, -14.0)
	if is_instance_valid(target_player):
		var dir: Vector2 = (target_player.global_position - global_position).normalized()
		aim_offset = Vector2(0.0, -10.0) + dir * 18.0
	_telegraph_root.position = aim_offset
	if is_instance_valid(_telegraph_ring):
		var ring_scale: float = lerpf(1.45, 0.55, progress)
		_telegraph_ring.scale = Vector2.ONE * ring_scale
	if is_instance_valid(_telegraph_orb):
		var orb_scale: float = lerpf(0.65, 1.55, progress)
		_telegraph_orb.scale = Vector2.ONE * orb_scale
		_telegraph_orb.color = Color(1.0, 0.22, 0.36, 0.95).lerp(Color(1.0, 0.92, 0.85, 1.0), progress * 0.65)


func _start_telegraph() -> void:
	_is_telegraphing = true
	_telegraph_timer = telegraph_duration
	if is_instance_valid(_telegraph_root):
		_telegraph_root.visible = true
		_update_telegraph_visual(0.0)
	if is_instance_valid(body_visual):
		body_visual.color = COLOR_TELEGRAPH


func _hide_telegraph() -> void:
	if is_instance_valid(_telegraph_root):
		_telegraph_root.visible = false


func _finish_telegraph_and_fire() -> void:
	_is_telegraphing = false
	_hide_telegraph()
	_sync_body_color()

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
		proj.speed = bolt_speed
		projectiles_parent.add_child(proj)


func _on_stunned() -> void:
	_is_telegraphing = false
	_telegraph_timer = 0.0
	_hide_telegraph()
	_attack_cooldown = maxf(_attack_cooldown, 0.8)


func _on_knockback_interrupt() -> void:
	if _is_telegraphing:
		_is_telegraphing = false
		_telegraph_timer = 0.0
		_hide_telegraph()
		_attack_cooldown = maxf(_attack_cooldown, 0.65)
		_sync_body_color()
