@tool
extends Node2D

const SanctumTextures = preload("res://terrain/scripts/sanctum_textures.gd")

const ARENA_HALF: float = 1200.0
const COLOR_STONE_WALL: Color = Color("#0f1018")
const COLOR_STONE_FACE: Color = Color("#181a26")
const COLOR_STONE_EDGE: Color = Color("#26293a")
const COLOR_ARCH_RECESS: Color = Color("#08090f")
const COLOR_GOLD_ETCH: Color = Color("#7a7248")
const COLOR_JADE_ETCH: Color = Color("#587d6b")
const COLOR_GROOVE: Color = Color("#0b0c12")
const COLOR_CARPET_BODY: Color = Color("#54101e")
const COLOR_CARPET_SHEEN: Color = Color("#6e182b")
const COLOR_CARPET_TRIM: Color = Color("#8c7242")
const COLOR_BRIAR_DARK: Color = Color("#08070d")
const COLOR_BRIAR_MID: Color = Color("#171422")

var _center_glow_sprite: Sprite2D = null
var _center_light: PointLight2D = null
var _brazier_lights: Array[PointLight2D] = []
var _elapsed: float = 0.0


static func _uses_low_light_budget() -> bool:
	return OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


func _ready() -> void:
	_rebuild_landmarks()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_elapsed += delta
	if (Engine.get_process_frames() & 3) != 0:
		return
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 1.9)
	if is_instance_valid(_center_glow_sprite):
		_center_glow_sprite.modulate = Color(0.45, 0.78, 0.65, lerpf(0.08, 0.16, pulse))
		var sc: float = lerpf(1.45, 1.68, pulse)
		_center_glow_sprite.scale = Vector2(sc, sc)
	if is_instance_valid(_center_light):
		_center_light.energy = lerpf(0.28, 0.44, pulse)

	for i in range(_brazier_lights.size()):
		var bl: PointLight2D = _brazier_lights[i]
		if is_instance_valid(bl):
			var flicker: float = 0.5 + 0.5 * sin(_elapsed * 7.2 + float(i) * 2.4)
			bl.energy = lerpf(0.72, 0.96, flicker)


func _rebuild_landmarks() -> void:
	for child in get_children():
		child.queue_free()
	_brazier_lights.clear()
	_center_glow_sprite = null
	_center_light = null

	_build_perimeter_shadows()
	_build_ritual_circle()
	_build_throne_dais_and_carpet()
	_build_perimeter_walls_and_arches()
	_build_throne_monolith_and_spires()


func _build_perimeter_shadows() -> void:
	var shadows := Node2D.new()
	shadows.name = "PerimeterShadows"
	shadows.z_index = -6
	add_child(shadows)

	var shadow_grad := Gradient.new()
	shadow_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	shadow_grad.colors = PackedColorArray([
		Color(0.02, 0.02, 0.04, 0.68),
		Color(0.02, 0.02, 0.04, 0.25),
		Color(0.02, 0.02, 0.04, 0.0),
	])

	var h_tex := GradientTexture2D.new()
	h_tex.width = 16
	h_tex.height = 128
	h_tex.fill = GradientTexture2D.FILL_LINEAR
	h_tex.fill_from = Vector2(0.5, 0.0)
	h_tex.fill_to = Vector2(0.5, 1.0)
	h_tex.gradient = shadow_grad

	var top_sh := Sprite2D.new()
	top_sh.texture = h_tex
	top_sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	top_sh.position = Vector2(0.0, -1120.0)
	top_sh.scale = Vector2(150.0, 1.35)
	shadows.add_child(top_sh)

	var bot_sh := Sprite2D.new()
	bot_sh.texture = h_tex
	bot_sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bot_sh.position = Vector2(0.0, 1120.0)
	bot_sh.rotation = PI
	bot_sh.scale = Vector2(150.0, 1.35)
	shadows.add_child(bot_sh)

	var left_sh := Sprite2D.new()
	left_sh.texture = h_tex
	left_sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	left_sh.position = Vector2(-1120.0, 0.0)
	left_sh.rotation = -PI * 0.5
	left_sh.scale = Vector2(150.0, 1.35)
	shadows.add_child(left_sh)

	var right_sh := Sprite2D.new()
	right_sh.texture = h_tex
	right_sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	right_sh.position = Vector2(1120.0, 0.0)
	right_sh.rotation = PI * 0.5
	right_sh.scale = Vector2(150.0, 1.35)
	shadows.add_child(right_sh)


