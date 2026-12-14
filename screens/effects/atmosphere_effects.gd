extends Node2D


const INITIAL_FEATHER_COUNT := 7
const MAX_FEATHER_COUNT := 12
const FEATHER_SPAWN_INTERVAL_MIN := 5.5
const FEATHER_SPAWN_INTERVAL_MAX := 8.5
const FEATHER_FADE_TIME := 1.4
const FEATHER_TEXTURE: Texture2D = preload("res://screens/assets/main_menu/effects/silver_feather_realistic.png")

@onready var feather_sprites: Node2D = $FeatherSprites
@onready var violet_particles: GPUParticles2D = $VioletParticles

var _random := RandomNumberGenerator.new()
var _feathers: Array[Dictionary] = []
var _spawn_timer := 0.0


func _ready() -> void:
	_random.randomize()
	get_viewport().size_changed.connect(_sync_emission_bounds)
	_sync_emission_bounds()
	var additive_material := CanvasItemMaterial.new()
	additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	violet_particles.material = additive_material
	for index in range(INITIAL_FEATHER_COUNT):
		_spawn_feather(true)
	_reset_spawn_timer()


func _process(delta: float) -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		if _feathers.size() < MAX_FEATHER_COUNT:
			_spawn_feather(false)
		_reset_spawn_timer()
	for index in range(_feathers.size() - 1, -1, -1):
		var feather: Dictionary = _feathers[index]
		feather.age += delta
		var sprite: Sprite2D = feather.sprite
		var elapsed: float = feather.age
		var fade_in: float = _smoothstep(clampf(elapsed / FEATHER_FADE_TIME, 0.0, 1.0))
		var fade_out: float = _smoothstep(clampf((feather.lifetime - elapsed) / FEATHER_FADE_TIME, 0.0, 1.0))
		var drift: float = feather.drift
		var wave: float = sin(elapsed * feather.wave_speed + feather.phase) * feather.wave_size
		sprite.position.x += feather.speed * delta
		sprite.position.y = feather.start_y + drift * elapsed + wave
		sprite.rotation += feather.rotation_speed * delta
		sprite.modulate = Color(0.88, 0.91, 1.0, minf(fade_in, fade_out) * feather.opacity)
		if elapsed >= feather.lifetime:
			sprite.queue_free()
			_feathers.remove_at(index)
		else:
			_feathers[index] = feather


func _sync_emission_bounds() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	position = viewport_size * 0.5
	violet_particles.position = Vector2.ZERO
	var violet_material := violet_particles.process_material as ParticleProcessMaterial
	violet_material.emission_box_extents = Vector3(viewport_size.x * 0.5 + 40.0, viewport_size.y * 0.5 + 40.0, 1.0)
	violet_particles.visibility_rect = Rect2(-viewport_size.x * 0.6, -viewport_size.y * 0.6, viewport_size.x * 1.2, viewport_size.y * 1.2)


func _spawn_feather(start_spread: bool) -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var sprite := Sprite2D.new()
	sprite.texture = FEATHER_TEXTURE
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var size_roll := _random.randf()
	var size_scale := _random.randf_range(0.017, 0.024) if size_roll < 0.72 else _random.randf_range(0.025, 0.034)
	sprite.scale = Vector2.ONE * size_scale
	sprite.rotation = _random.randf_range(-PI, PI)
	sprite.z_index = 0
	feather_sprites.add_child(sprite)
	var left_edge := -viewport_size.x * 0.5 - 56.0
	var right_edge := viewport_size.x * 0.5 + 56.0
	sprite.position.x = _random.randf_range(left_edge, lerpf(left_edge, right_edge, 0.68)) if start_spread else left_edge
	var start_y := _random.randf_range(-viewport_size.y * 0.5 - 36.0, viewport_size.y * 0.5 + 36.0)
	sprite.position.y = start_y
	var speed_scale := viewport_size.x / 1152.0
	var speed := _random.randf_range(14.0, 26.0) * speed_scale
	var remaining_distance := right_edge - sprite.position.x
	_feathers.append({
		"sprite": sprite,
		"age": 0.0,
		"lifetime": remaining_distance / speed,
		"speed": speed,
		"start_y": start_y,
		"drift": _random.randf_range(-7.0, 7.0) * speed_scale,
		"wave_size": _random.randf_range(7.0, 22.0),
		"wave_speed": _random.randf_range(0.16, 0.42),
		"phase": _random.randf_range(-PI, PI),
		"rotation_speed": _random.randf_range(-0.10, 0.10),
		"opacity": _random.randf_range(0.52, 0.82),
	})


func _reset_spawn_timer() -> void:
	_spawn_timer = _random.randf_range(FEATHER_SPAWN_INTERVAL_MIN, FEATHER_SPAWN_INTERVAL_MAX)


func _smoothstep(value: float) -> float:
	return value * value * (3.0 - 2.0 * value)
