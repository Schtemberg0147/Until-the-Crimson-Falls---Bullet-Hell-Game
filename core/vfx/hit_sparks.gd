class_name HitSparks
extends GPUParticles2D

var _base_mat: ParticleProcessMaterial = null
var _busy_until_usec: int = 0


func _ready() -> void:
	one_shot = true
	explosiveness = 0.94
	emitting = false
	z_index = 9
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
	amount = 18 if is_crit else 10
	lifetime = 0.28 if is_crit else 0.22
	if _base_mat != null:
		_base_mat.spread = 32.0 if is_crit else 26.0
		_base_mat.initial_velocity_min = 210.0 if is_crit else 150.0
		_base_mat.initial_velocity_max = 420.0 if is_crit else 310.0
		_base_mat.scale_min = 1.1 if is_crit else 0.75
		_base_mat.scale_max = 2.0 if is_crit else 1.4
	_busy_until_usec = Time.get_ticks_usec() + int((lifetime + 0.04) * 1_000_000.0)
	restart()
	emitting = true