func _build_ritual_circle() -> void:
	var ritual := Node2D.new()
	ritual.name = "RitualCircle"
	ritual.z_index = -8
	add_child(ritual)

	var gold_dim := Color(COLOR_GOLD_ETCH.r, COLOR_GOLD_ETCH.g, COLOR_GOLD_ETCH.b, 0.27)
	var jade_dim := Color(COLOR_JADE_ETCH.r, COLOR_JADE_ETCH.g, COLOR_JADE_ETCH.b, 0.25)
	var groove := Color(COLOR_GROOVE.r, COLOR_GROOVE.g, COLOR_GROOVE.b, 0.45)

	# Concentric engraved rings
	_add_etched_ring(ritual, 250.0, 4.0, gold_dim, groove, 64)
	_add_etched_ring(ritual, 224.0, 2.5, jade_dim, groove, 64)
	_add_etched_ring(ritual, 184.0, 3.0, gold_dim, groove, 56)
	_add_etched_ring(ritual, 120.0, 2.5, jade_dim, groove, 48)
	_add_etched_ring(ritual, 62.0, 2.5, gold_dim, groove, 36)

	# Geometric 8-point arcane star inscribed between r=62 and r=184
	for offset_idx in range(2):
		var square_pts := PackedVector2Array()
		var rot_off: float = float(offset_idx) * (PI * 0.25)
		for i in range(4):
			var a: float = rot_off + float(i) * (PI * 0.5)
			square_pts.append(Vector2(cos(a), sin(a)) * 184.0)
		var star_groove := Line2D.new()
		star_groove.closed = true
		star_groove.width = 4.2
		star_groove.default_color = groove
		star_groove.points = square_pts
		ritual.add_child(star_groove)

		var star_line := Line2D.new()
		star_line.closed = true
		star_line.width = 2.0
		star_line.default_color = gold_dim if offset_idx == 0 else jade_dim
		star_line.points = square_pts
		ritual.add_child(star_line)

	# 8 radial spokes & rune tick glyphs around the outer band (r=224..250)
	for i in range(8):
		var a: float = float(i) * (PI * 0.25)
		var dir := Vector2(cos(a), sin(a))
		var spoke := Line2D.new()
		spoke.width = 2.0
		spoke.default_color = jade_dim
		spoke.points = PackedVector2Array([dir * 62.0, dir * 184.0])
		ritual.add_child(spoke)

		# Cardinal/ordinal node diamond at r=184
		var perp := Vector2(-dir.y, dir.x)
		var c: Vector2 = dir * 184.0
		var node_diamond := Polygon2D.new()
		node_diamond.color = Color(COLOR_GOLD_ETCH.r, COLOR_GOLD_ETCH.g, COLOR_GOLD_ETCH.b, 0.30)
		node_diamond.polygon = PackedVector2Array([
			c + dir * 10.0,
			c + perp * 7.0,
			c - dir * 10.0,
			c - perp * 7.0,
		])
		ritual.add_child(node_diamond)

	# Engraved rune marks between r=229 and r=245
	for i in range(32):
		var a: float = float(i) * (TAU / 32.0)
		var dir := Vector2(cos(a), sin(a))
		var perp := Vector2(-dir.y, dir.x)
		var tick := Line2D.new()
		tick.width = 2.0
		tick.default_color = gold_dim if (i % 2 == 0) else jade_dim
		tick.points = PackedVector2Array([dir * 231.0, dir * 243.0])
		ritual.add_child(tick)

		if i % 4 == 2:
			var glyph := Line2D.new()
			glyph.width = 1.6
			glyph.default_color = jade_dim
			glyph.points = PackedVector2Array([
				dir * 234.0 - perp * 6.0,
				dir * 241.0 + perp * 6.0,
			])
			ritual.add_child(glyph)

	# Central subtle etched sigil & pulsing glow
	var core_sigil := Polygon2D.new()
	core_sigil.color = Color(COLOR_JADE_ETCH.r, COLOR_JADE_ETCH.g, COLOR_JADE_ETCH.b, 0.22)
	core_sigil.polygon = PackedVector2Array([
		Vector2(0, -28), Vector2(20, -10), Vector2(28, 0), Vector2(20, 10),
		Vector2(0, 28), Vector2(-20, 10), Vector2(-28, 0), Vector2(-20, -10)
	])
	ritual.add_child(core_sigil)

	_center_glow_sprite = Sprite2D.new()
	_center_glow_sprite.name = "RitualCenterGlow"
	_center_glow_sprite.texture = SanctumTextures.get_radial_light_texture(256)
	_center_glow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_center_glow_sprite.material = SanctumTextures.get_unshaded_add_material()
	_center_glow_sprite.modulate = Color(0.45, 0.78, 0.65, 0.12)
	_center_glow_sprite.scale = Vector2(1.55, 1.55)
	ritual.add_child(_center_glow_sprite)

	if Engine.is_editor_hint() or not _uses_low_light_budget():
		_center_light = PointLight2D.new()
		_center_light.name = "RitualCenterLight"
		_center_light.texture = SanctumTextures.get_radial_light_texture(256)
		_center_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_center_light.color = Color("#58b393")
		_center_light.energy = 0.35
		_center_light.texture_scale = 2.1
		ritual.add_child(_center_light)


