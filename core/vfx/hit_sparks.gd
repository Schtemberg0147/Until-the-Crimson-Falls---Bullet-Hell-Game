class_name HitSparks
extends GPUParticles2D

static var _shared_mat: ParticleProcessMaterial = null
static var _shared_canvas_mat: CanvasItemMaterial = null
var _busy_until_usec: int = 0


func _ready() -> void:
	one_shot = true
	explosiveness = 0.94
	emitting = false
	amount = 16
	amount_ratio = 1.0
	z_index = 9
	_ensure_unshaded_material()
	_ensure_texture()
	if _shared_mat == null and process_material is ParticleProcessMaterial:
		_shared_mat = (process_material as ParticleProcessMaterial).duplicate() as ParticleProcessMaterial
		_shared_mat.spread = 28.0
		_shared_mat.initial_velocity_min = 170.0
		_shared_mat.initial_velocity_max = 350.0
		_shared_mat.scale_min = 0.85
		_shared_mat.scale_max = 1.6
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
	var img := Image.create(6, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)


func is_available() -> bool:
	return (not emitting) and Time.get_ticks_usec() >= _busy_until_usec


func trigger(world_pos: Vector2, hit_dir: Vector2, tint: Color, is_crit: bool = false) -> void:
	global_position = world_pos
	var dir: Vector2 = hit_dir.normalized() if hit_dir.length_squared() > 0.0001 else Vector2.RIGHT
	rotation = dir.angle()
	modulate = tint
	scale = Vector2(1.25, 1.25) if is_crit else Vector2.ONE
	amount_ratio = 1.0 if is_crit else 0.6
	lifetime = 0.28 if is_crit else 0.22
	_busy_until_usec = Time.get_ticks_usec() + int((lifetime + 0.04) * 1_000_000.0)
	restart()
	emitting = true
