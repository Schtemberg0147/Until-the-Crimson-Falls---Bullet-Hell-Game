class_name ElementalConvergenceAura
extends Node2D

const COLOR_OUTER: Color = Color("#ffd95a")
const COLOR_INNER: Color = Color("#b996ff")
const ELEMENT_ORB_VISUAL_SCENE: PackedScene = preload("res://sprites/visuals/element_orb_visual.tscn")
const ORB_ELEMENTS: PackedStringArray = ["fire", "lightning", "ice", "wind"]

var _outer_ring: Line2D
var _inner_ring: Line2D
var _sigils_pivot: Node2D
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
	_outer_ring.width = 3.0
	_outer_ring.default_color = Color(COLOR_OUTER.r, COLOR_OUTER.g, COLOR_OUTER.b, 0.85)
	_outer_ring.points = _circle_points(54.0, 28)
	ring_container.add_child(_outer_ring)

	_inner_ring = Line2D.new()
	_inner_ring.material = mat
	_inner_ring.closed = true
	_inner_ring.width = 2.4
	_inner_ring.default_color = Color(COLOR_INNER.r, COLOR_INNER.g, COLOR_INNER.b, 0.90)
	_inner_ring.points = _circle_points(40.0, 24)
	ring_container.add_child(_inner_ring)

	_sigils_pivot = Node2D.new()
	_sigils_pivot.z_index = 4
	add_child(_sigils_pivot)
	for i in range(4):
		var a: float = TAU * float(i) / 4.0
		var orb_vis := ELEMENT_ORB_VISUAL_SCENE.instantiate() as ElementVfx
		if orb_vis != null:
			orb_vis.position = Vector2.from_angle(a) * 48.0
			orb_vis.rotation = a + PI * 0.5
			orb_vis.scale = Vector2(0.50, 0.50)
			_sigils_pivot.add_child(orb_vis)
			orb_vis.setup(ORB_ELEMENTS[i])

	_aura_light = PointLight2D.new()
	_aura_light.texture = SanctumDeployable.create_radial_light_texture(256)
	_aura_light.color = Color(0.95, 0.90, 1.0, 1.0)
	_aura_light.energy = 1.35
	_aura_light.texture_scale = 3.4
	add_child(_aura_light)


func _physics_process(delta: float) -> void:
	if _fading:
		return
	_elapsed += delta
	_outer_ring.rotation += 2.0 * delta
	_inner_ring.rotation -= 2.8 * delta
	_sigils_pivot.rotation += 4.6 * delta
	var pulse: float = 1.0 + 0.05 * sin(_elapsed * 7.5)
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


static func _circle_points(r: float, count: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(count):
		pts.append(Vector2.from_angle(TAU * float(i) / float(count)) * r)
	return pts