func _add_etched_ring(parent: Node2D, radius: float, width: float, col: Color, groove_col: Color, segments: int) -> void:
	var pts := PackedVector2Array()
	for i in range(segments):
		var a: float = (float(i) / float(segments)) * TAU
		pts.append(Vector2(cos(a), sin(a)) * radius)

	var groove_line := Line2D.new()
	groove_line.closed = true
	groove_line.width = width + 2.5
	groove_line.default_color = groove_col
	groove_line.points = pts
	parent.add_child(groove_line)

	var ring := Line2D.new()
	ring.closed = true
	ring.width = width
	ring.default_color = col
	ring.points = pts
	parent.add_child(ring)


func _build_throne_dais_and_carpet() -> void:
	var dais_group := Node2D.new()
	dais_group.name = "ThroneDaisAndCarpet"
	dais_group.z_index = -7
	add_child(dais_group)

	# 3-tier stepped obsidian throne dais anchored at north wall (y = -1196..-990)
	var tiers: Array[Dictionary] = [
		{"rect": Rect2(-260.0, -1196.0, 520.0, 210.0), "fill": Color("#13151e"), "edge": Color("#232738")},
		{"rect": Rect2(-220.0, -1196.0, 440.0, 174.0), "fill": Color("#171925"), "edge": Color("#2b3044")},
		{"rect": Rect2(-175.0, -1196.0, 350.0, 138.0), "fill": Color("#1b1e2c"), "edge": Color("#323850")},
	]
	for t in tiers:
		var r: Rect2 = t["rect"]
		var shadow_poly := Polygon2D.new()
		shadow_poly.color = Color(0.02, 0.02, 0.04, 0.55)
		shadow_poly.polygon = PackedVector2Array([
			r.position + Vector2(-6, 0),
			r.position + Vector2(r.size.x + 6, 0),
			r.position + Vector2(r.size.x + 10, r.size.y + 10),
			r.position + Vector2(-10, r.size.y + 10),
		])
		dais_group.add_child(shadow_poly)

		var step_poly := Polygon2D.new()
		step_poly.color = t["fill"]
		step_poly.polygon = PackedVector2Array([
			r.position,
			r.position + Vector2(r.size.x, 0),
			r.position + r.size,
			r.position + Vector2(0, r.size.y),
		])
		dais_group.add_child(step_poly)

		var bevel := Line2D.new()
		bevel.width = 2.2
		bevel.default_color = t["edge"]
		bevel.points = PackedVector2Array([
			r.position + Vector2(0, r.size.y),
			r.position + r.size,
			r.position + Vector2(r.size.x, 0),
		])
		dais_group.add_child(bevel)

	# Long rich crimson velvet carpet draping from throne down toward arena center (y=-1140 to -495)
	var carpet_shadow := Polygon2D.new()
	carpet_shadow.color = Color(0.03, 0.01, 0.02, 0.45)
	carpet_shadow.polygon = PackedVector2Array([
		Vector2(-94, -1140), Vector2(94, -1140),
		Vector2(98, -502), Vector2(48, -482), Vector2(10, -500),
		Vector2(-24, -478), Vector2(-64, -505), Vector2(-98, -486)
	])
	dais_group.add_child(carpet_shadow)

	var carpet_main := Polygon2D.new()
	carpet_main.color = COLOR_CARPET_BODY
	carpet_main.polygon = PackedVector2Array([
		Vector2(-88, -1140), Vector2(88, -1140),
		Vector2(90, -506), Vector2(46, -486), Vector2(10, -506),
		Vector2(-24, -484), Vector2(-62, -510), Vector2(-90, -490)
	])
	dais_group.add_child(carpet_main)

	# Central velvet sheen & step creases
	var carpet_sheen := Polygon2D.new()
	carpet_sheen.color = Color(COLOR_CARPET_SHEEN.r, COLOR_CARPET_SHEEN.g, COLOR_CARPET_SHEEN.b, 0.48)
	carpet_sheen.polygon = PackedVector2Array([
		Vector2(-52, -1135), Vector2(52, -1135),
		Vector2(54, -518), Vector2(0, -502), Vector2(-54, -518)
	])
	dais_group.add_child(carpet_sheen)

	for step_y in [-1058.0, -1022.0, -986.0]:
		var fold := Line2D.new()
		fold.width = 4.0
		fold.default_color = Color(0.12, 0.02, 0.04, 0.55)
		fold.points = PackedVector2Array([Vector2(-88, step_y), Vector2(88, step_y)])
		dais_group.add_child(fold)

	# Antique gold double borders along carpet edges
	for side_sign in [-1.0, 1.0]:
		var outer_trim := Line2D.new()
		outer_trim.width = 3.2
		outer_trim.default_color = Color(COLOR_CARPET_TRIM.r, COLOR_CARPET_TRIM.g, COLOR_CARPET_TRIM.b, 0.72)
		outer_trim.points = PackedVector2Array([
			Vector2(side_sign * 80.0, -1136.0),
			Vector2(side_sign * 82.0, -502.0),
		])
		dais_group.add_child(outer_trim)

		var inner_trim := Line2D.new()
		inner_trim.width = 1.6
		inner_trim.default_color = Color(COLOR_CARPET_TRIM.r, COLOR_CARPET_TRIM.g, COLOR_CARPET_TRIM.b, 0.48)
		inner_trim.points = PackedVector2Array([
			Vector2(side_sign * 71.0, -1136.0),
			Vector2(side_sign * 73.0, -508.0),
		])
		dais_group.add_child(inner_trim)


