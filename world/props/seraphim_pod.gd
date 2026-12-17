@tool
class_name SeraphimPod
extends StaticBody2D

const FogTextures = preload("res://world/lighting/fog_textures.gd")
const CaptiveSeraphimScript = preload("res://world/props/captive_seraphim.gd")

static var _shared_sparkle_mat: ParticleProcessMaterial = null
static var _shared_shatter_mat: ParticleProcessMaterial = null
const POD_VISUAL_PATH: String = "res://sprites/visuals/seraphim_pod_visual.tscn"
const WISP_VISUAL_PATH: String = "res://sprites/visuals/seraphim_wisp_visual.tscn"

@export var max_hp: float = 40.0
@export var vision_bonus: float = 0.14

var current_hp: float = 40.0
var is_freed: bool = false

@onready var shadow_sprite: Sprite2D = $ShadowSprite
@onready var base_collision: CollisionShape2D = $BaseCollision
@onready var pod_hitbox: AnimatableBody2D = $PodHitbox
@onready var hitbox_collision: CollisionShape2D = $PodHitbox/HitboxCollision
@onready var intact_visual: Node2D = $IntactVisual
@onready var broken_visual: Node2D = $BrokenVisual
@onready var beacon_halo: Sprite2D = $BeaconHalo
@onready var beacon_light: PointLight2D = $BeaconLight
@onready var sparkle_particles: GPUParticles2D = $SparkleParticles
@onready var shatter_particles: GPUParticles2D = $ShatterParticles

var _captive_wisp_node: Node2D = null
var _pulse_time: float = 0.0
var _flash_tween: Tween = null
var _last_hit_frame: int = -1
var _last_hit_source: String = ""
var _last_swing_counter: int = -1


func _ready() -> void:
	collision_layer = 1 # Bit 1 (world) only; PodHitbox (AnimatableBody2D) owns Bit 3 (enemies)
	collision_mask = 0
	if is_in_group("enemies"):
		remove_from_group("enemies")
	if not is_in_group("seraphim_pods"):
		add_to_group("seraphim_pods")
	if not is_in_group("destructible_props"):
		add_to_group("destructible_props")

	current_hp = max_hp
	is_freed = false

	if is_instance_valid(pod_hitbox):
		pod_hitbox.collision_layer = 4 # Bit 3 (enemies) only so incoming arrows & monitorable=false areas detect it
		pod_hitbox.collision_mask = 0
		pod_hitbox.sync_to_physics = false
		if pod_hitbox.is_in_group("enemies"):
			pod_hitbox.remove_from_group("enemies")

	var rng := RandomNumberGenerator.new()
	rng.seed = int(abs(global_position.x * 31.0 + global_position.y * 47.0)) + 707
	_pulse_time = rng.randf_range(0.0, TAU)

	_build_visuals()
	_configure_lighting_and_particles()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or is_freed:
		return
	_pulse_time += delta
	if (Engine.get_process_frames() & 3) != 0:
		return
	var wave: float = 0.5 + 0.5 * sin(_pulse_time * 2.6)
	if is_instance_valid(beacon_light):
		beacon_light.energy = lerpf(0.68, 0.96, wave)
		beacon_light.texture_scale = lerpf(1.52, 1.78, wave)
	if is_instance_valid(beacon_halo):
		beacon_halo.modulate = Color(1.0, 0.89, 0.58, lerpf(0.24, 0.42, wave))
	if is_instance_valid(_captive_wisp_node):
		_captive_wisp_node.position.y = -24.0 + sin(_pulse_time * 3.8) * 3.0


func is_destructible_intact() -> bool:
	return not is_freed


func get_hurt_world_rect() -> Rect2:
	return Rect2(global_position + Vector2(-26.0, -47.0), Vector2(52.0, 74.0))


func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 0.0) -> void:
	_receive_damage_from(amount, knockback_dir, knockback_force, "root")


