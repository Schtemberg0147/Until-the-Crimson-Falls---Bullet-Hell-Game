@tool
class_name SanctumTextures
extends RefCounted

static var _radial_light_cache: Dictionary = {}
static var _shadow_cache: Dictionary = {}
static var _dot_cache: Dictionary = {}
static var _god_ray_cache: Dictionary = {}
static var _unshaded_add_material: CanvasItemMaterial = null
static var _unshaded_mix_material: CanvasItemMaterial = null


static func get_radial_light_texture(size: int = 256) -> GradientTexture2D:
	if _radial_light_cache.has(size):
		return _radial_light_cache[size] as GradientTexture2D

	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 0.82, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.72),
		Color(1.0, 1.0, 1.0, 0.28),
		Color(1.0, 1.0, 1.0, 0.06),
		Color(1.0, 1.0, 1.0, 0.0),
	])

	var tex := GradientTexture2D.new()
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	_radial_light_cache[size] = tex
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
		Color(1.0, 1.0, 1.0, 0.45),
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


static func get_god_ray_texture(width: int = 128, height: int = 512) -> ImageTexture:
	var key := "%dx%d" % [width, height]
	if _god_ray_cache.has(key):
		return _god_ray_cache[key] as ImageTexture

	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in range(height):
		var v: float = float(y) / maxf(1.0, float(height - 1))
		var top_fade: float = smoothstep_val(0.0, 0.20, v)
		var bottom_fade: float = 1.0 - smoothstep_val(0.45, 1.0, v)
		var v_alpha: float = top_fade * bottom_fade
		for x in range(width):
			var u: float = float(x) / maxf(1.0, float(width - 1))
			var center_dist: float = absf(u - 0.5) * 2.0
			var h_alpha: float = clampf(1.0 - center_dist, 0.0, 1.0)
			h_alpha = pow(h_alpha, 1.75)
			var a: float = v_alpha * h_alpha
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))

	var tex := ImageTexture.create_from_image(img)
	_god_ray_cache[key] = tex
	return tex


static func get_unshaded_add_material() -> CanvasItemMaterial:
	if _unshaded_add_material == null:
		_unshaded_add_material = CanvasItemMaterial.new()
		_unshaded_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_unshaded_add_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_add_material


static func get_unshaded_mix_material() -> CanvasItemMaterial:
	if _unshaded_mix_material == null:
		_unshaded_mix_material = CanvasItemMaterial.new()
		_unshaded_mix_material.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
		_unshaded_mix_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_mix_material


static func smoothstep_val(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