func _build_perimeter_walls_and_arches() -> void:
	var walls_back := Node2D.new()
	walls_back.name = "PerimeterWallsBack"
	walls_back.z_index = -3
	add_child(walls_back)

	var walls_top := Node2D.new()
	walls_top.name = "PerimeterWallsFrame"
	walls_top.z_index = 4
	add_child(walls_top)

	# Solid stone outer border bands around +-1200
	_add_rect_poly(walls_back, Rect2(-1280.0, -1280.0, 2560.0, 88.0), COLOR_STONE_WALL)
	_add_rect_poly(walls_back, Rect2(-1280.0, 1192.0, 2560.0, 88.0), COLOR_STONE_WALL)
	_add_rect_poly(walls_back, Rect2(-1280.0, -1200.0, 88.0, 2400.0), COLOR_STONE_WALL)
	_add_rect_poly(walls_back, Rect2(1192.0, -1200.0, 88.0, 2400.0), COLOR_STONE_WALL)

	# Inner stone cornice bevels along the 4 inner wall edges
	_add_line(walls_back, PackedVector2Array([Vector2(-1200, -1194), Vector2(1200, -1194)]), COLOR_STONE_EDGE, 3.0)
	_add_line(walls_back, PackedVector2Array([Vector2(-1200, 1194), Vector2(1200, 1194)]), COLOR_STONE_EDGE, 3.0)
	_add_line(walls_back, PackedVector2Array([Vector2(-1194, -1200), Vector2(-1194, 1200)]), COLOR_STONE_EDGE, 3.0)
	_add_line(walls_back, PackedVector2Array([Vector2(1194, -1200), Vector2(1194, 1200)]), COLOR_STONE_EDGE, 3.0)

	# Gothic stone buttresses and recessed arches along North and South walls
	for i in range(-4, 5):
		var bx: float = float(i) * 260.0
		if absf(bx) > 100.0:
			_add_gothic_buttress(walls_top, Vector2(bx, -1204.0), false)
			if i < 4 and absf(bx + 130.0) > 220.0:
				_add_gothic_arch(walls_back, Vector2(bx + 130.0, -1202.0), 170.0, 54.0, false)
		_add_gothic_buttress(walls_top, Vector2(bx, 1204.0), true)

	# Gothic stone buttresses along East and West walls
	for j in range(-4, 5):
		var by: float = float(j) * 260.0
		_add_gothic_buttress_side(walls_top, Vector2(-1204.0, by), -1.0)
		_add_gothic_buttress_side(walls_top, Vector2(1204.0, by), 1.0)

	# Corner obsidian bastions
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var cx: float = sx * 1202.0
			var cy: float = sy * 1202.0
			var bastion := Polygon2D.new()
			bastion.color = COLOR_STONE_FACE
			bastion.polygon = PackedVector2Array([
				Vector2(cx - 56, cy - 56), Vector2(cx + 56, cy - 56),
				Vector2(cx + 56, cy + 56), Vector2(cx - 56, cy + 56)
			])
			walls_top.add_child(bastion)

	# Dense black thorny briar vines creeping along all 4 perimeter walls
	var rng := RandomNumberGenerator.new()
	rng.seed = 40409
	_add_perimeter_briars(walls_top, Vector2(-1180, -1194), Vector2(1180, -1194), Vector2(0, 1), rng, 28, 300.0)
	_add_perimeter_briars(walls_top, Vector2(-1180, 1194), Vector2(1180, 1194), Vector2(0, -1), rng, 28, 0.0)
	_add_perimeter_briars(walls_top, Vector2(-1194, -1180), Vector2(-1194, 1180), Vector2(1, 0), rng, 28, 0.0)
	_add_perimeter_briars(walls_top, Vector2(1194, -1180), Vector2(1194, 1180), Vector2(-1, 0), rng, 28, 0.0)

	# Perimeter background teal crystal outcrops (non-blocking visual framing on East/West/South borders)
	var border_clusters: Array[Vector2] = [
		Vector2(-1192, -620), Vector2(-1192, 160), Vector2(-1192, 760),
		Vector2(1192, -620), Vector2(1192, 160), Vector2(1192, 760),
		Vector2(-680, 1194), Vector2(680, 1194),
	]
	for pos in border_clusters:
		_add_background_crystal_cluster(walls_top, pos, 0.88, rng)


