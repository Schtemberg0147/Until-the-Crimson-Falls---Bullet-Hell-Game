@tool
class_name HealingCrystal
extends StaticBody2D

const SanctumTextures = preload("res://terrain/scripts/sanctum_textures.gd")

const COLOR_SHADOW_FACET: Color = Color("#7a1033")
const COLOR_BODY: Color = Color("#c41e4d")
const COLOR_CORE: Color = Color("#ff3d6e")
const COLOR_FACET_LIGHT: Color = Color("#ff8cb0")
const COLOR_RIM_HIGHLIGHT: Color = Color("#ffd6e0")
const COLOR_GOLD_CRADLE: Color = Color("#7a683f")
const COLOR_GOLD_HIGHLIGHT: Color = Color("#b59a5b")
const COLOR_DEPLETED_BASE: Color = Color("#2c1522")
const COLOR_DEPLETED_SHARD: Color = Color("#5e2138")

@export var max_hp: float = 35.0
@export var heal_amount: float = 25.0
@export var respawn_time: float = 60.0

var current_hp: float = 35.0
var is_shattered: bool = false

@onready var shadow_sprite: Sprite2D = $ShadowSprite
@onready var base_collision: CollisionShape2D = $BaseCollision
@onready var arrow_hitbox: AnimatableBody2D = $ArrowHitbox
@onready var arrow_hitbox_collision: CollisionShape2D = $ArrowHitbox/HitboxCollision
@onready var intact_visual: Node2D = $IntactVisual
@onready var depleted_visual: Node2D = $DepletedVisual
@onready var glow_halo: Sprite2D = $GlowHalo
@onready var crystal_light: PointLight2D = $CrystalLight
@onready var sparkle_particles: GPUParticles2D = $SparkleParticles
@onready var shatter_particles: GPUParticles2D = $ShatterParticles
@onready var respawn_timer: Timer = $RespawnTimer

var _pulse_time: float = 0.0
var _flash_tween: Tween = null
var _regrow_tween: Tween = null
var _crack_lines: Node2D = null
var _last_hit_frame: int = -1
var _last_hit_source: String = ""
var _last_swing_counter: int = -1

static var _shared_sparkle_mat: ParticleProcessMaterial = null
static var _shared_shatter_mat: ParticleProcessMaterial = null


static func _uses_low_light_budget() -> bool:
	return OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


func _ready() -> void:
	collision_layer = 1 # Bit 1 (world) only; ArrowHitbox (AnimatableBody2D) owns Bit 3 (enemies)
	collision_mask = 0
	if is_in_group("enemies"):
		remove_from_group("enemies")
	if not is_in_group("healing_crystals"):
		add_to_group("healing_crystals")
	if not is_in_group("destructible_props"):
		add_to_group("destructible_props")

	current_hp = max_hp
	is_shattered = false

	if is_instance_valid(arrow_hitbox):
		arrow_hitbox.collision_layer = 4 # Bit 3 (enemies) only so arrows & monitorable=false areas detect it
		arrow_hitbox.collision_mask = 0
		arrow_hitbox.sync_to_physics = false
		if arrow_hitbox.is_in_group("enemies"):
			arrow_hitbox.remove_from_group("enemies")

	if is_instance_valid(respawn_timer):
		respawn_timer.one_shot = true
		respawn_timer.wait_time = respawn_time
		if not respawn_timer.timeout.is_connected(_regrow):
			respawn_timer.timeout.connect(_regrow)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(abs(global_position.x * 23.0 + global_position.y * 41.0)) + 901
	_pulse_time = rng.randf_range(0.0, TAU)

	_build_visuals()
	_configure_lighting_and_particles()
	_apply_intact_state(false)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or is_shattered:
		return
	_pulse_time += delta
	var wave: float = 0.5 + 0.5 * sin(_pulse_time * 3.1)
	if is_instance_valid(crystal_light) and crystal_light.enabled:
		crystal_light.energy = lerpf(0.85, 1.22, wave)
		crystal_light.texture_scale = lerpf(1.65, 1.92, wave)
	if is_instance_valid(glow_halo):
		var low_light: bool = _uses_low_light_budget()
		var halo_boost: float = 1.45 if low_light else 1.0
		glow_halo.modulate = Color(1.0, 0.24, 0.45, lerpf(0.22, 0.36, wave) * halo_boost)
		var s: float = lerpf(1.08, 1.24, wave) * (1.14 if low_light else 1.0)
		glow_halo.scale = Vector2(s, s)


