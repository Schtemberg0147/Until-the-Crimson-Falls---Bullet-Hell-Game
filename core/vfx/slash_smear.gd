class_name SlashSmear
extends Node2D

# Character-themed active smear palettes: [outer_color, core_color]
const CHARACTER_PALETTES: Dictionary = {
	"frey": [Color(0.95, 0.88, 0.65, 0.92), Color(1.0, 0.99, 0.92, 0.98)],   # Silver-gold
	"kyle": [Color(0.24, 0.76, 1.0, 0.92), Color(0.84, 0.97, 1.0, 0.98)],    # Electric-blue flame
	"shirou": [Color(0.32, 0.94, 0.68, 0.92), Color(0.94, 0.82, 0.46, 0.98)], # Emerald-brass
}

static func spawn(
	parent: Node,
	world_pos: Vector2,
	aim_angle: float,
	character_id: String,
	swing_dir: int,
	arc_scale: float = 1.0,
	is_heavy: bool = false,
	is_crit: bool = false,
	element_tint: Color = Color.WHITE
) -> void:
	if parent == null:
		return

	var node := Node2D.new()
	node.global_position = world_pos
	node.rotation = aim_angle
	node.z_index = 7
	var s: float = arc_scale * (1.25 if is_heavy else 1.0)
	node.scale = Vector2(s, s * float(swing_dir))

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var palette: Array = CHARACTER_PALETTES.get(character_id, CHARACTER_PALETTES["frey"])
	var outer_col: Color = (palette[0] as Color).lerp(element_tint, 0.28)
	var core_col: Color = palette[1] as Color
	if is_crit:
		outer_col = Color("#ffd95a")
		core_col = Color(1.0, 1.0, 0.95, 1.0)

	var outer := Polygon2D.new()
	outer.material = mat
	outer.color = outer_col
	if character_id == "shirou" and not is_heavy:
		# Crisp emerald-brass thrust/sweep lance smear
		outer.polygon = PackedVector2Array([
			Vector2(18, -14), Vector2(46, -12), Vector2(78, 0), Vector2(46, 12), Vector2(18, 14), Vector2(36, 0)
		])
	elif is_heavy:
		# Wide heavy cleave arc
		outer.polygon = PackedVector2Array([
			Vector2(8, -56), Vector2(36, -48), Vector2(58, -26), Vector2(68, 0),
			Vector2(58, 26), Vector2(36, 48), Vector2(8, 56),
			Vector2(28, 34), Vector2(42, 16), Vector2(46, 0), Vector2(42, -16), Vector2(28, -34)
		])
	else:
		# Instant 1-frame snap crescent
		outer.polygon = PackedVector2Array([
			Vector2(16, -42), Vector2(40, -34), Vector2(56, -16), Vector2(62, 0),
			Vector2(56, 16), Vector2(40, 34), Vector2(16, 42),
			Vector2(34, 22), Vector2(44, 0), Vector2(34, -22)
		])
	node.add_child(outer)

	var core := Polygon2D.new()
	core.material = mat
	core.color = core_col
	core.scale = Vector2(0.92, 0.72)
	core.polygon = outer.polygon
	node.add_child(core)

	parent.add_child(node)

	var dur: float = 0.14 if is_heavy else 0.095
	var tw := node.create_tween().set_parallel(true)
	tw.tween_property(node, "scale", Vector2(s * 1.16, s * 1.08 * float(swing_dir)), dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 0.0, dur).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(node.queue_free)
