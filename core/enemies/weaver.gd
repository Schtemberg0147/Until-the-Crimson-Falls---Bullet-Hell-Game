extends EnemyBase

const COLOR_CORE_IDLE: Color = Color(0.95, 0.14, 0.28, 1.0)
const COLOR_CORE_PULSE: Color = Color(1.0, 0.52, 0.56, 1.0)

@export var ring_interval: float = 3.2
@export var telegraph_duration: float = 0.55
@export var ring_projectile_count: int = 8 # 45° spacing: wide enough to weave or Parry cleanly
@export var ring_projectile_speed: float = 165.0
@export var projectile_scene: PackedScene = preload("res://core/projectiles/projectile.tscn")

@onready var core_visual: Polygon2D = $CoreVisual

var _fire_timer: float = 1.6
var _is_telegraphing: bool = false
var _telegraph_timer: float = 0.0
var _pulse_time: float = 0.0
var _phase_offset: float = 0.0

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
	_telegraph_root.position = Vector2(0.0, -8.0)
	_telegraph_root.z_index = 6
	_telegraph_root.visible = false
	add_child(_telegraph_root)

	_telegraph_ring = Line2D.new()
	_telegraph_ring.material = mat
	_telegraph_ring.closed = true
	_telegraph_ring.width = 3.0
	_telegraph_ring.default_color = Color(1.0, 0.22, 0.36, 0.92)
	var ring_pts := PackedVector2Array()
	for i in range(20):
		ring_pts.append(Vector2.from_angle(TAU * float(i) / 20.0) * 24.0)
	_telegraph_ring.points = ring_pts
	_telegraph_root.add_child(_telegraph_ring)

	_telegraph_orb = Polygon2D.new()
	_telegraph_orb.material = mat
	_telegraph_orb.color = Color(1.0, 0.38, 0.50, 0.95)
	var orb_pts := PackedVector2Array()
	for i in range(12):
		orb_pts.append(Vector2.from_angle(TAU * float(i) / 12.0) * 8.0)
	_telegraph_orb.polygon = orb_pts
	_telegraph_root.add_child(_telegraph_orb)


func _needs_full_rate_ai() -> bool:
	return _is_telegraphing or is_boss


func _update_ai(delta: float) -> void:
	_pulse_time += delta
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	if _is_telegraphing:
		_move_velocity = Vector2.ZERO
		_telegraph_timer -= delta * get_cooldown_rate()
		var progress: float = clampf(1.0 - (_telegraph_timer / maxf(telegraph_duration, 0.01)), 0.0, 1.0)
		_update_telegraph_visual(progress)
		if is_instance_valid(core_visual):
			var p: float = 0.5 + 0.5 * sin(_telegraph_timer * 34.0)
			core_visual.scale = Vector2.ONE * (1.15 + 0.35 * p)
			core_visual.color = COLOR_CORE_IDLE.lerp(COLOR_CORE_PULSE, p)
		if _telegraph_timer <= 0.0:
			_fire_radial_ring()
		return

	# Subtle idle core pulse
	if is_instance_valid(core_visual):
		var idle_p: float = 0.5 + 0.5 * sin(_pulse_time * 4.5)
		core_visual.scale = Vector2.ONE * (0.95 + 0.12 * idle_p)
		core_visual.color = COLOR_CORE_IDLE

	var dir: Vector2 = (target_player.global_position - global_position).normalized()
	_move_velocity = dir * move_speed

	_fire_timer -= delta * get_cooldown_rate()
	if _fire_timer <= 0.0:
		_is_telegraphing = true
		_telegraph_timer = telegraph_duration
		if is_instance_valid(_telegraph_root):
			_telegraph_root.visible = true
			_update_telegraph_visual(0.0)


func _update_telegraph_visual(progress: float) -> void:
	if not is_instance_valid(_telegraph_root):
		return
	if is_instance_valid(_telegraph_ring):
		_telegraph_ring.scale = Vector2.ONE * lerpf(1.5, 0.55, progress)
		_telegraph_ring.rotation += 0.08
	if is_instance_valid(_telegraph_orb):
		_telegraph_orb.scale = Vector2.ONE * lerpf(0.7, 1.6, progress)
		_telegraph_orb.color = COLOR_CORE_IDLE.lerp(Color(1.0, 0.92, 0.85, 1.0), progress * 0.65)


func _hide_telegraph() -> void:
	if is_instance_valid(_telegraph_root):
		_telegraph_root.visible = false


func _fire_radial_ring() -> void:
	_is_telegraphing = false
	_hide_telegraph()
	_fire_timer = ring_interval
	if is_instance_valid(core_visual):
		core_visual.scale = Vector2.ONE
		core_visual.color = COLOR_CORE_IDLE

	if projectile_scene == null:
		return

	var projectiles_parent: Node = get_tree().get_first_node_in_group("projectiles_container")
	if projectiles_parent == null:
		projectiles_parent = get_parent()
	if projectiles_parent == null:
		return

	var step: float = TAU / float(ring_projectile_count)
	for i in range(ring_projectile_count):
		var angle: float = _phase_offset + step * float(i)
		var shot_dir: Vector2 = Vector2.from_angle(angle)
		var proj := projectile_scene.instantiate() as Projectile
		if proj == null:
			continue
		proj.global_position = global_position + shot_dir * 26.0
		proj.direction = shot_dir
		proj.speed = ring_projectile_speed
		projectiles_parent.add_child(proj)

	_phase_offset += step * 0.5


func _on_stunned() -> void:
	_is_telegraphing = false
	_telegraph_timer = 0.0
	_hide_telegraph()
	_fire_timer = maxf(_fire_timer, 1.0)
	if is_instance_valid(core_visual):
		core_visual.scale = Vector2.ONE
		core_visual.color = COLOR_CORE_IDLE


func _on_knockback_interrupt() -> void:
	if _is_telegraphing:
		_is_telegraphing = false
		_telegraph_timer = 0.0
		_hide_telegraph()
		_fire_timer = maxf(_fire_timer, 0.75)
		if is_instance_valid(core_visual):
			core_visual.scale = Vector2.ONE
			core_visual.color = COLOR_CORE_IDLE
