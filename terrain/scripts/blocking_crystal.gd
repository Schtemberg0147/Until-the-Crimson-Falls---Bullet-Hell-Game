@tool
class_name BlockingCrystal
extends StaticBody2D

const SanctumTextures = preload("res://terrain/scripts/sanctum_textures.gd")

enum CrystalVariant {
	SMALL_SHARD = 0,
	MEDIUM_TWIN = 1,
	LARGE_CLUSTER = 2,
}

const COLOR_SHADOW_FACET: Color = Color("#0e2f2b")
const COLOR_BODY: Color = Color("#194f47")
const COLOR_MID_FACET: Color = Color("#247568")
const COLOR_HIGHLIGHT: Color = Color("#38bfa6")
const COLOR_RIDGE_BEVEL: Color = Color("#7bf0d8")
const COLOR_BRIAR_DARK: Color = Color("#09080e")
const COLOR_BRIAR_EDGE: Color = Color("#1c1826")
const COLOR_BRIAR_THORN: Color = Color("#14111c")

@export var variant: CrystalVariant = CrystalVariant.MEDIUM_TWIN:
	set(value):
		variant = value
		if is_inside_tree():
			_rebuild_crystal()

@export var random_variant_on_ready: bool = false
@export var visual_seed: int = 0

@onready var shadow_sprite: Sprite2D = $ShadowSprite
@onready var base_collision: CollisionShape2D = $BaseCollision
@onready var crystal_visual: Node2D = $CrystalVisual
@onready var glow_halo: Sprite2D = $GlowHalo
@onready var crystal_light: PointLight2D = $CrystalLight


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	if not Engine.is_editor_hint() and random_variant_on_ready:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		variant = rng.randi_range(0, 2) as CrystalVariant
		if visual_seed == 0:
			visual_seed = rng.randi()
	_rebuild_crystal()


func configure(new_variant: int, seed_val: int = 0) -> void:
	variant = clampi(new_variant, 0, 2) as CrystalVariant
	visual_seed = seed_val
	if is_inside_tree():
		_rebuild_crystal()


func _rebuild_crystal() -> void:
	if not is_instance_valid(crystal_visual):
		return

	for child in crystal_visual.get_children():
		child.queue_free()

	crystal_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var rng := RandomNumberGenerator.new()
	if visual_seed != 0:
		rng.seed = visual_seed
	else:
		rng.seed = int(abs(global_position.x * 37.0 + global_position.y * 73.0)) + int(variant) * 997 + 1337

	# Subtle deterministic tint & tilt variation while keeping collision upright
	var tint_shift: float = rng.randf_range(0.94, 1.07)
	var hue_shift: float = rng.randf_range(-0.02, 0.025)
	var base_tint := Color.from_hsv(
		wrapf(0.47 + hue_shift, 0.0, 1.0),
		clampf(0.68 * tint_shift, 0.50, 0.85),
		clampf(0.95 * tint_shift, 0.85, 1.08),
		1.0
	)
	crystal_visual.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(base_tint, 0.35)
	crystal_visual.rotation = rng.randf_range(-0.11, 0.11)
	var mirror_x: float = -1.0 if rng.randf() < 0.5 else 1.0
	crystal_visual.scale = Vector2(mirror_x, 1.0)

	_configure_collision_and_lighting()

	match variant:
		CrystalVariant.SMALL_SHARD:
			_build_small_shard(rng)
		CrystalVariant.MEDIUM_TWIN:
			_build_medium_twin(rng)
		CrystalVariant.LARGE_CLUSTER:
			_build_large_cluster(rng)


