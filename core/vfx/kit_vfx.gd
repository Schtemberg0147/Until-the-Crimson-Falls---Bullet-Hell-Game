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


## One straight piece of frost trail from from_pos to world_pos; pieces laid end to end form a single line.
static func spawn_frost_trail_patch(parent: Node, from_pos: Vector2, world_pos: Vector2, width: float = 34.0, slow_pct: float = 0.42, duration: float = 2.6) -> void:
	if parent == null:
		return
	var span: Vector2 = world_pos - from_pos
	var patch := Area2D.new()
	patch.global_position = from_pos + span * 0.5
	patch.rotation = span.angle()
	patch.z_index = -1
	patch.collision_layer = 0
	patch.collision_mask = 4 # Layer 3 enemies
	patch.monitorable = false

	var half := Vector2(maxf(span.length(), 1.0), width) * 0.5
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = half * 2.0
	col.shape = shape
	patch.add_child(col)

	# Drawn as a thin frozen streak with ice splinters; the slow area keeps its full width.
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	for layer in [[3.0, Color(0.45, 0.85, 1.0, 0.55)], [1.2, Color(0.9, 0.98, 1.0, 0.85)]]:
		var streak := Line2D.new()
		streak.material = mat
		streak.points = PackedVector2Array([Vector2(-half.x, 0.0), Vector2(half.x, 0.0)])
		streak.width = layer[0]
		streak.default_color = layer[1]
		patch.add_child(streak)
	for i in range(int(clampf(half.x / 10.0, 1.0, 4.0))):
		var shard := Polygon2D.new()
		shard.material = mat
		shard.color = Color(0.72, 0.95, 1.0, 0.8)
		var s: float = randf_range(2.5, 5.0)
		shard.polygon = PackedVector2Array([Vector2(-s, 0.0), Vector2(0.0, -s * 0.35), Vector2(s, 0.0), Vector2(0.0, s * 0.35)])
		shard.position = Vector2(randf_range(-half.x, half.x), randf_range(-4.0, 4.0))
		shard.rotation = randf_range(-0.9, 0.9)
		patch.add_child(shard)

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