func _receive_damage_from(amount: float, _knockback_dir: Vector2, _knockback_force: float, source_tag: String) -> void:
	if is_freed or amount <= 0.0:
		return

	var cur_frame: int = Engine.get_physics_frames()
	var player_node: Node = get_tree().get_first_node_in_group("player") if get_tree() != null else null
	var is_melee_swing: bool = is_instance_valid(player_node) and player_node.get("_is_attacking") == true
	var swing_idx: int = int(player_node.get("swing_counter")) if is_instance_valid(player_node) and "swing_counter" in player_node else -1
	if is_melee_swing and swing_idx >= 0 and source_tag != _last_hit_source and swing_idx == _last_swing_counter:
		return
	if source_tag != _last_hit_source and cur_frame == _last_hit_frame:
		return

	_last_hit_frame = cur_frame
	_last_hit_source = source_tag
	_last_swing_counter = swing_idx

	current_hp = maxf(0.0, current_hp - amount)
	_play_hit_flash()

	if current_hp <= 0.0:
		_break_pod()


func _play_hit_flash() -> void:
	if not is_instance_valid(intact_visual):
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	intact_visual.modulate = Color(2.8, 2.6, 2.0, 1.0)
	intact_visual.position = Vector2(randf_range(-3.0, 3.0), 0.0)
	_flash_tween = create_tween().set_parallel(true)
	_flash_tween.tween_property(intact_visual, "modulate", Color.WHITE, 0.14)
	_flash_tween.tween_property(intact_visual, "position", Vector2.ZERO, 0.12)


func _break_pod() -> void:
	if is_freed:
		return
	is_freed = true

	if is_instance_valid(base_collision):
		base_collision.set_deferred("disabled", true)
	if is_instance_valid(hitbox_collision):
		hitbox_collision.set_deferred("disabled", true)

	if is_instance_valid(intact_visual):
		intact_visual.visible = false
	if is_instance_valid(broken_visual):
		broken_visual.visible = true
	if is_instance_valid(sparkle_particles):
		sparkle_particles.emitting = false

	if is_instance_valid(shatter_particles):
		shatter_particles.restart()
		shatter_particles.emitting = true

	var fade_tw := create_tween().set_parallel(true)
	if is_instance_valid(beacon_light):
		fade_tw.tween_property(beacon_light, "energy", 0.0, 0.45)
	if is_instance_valid(beacon_halo):
		fade_tw.tween_property(beacon_halo, "modulate:a", 0.0, 0.45)
	fade_tw.chain().tween_callback(func():
		if is_instance_valid(beacon_light):
			beacon_light.enabled = false
			beacon_light.visible = false
		if is_instance_valid(beacon_halo):
			beacon_halo.visible = false
	)

	_spawn_captive_seraphim()
	_widen_player_vision()
	_spawn_rescue_label()

	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_relic_chest_open", 1.1, 0.0)

	var total_rescued: int = _count_rescued_pods()
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("seraphim_rescued"):
		bus.seraphim_rescued.emit(total_rescued)


func _spawn_captive_seraphim() -> void:
	var spawn_parent: Node = get_parent()
	if spawn_parent == null:
		spawn_parent = get_tree().current_scene if get_tree() != null else null
	if spawn_parent == null:
		return

	var seraphim := CaptiveSeraphimScript.new()
	seraphim.name = "CaptiveSeraphim_%s" % name
	seraphim.global_position = global_position + Vector2(0.0, -24.0)
	if get_tree() != null:
		seraphim.owner_player = get_tree().get_first_node_in_group("player") as Node2D
	spawn_parent.add_child(seraphim)


func _widen_player_vision() -> void:
	if get_tree() == null:
		return
	var eclipse := get_tree().get_first_node_in_group("eclipse_lighting")
	if is_instance_valid(eclipse) and eclipse.has_method("add_seraphim_vision_bonus"):
		eclipse.add_seraphim_vision_bonus(vision_bonus)


func _count_rescued_pods() -> int:
	if get_tree() == null:
		return 1
	var count: int = 0
	for pod in get_tree().get_nodes_in_group("seraphim_pods"):
		if is_instance_valid(pod) and pod.get("is_freed") == true:
			count += 1
	return count