func _configure_collision_and_lighting() -> void:
	if is_instance_valid(shadow_sprite):
		shadow_sprite.texture = SanctumTextures.get_soft_shadow_texture(128, 64)
		shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shadow_sprite.z_index = -1
		shadow_sprite.modulate = Color(0.02, 0.02, 0.05, 0.56)

	if is_instance_valid(glow_halo):
		glow_halo.texture = SanctumTextures.get_radial_light_texture(128)
		glow_halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		glow_halo.material = SanctumTextures.get_unshaded_add_material()

	if is_instance_valid(crystal_light):
		crystal_light.texture = SanctumTextures.get_radial_light_texture(256)
		crystal_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		crystal_light.color = Color("#38bfa6")
		crystal_light.blend_mode = Light2D.BLEND_MODE_ADD

	match variant:
		CrystalVariant.SMALL_SHARD:
			if is_instance_valid(base_collision):
				var circle := CircleShape2D.new()
				circle.radius = 16.0
				base_collision.shape = circle
				base_collision.position = Vector2(0.0, 4.0)
				base_collision.rotation = 0.0
			if is_instance_valid(shadow_sprite):
				shadow_sprite.position = Vector2(0.0, 8.0)
				shadow_sprite.scale = Vector2(0.46, 0.42)
			if is_instance_valid(glow_halo):
				glow_halo.position = Vector2(0.0, -14.0)
				glow_halo.scale = Vector2(0.75, 0.75)
				glow_halo.modulate = Color(0.22, 0.75, 0.65, 0.14)
			if is_instance_valid(crystal_light):
				crystal_light.position = Vector2(0.0, -16.0)
				crystal_light.energy = 0.42
				crystal_light.texture_scale = 1.15
		CrystalVariant.MEDIUM_TWIN:
			if is_instance_valid(base_collision):
				var cap := CapsuleShape2D.new()
				cap.radius = 18.0
				cap.height = 54.0
				base_collision.shape = cap
				base_collision.position = Vector2(0.0, 5.0)
				base_collision.rotation = PI * 0.5
			if is_instance_valid(shadow_sprite):
				shadow_sprite.position = Vector2(0.0, 10.0)
				shadow_sprite.scale = Vector2(0.72, 0.54)
			if is_instance_valid(glow_halo):
				glow_halo.position = Vector2(0.0, -22.0)
				glow_halo.scale = Vector2(1.05, 1.0)
				glow_halo.modulate = Color(0.22, 0.75, 0.65, 0.16)
			if is_instance_valid(crystal_light):
				crystal_light.position = Vector2(0.0, -24.0)
				crystal_light.energy = 0.52
				crystal_light.texture_scale = 1.45
		CrystalVariant.LARGE_CLUSTER:
			if is_instance_valid(base_collision):
				var cap_large := CapsuleShape2D.new()
				cap_large.radius = 22.0
				cap_large.height = 76.0
				base_collision.shape = cap_large
				base_collision.position = Vector2(0.0, 6.0)
				base_collision.rotation = PI * 0.5
			if is_instance_valid(shadow_sprite):
				shadow_sprite.position = Vector2(0.0, 12.0)
				shadow_sprite.scale = Vector2(0.98, 0.68)
			if is_instance_valid(glow_halo):
				glow_halo.position = Vector2(0.0, -30.0)
				glow_halo.scale = Vector2(1.38, 1.25)
				glow_halo.modulate = Color(0.22, 0.75, 0.65, 0.18)
			if is_instance_valid(crystal_light):
				crystal_light.position = Vector2(0.0, -32.0)
				crystal_light.energy = 0.62
				crystal_light.texture_scale = 1.80

	# Keep WebGL 2 / mobile GLES3 well under Compatibility's 16-lights-per-object limit by using additive GlowHalo.
	var low_light_budget: bool = OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	if not Engine.is_editor_hint() and low_light_budget:
		if is_instance_valid(crystal_light):
			crystal_light.enabled = false
			crystal_light.visible = false
		if is_instance_valid(glow_halo):
			glow_halo.modulate.a = minf(glow_halo.modulate.a * 1.65, 0.34)
			glow_halo.scale *= 1.18


func _build_small_shard(rng: RandomNumberGenerator) -> void:
	# Back tiny side sliver
	_add_crystal_spire(Vector2(-11.0, 6.0), 30.0, 10.0, -0.24 + rng.randf_range(-0.06, 0.06))
	# Primary slanted shard
	_add_crystal_spire(Vector2(2.0, 8.0), 54.0, 15.0, 0.08 + rng.randf_range(-0.05, 0.05))
	# Front low chip
	_add_crystal_spire(Vector2(12.0, 9.0), 22.0, 9.0, 0.36)
	_add_briar_base(22.0, rng)


func _build_medium_twin(rng: RandomNumberGenerator) -> void:
	# Rear support spire
	_add_crystal_spire(Vector2(-15.0, 6.0), 54.0, 15.0, -0.22 + rng.randf_range(-0.04, 0.04))
	# Tall primary spire
	_add_crystal_spire(Vector2(7.0, 8.0), 78.0, 19.0, 0.10 + rng.randf_range(-0.04, 0.04))
	# Front secondary splinter
	_add_crystal_spire(Vector2(-4.0, 11.0), 34.0, 12.0, -0.08)
	_add_crystal_spire(Vector2(19.0, 10.0), 30.0, 10.0, 0.34)
	_add_briar_base(31.0, rng)


func _build_large_cluster(rng: RandomNumberGenerator) -> void:
	# Outer left spire
	_add_crystal_spire(Vector2(-26.0, 7.0), 62.0, 17.0, -0.34 + rng.randf_range(-0.04, 0.04))
	# Outer right spire
	_add_crystal_spire(Vector2(27.0, 8.0), 58.0, 16.0, 0.32 + rng.randf_range(-0.04, 0.04))
	# Central towering spire
	_add_crystal_spire(Vector2(-3.0, 7.0), 102.0, 23.0, -0.05 + rng.randf_range(-0.03, 0.03))
	# Right shoulder spire
	_add_crystal_spire(Vector2(13.0, 10.0), 76.0, 18.0, 0.16)
	# Front low shards
	_add_crystal_spire(Vector2(-16.0, 12.0), 38.0, 13.0, -0.18)
	_add_crystal_spire(Vector2(4.0, 13.0), 34.0, 12.0, 0.07)
	_add_briar_base(43.0, rng)


