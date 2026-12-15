@tool
extends RefCounted

static var _vision_ring_cache: Dictionary = {}
static var _soft_radial_cache: Dictionary = {}
static var _shadow_cache: Dictionary = {}
static var _dot_cache: Dictionary = {}
static var _unshaded_mix_mat: CanvasItemMaterial = null
static var _unshaded_add_mat: CanvasItemMaterial = null


static func get_vision_ring_texture(size: int = 512) -> GradientTexture2D:
	if _vision_ring_cache.has(size):
		return _vision_ring_cache[size] as GradientTexture2D

	# 20-Minutes-Till-Dawn style circular mask: crisp bright inner disc + soft edge falloff
	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.52, 0.72, 0.88, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.96),
		Color(1.0, 1.0, 1.0, 0.62),
		Color(1.0, 1.0, 1.0, 0.18),
		Color(1.0, 1.0, 1.0, 0.0),
	])

	var tex := GradientTexture2D.new()
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	_vision_ring_cache[size] = tex
	return tex


static func get_soft_radial_texture(size: int = 256) -> GradientTexture2D:
	if _soft_radial_cache.has(size):
		return _soft_radial_cache[size] as GradientTexture2D

	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.30, 0.62, 0.86, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.76),
		Color(1.0, 1.0, 1.0, 0.32),
		Color(1.0, 1.0, 1.0, 0.08),
		Color(1.0, 1.0, 1.0, 0.0),
	])

	var tex := GradientTexture2D.new()
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	_soft_radial_cache[size] = tex
	return tex


static func get_soft_shadow_texture(width: int = 128, height: int = 64) -> ImageTexture:
	var key := "%dx%d" % [width, height]
	if _shadow_cache.has(key):
		return _shadow_cache[key] as ImageTexture

	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var half_w: float = float(width) * 0.5
	var half_h: float = float(height) * 0.5
	for y in range(height):
		var dy: float = (float(y) + 0.5 - half_h) / half_h
		for x in range(width):
			var dx: float = (float(x) + 0.5 - half_w) / half_w
			var dist: float = sqrt(dx * dx + dy * dy)
			var alpha: float = clampf(1.0 - dist, 0.0, 1.0)
			alpha = alpha * alpha * (3.0 - 2.0 * alpha)
			img.set_pixel(x, y, Color(0.02, 0.02, 0.05, alpha))

	var tex := ImageTexture.create_from_image(img)
	_shadow_cache[key] = tex
	return tex


static func get_soft_dot_texture(size: int = 32) -> GradientTexture2D:
	if _dot_cache.has(size):
		return _dot_cache[size] as GradientTexture2D

	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.48),
		Color(1.0, 1.0, 1.0, 0.0),
	])

	var tex := GradientTexture2D.new()
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	_dot_cache[size] = tex
	return tex


static func get_unshaded_mix_material() -> CanvasItemMaterial:
	if _unshaded_mix_mat == null:
		_unshaded_mix_mat = CanvasItemMaterial.new()
		_unshaded_mix_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
		_unshaded_mix_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_mix_mat


static func get_unshaded_add_material() -> CanvasItemMaterial:
	if _unshaded_add_mat == null:
		_unshaded_add_mat = CanvasItemMaterial.new()
		_unshaded_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_unshaded_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_add_mat