func _build_throne_monolith_and_spires() -> void:
	var throne_layer := Node2D.new()
	throne_layer.name = "VillainThroneLandmark"
	throne_layer.z_index = 5
	add_child(throne_layer)

	# Flanking massive emerald-teal crystal spires wrapped in briars
	var rng := RandomNumberGenerator.new()
	rng.seed = 77123
	_add_background_crystal_cluster(throne_layer, Vector2(-285.0, -1135.0), 1.38, rng)
	_add_background_crystal_cluster(throne_layer, Vector2(285.0, -1135.0), 1.38, rng)
	_add_background_crystal_cluster(throne_layer, Vector2(-470.0, -1165.0), 1.15, rng)
	_add_background_crystal_cluster(throne_layer, Vector2(470.0, -1165.0), 1.15, rng)

	# Northern Gothic Sanctuary Arch framing the Villain's Throne
	_add_gothic_arch(throne_layer, Vector2(0.0, -1185.0), 340.0, 96.0, false)

	# Villain's Jagged Obsidian Throne at (0, -1100)
	var throne := Node2D.new()
	throne.name = "JaggedObsidianThrone"
	throne.position = Vector2(0.0, -1100.0)
	throne_layer.add_child(throne)

	# Grounded shadow under throne base
	var throne_shadow := Sprite2D.new()
	throne_shadow.texture = SanctumTextures.get_soft_shadow_texture(128, 64)
	throne_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	throne_shadow.position = Vector2(0.0, 26.0)
	throne_shadow.scale = Vector2(1.85, 1.1)
	throne_shadow.modulate = Color(0.01, 0.01, 0.03, 0.72)
	throne.add_child(throne_shadow)

	# Jagged obsidian backrest spires (tall spiky villain silhouette)
	var back_spikes := Polygon2D.new()
	back_spikes.color = Color("#10121b")
	back_spikes.polygon = PackedVector2Array([
		Vector2(-74, 16), Vector2(-92, -62), Vector2(-62, -48),
		Vector2(-58, -112), Vector2(-34, -76), Vector2(-24, -142),
		Vector2(-8, -98), Vector2(0, -166), Vector2(8, -98),
		Vector2(24, -142), Vector2(34, -76), Vector2(58, -112),
		Vector2(62, -48), Vector2(92, -62), Vector2(74, 16),
	])
	throne.add_child(back_spikes)

	# Faceted obsidian highlights on throne spires
	var back_facet := Polygon2D.new()
	back_facet.color = Color("#212638")
	back_facet.polygon = PackedVector2Array([
		Vector2(0, -166), Vector2(8, -98), Vector2(24, -142), Vector2(14, -30),
		Vector2(-14, -30), Vector2(-24, -142), Vector2(-8, -98)
	])
	throne.add_child(back_facet)

	# Glowing crimson arcane crest embedded in throne backrest
	var crest := Polygon2D.new()
	crest.color = Color("#b81838")
	crest.material = SanctumTextures.get_unshaded_mix_material()
	crest.polygon = PackedVector2Array([
		Vector2(0, -104), Vector2(12, -74), Vector2(0, -48), Vector2(-12, -74)
	])
	throne.add_child(crest)

	# Horned obsidian armrests + stepped seat base
	var seat_base := Polygon2D.new()
	seat_base.color = Color("#171a26")
	seat_base.polygon = PackedVector2Array([
		Vector2(-82, 26), Vector2(-72, -16), Vector2(72, -16), Vector2(82, 26)
	])
	throne.add_child(seat_base)

	var velvet_seat := Polygon2D.new()
	velvet_seat.color = Color("#5f1224")
	velvet_seat.polygon = PackedVector2Array([
		Vector2(-46, 18), Vector2(-40, -24), Vector2(40, -24), Vector2(46, 18)
	])
	throne.add_child(velvet_seat)

	for s_sign in [-1.0, 1.0]:
		var arm := Polygon2D.new()
		arm.color = Color("#1d2130")
		arm.polygon = PackedVector2Array([
			Vector2(s_sign * 46, 22), Vector2(s_sign * 46, -18),
			Vector2(s_sign * 78, -32), Vector2(s_sign * 88, -12),
			Vector2(s_sign * 76, 22),
		])
		throne.add_child(arm)

	# Subtle ridge linework on throne silhouette
	_add_line(throne, PackedVector2Array([
		Vector2(-58, -112), Vector2(-34, -76), Vector2(-24, -142),
		Vector2(0, -166), Vector2(24, -142), Vector2(34, -76), Vector2(58, -112)
	]), Color("#363d57"), 1.8)

	# Two crimson sanctum braziers flanking the throne steps
	for bx in [-185.0, 185.0]:
		_add_throne_brazier(throne_layer, Vector2(bx, -1045.0))


