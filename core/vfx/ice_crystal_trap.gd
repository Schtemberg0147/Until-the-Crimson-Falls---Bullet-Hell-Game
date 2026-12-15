class_name IceCrystalTrap
extends Node2D

## Faceted crystalline ice prison that dynamically adapts to an enemy's visible sprite bounds.
## Uses UNSHADED material so frozen enemies gleam clearly inside Fog of War.

var _bounds_rect: Rect2 = Rect2(-18.0, -34.0, 36.0, 44.0)
var _crystal_root: Node2D = null
var _crack_lines: Node2D = null
var _shimmer_facet: Polygon2D = null
var _erupt_tween: Tween = null
var _is_cracking: bool = false
var _time: float = 0.0
var _base_anchor: Vector2 = Vector2.ZERO


func setup_for_bounds(local_rect: Rect2) -> void:
	_bounds_rect = local_rect
	_rebuild_geometry()


func _rebuild_geometry() -> void:
	for child in get_children():
		child.queue_free()

	z_index = 6

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	# Anchor crystal scaling to the monster's feet so it erupts upward from the ground
	var w: float = maxf(_bounds_rect.size.x * 1.28, 28.0)
	var h: float = maxf(_bounds_rect.size.y * 1.24, 34.0)
	var hw: float = w * 0.5
	var center_x: float = _bounds_rect.position.x + _bounds_rect.size.x * 0.5
	var bottom_y: float = _bounds_rect.position.y + _bounds_rect.size.y + maxf(3.0, h * 0.06)
	_base_anchor = Vector2(center_x, bottom_y)

	_crystal_root = Node2D.new()
	_crystal_root.position = _base_anchor
	add_child(_crystal_root)

	# All coordinates below are relative to _base_anchor (y = 0 at ground/feet, y = -h at crystal crown)
	# 1. Grounded crystalline frost base glow
	var frost_base := Polygon2D.new()
	frost_base.material = mat
	frost_base.color = Color(0.45, 0.90, 1.0, 0.34)
	var base_pts := PackedVector2Array()
	for i in range(10):
		var a: float = TAU * float(i) / 10.0
		base_pts.append(Vector2(cos(a) * hw * 1.18, sin(a) * maxf(5.5, hw * 0.32)))
	frost_base.polygon = base_pts
	_crystal_root.add_child(frost_base)

	# 2. Side crystal spurs anchored near feet (left & right jagged shards)
	var left_spur := Polygon2D.new()
	left_spur.material = mat
	left_spur.color = Color(0.34, 0.84, 1.0, 0.62)
	left_spur.polygon = PackedVector2Array([
		Vector2(-hw * 0.72, 2.0),
		Vector2(-hw * 1.32, -h * 0.28),
		Vector2(-hw * 0.94, -h * 0.44),
		Vector2(-hw * 0.54, -h * 0.16),
	])
	_crystal_root.add_child(left_spur)

	var right_spur := Polygon2D.new()
	right_spur.material = mat
	right_spur.color = Color(0.42, 0.88, 1.0, 0.60)
	right_spur.polygon = PackedVector2Array([
		Vector2(hw * 0.68, 2.0),
		Vector2(hw * 1.28, -h * 0.24),
		Vector2(hw * 0.96, -h * 0.48),
		Vector2(hw * 0.52, -h * 0.18),
	])
	_crystal_root.add_child(right_spur)

	# 3. Main faceted ice crystal prism encasing the monster's body
	var main_pts := PackedVector2Array([
		Vector2(-hw * 0.76, 2.0),
		Vector2(-hw * 1.04, -h * 0.34),
		Vector2(-hw * 0.86, -h * 0.78),
		Vector2(-hw * 0.26, -h * 1.02),
		Vector2(hw * 0.16, -h * 1.09),
		Vector2(hw * 0.82, -h * 0.82),
		Vector2(hw * 1.02, -h * 0.36),
		Vector2(hw * 0.74, 2.0),
	])

	var outer_shell := Polygon2D.new()
	outer_shell.material = mat
	outer_shell.color = Color(0.28, 0.79, 1.0, 0.42)
	outer_shell.polygon = main_pts
	_crystal_root.add_child(outer_shell)

	# 4. Left specular highlight facet (refracted light catching cut ice face)
	var left_facet := Polygon2D.new()
	left_facet.material = mat
	left_facet.color = Color(0.82, 0.98, 1.0, 0.36)
	left_facet.polygon = PackedVector2Array([
		Vector2(-hw * 0.76, 2.0),
		Vector2(-hw * 1.04, -h * 0.34),
		Vector2(-hw * 0.86, -h * 0.78),
		Vector2(-hw * 0.26, -h * 1.02),
		Vector2(-hw * 0.10, -h * 0.58),
		Vector2(-hw * 0.28, -h * 0.04),
	])
	_crystal_root.add_child(left_facet)

	# 5. Diagonal crystalline shimmer plane
	_shimmer_facet = Polygon2D.new()
	_shimmer_facet.material = mat
	_shimmer_facet.color = Color(0.95, 1.0, 1.0, 0.34)
	_shimmer_facet.polygon = PackedVector2Array([
		Vector2(-hw * 0.26, -h * 1.02),
		Vector2(hw * 0.16, -h * 1.09),
		Vector2(hw * 0.52, -h * 0.48),
		Vector2(-hw * 0.08, -h * 0.38),
	])
	_crystal_root.add_child(_shimmer_facet)

	# 6. Darker glacier-blue lower-right depth facet for 3D crystal volume
	var shadow_facet := Polygon2D.new()
	shadow_facet.material = mat
	shadow_facet.color = Color(0.14, 0.54, 0.86, 0.30)
	shadow_facet.polygon = PackedVector2Array([
		Vector2(hw * 0.10, -h * 0.42),
		Vector2(hw * 1.02, -h * 0.36),
		Vector2(hw * 0.74, 2.0),
		Vector2(-hw * 0.08, 2.0),
	])
	_crystal_root.add_child(shadow_facet)

	# 7. Crisp ice-white outer rim outline & internal facet ridges
	var rim := Line2D.new()
	rim.material = mat
	rim.points = main_pts
	rim.closed = true
	rim.width = clampf(w * 0.055, 1.8, 3.4)
	rim.default_color = Color(0.86, 0.98, 1.0, 0.92)
	_crystal_root.add_child(rim)

	var ridge_a := Line2D.new()
	ridge_a.material = mat
	ridge_a.width = clampf(w * 0.038, 1.2, 2.4)
	ridge_a.default_color = Color(0.92, 0.99, 1.0, 0.70)
	ridge_a.points = PackedVector2Array([
		Vector2(-hw * 0.26, -h * 1.02),
		Vector2(-hw * 0.10, -h * 0.58),
		Vector2(hw * 0.52, -h * 0.48),
		Vector2(hw * 0.82, -h * 0.82),
	])
	_crystal_root.add_child(ridge_a)

	var ridge_b := Line2D.new()
	ridge_b.material = mat
	ridge_b.width = clampf(w * 0.035, 1.1, 2.2)
	ridge_b.default_color = Color(0.76, 0.96, 1.0, 0.62)
	ridge_b.points = PackedVector2Array([
		Vector2(-hw * 0.10, -h * 0.58),
		Vector2(-hw * 0.28, -h * 0.04),
		Vector2(hw * 0.10, -h * 0.42),
		Vector2(hw * 0.16, -h * 1.09),
	])
	_crystal_root.add_child(ridge_b)

	# 8. Fracture crack overlay (shown during the final 0.45s before breaking)
	_crack_lines = Node2D.new()
	_crack_lines.visible = false
	var crack_a := Line2D.new()
	crack_a.material = mat
	crack_a.width = 2.0
	crack_a.default_color = Color(1.0, 1.0, 1.0, 0.95)
	crack_a.points = PackedVector2Array([
		Vector2(-hw * 0.62, -h * 0.66),
		Vector2(-hw * 0.14, -h * 0.52),
		Vector2(hw * 0.22, -h * 0.60),
		Vector2(hw * 0.68, -h * 0.40),
	])
	_crack_lines.add_child(crack_a)

	var crack_b := Line2D.new()
	crack_b.material = mat
	crack_b.width = 1.6
	crack_b.default_color = Color(0.82, 0.98, 1.0, 0.90)
	crack_b.points = PackedVector2Array([
		Vector2(-hw * 0.14, -h * 0.52),
		Vector2(-hw * 0.34, -h * 0.24),
		Vector2(hw * 0.06, -h * 0.10),
	])
	_crack_lines.add_child(crack_b)
	_crystal_root.add_child(_crack_lines)


