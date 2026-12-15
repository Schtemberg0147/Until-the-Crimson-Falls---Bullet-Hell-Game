class_name SovereignOverdriveAura
extends Node2D

const COLOR_OUTER: Color = Color("#38b6ff")
const COLOR_INNER: Color = Color("#5ce8ff")

var _outer_ring: Line2D
var _inner_ring: Line2D
var _claws_pivot: Node2D
var _aura_light: PointLight2D
var _elapsed: float = 0.0
var _fading: bool = false


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var ring_container := Node2D.new()
	ring_container.z_index = -1
	add_child(ring_container)

	_outer_ring = Line2D.new()
	_outer_ring.material = mat
	_outer_ring.closed = true
	_outer_ring.width = 3.2
	_outer_ring.default_color = Color(COLOR_OUTER.r, COLOR_OUTER.g, COLOR_OUTER.b, 0.85)
	_outer_ring.points = _circle_points(58.0, 28)
	ring_container.add_child(_outer_ring)

	_inner_ring = Line2D.new()
	_inner_ring.material = mat
	_inner_ring.closed = true
	_inner_ring.width = 2.4
	_inner_ring.default_color = Color(COLOR_INNER.r, COLOR_INNER.g, COLOR_INNER.b, 0.92)
	_inner_ring.points = _circle_points(44.0, 24)
	ring_container.add_child(_inner_ring)

	_claws_pivot = Node2D.new()
	_claws_pivot.z_index = 4
	add_child(_claws_pivot)
	for i in range(4):
		var a: float = TAU * float(i) / 4.0
		var claw := Polygon2D.new()
		claw.material = mat
		claw.color = COLOR_INNER.lerp(Color.WHITE, 0.25)
		claw.polygon = PackedVector2Array([
			Vector2(-7, -4), Vector2(4, -5), Vector2(12, 0), Vector2(4, 5), Vector2(-7, 4), Vector2(-2, 0),
		])
		claw.position = Vector2.from_angle(a) * 54.0
		claw.rotation = a + PI * 0.5
		_claws_pivot.add_child(claw)

	_aura_light = PointLight2D.new()
	_aura_light.texture = SanctumDeployable.create_radial_light_texture(256)
	_aura_light.color = Color(0.32, 0.80, 1.0, 1.0)
	_aura_light.energy = 1.35
	_aura_light.texture_scale = 3.2
	add_child(_aura_light)


func _physics_process(delta: float) -> void:
	if _fading:
		return
	_elapsed += delta
	_outer_ring.rotation += 2.2 * delta
	_inner_ring.rotation -= 3.1 * delta
	_claws_pivot.rotation += 4.2 * delta
	var pulse: float = 1.0 + 0.06 * sin(_elapsed * 8.0)
	_outer_ring.scale = Vector2.ONE * pulse
	_inner_ring.scale = Vector2.ONE * (2.0 - pulse)


func fade_out_and_free() -> void:
	if _fading:
		return
	_fading = true
	set_physics_process(false)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	if is_instance_valid(_aura_light):
		tw.tween_property(_aura_light, "energy", 0.0, 0.25)
	tw.chain().tween_callback(queue_free)


static func _circle_points(radius: float, count: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(count):
		pts.append(Vector2.from_angle(TAU * float(i) / float(count)) * radius)
	return pts

