class_name SanctumDeployable
extends Area2D

const LAYER_ENEMIES: int = 1 << 2
const LAYER_ENEMY_PROJECTILES: int = 1 << 3

var deploy_type: String = "flask" # "flask" | "ward"
var radius: float = 85.0
var duration: float = 6.0
var tick_damage: float = 12.0
var is_charged: bool = false
var light_scale: float = 1.0
var owner_player: Node2D = null

var _elapsed: float = 0.0
var _tick_timer: float = 0.05
var _ring_line: Line2D
var _fill_poly: Polygon2D
var _warm_light: PointLight2D


static func create_radial_light_texture(size: int = 256) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.45),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _ready() -> void:
	add_to_group("sanctum_deployables")
	z_index = -2
	collision_layer = 16 # Layer 5 player_attacks
	collision_mask = LAYER_ENEMIES | LAYER_ENEMY_PROJECTILES
	monitorable = false

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	col.shape = shape
	add_child(col)

	var pts := PackedVector2Array()
	for i in range(24):
		pts.append(Vector2.from_angle(TAU * float(i) / 24.0) * radius)

	var base_col: Color = Color("#ff9d3b") if deploy_type == "flask" else Color("#6effb8")

	_fill_poly = Polygon2D.new()
	_fill_poly.polygon = pts
	_fill_poly.color = Color(base_col.r, base_col.g, base_col.b, 0.22)
	add_child(_fill_poly)

	_ring_line = Line2D.new()
	_ring_line.points = pts
	_ring_line.closed = true
	_ring_line.width = 3.0
	_ring_line.default_color = Color(base_col.r, base_col.g, base_col.b, 0.9)
	add_child(_ring_line)

	# Shirou Passive: Attach a warm PointLight2D to illuminate Fog of War
	_warm_light = PointLight2D.new()
	_warm_light.texture = create_radial_light_texture(256)
	_warm_light.color = Color(1.0, 0.86, 0.54, 1.0) if deploy_type == "flask" else Color(0.75, 1.0, 0.82, 1.0)
	_warm_light.energy = 1.15
	_warm_light.texture_scale = (radius / 75.0) * 1.45 * light_scale
	add_child(_warm_light)

	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= duration:
		queue_free()
		return

	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 5.0)
	_ring_line.width = 2.6 + 1.0 * pulse
	if duration - _elapsed < 0.8:
		var fade: float = clampf((duration - _elapsed) / 0.8, 0.0, 1.0)
		modulate.a = fade
		_warm_light.energy = 1.15 * fade

	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = 0.5 if deploy_type == "flask" else 0.6
		_apply_zone_tick()


func _apply_zone_tick() -> void:
	for body in get_overlapping_bodies():
		if not is_instance_valid(body):
			continue
		body.set_meta("last_hit_by", "player")
		if body is EnemyBase:
			var push: Vector2 = (body.global_position - global_position).normalized()
			body.take_damage(tick_damage, push, 35.0)
		elif body.has_method("take_damage"):
			body.take_damage(tick_damage)

		if deploy_type == "flask" and body.has_method("apply_burn"):
			body.apply_burn(14.0, 3.0)
		elif deploy_type == "ward" and body.has_method("apply_frost"):
			body.apply_frost(0.35, 1.2)

		if is_instance_valid(owner_player):
			if owner_player.has_method("apply_on_hit_buffs"):
				owner_player.apply_on_hit_buffs(body, false)
			if owner_player.has_method("add_ult_energy"):
				owner_player.add_ult_energy(1.0)


func _on_area_entered(area: Area2D) -> void:
	if deploy_type == "ward" and is_charged:
		if area is Projectile and not area.is_reflected and not area.is_consumed():
			area.consume()
