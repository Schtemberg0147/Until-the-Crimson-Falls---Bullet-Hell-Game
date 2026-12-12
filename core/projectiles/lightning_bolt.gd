class_name LightningBolt
extends Line2D

@export var fade_duration: float = 0.18

var _elapsed: float = 0.0


static func spawn_arc(parent_node: Node, points_world: Array[Vector2], bolt_color: Color = Color(0.55, 0.92, 1.0, 1.0)) -> void:
	if parent_node == null or points_world.size() < 2:
		return
	var bolt := LightningBolt.new()
	bolt.z_index = 10
	bolt.width = 3.5
	bolt.default_color = bolt_color
	bolt.begin_cap_mode = Line2D.LINE_CAP_ROUND
	bolt.end_cap_mode = Line2D.LINE_CAP_ROUND

	var jagged: PackedVector2Array = PackedVector2Array()
	for i in range(points_world.size() - 1):
		var a: Vector2 = points_world[i]
		var b: Vector2 = points_world[i + 1]
		var seg: Vector2 = b - a
		var perp: Vector2 = Vector2(-seg.y, seg.x).normalized()
		jagged.append(a)
		for step in range(1, 4):
			var frac: float = float(step) / 4.0
			var jitter: float = randf_range(-10.0, 10.0)
			jagged.append(a.lerp(b, frac) + perp * jitter)
	jagged.append(points_world[points_world.size() - 1])

	bolt.points = jagged
	parent_node.add_child(bolt)


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(fade_duration, 0.01), 0.0, 1.0)
	modulate.a = 1.0 - t
	width = lerpf(3.5, 0.8, t)
	if t >= 1.0:
		queue_free()
