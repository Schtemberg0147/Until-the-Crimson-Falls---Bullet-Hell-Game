class_name DeathBurst
extends GPUParticles2D

static var _shared_mat: ParticleProcessMaterial = null
static var _shared_canvas_mat: CanvasItemMaterial = null
var _busy_until_usec: int = 0


func _ready() -> void:
	one_shot = true
	explosiveness = 0.96
	emitting = false
	amount = 24
	amount_ratio = 1.0
	z_index = 8
	_ensure_unshaded_material()
	_ensure_texture()
	if _shared_mat == null and process_material is ParticleProcessMaterial:
		_shared_mat = (process_material as ParticleProcessMaterial).duplicate() as ParticleProcessMaterial
		_shared_mat.spread = 95.0
		_shared_mat.initial_velocity_min = 95.0
		_shared_mat.initial_velocity_max = 280.0
		_shared_mat.scale_min = 0.95
		_shared_mat.scale_max = 2.0
	if _shared_mat != null:
		process_material = _shared_mat


func _ensure_unshaded_material() -> void:
	if _shared_canvas_mat == null:
		_shared_canvas_mat = CanvasItemMaterial.new()
		_shared_canvas_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = _shared_canvas_mat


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
	scale = Vector2(1.25, 1.25) if is_boss else Vector2.ONE
	amount_ratio = 1.0 if is_boss else 0.7
	lifetime = 0.48 if is_boss else 0.34
	_busy_until_usec = Time.get_ticks_usec() + int((lifetime + 0.06) * 1_000_000.0)
	restart()
	emitting = true
	_spawn_pop_ring(world_pos, tint, is_boss)


func _spawn_pop_ring(world_pos: Vector2, tint: Color, is_boss: bool) -> void:
	CombatVfx.spawn_ring(
		get_tree(),
		world_pos,
		20.0 if is_boss else 12.0,
		tint.lerp(Color.WHITE, 0.35),
		4.5 if is_boss else 3.0,
		0.26 if is_boss else 0.18,
		1.0,
		4.2 if is_boss else 2.6
	)