func _add_crystal_spire(base_pos: Vector2, height: float, half_width: float, tilt_rad: float) -> void:
	var spire := Node2D.new()
	spire.position = base_pos
	spire.rotation = tilt_rad
	crystal_visual.add_child(spire)

	var tip := Vector2(0.0, -height)
	var shoulder_y: float = -height * 0.68
	var mid_y: float = -height * 0.24
	var left_shoulder := Vector2(-half_width * 0.92, shoulder_y)
	var right_shoulder := Vector2(half_width * 0.95, shoulder_y * 0.95)
	var left_base := Vector2(-half_width * 0.78, 0.0)
	var right_base := Vector2(half_width * 0.80, 0.0)
	var ridge_top := Vector2(-half_width * 0.10, -height * 0.62)
	var ridge_bot := Vector2(half_width * 0.08, mid_y * 0.25)

	# Full silhouette (deep shadow base)
	var body_poly := Polygon2D.new()
	body_poly.color = COLOR_BODY
	body_poly.polygon = PackedVector2Array([
		left_base, left_shoulder, tip, right_shoulder, right_base
	])
	spire.add_child(body_poly)

	# Right shadowed bevel facet
	var right_facet := Polygon2D.new()
	right_facet.color = COLOR_SHADOW_FACET
	right_facet.polygon = PackedVector2Array([
		tip, right_shoulder, right_base, ridge_bot, ridge_top
	])
	spire.add_child(right_facet)

	# Left lit highlight facet
	var left_facet := Polygon2D.new()
	left_facet.color = COLOR_HIGHLIGHT
	left_facet.polygon = PackedVector2Array([
		tip, ridge_top, ridge_bot, left_base, left_shoulder
	])
	spire.add_child(left_facet)

	# Upper crown bright facet
	var crown_facet := Polygon2D.new()
	crown_facet.color = COLOR_MID_FACET
	crown_facet.polygon = PackedVector2Array([
		tip, ridge_top, Vector2(half_width * 0.38, shoulder_y * 0.88)
	])
	spire.add_child(crown_facet)

	# Crisp specular ridge highlight line
	var ridge_line := Line2D.new()
	ridge_line.width = 1.6
	ridge_line.default_color = COLOR_RIDGE_BEVEL
	ridge_line.points = PackedVector2Array([
		left_shoulder, tip, ridge_top, ridge_bot
	])
	spire.add_child(ridge_line)


func _add_briar_base(radius_x: float, rng: RandomNumberGenerator) -> void:
	# Grounded obsidian rubble plinth under briars
	var plinth := Polygon2D.new()
	plinth.color = Color("#0c0d14")
	var plinth_pts := PackedVector2Array()
	for i in range(8):
		var a: float = (float(i) / 8.0) * TAU
		plinth_pts.append(Vector2(cos(a) * radius_x * 0.92, sin(a) * 9.5 + 7.0))
	plinth.polygon = plinth_pts
	crystal_visual.add_child(plinth)

	# Twisted thorny black briar vines wrapping the crystal base
	for band in range(2):
		var vine_pts := PackedVector2Array()
		var y_off: float = 5.0 if band == 0 else -1.0
		var segs: int = 8
		for i in range(segs + 1):
			var t: float = float(i) / float(segs)
			var px: float = lerpf(-radius_x, radius_x, t)
			var py: float = y_off + sin(t * PI * 2.2 + float(band) * 1.3) * 4.5 + rng.randf_range(-1.5, 1.5)
			vine_pts.append(Vector2(px, py))

		var shadow_vine := Line2D.new()
		shadow_vine.width = 5.2 - float(band) * 1.1
		shadow_vine.default_color = COLOR_BRIAR_DARK
		shadow_vine.points = vine_pts
		shadow_vine.joint_mode = Line2D.LINE_JOINT_ROUND
		shadow_vine.begin_cap_mode = Line2D.LINE_CAP_ROUND
		shadow_vine.end_cap_mode = Line2D.LINE_CAP_ROUND
		crystal_visual.add_child(shadow_vine)

		var edge_vine := Line2D.new()
		edge_vine.width = 1.8
		edge_vine.default_color = COLOR_BRIAR_EDGE
		edge_vine.points = vine_pts
		crystal_visual.add_child(edge_vine)

		# Sharp briar thorns protruding along each vine
		for i in range(1, segs):
			var p: Vector2 = vine_pts[i]
			var dir_sign: float = -1.0 if (i + band) % 2 == 0 else 1.0
			var thorn := Polygon2D.new()
			thorn.color = COLOR_BRIAR_THORN
			thorn.polygon = PackedVector2Array([
				p + Vector2(-3.0, 0.0),
				p + Vector2(dir_sign * 4.5, -7.5 if dir_sign < 0.0 else 5.5),
				p + Vector2(3.0, 0.0),
			])
			crystal_visual.add_child(thorn)