func _add_throne_brazier(parent: Node2D, pos: Vector2) -> void:
	var brazier := Node2D.new()
	brazier.position = pos
	parent.add_child(brazier)

	var bowl := Polygon2D.new()
	bowl.color = Color("#1b1d29")
	bowl.polygon = PackedVector2Array([
		Vector2(-16, -6), Vector2(16, -6), Vector2(11, 8), Vector2(-11, 8)
	])
	brazier.add_child(bowl)

	var ember := Polygon2D.new()
	ember.color = Color("#ff3d63")
	ember.material = SanctumTextures.get_unshaded_mix_material()
	ember.polygon = PackedVector2Array([
		Vector2(-10, -6), Vector2(0, -18), Vector2(10, -6), Vector2(0, -2)
	])
	brazier.add_child(ember)

	if Engine.is_editor_hint() or not _uses_low_light_budget():
		var light := PointLight2D.new()
		light.texture = SanctumTextures.get_radial_light_texture(256)
		light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		light.color = Color("#ff4568")
		light.energy = 0.84
		light.texture_scale = 2.0
		brazier.add_child(light)
		_brazier_lights.append(light)
	else:
		var halo := Sprite2D.new()
		halo.texture = SanctumTextures.get_radial_light_texture(128)
		halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		halo.material = SanctumTextures.get_unshaded_add_material()
		halo.modulate = Color(1.0, 0.27, 0.41, 0.26)
		halo.scale = Vector2(1.4, 1.4)
		brazier.add_child(halo)


