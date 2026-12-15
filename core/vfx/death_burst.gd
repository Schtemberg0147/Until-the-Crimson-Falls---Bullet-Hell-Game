class_name DeathBurst
extends GPUParticles2D

var _base_mat: ParticleProcessMaterial = null
var _busy_until_usec: int = 0


func _ready() -> void:
	one_shot = true
	explosiveness = 0.96
	emitting = false
	z_index = 8
	_ensure_unshaded_material()
	_ensure_texture()
	if process_material is ParticleProcessMaterial:
		_base_mat = (process_material as ParticleProcessMaterial).duplicate() as ParticleProcessMaterial
		process_material = _base_mat


func _ensure_unshaded_material() -> void:
	if material is CanvasItemMaterial:
		(material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		return
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


func _ensure_texture() -> void:
	if texture != null:
		return
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in range(8):
		for x in range(8):
			var d: float = Vector2(x - 3.5, y - 3.5).length()
			var a: float = clampf(1.0 - (d / 4.0), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	texture = ImageTexture.create_from_image(img)


func is_available() -> bool:
	return (not emitting) and Time.get_ticks_usec() >= _busy_until_usec


func trigger(world_pos: Vector2, hit_dir: Vector2, tint: Color, is_boss: bool = false) -> void:
	global_position = world_pos
	var dir: Vector2 = hit_dir.normalized() if hit_dir.length_squared() > 0.0001 else Vector2.UP
	rotation = dir.angle()
	modulate = tint
	amount = 34 if is_boss else 18
	lifetime = 0.48 if is_boss else 0.34
	if _base_mat != null:
		_base_mat.spread = 115.0 if is_boss else 85.0
		_base_mat.initial_velocity_min = 120.0 if is_boss else 80.0
		_base_mat.initial_velocity_max = 360.0 if is_boss else 240.0
		_base_mat.scale_min = 1.2 if is_boss else 0.8
		_base_mat.scale_max = 2.6 if is_boss else 1.7
	_busy_until_usec = Time.get_ticks_usec() + int((lifetime + 0.06) * 1_000_000.0)
	restart()
	emitting = true
	_spawn_pop_ring(world_pos, tint, is_boss)


func _spawn_pop_ring(world_pos: Vector2, tint: Color, is_boss: bool) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var ring := Line2D.new()
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	ring.material = mat
	ring.z_index = 8
	ring.closed = true
	ring.width = 4.5 if is_boss else 3.0
	ring.default_color = tint.lerp(Color.WHITE, 0.35)
	var pts := PackedVector2Array()
	var r: float = 20.0 if is_boss else 12.0
	for i in range(16):
		pts.append(Vector2.from_angle(TAU * float(i) / 16.0) * r)
	ring.points = pts
	ring.global_position = world_pos
	host.add_child(ring)

	var target_s: float = 4.2 if is_boss else 2.6
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(target_s, target_s), 0.26 if is_boss else 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.26 if is_boss else 0.18)
	tw.chain().tween_callback(ring.queue_free)
