@tool
class_name SanctumCrystal
extends StaticBody2D

const FogTextures = preload("res://world/lighting/fog_textures.gd")

static var _shared_shatter_mat: ParticleProcessMaterial = null
const CRYSTAL_VISUAL_PATH: String = "res://sprites/visuals/sanctum_crystal_visual.tscn"

@export var max_hp: float = 90.0
@export var safe_pocket_scale: float = 2.4
@export var safe_pocket_energy: float = 1.25

var current_hp: float = 90.0
var is_shattered: bool = false

@onready var shadow_sprite: Sprite2D = $ShadowSprite
@onready var base_collision: CollisionShape2D = $BaseCollision
@onready var visual_mount: Node2D = $VisualMount
@onready var glow_halo: Sprite2D = $GlowHalo
@onready var safe_pocket_light: PointLight2D = $SafePocketLight
@onready var boss_damage_detector: Area2D = $BossDamageDetector
@onready var detector_shape: CollisionShape2D = $BossDamageDetector/DetectorShape
@onready var shatter_particles: GPUParticles2D = $ShatterParticles

var _sprite_visual: Node = null
var _fallback_intact: Node2D = null
var _fallback_shattered: Node2D = null
var _flash_tween: Tween = null
var _pulse_time: float = 0.0
var _last_laser_tick_msec: int = -1000


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	if is_in_group("enemies"):
		remove_from_group("enemies")
	if not is_in_group("sanctum_crystals"):
		add_to_group("sanctum_crystals")

	current_hp = max_hp
	is_shattered = false

	var rng := RandomNumberGenerator.new()
	rng.seed = int(abs(global_position.x * 19.0 + global_position.y * 37.0)) + 404
	_pulse_time = rng.randf_range(0.0, TAU)

	_setup_visuals()
	_setup_lighting_and_particles()

	if is_instance_valid(boss_damage_detector):
		boss_damage_detector.collision_layer = 0
		boss_damage_detector.collision_mask = 24 # Layer 4 (enemy_projectiles) + Layer 5 (player_attacks)
		if not boss_damage_detector.area_entered.is_connected(_on_detector_area_entered):
			boss_damage_detector.area_entered.connect(_on_detector_area_entered)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or is_shattered:
		return
	_pulse_time += delta
	if (Engine.get_process_frames() & 3) != 0:
		return
	if is_instance_valid(glow_halo):
		var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 2.4)
		glow_halo.modulate = Color(0.24, 0.90, 0.77, lerpf(0.14, 0.24, pulse))


func take_damage(amount: float, _knockback_dir: Vector2 = Vector2.ZERO, _knockback_force: float = 0.0) -> void:
	if is_shattered or amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_play_hit_flash()
	if current_hp <= 0.0:
		_shatter()


func damage_crystal(amount: float) -> void:
	take_damage(amount)


func _on_detector_area_entered(area: Area2D) -> void:
	if is_shattered or not is_instance_valid(area):
		return

	var layer: int = int(area.collision_layer)
	if (layer & 8) != 0: # Layer 4: enemy_projectiles or boss laser
		if area.has_method("is_consumed") and area.is_consumed():
			return
		if area.get("is_reflected") == true:
			return
		var dmg_val: Variant = area.get("damage")
		var dmg: float = float(dmg_val) if (dmg_val is float or dmg_val is int) else 0.0
		if dmg <= 0.0:
			var now_msec: int = Time.get_ticks_msec()
			if now_msec - _last_laser_tick_msec < 350:
				return
			_last_laser_tick_msec = now_msec
			dmg = 30.0
		take_damage(dmg)
		if area.has_method("consume"):
			area.consume()
	elif (layer & 16) != 0: # Layer 5: heavy/charged player attacks only
		var dmg_val: Variant = area.get("damage")
		var dmg: float = float(dmg_val) if (dmg_val is float or dmg_val is int) else 0.0
		var is_heavy: bool = area.get("is_charged") == true or area.get("is_crit") == true or area.get("is_vengeful_crit") == true or dmg >= 30.0
		if is_heavy:
			take_damage(maxf(30.0, dmg))


func _play_hit_flash() -> void:
	if not is_instance_valid(visual_mount):
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	visual_mount.modulate = Color(2.6, 2.8, 2.8, 1.0)
	visual_mount.position = Vector2(randf_range(-3.0, 3.0), 0.0)
	_flash_tween = create_tween().set_parallel(true)
	_flash_tween.tween_property(visual_mount, "modulate", Color.WHITE, 0.14)
	_flash_tween.tween_property(visual_mount, "position", Vector2.ZERO, 0.12)


func _shatter() -> void:
	if is_shattered:
		return
	is_shattered = true

	if is_instance_valid(base_collision):
		base_collision.set_deferred("disabled", true)
	if is_instance_valid(detector_shape):
		detector_shape.set_deferred("disabled", true)

	# Snap safe pocket light OFF permanently
	if is_instance_valid(safe_pocket_light):
		safe_pocket_light.enabled = false
		safe_pocket_light.visible = false
		safe_pocket_light.energy = 0.0
	if is_instance_valid(glow_halo):
		glow_halo.visible = false

	# Swap visual to shattered stump
	if is_instance_valid(_sprite_visual):
		var anim := _sprite_visual.get_node_or_null("Sprite") as AnimatedSprite2D
		if anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation(&"shattered"):
			anim.play(&"shattered")
	else:
		if is_instance_valid(_fallback_intact):
			_fallback_intact.visible = false
		if is_instance_valid(_fallback_shattered):
			_fallback_shattered.visible = true

	if is_instance_valid(shatter_particles):
		shatter_particles.restart()
		shatter_particles.emitting = true

	var remaining: int = _count_remaining_crystals()
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("crystal_shattered"):
		bus.crystal_shattered.emit(remaining)
	else:
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("play"):
			audio.play("sfx_crystal_shatter")