func _add_background_crystal_cluster(parent: Node2D, pos: Vector2, scale_val: float, rng: RandomNumberGenerator) -> void:
	var cluster := Node2D.new()
	cluster.position = pos
	cluster.scale = Vector2.ONE * scale_val
	parent.add_child(cluster)

	var shadow := Sprite2D.new()
	shadow.texture = SanctumTextures.get_soft_shadow_texture(128, 64)
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shadow.position = Vector2(0, 12)
	shadow.scale = Vector2(1.05, 0.72)
	shadow.modulate = Color(0.01, 0.02, 0.04, 0.62)
	cluster.add_child(shadow)

	var spires := [
		{"x": -28.0, "h": 72.0, "w": 18.0, "rot": -0.32},
		{"x": 28.0, "h": 66.0, "w": 17.0, "rot": 0.30},
		{"x": -4.0, "h": 114.0, "w": 24.0, "rot": -0.05},
		{"x": 14.0, "h": 84.0, "w": 19.0, "rot": 0.16},
	]
	for s in spires:
		var sp := Node2D.new()
		sp.position = Vector2(float(s["x"]), 6.0)
		sp.rotation = float(s["rot"]) + rng.randf_range(-0.04, 0.04)
		cluster.add_child(sp)
		var h: float = float(s["h"])
		var w: float = float(s["w"])

		var body := Polygon2D.new()
		body.color = Color("#14423c")
		body.polygon = PackedVector2Array([
			Vector2(-w * 0.75, 0), Vector2(-w * 0.9, -h * 0.68), Vector2(0, -h),
			Vector2(w * 0.9, -h * 0.66), Vector2(w * 0.75, 0)
		])
		sp.add_child(body)

		var highlight := Polygon2D.new()
		highlight.color = Color("#34b39b")
		highlight.polygon = PackedVector2Array([
			Vector2(0, -h), Vector2(-w * 0.1, -h * 0.6), Vector2(0, -h * 0.15),
			Vector2(-w * 0.75, 0), Vector2(-w * 0.9, -h * 0.68)
		])
		sp.add_child(highlight)

	# Briar wrap at base
	var briar_pts := PackedVector2Array()
	for i in range(9):
		var t: float = float(i) / 8.0
		briar_pts.append(Vector2(lerpf(-48.0, 48.0, t), 4.0 + sin(t * TAU) * 5.0))
	_add_line(cluster, briar_pts, COLOR_BRIAR_DARK, 5.5)
	_add_line(cluster, briar_pts, COLOR_BRIAR_MID, 1.8)

	if Engine.is_editor_hint() or not _uses_low_light_budget():
		var light := PointLight2D.new()
		light.texture = SanctumTextures.get_radial_light_texture(256)
		light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		light.position = Vector2(0.0, -34.0)
		light.color = Color("#38bfa6")
		light.energy = 0.62
		light.texture_scale = 2.0
		cluster.add_child(light)
	else:
		var halo := Sprite2D.new()
		halo.texture = SanctumTextures.get_radial_light_texture(128)
		halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		halo.material = SanctumTextures.get_unshaded_add_material()
		halo.position = Vector2(0.0, -34.0)
		halo.modulate = Color(0.22, 0.75, 0.65, 0.22)
		halo.scale = Vector2(1.3, 1.3)
		cluster.add_child(halo)