func is_destructible_intact() -> bool:
	return not is_shattered


func get_hurt_world_rect() -> Rect2:
	return Rect2(global_position + Vector2(-24.0, -41.0), Vector2(48.0, 66.0))


func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 0.0) -> void:
	_receive_damage_from(amount, knockback_dir, knockback_force, "root")


func _receive_damage_from(amount: float, _knockback_dir: Vector2, _knockback_force: float, source_tag: String) -> void:
	if is_shattered or amount <= 0.0:
		return

	# Deduplicate simultaneous hits on root + ArrowHitbox from a single melee swing or same-frame AoE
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

	if is_instance_valid(_crack_lines):
		_crack_lines.visible = current_hp <= max_hp * 0.6

	if current_hp <= 0.0:
		_shatter()


func _play_hit_flash() -> void:
	if not is_instance_valid(intact_visual):
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	intact_visual.modulate = Color(2.8, 2.5, 2.7, 1.0)
	intact_visual.position = Vector2(randf_range(-3.0, 3.0), 0.0)
	_flash_tween = create_tween().set_parallel(true)
	_flash_tween.tween_property(intact_visual, "modulate", Color.WHITE, 0.13)
	_flash_tween.tween_property(intact_visual, "position", Vector2.ZERO, 0.11)


func _shatter() -> void:
	if is_shattered:
		return
	is_shattered = true

	if is_instance_valid(base_collision):
		base_collision.set_deferred("disabled", true)
	if is_instance_valid(arrow_hitbox_collision):
		arrow_hitbox_collision.set_deferred("disabled", true)

	if is_instance_valid(intact_visual):
		intact_visual.visible = false
		intact_visual.modulate = Color.WHITE
		intact_visual.position = Vector2.ZERO
	if is_instance_valid(depleted_visual):
		depleted_visual.visible = true
	if is_instance_valid(glow_halo):
		glow_halo.visible = false
	if is_instance_valid(sparkle_particles):
		sparkle_particles.emitting = false
	if is_instance_valid(crystal_light):
		crystal_light.energy = 0.14
		crystal_light.texture_scale = 0.65

	if is_instance_valid(shatter_particles):
		shatter_particles.restart()
		shatter_particles.emitting = true

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_crystal_shatter", 1.15, -1.0)

	var feel: Node = get_node_or_null("/root/CombatFeel")
	if feel != null and feel.has_method("shake_radial"):
		feel.shake_radial(4.5, 0.12)

	_heal_player()
	_spawn_heal_label()

	if is_instance_valid(respawn_timer):
		respawn_timer.wait_time = respawn_time
		respawn_timer.start()


func _heal_player() -> void:
	if get_tree() == null:
		return
	var player_node: Node = get_tree().get_first_node_in_group("player")
	if not is_instance_valid(player_node):
		return

	if player_node.has_method("heal"):
		player_node.heal(heal_amount)
	elif "current_hp" in player_node and "max_hp" in player_node:
		var new_hp: float = minf(float(player_node.current_hp) + heal_amount, float(player_node.max_hp))
		player_node.current_hp = new_hp
		if player_node.has_signal("hp_changed"):
			player_node.hp_changed.emit(new_hp, float(player_node.max_hp))


func _spawn_heal_label() -> void:
	var lbl := Label.new()
	lbl.name = "HealFloatLabel"
	lbl.text = "+%d HP" % int(round(heal_amount))
	lbl.position = Vector2(-56.0, -48.0)
	lbl.custom_minimum_size = Vector2(112.0, 24.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.z_index = 25
	lbl.material = SanctumTextures.get_unshaded_mix_material()
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color("#9dffbf"))
	lbl.add_theme_color_override("font_outline_color", Color("#8f1d45"))
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)

	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 44.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.95).set_delay(0.15)
	tw.chain().tween_callback(lbl.queue_free)


