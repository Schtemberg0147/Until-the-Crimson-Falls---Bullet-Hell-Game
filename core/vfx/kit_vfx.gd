class_name KitVfx
extends RefCounted


static func spawn_kyle_morph_burst(parent: Node, world_pos: Vector2, aim_angle: float, accent: Color, duration: float = 0.22) -> void:
	if parent == null:
		return
	var offset: Vector2 = Vector2.from_angle(aim_angle) * 16.0 + Vector2(0.0, -4.0)
	var root := Node2D.new()
	root.global_position = world_pos + offset
	root.z_index = 9

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	# Outer condensing azure-flame ring (shrinks sharply into Kyle's right forearm!)
	var ring := Line2D.new()
	ring.material = mat
	ring.closed = true
	ring.width = 3.5
	ring.default_color = accent
	var pts := PackedVector2Array()
	for i in range(18):
		pts.append(Vector2.from_angle(TAU * float(i) / 18.0) * 34.0)
	ring.points = pts
	root.add_child(ring)

	# Inner bright azure-white core flare
	var core := Polygon2D.new()
	core.material = mat
	core.color = accent.lerp(Color.WHITE, 0.55)
	core.polygon = PackedVector2Array([
		Vector2(0, -10), Vector2(4, -4), Vector2(10, 0), Vector2(4, 4),
		Vector2(0, 10), Vector2(-4, 4), Vector2(-10, 0), Vector2(-4, -4),
	])
	core.scale = Vector2(0.3, 0.3)
	root.add_child(core)

	parent.add_child(root)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(0.22, 0.22), duration).set_ease(Tween.EASE_IN)
	tw.tween_property(ring, "rotation", PI * 0.75, duration)
	tw.tween_property(core, "scale", Vector2(1.45, 1.45), duration * 0.65).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "modulate:a", 0.0, duration).set_delay(duration * 0.45)
	tw.chain().tween_callback(root.queue_free)


static func spawn_circular_blast(parent: Node, center: Vector2, radius: float, col: Color) -> void:
	if parent == null:
		return
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var node := Node2D.new()
	node.global_position = center
	node.z_index = 7

	var pts := PackedVector2Array()
	for i in range(22):
		pts.append(Vector2.from_angle(TAU * float(i) / 22.0) * radius)

	var fill := Polygon2D.new()
	fill.material = mat
	fill.polygon = pts
	fill.color = Color(col.r, col.g, col.b, 0.36)
	node.add_child(fill)

	var ring := Line2D.new()
	ring.material = mat
	ring.points = pts
	ring.closed = true
	ring.width = 4.0
	ring.default_color = col.lerp(Color.WHITE, 0.35)
	node.add_child(ring)

	node.scale = Vector2(0.22, 0.22)
	parent.add_child(node)
	var tw := node.create_tween().set_parallel(true)
	tw.tween_property(node, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 0.0, 0.22)
	tw.chain().tween_callback(node.queue_free)


static func spawn_frost_trail_patch(parent: Node, world_pos: Vector2, radius: float = 34.0, slow_pct: float = 0.42, duration: float = 2.6) -> void:
	if parent == null:
		return
	var patch := Area2D.new()
	patch.global_position = world_pos
	patch.z_index = -1
	patch.collision_layer = 0
	patch.collision_mask = 4 # Layer 3 enemies
	patch.monitorable = false

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	col.shape = shape
	patch.add_child(col)

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var poly := Polygon2D.new()
	poly.material = mat
	poly.color = Color(0.36, 0.88, 1.0, 0.30)
	var pts := PackedVector2Array()
	for i in range(12):
		pts.append(Vector2.from_angle(TAU * float(i) / 12.0) * radius)
	poly.polygon = pts
	patch.add_child(poly)

	patch.body_entered.connect(func(body: Node2D) -> void:
		if is_instance_valid(body):
			if body.has_method("apply_frost"):
				body.apply_frost(slow_pct, 1.8)
			if body.has_method("apply_freeze"):
				body.apply_freeze(1.5, 0.20)
	)
	parent.add_child(patch)

	var tw := patch.create_tween()
	tw.tween_interval(maxf(0.2, duration - 0.5))
	tw.tween_property(patch, "modulate:a", 0.0, 0.5)
	tw.tween_callback(patch.queue_free)
