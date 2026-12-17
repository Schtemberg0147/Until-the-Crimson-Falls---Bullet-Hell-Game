@tool
extends Node2D

const SanctumTextures = preload("res://terrain/scripts/sanctum_textures.gd")

var _shafts: Array[Dictionary] = []
var _elapsed: float = 0.0


func _ready() -> void:
	_build_atmosphere()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_elapsed += delta
	if (Engine.get_process_frames() & 3) != 0:
		return
	for entry in _shafts:
		var sprite: Sprite2D = entry["sprite"]
		if not is_instance_valid(sprite):
			continue
		var base_pos: Vector2 = entry["base_pos"]
		var base_alpha: float = entry["base_alpha"]
		var phase: float = entry["phase"]
		var col: Color = entry["base_color"]
		var sway: float = sin(_elapsed * 0.45 + phase) * 14.0
		var breath: float = 0.85 + 0.15 * sin(_elapsed * 0.7 + phase * 1.4)
		sprite.position = base_pos + Vector2(sway, 0.0)
		sprite.modulate = Color(col.r, col.g, col.b, base_alpha * breath)


func _build_atmosphere() -> void:
	for child in get_children():
		child.queue_free()
	_shafts.clear()

	var unshaded_add := SanctumTextures.get_unshaded_add_material()
	var ray_tex: Texture2D = SanctumTextures.get_god_ray_texture(128, 512)

	# 3 angled volumetric light shafts slanting across the throne dais and central ritual circle
	var shaft_specs: Array[Dictionary] = [
		{
			"name": "ThroneGodRay",
			"pos": Vector2(-130.0, -900.0),
			"rot_deg": -28.0,
			"scale": Vector2(3.6, 2.5),
			"color": Color(0.86, 0.74, 0.82, 0.075),
			"phase": 0.0,
		},
		{
			"name": "RunnerGodRay",
			"pos": Vector2(180.0, -560.0),
			"rot_deg": -31.0,
			"scale": Vector2(3.2, 2.3),
			"color": Color(0.62, 0.88, 0.84, 0.068),
			"phase": 2.1,
		},
		{
			"name": "RitualGodRay",
			"pos": Vector2(-30.0, -20.0),
			"rot_deg": -29.0,
			"scale": Vector2(4.4, 2.7),
			"color": Color(0.66, 0.86, 0.82, 0.072),
			"phase": 4.2,
		},
	]

	var low_power: bool = not Engine.is_editor_hint() and (OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"))
	for idx in range(shaft_specs.size()):
		if low_power and idx < 2:
			continue
		var spec: Dictionary = shaft_specs[idx]
		var ray := Sprite2D.new()
		ray.name = spec["name"]
		ray.texture = ray_tex
		ray.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ray.material = unshaded_add
		ray.position = spec["pos"]
		ray.rotation = deg_to_rad(float(spec["rot_deg"]))
		ray.scale = spec["scale"]
		var c: Color = spec["color"]
		ray.modulate = c
		add_child(ray)
		_shafts.append({
			"sprite": ray,
			"base_pos": spec["pos"],
			"base_alpha": c.a,
			"base_color": c,
			"phase": float(spec["phase"]),
		})

	var dot_tex: Texture2D = SanctumTextures.get_soft_dot_texture(32)

	# Ambient crimson-ash embers drifting across the sanctum
	var crimson_ash := GPUParticles2D.new()
	crimson_ash.name = "CrimsonAshParticles"
	crimson_ash.texture = dot_tex
	crimson_ash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	crimson_ash.material = unshaded_add
	crimson_ash.amount = 24 if low_power else 85
	crimson_ash.lifetime = 7.5
	crimson_ash.preprocess = 4.0
	crimson_ash.visibility_rect = Rect2(-1350.0, -1350.0, 2700.0, 2700.0)
	crimson_ash.process_material = _make_drift_material(
		Color(1.0, 0.28, 0.42, 0.52),
		Vector3(0.28, -1.0, 0.0),
		12.0,
		26.0,
		0.14,
		0.30
	)
	add_child(crimson_ash)

	# Ambient pale-teal crystal dust drifting across the sanctum
	var teal_dust := GPUParticles2D.new()
	teal_dust.name = "TealDustParticles"
	teal_dust.texture = dot_tex
	teal_dust.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	teal_dust.material = unshaded_add
	teal_dust.amount = 28 if low_power else 105
	teal_dust.lifetime = 8.5
	teal_dust.preprocess = 4.0
	teal_dust.visibility_rect = Rect2(-1350.0, -1350.0, 2700.0, 2700.0)
	teal_dust.process_material = _make_drift_material(
		Color(0.45, 0.92, 0.84, 0.44),
		Vector3(-0.22, -0.8, 0.0),
		8.0,
		18.0,
		0.12,
		0.26
	)
	add_child(teal_dust)


func _make_drift_material(peak_col: Color, dir: Vector3, speed_min: float, speed_max: float, scale_min: float, scale_max: float) -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(1200.0, 1200.0, 0.0)
	mat.direction = dir.normalized()
	mat.spread = 38.0
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = speed_min
	mat.initial_velocity_max = speed_max
	mat.scale_min = scale_min
	mat.scale_max = scale_max

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(peak_col.r, peak_col.g, peak_col.b, 0.0),
		peak_col,
		peak_col,
		Color(peak_col.r, peak_col.g, peak_col.b, 0.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	mat.color_ramp = grad_tex
	return mat