func _regrow() -> void:
	is_shattered = false
	current_hp = max_hp

	if is_instance_valid(base_collision):
		base_collision.set_deferred("disabled", false)
	if is_instance_valid(arrow_hitbox_collision):
		arrow_hitbox_collision.set_deferred("disabled", false)

	_apply_intact_state(true)


func _apply_intact_state(with_reform_flash: bool) -> void:
	if is_instance_valid(depleted_visual):
		depleted_visual.visible = false
	if is_instance_valid(_crack_lines):
		_crack_lines.visible = false
	if is_instance_valid(intact_visual):
		intact_visual.visible = true
		intact_visual.position = Vector2.ZERO
	if is_instance_valid(glow_halo):
		glow_halo.visible = true
	if is_instance_valid(sparkle_particles):
		sparkle_particles.emitting = true
	if is_instance_valid(crystal_light):
		crystal_light.energy = 1.0
		crystal_light.texture_scale = 1.78

	if with_reform_flash and is_instance_valid(intact_visual):
		if _regrow_tween != null and _regrow_tween.is_valid():
			_regrow_tween.kill()
		intact_visual.scale = Vector2(0.25, 0.25)
		intact_visual.modulate = Color(2.6, 1.9, 2.2, 1.0)
		_regrow_tween = create_tween().set_parallel(true)
		_regrow_tween.tween_property(intact_visual, "scale", Vector2(1.12, 1.12), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_regrow_tween.tween_property(intact_visual, "modulate", Color.WHITE, 0.45)
		if is_instance_valid(crystal_light):
			crystal_light.energy = 2.0
			_regrow_tween.tween_property(crystal_light, "energy", 1.0, 0.45)
		_regrow_tween.chain().tween_property(intact_visual, "scale", Vector2.ONE, 0.14)


func _build_visuals() -> void:
	if is_instance_valid(intact_visual):
		for child in intact_visual.get_children():
			child.queue_free()
		intact_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_build_intact_crystal()

	if is_instance_valid(depleted_visual):
		for child in depleted_visual.get_children():
			child.queue_free()
		depleted_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_build_depleted_stump()


func _build_intact_crystal() -> void:
	# Ornate antique-gold base cradle to distinguish healing crystals at a glance
	var cradle_shadow := Polygon2D.new()
	cradle_shadow.color = Color("#16111a")
	cradle_shadow.polygon = PackedVector2Array([
		Vector2(-22, 6), Vector2(-14, -2), Vector2(14, -2), Vector2(22, 6), Vector2(16, 13), Vector2(-16, 13)
	])
	intact_visual.add_child(cradle_shadow)

	var cradle_gold := Polygon2D.new()
	cradle_gold.color = COLOR_GOLD_CRADLE
	cradle_gold.polygon = PackedVector2Array([
		Vector2(-19, 5), Vector2(-12, 0), Vector2(12, 0), Vector2(19, 5), Vector2(12, 10), Vector2(-12, 10)
	])
	intact_visual.add_child(cradle_gold)

	var cradle_rim := Line2D.new()
	cradle_rim.width = 1.5
	cradle_rim.default_color = COLOR_GOLD_HIGHLIGHT
	cradle_rim.points = PackedVector2Array([
		Vector2(-18, 5), Vector2(-11, 0), Vector2(11, 0), Vector2(18, 5)
	])
	intact_visual.add_child(cradle_rim)

	# Side rose shards
	_add_rose_spire(intact_visual, Vector2(-12, 4), 38.0, 9.0, -0.26)
	_add_rose_spire(intact_visual, Vector2(12, 4), 34.0, 9.0, 0.28)
	# Central tall crimson-rose crystal
	_add_rose_spire(intact_visual, Vector2(0, 5), 62.0, 14.0, 0.0)

	# Fracture overlay shown below 60% HP
	_crack_lines = Node2D.new()
	_crack_lines.visible = false
	intact_visual.add_child(_crack_lines)

	var crack_a := Line2D.new()
	crack_a.width = 1.6
	crack_a.default_color = Color("#240610")
	crack_a.points = PackedVector2Array([
		Vector2(-6, -18), Vector2(1, -26), Vector2(-3, -34), Vector2(4, -44)
	])
	_crack_lines.add_child(crack_a)

	var crack_b := Line2D.new()
	crack_b.width = 1.4
	crack_b.default_color = Color("#ffeaf0")
	crack_b.points = PackedVector2Array([
		Vector2(5, -14), Vector2(-1, -23), Vector2(6, -31)
	])
	_crack_lines.add_child(crack_b)


func _add_rose_spire(parent: Node2D, base_pos: Vector2, height: float, half_w: float, tilt_rad: float) -> void:
	var spire := Node2D.new()
	spire.position = base_pos
	spire.rotation = tilt_rad
	parent.add_child(spire)

	var tip := Vector2(0.0, -height)
	var sh_l := Vector2(-half_w * 0.95, -height * 0.64)
	var sh_r := Vector2(half_w * 0.95, -height * 0.64)
	var base_l := Vector2(-half_w * 0.72, 0.0)
	var base_r := Vector2(half_w * 0.72, 0.0)
	var core_top := Vector2(-half_w * 0.06, -height * 0.58)
	var core_bot := Vector2(0.0, -height * 0.14)

	var body := Polygon2D.new()
	body.color = COLOR_BODY
	body.polygon = PackedVector2Array([base_l, sh_l, tip, sh_r, base_r])
	spire.add_child(body)

	var right_shadow := Polygon2D.new()
	right_shadow.color = COLOR_SHADOW_FACET
	right_shadow.polygon = PackedVector2Array([tip, sh_r, base_r, core_bot, core_top])
	spire.add_child(right_shadow)

	var left_light := Polygon2D.new()
	left_light.color = COLOR_FACET_LIGHT
	left_light.polygon = PackedVector2Array([tip, core_top, core_bot, base_l, sh_l])
	spire.add_child(left_light)

	# Glowing crimson-rose inner heart facet
	var core := Polygon2D.new()
	core.color = COLOR_CORE
	core.material = SanctumTextures.get_unshaded_mix_material()
	core.polygon = PackedVector2Array([
		Vector2(0.0, -height * 0.84),
		Vector2(half_w * 0.42, -height * 0.56),
		Vector2(0.0, -height * 0.16),
		Vector2(-half_w * 0.42, -height * 0.56),
	])
	spire.add_child(core)

	# Rim highlight
	var rim := Line2D.new()
	rim.width = 1.6
	rim.default_color = COLOR_RIM_HIGHLIGHT
	rim.material = SanctumTextures.get_unshaded_mix_material()
	rim.points = PackedVector2Array([sh_l, tip, core_top, core_bot])
	spire.add_child(rim)


func _build_depleted_stump() -> void:
	var rubble := Polygon2D.new()
	rubble.color = COLOR_DEPLETED_BASE
	rubble.polygon = PackedVector2Array([
		Vector2(-20, 6), Vector2(-13, -1), Vector2(13, -1), Vector2(20, 6), Vector2(14, 13), Vector2(-14, 13)
	])
	depleted_visual.add_child(rubble)

	var cradle_dim := Polygon2D.new()
	cradle_dim.color = Color("#4a3f29")
	cradle_dim.polygon = PackedVector2Array([
		Vector2(-17, 5), Vector2(-10, 1), Vector2(10, 1), Vector2(17, 5), Vector2(10, 9), Vector2(-10, 9)
	])
	depleted_visual.add_child(cradle_dim)

	# Broken residual crystal stubs
	var stub_a := Polygon2D.new()
	stub_a.color = COLOR_DEPLETED_SHARD
	stub_a.polygon = PackedVector2Array([
		Vector2(-9, 3), Vector2(-6, -8), Vector2(-1, -4), Vector2(2, 3)
	])
	depleted_visual.add_child(stub_a)

	var stub_b := Polygon2D.new()
	stub_b.color = COLOR_DEPLETED_SHARD
	stub_b.polygon = PackedVector2Array([
		Vector2(1, 4), Vector2(5, -10), Vector2(10, -5), Vector2(11, 4)
	])
	depleted_visual.add_child(stub_b)

	var crack := Line2D.new()
	crack.width = 1.4
	crack.default_color = Color("#12080d")
	crack.points = PackedVector2Array([
		Vector2(-10, 5), Vector2(-2, 2), Vector2(4, 6), Vector2(11, 3)
	])
	depleted_visual.add_child(crack)


func _configure_lighting_and_particles() -> void:
	if is_instance_valid(shadow_sprite):
		shadow_sprite.texture = SanctumTextures.get_soft_shadow_texture(128, 64)
		shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shadow_sprite.z_index = -1
		shadow_sprite.position = Vector2(0.0, 9.0)
		shadow_sprite.scale = Vector2(0.56, 0.48)
		shadow_sprite.modulate = Color(0.03, 0.01, 0.03, 0.56)

	if is_instance_valid(glow_halo):
		glow_halo.texture = SanctumTextures.get_radial_light_texture(128)
		glow_halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		glow_halo.material = SanctumTextures.get_unshaded_add_material()
		glow_halo.position = Vector2(0.0, -24.0)
		glow_halo.modulate = Color(1.0, 0.24, 0.45, 0.28)

	if is_instance_valid(crystal_light):
		crystal_light.texture = SanctumTextures.get_radial_light_texture(256)
		crystal_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		crystal_light.position = Vector2(0.0, -24.0)
		crystal_light.color = Color("#ff4f82")
		crystal_light.blend_mode = Light2D.BLEND_MODE_ADD
		crystal_light.energy = 1.0
		crystal_light.texture_scale = 1.78
		if not Engine.is_editor_hint() and _uses_low_light_budget():
			crystal_light.enabled = false
			crystal_light.visible = false

	var dot_tex: Texture2D = SanctumTextures.get_soft_dot_texture(32)
	var unshaded_add := SanctumTextures.get_unshaded_add_material()

	if is_instance_valid(sparkle_particles):
		sparkle_particles.texture = dot_tex
		sparkle_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sparkle_particles.material = unshaded_add
		sparkle_particles.amount = 6 if (not Engine.is_editor_hint() and _uses_low_light_budget()) else 14
		sparkle_particles.lifetime = 1.6
		sparkle_particles.preprocess = 1.0

		if _shared_sparkle_mat == null:
			var mat := ParticleProcessMaterial.new()
			mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			mat.emission_box_extents = Vector3(16.0, 12.0, 0.0)
			mat.direction = Vector3(0.0, -1.0, 0.0)
			mat.spread = 22.0
			mat.gravity = Vector3(0.0, -8.0, 0.0)
			mat.initial_velocity_min = 12.0
			mat.initial_velocity_max = 26.0
			mat.scale_min = 0.14
			mat.scale_max = 0.30

			var grad := Gradient.new()
			grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
			grad.colors = PackedColorArray([
				Color(1.0, 0.84, 0.88, 0.0),
				Color(1.0, 0.55, 0.72, 0.85),
				Color(1.0, 0.90, 0.94, 0.0),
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
		shatter_particles.amount = 14 if (not Engine.is_editor_hint() and _uses_low_light_budget()) else 24
		shatter_particles.lifetime = 0.55
		shatter_particles.emitting = false

		if _shared_shatter_mat == null:
			var smat := ParticleProcessMaterial.new()
			smat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			smat.emission_sphere_radius = 12.0
			smat.direction = Vector3(0.0, -1.0, 0.0)
			smat.spread = 180.0
			smat.gravity = Vector3(0.0, 140.0, 0.0)
			smat.initial_velocity_min = 75.0
			smat.initial_velocity_max = 185.0
			smat.damping_min = 120.0
			smat.damping_max = 200.0
			smat.scale_min = 0.22
			smat.scale_max = 0.45

			var sgrad := Gradient.new()
			sgrad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
			sgrad.colors = PackedColorArray([
				Color(1.0, 0.92, 0.95, 1.0),
				Color(1.0, 0.28, 0.50, 0.92),
				Color(0.65, 0.98, 0.75, 0.0),
			])
			var sgrad_tex := GradientTexture1D.new()
			sgrad_tex.gradient = sgrad
			smat.color_ramp = sgrad_tex
			_shared_shatter_mat = smat
		shatter_particles.process_material = _shared_shatter_mat