func play_erupt() -> void:
	if not is_instance_valid(_crystal_root):
		return
	if _erupt_tween and _erupt_tween.is_valid():
		_erupt_tween.kill()
	_crystal_root.scale = Vector2(0.84, 0.22)
	_erupt_tween = create_tween()
	_erupt_tween.tween_property(_crystal_root, "scale", Vector2(1.06, 1.05), 0.075).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_erupt_tween.tween_property(_crystal_root, "scale", Vector2.ONE, 0.055)


func set_cracking(enabled: bool) -> void:
	_is_cracking = enabled
	if is_instance_valid(_crack_lines):
		_crack_lines.visible = enabled
	if not enabled and is_instance_valid(_crystal_root):
		_crystal_root.position = _base_anchor


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(_shimmer_facet):
		_shimmer_facet.color.a = 0.24 + 0.14 * (0.5 + 0.5 * sin(_time * 5.2))
	if _is_cracking and is_instance_valid(_crystal_root):
		_crystal_root.position = _base_anchor + Vector2(sin(_time * 68.0) * 1.8, 0.0)


static func spawn_shatter_vfx(parent: Node, world_center: Vector2, world_size: Vector2, play_sfx: bool = true) -> void:
	if parent == null:
		return

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var container := Node2D.new()
	container.global_position = world_center
	container.z_index = 9
	parent.add_child(container)

	var avg_extent: float = clampf(maxf(world_size.x, world_size.y) * 0.5, 16.0, 72.0)

	# Crisp icy flash ring
	var ring := Line2D.new()
	ring.material = mat
	ring.closed = true
	ring.width = 3.2
	ring.default_color = Color(0.82, 0.98, 1.0, 0.92)
	var rpts := PackedVector2Array()
	for i in range(14):
		rpts.append(Vector2.from_angle(TAU * float(i) / 14.0) * (avg_extent * 1.25))
	ring.points = rpts
	ring.scale = Vector2(0.4, 0.4)
	container.add_child(ring)

	var ring_tw := container.create_tween().set_parallel(true)
	ring_tw.tween_property(ring, "scale", Vector2(1.25, 1.25), 0.18).set_ease(Tween.EASE_OUT)
	ring_tw.tween_property(ring, "modulate:a", 0.0, 0.20)

	# 12 spinning crystalline ice shards bursting outward
	var shard_count: int = clampi(int(avg_extent * 0.35), 9, 16)
	for i in range(shard_count):
		var shard := Polygon2D.new()
		shard.material = mat
		var s: float = randf_range(0.65, 1.35) * clampf(avg_extent / 28.0, 0.8, 1.75)
		shard.polygon = PackedVector2Array([
			Vector2(0.0, -7.0 * s),
			Vector2(3.5 * s, -1.0 * s),
			Vector2(1.5 * s, 6.0 * s),
			Vector2(-3.2 * s, 2.0 * s),
		])
		shard.color = Color(0.76, 0.97, 1.0, 0.92) if (i % 2 == 0) else Color(0.36, 0.85, 1.0, 0.88)
		var angle: float = (TAU * float(i) / float(shard_count)) + randf_range(-0.25, 0.25)
		var start_off: Vector2 = Vector2(randf_range(-world_size.x * 0.25, world_size.x * 0.25), randf_range(-world_size.y * 0.25, world_size.y * 0.25))
		var travel: Vector2 = Vector2.from_angle(angle) * randf_range(avg_extent * 0.9, avg_extent * 2.1) + Vector2(0.0, 14.0)
		shard.position = start_off
		shard.rotation = randf() * TAU
		container.add_child(shard)

		var dur: float = randf_range(0.22, 0.36)
		var tw := container.create_tween().set_parallel(true)
		tw.tween_property(shard, "position", start_off + travel, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(shard, "rotation", shard.rotation + randf_range(-5.5, 5.5), dur)
		tw.tween_property(shard, "scale", Vector2(0.2, 0.2), dur).set_delay(dur * 0.35)
		tw.tween_property(shard, "modulate:a", 0.0, dur * 0.7).set_delay(dur * 0.3)

	var cleanup := container.create_tween()
	cleanup.tween_interval(0.42)
	cleanup.tween_callback(container.queue_free)

	if play_sfx and parent.get_tree() != null:
		var audio: Node = parent.get_tree().root.get_node_or_null("AudioManager")
		if audio != null and audio.has_method("play"):
			audio.play("sfx_crystal_shatter", randf_range(1.05, 1.25), -2.5)