func _add_gothic_buttress(parent: Node2D, pos: Vector2, is_bottom: bool) -> void:
	var b := Polygon2D.new()
	b.position = pos
	b.color = COLOR_STONE_FACE
	var dir_y: float = -1.0 if is_bottom else 1.0
	b.polygon = PackedVector2Array([
		Vector2(-24, -26 * dir_y), Vector2(24, -26 * dir_y),
		Vector2(28, 22 * dir_y), Vector2(-28, 22 * dir_y)
	])
	parent.add_child(b)
	_add_line(b, PackedVector2Array([
		Vector2(-28, 22 * dir_y), Vector2(28, 22 * dir_y)
	]), COLOR_STONE_EDGE, 2.0)


func _add_gothic_buttress_side(parent: Node2D, pos: Vector2, side_sign: float) -> void:
	var b := Polygon2D.new()
	b.position = pos
	b.color = COLOR_STONE_FACE
	b.polygon = PackedVector2Array([
		Vector2(-22 * side_sign, -24), Vector2(26 * side_sign, -28),
		Vector2(26 * side_sign, 28), Vector2(-22 * side_sign, 24)
	])
	parent.add_child(b)


func _add_gothic_arch(parent: Node2D, pos: Vector2, width: float, height: float, inverted: bool) -> void:
	var arch := Node2D.new()
	arch.position = pos
	parent.add_child(arch)
	var hw: float = width * 0.5
	var dir_y: float = -1.0 if inverted else 1.0

	var recess := Polygon2D.new()
	recess.color = COLOR_ARCH_RECESS
	recess.polygon = PackedVector2Array([
		Vector2(-hw, 14 * dir_y), Vector2(-hw * 0.86, -height * 0.55 * dir_y),
		Vector2(0, -height * dir_y), Vector2(hw * 0.86, -height * 0.55 * dir_y),
		Vector2(hw, 14 * dir_y)
	])
	arch.add_child(recess)

	_add_line(arch, PackedVector2Array([
		Vector2(-hw, 14 * dir_y), Vector2(-hw * 0.86, -height * 0.55 * dir_y),
		Vector2(0, -height * dir_y), Vector2(hw * 0.86, -height * 0.55 * dir_y),
		Vector2(hw, 14 * dir_y)
	]), COLOR_STONE_EDGE, 3.0)


func _add_perimeter_briars(parent: Node2D, p_start: Vector2, p_end: Vector2, inward_dir: Vector2, rng: RandomNumberGenerator, steps: int, skip_center_width: float) -> void:
	var pts := PackedVector2Array()
	var tangent: Vector2 = (p_end - p_start).normalized()
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var base_pt: Vector2 = p_start.lerp(p_end, t)
		if skip_center_width > 0.0 and absf(base_pt.x) < skip_center_width * 0.5:
			if pts.size() >= 2:
				_commit_briar_run(parent, pts, inward_dir, tangent)
			pts = PackedVector2Array()
			continue
		var wave: float = sin(t * PI * 9.0) * 10.0 + rng.randf_range(-5.0, 5.0)
		pts.append(base_pt + inward_dir * (10.0 + absf(wave)))

	if pts.size() >= 2:
		_commit_briar_run(parent, pts, inward_dir, tangent)


func _commit_briar_run(parent: Node2D, pts: PackedVector2Array, inward_dir: Vector2, tangent: Vector2) -> void:
	_add_line(parent, pts, COLOR_BRIAR_DARK, 6.0)
	_add_line(parent, pts, COLOR_BRIAR_MID, 2.0)
	for i in range(1, pts.size() - 1, 2):
		var p: Vector2 = pts[i]
		var thorn := Polygon2D.new()
		thorn.color = COLOR_BRIAR_DARK
		thorn.polygon = PackedVector2Array([
			p - tangent * 3.5,
			p + inward_dir * 10.0,
			p + tangent * 3.5,
		])
		parent.add_child(thorn)


func _add_rect_poly(parent: Node2D, r: Rect2, col: Color) -> void:
	var poly := Polygon2D.new()
	poly.color = col
	poly.polygon = PackedVector2Array([
		r.position,
		r.position + Vector2(r.size.x, 0),
		r.position + r.size,
		r.position + Vector2(0, r.size.y),
	])
	parent.add_child(poly)


func _add_line(parent: Node2D, pts: PackedVector2Array, col: Color, width: float) -> void:
	var l := Line2D.new()
	l.width = width
	l.default_color = col
	l.points = pts
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	parent.add_child(l)