func _count_remaining_crystals() -> int:
	if get_tree() == null:
		return 0
	var count: int = 0
	for node in get_tree().get_nodes_in_group("sanctum_crystals"):
		if is_instance_valid(node) and node.get("is_shattered") != true:
			count += 1
	return count


func _setup_visuals() -> void:
	if not is_instance_valid(visual_mount):
		return
	for child in visual_mount.get_children():
		child.queue_free()
	visual_mount.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_visual = null
	_fallback_intact = null
	_fallback_shattered = null

	if ResourceLoader.exists(CRYSTAL_VISUAL_PATH):
		var packed := load(CRYSTAL_VISUAL_PATH) as PackedScene
		if packed != null:
			_sprite_visual = packed.instantiate()
			if _sprite_visual != null:
				visual_mount.add_child(_sprite_visual)
				var anim := _sprite_visual.get_node_or_null("Sprite") as AnimatedSprite2D
				if anim != null:
					anim.play(&"intact")
				return

	_build_fallback_polygons()


func _build_fallback_polygons() -> void:
	_fallback_intact = Node2D.new()
	visual_mount.add_child(_fallback_intact)

	var body := Polygon2D.new()
	body.color = Color("#195e54")
	body.polygon = PackedVector2Array([
		Vector2(-18, 6), Vector2(-22, -28), Vector2(0, -64), Vector2(22, -28), Vector2(18, 6)
	])
	_fallback_intact.add_child(body)

	var highlight := Polygon2D.new()
	highlight.color = Color("#3ee6c5")
	highlight.polygon = PackedVector2Array([
		Vector2(0, -64), Vector2(-4, -36), Vector2(0, -8), Vector2(-18, 6), Vector2(-22, -28)
	])
	_fallback_intact.add_child(highlight)

	_fallback_shattered = Node2D.new()
	_fallback_shattered.visible = false
	visual_mount.add_child(_fallback_shattered)

	var stump := Polygon2D.new()
	stump.color = Color("#142826")
	stump.polygon = PackedVector2Array([
		Vector2(-18, 6), Vector2(-12, -10), Vector2(-2, -4), Vector2(8, -12), Vector2(18, 6)
	])
	_fallback_shattered.add_child(stump)


func _setup_lighting_and_particles() -> void:
	if is_instance_valid(shadow_sprite):
		shadow_sprite.texture = FogTextures.get_soft_shadow_texture(128, 64)
		shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shadow_sprite.z_index = -1
		shadow_sprite.position = Vector2(0.0, 10.0)
		shadow_sprite.scale = Vector2(0.75, 0.56)
		shadow_sprite.modulate = Color(0.02, 0.02, 0.05, 0.58)

	if is_instance_valid(glow_halo):
		glow_halo.texture = FogTextures.get_soft_radial_texture(128)
		glow_halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		glow_halo.material = FogTextures.get_unshaded_add_material()
		glow_halo.position = Vector2(0.0, -24.0)
		glow_halo.scale = Vector2(1.4, 1.3)
		glow_halo.modulate = Color(0.24, 0.90, 0.77, 0.18)

	if is_instance_valid(safe_pocket_light):
		safe_pocket_light.texture = FogTextures.get_soft_radial_texture(256)
		safe_pocket_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		safe_pocket_light.position = Vector2(0.0, -20.0)
		safe_pocket_light.color = Color("#3ee6c5")
		safe_pocket_light.energy = safe_pocket_energy
		safe_pocket_light.texture_scale = safe_pocket_scale
		safe_pocket_light.blend_mode = Light2D.BLEND_MODE_ADD
		safe_pocket_light.enabled = true
		safe_pocket_light.visible = true

	if is_instance_valid(shatter_particles):
		shatter_particles.texture = FogTextures.get_soft_dot_texture(32)
		shatter_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shatter_particles.material = FogTextures.get_unshaded_add_material()
		shatter_particles.one_shot = true
		shatter_particles.explosiveness = 0.95
		shatter_particles.amount = 28
		shatter_particles.lifetime = 0.6
		shatter_particles.emitting = false

		if _shared_shatter_mat == null:
			var mat := ParticleProcessMaterial.new()
			mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			mat.emission_sphere_radius = 14.0
			mat.direction = Vector3(0.0, -1.0, 0.0)
			mat.spread = 180.0
			mat.gravity = Vector3(0.0, 130.0, 0.0)
			mat.initial_velocity_min = 80.0
			mat.initial_velocity_max = 195.0
			mat.damping_min = 120.0
			mat.damping_max = 190.0
			mat.scale_min = 0.24
			mat.scale_max = 0.48

			var grad := Gradient.new()
			grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
			grad.colors = PackedColorArray([
				Color(0.85, 1.0, 0.97, 1.0),
				Color(0.24, 0.90, 0.77, 0.90),
				Color(0.08, 0.35, 0.32, 0.0),
			])
			var grad_tex := GradientTexture1D.new()
			grad_tex.gradient = grad
			mat.color_ramp = grad_tex
			_shared_shatter_mat = mat
		shatter_particles.process_material = _shared_shatter_mat