func _spawn_rescue_label() -> void:
	var lbl := Label.new()
	lbl.name = "RescueFloatLabel"
	lbl.text = "SERAPHIM FREED!"
	lbl.position = Vector2(-78.0, -56.0)
	lbl.custom_minimum_size = Vector2(156.0, 24.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.z_index = 25
	lbl.material = FogTextures.get_unshaded_mix_material()
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color("#ffe9a3"))
	lbl.add_theme_color_override("font_outline_color", Color("#2a1e0a"))
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)

	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 46.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.1).set_delay(0.2)
	tw.chain().tween_callback(lbl.queue_free)


func _build_visuals() -> void:
	if is_instance_valid(intact_visual):
		for child in intact_visual.get_children():
			child.queue_free()
		intact_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_captive_wisp_node = null

		var cage_loaded: bool = false
		if ResourceLoader.exists(POD_VISUAL_PATH):
			var packed := load(POD_VISUAL_PATH) as PackedScene
			if packed != null:
				var cage := packed.instantiate()
				if cage != null:
					intact_visual.add_child(cage)
					cage_loaded = true

		if not cage_loaded:
			_build_fallback_lantern(intact_visual)

		# Subtle glowing captive wisp visible inside the golden cage
		_captive_wisp_node = Node2D.new()
		_captive_wisp_node.position = Vector2(0.0, -24.0)
		intact_visual.add_child(_captive_wisp_node)
		if ResourceLoader.exists(WISP_VISUAL_PATH):
			var wisp_packed := load(WISP_VISUAL_PATH) as PackedScene
			if wisp_packed != null:
				var wisp_inst := wisp_packed.instantiate()
				if wisp_inst != null:
					wisp_inst.scale = Vector2(0.55, 0.55)
					var spr := wisp_inst.get_node_or_null("Sprite") as CanvasItem
					if spr != null:
						spr.material = FogTextures.get_unshaded_mix_material()
						spr.modulate = Color(1.0, 0.92, 0.65, 0.95)
					_captive_wisp_node.add_child(wisp_inst)
		else:
			var core := Polygon2D.new()
			core.color = Color("#ffe9a3")
			core.material = FogTextures.get_unshaded_mix_material()
			core.polygon = PackedVector2Array([Vector2(0, -7), Vector2(5, 0), Vector2(0, 7), Vector2(-5, 0)])
			_captive_wisp_node.add_child(core)

	if is_instance_valid(broken_visual):
		for child in broken_visual.get_children():
			child.queue_free()
		broken_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var base_ring := Polygon2D.new()
		base_ring.color = Color("#2e2618")
		base_ring.polygon = PackedVector2Array([
			Vector2(-20, 4), Vector2(-12, -4), Vector2(12, -4), Vector2(20, 4), Vector2(12, 12), Vector2(-12, 12)
		])
		broken_visual.add_child(base_ring)
		var shard := Line2D.new()
		shard.width = 2.0
		shard.default_color = Color("#6e5b34")
		shard.points = PackedVector2Array([Vector2(-15, 3), Vector2(-11, -10), Vector2(-6, -2)])
		broken_visual.add_child(shard)


func _build_fallback_lantern(parent: Node2D) -> void:
	var frame := Polygon2D.new()
	frame.color = Color("#8f7239")
	frame.polygon = PackedVector2Array([
		Vector2(-18, 6), Vector2(-20, -34), Vector2(0, -52), Vector2(20, -34), Vector2(18, 6)
	])
	parent.add_child(frame)
	var glass := Polygon2D.new()
	glass.color = Color(1.0, 0.88, 0.56, 0.38)
	glass.material = FogTextures.get_unshaded_mix_material()
	glass.polygon = PackedVector2Array([
		Vector2(-12, 0), Vector2(-13, -30), Vector2(0, -42), Vector2(13, -30), Vector2(12, 0)
	])
	parent.add_child(glass)


func _configure_lighting_and_particles() -> void:
	if is_instance_valid(shadow_sprite):
		shadow_sprite.texture = FogTextures.get_soft_shadow_texture(128, 64)
		shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shadow_sprite.z_index = -1
		shadow_sprite.position = Vector2(0.0, 10.0)
		shadow_sprite.scale = Vector2(0.68, 0.52)
		shadow_sprite.modulate = Color(0.02, 0.02, 0.04, 0.58)

	if is_instance_valid(beacon_halo):
		beacon_halo.texture = FogTextures.get_soft_radial_texture(128)
		beacon_halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		beacon_halo.material = FogTextures.get_unshaded_add_material()
		beacon_halo.position = Vector2(0.0, -24.0)
		beacon_halo.scale = Vector2(1.25, 1.25)
		beacon_halo.modulate = Color(1.0, 0.89, 0.58, 0.32)

	if is_instance_valid(beacon_light):
		beacon_light.texture = FogTextures.get_soft_radial_texture(256)
		beacon_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		beacon_light.position = Vector2(0.0, -24.0)
		beacon_light.color = Color("#ffe394")
		beacon_light.energy = 0.82
		beacon_light.texture_scale = 1.65
		beacon_light.blend_mode = Light2D.BLEND_MODE_ADD
		beacon_light.enabled = true
		beacon_light.visible = true

	var dot_tex: Texture2D = FogTextures.get_soft_dot_texture(32)
	var unshaded_add := FogTextures.get_unshaded_add_material()

	if is_instance_valid(sparkle_particles):
		sparkle_particles.texture = dot_tex
		sparkle_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sparkle_particles.material = unshaded_add
		sparkle_particles.amount = 12
		sparkle_particles.lifetime = 1.8
		sparkle_particles.preprocess = 1.0

		if _shared_sparkle_mat == null:
			var mat := ParticleProcessMaterial.new()
			mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			mat.emission_box_extents = Vector3(14.0, 14.0, 0.0)
			mat.direction = Vector3(0.0, -1.0, 0.0)
			mat.spread = 24.0
			mat.gravity = Vector3(0.0, -6.0, 0.0)
			mat.initial_velocity_min = 10.0
			mat.initial_velocity_max = 22.0
			mat.scale_min = 0.14
			mat.scale_max = 0.28

			var grad := Gradient.new()
			grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
			grad.colors = PackedColorArray([
				Color(1.0, 0.92, 0.65, 0.0),
				Color(1.0, 0.90, 0.58, 0.85),
				Color(1.0, 0.96, 0.82, 0.0),
			])
			var grad_tex := GradientTexture1D.new()
			grad_tex.gradient = grad
			mat.color_ramp = grad_tex
			_shared_sparkle_mat = mat
		sparkle_particles.process_material = _shared_sparkle_mat

	if is_instance_valid(shatter_particles):
		shatter_particles.texture = dot_tex
		shatter_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shatter_particles.material = unshaded_add
		shatter_particles.one_shot = true
		shatter_particles.explosiveness = 0.95
		shatter_particles.amount = 26
		shatter_particles.lifetime = 0.65
		shatter_particles.emitting = false

		if _shared_shatter_mat == null:
			var smat := ParticleProcessMaterial.new()
			smat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			smat.emission_sphere_radius = 14.0
			smat.direction = Vector3(0.0, -1.0, 0.0)
			smat.spread = 180.0
			smat.gravity = Vector3(0.0, 60.0, 0.0)
			smat.initial_velocity_min = 70.0
			smat.initial_velocity_max = 175.0
			smat.damping_min = 110.0
			smat.damping_max = 180.0
			smat.scale_min = 0.22
			smat.scale_max = 0.44

			var sgrad := Gradient.new()
			sgrad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
			sgrad.colors = PackedColorArray([
				Color(1.0, 0.98, 0.86, 1.0),
				Color(1.0, 0.86, 0.46, 0.92),
				Color(1.0, 0.94, 0.72, 0.0),
			])
			var sgrad_tex := GradientTexture1D.new()
			sgrad_tex.gradient = sgrad
			smat.color_ramp = sgrad_tex
			_shared_shatter_mat = smat
		shatter_particles.process_material = _shared_shatter_mat
