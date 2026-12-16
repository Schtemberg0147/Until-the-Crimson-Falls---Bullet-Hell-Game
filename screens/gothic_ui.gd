extends RefCounted
class_name GothicUI

const DISPLAY_FONT: Font = preload("res://screens/assets/fonts/display_serif.ttf")
const UI_FONT: Font = preload("res://screens/assets/fonts/ui_sans.ttf")
const UI_FONT_BOLD: Font = preload("res://screens/assets/fonts/ui_sans_bold.ttf")

static var _display_cache: Dictionary = {}


static func display_tracked(tracking: int = 2, weight: int = 680) -> FontVariation:
	var key := "%d_%d" % [tracking, weight]
	if _display_cache.has(key):
		return _display_cache[key]
	var fv := FontVariation.new()
	fv.base_font = DISPLAY_FONT
	fv.spacing_glyph = tracking
	fv.variation_opentype = {2003265652: weight} # 'wght' OpenType tag
	_display_cache[key] = fv
	return fv


static func draw_crisp_text(
	canvas: CanvasItem,
	font: Font,
	pos: Vector2,
	text_value: String,
	align: HorizontalAlignment,
	width: float,
	font_size: int,
	color: Color,
	outline_px: int = 2,
	shadow_offset: Vector2 = Vector2(0.0, 1.5)
) -> void:
	if shadow_offset != Vector2.ZERO:
		canvas.draw_string(font, pos + shadow_offset, text_value, align, width, font_size, Color(0.015, 0.018, 0.025, 0.85))
	if outline_px > 0:
		canvas.draw_string_outline(font, pos, text_value, align, width, font_size, outline_px, Color(0.025, 0.028, 0.04, 0.92))
	canvas.draw_string(font, pos, text_value, align, width, font_size, color)

# Core Sanctuary Palette (2 core + 1 accent + neutrals)
const BG_SCRIM := Color(0.015, 0.018, 0.026, 0.80)
const BG_OBSIDIAN := Color(0.055, 0.071, 0.102, 0.96) # #0E121A
const SURFACE_DARK := Color(0.086, 0.106, 0.149, 0.98) # #161B26
const SURFACE_HOVER := Color(0.122, 0.149, 0.212, 0.98) # #1F2636
const SURFACE_SELECTED := Color(0.149, 0.129, 0.094, 0.98) # #262118

const GOLD_BRIGHT := Color("#E8CE96")
const GOLD_MID := Color("#C8AB72")
const GOLD_DIM := Color("#7E6B47")
const GOLD_HAIRLINE := Color("#4C412E")

const BRONZE_TOP := Color("#8B6D3B")
const BRONZE_BOT := Color("#543E1D")
const CRIMSON_TOP := Color("#7F282C")
const CRIMSON_BOT := Color("#4B1519")

const INK_PRIMARY := Color("#EFEAE0")
const INK_SECONDARY := Color("#C9C3B6")
const INK_MUTED := Color("#A39C8E")
const INK_LOCKED := Color("#7E7A72")


static func make_label(text: String, size: int = 16, display: bool = false, color: Color = INK_PRIMARY, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.025, 0.028, 0.04, 0.85 if display else 0.65))
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	lbl.add_theme_constant_override("outline_size", 2 if (display or size >= 18) else 1)
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.add_theme_font_override("font", display_tracked(1) if display else UI_FONT)
	return lbl


static func make_rich_summary(font_size: int = 15, min_height: float = 44.0) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = false
	rtl.scroll_active = false
	rtl.selection_enabled = false
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.custom_minimum_size.y = min_height
	rtl.add_theme_font_override("normal_font", UI_FONT)
	rtl.add_theme_font_override("bold_font", UI_FONT_BOLD)
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_font_size_override("bold_font_size", font_size)
	rtl.add_theme_color_override("default_color", INK_PRIMARY)
	rtl.add_theme_color_override("font_outline_color", Color(0.025, 0.028, 0.04, 0.68))
	rtl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	rtl.add_theme_constant_override("outline_size", 1)
	rtl.add_theme_constant_override("shadow_offset_x", 0)
	rtl.add_theme_constant_override("shadow_offset_y", 1)
	rtl.add_theme_constant_override("line_separation", 2)
	return rtl


static func play_cue(node: Node) -> void:
	if not is_instance_valid(node) or node.get_tree() == null:
		return
	var audio := node.get_tree().get_first_node_in_group("screen_audio")
	if audio != null and audio.has_method("cue"):
		audio.cue()


static func play_entrance(panel: Control, scrim: CanvasItem = null) -> void:
	if not is_instance_valid(panel):
		return
	var feel: Node = panel.get_node_or_null("/root/CombatFeel")
	var reduced: bool = feel != null and feel.has_method("get_flash_intensity") and float(feel.get_flash_intensity()) < 0.8
	var dur: float = 0.08 if reduced else 0.16

	panel.modulate.a = 0.0
	if not reduced:
		panel.pivot_offset = panel.size * 0.5
		panel.scale = Vector2(0.97, 0.97)
		panel.resized.connect(func() -> void:
			if is_instance_valid(panel):
				panel.pivot_offset = panel.size * 0.5
		, CONNECT_ONE_SHOT)

	if is_instance_valid(scrim):
		var target_a: float = scrim.modulate.a
		scrim.modulate.a = 0.0
		var stw := scrim.create_tween()
		stw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		stw.tween_property(scrim, "modulate:a", target_a, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var tw := panel.create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(panel, "modulate:a", 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not reduced:
		tw.tween_property(panel, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func set_subtree_interactive(root: Control, enabled: bool) -> void:
	if not is_instance_valid(root):
		return
	root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if enabled else Control.FOCUS_BEHAVIOR_DISABLED
	root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if enabled else Control.MOUSE_BEHAVIOR_DISABLED


static func format_number(value: int) -> String:
	var neg: bool = value < 0
	var s: String = str(absi(value))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-" + out) if neg else out


static func format_time(seconds: float) -> String:
	var sec: int = maxi(0, int(seconds))
	return "%02d:%02d" % [sec / 60, sec % 60]


static func roman_numeral(num: int) -> String:
	match num:
		1: return "I"
		2: return "II"
		3: return "III"
		4: return "IV"
		5: return "V"
		_: return str(num)


static func draw_chamfer_poly(rect: Rect2, cut: float) -> PackedVector2Array:
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var x1: float = rect.end.x
	var y1: float = rect.end.y
	return PackedVector2Array([
		Vector2(x0 + cut, y0),
		Vector2(x1 - cut, y0),
		Vector2(x1, y0 + cut),
		Vector2(x1, y1 - cut),
		Vector2(x1 - cut, y1),
		Vector2(x0 + cut, y1),
		Vector2(x0, y1 - cut),
		Vector2(x0, y0 + cut),
	])


static func draw_hex_button_poly(rect: Rect2, tip: float) -> PackedVector2Array:
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var x1: float = rect.end.x
	var y1: float = rect.end.y
	var ym: float = (y0 + y1) * 0.5
	return PackedVector2Array([
		Vector2(x0 + tip, y0),
		Vector2(x1 - tip, y0),
		Vector2(x1, ym),
		Vector2(x1 - tip, y1),
		Vector2(x0 + tip, y1),
		Vector2(x0, ym),
	])


## The line icon on each character's 1-4 kit chip (HUD and touch bar): Frey's elements, Kyle's aura forms,
## Shirou's alchemy formulas. Each is a list of polylines in a 20 px box round the chip's centre.
const KIT_ICONS := {
	"frey": ["fire", "ice", "wind", "lightning"],
	"kyle": ["rend", "bulwark", "breaker", "overdrive"],
	"shirou": ["acid", "flare", "shrapnel", "ward"],
}


static func kit_icon_paths(kind: String) -> Array:
	match kind:
		"fire":
			return [[Vector2(-8, 4), Vector2(-7, -2), Vector2(-2, 0), Vector2(2, -10),
				Vector2(8, -1), Vector2(8, 5), Vector2(4, 9), Vector2(-4, 9), Vector2(-8, 4)]]
		"ice":
			return [[Vector2(0, -10), Vector2(0, 10)], [Vector2(-9, -5), Vector2(9, 5)],
				[Vector2(-9, 5), Vector2(9, -5)]]
		"wind":
			return [[Vector2(-10, -4), Vector2(3, -4), Vector2(7, -7), Vector2(4, -10)],
				[Vector2(-10, 1), Vector2(8, 1), Vector2(11, -2)],
				[Vector2(-7, 6), Vector2(3, 6), Vector2(6, 9)]]
		"lightning":
			return [[Vector2(2, -10), Vector2(-7, 1), Vector2(1, 1), Vector2(-2, 10), Vector2(8, -2), Vector2(1, -2), Vector2(2, -10)]]
		"rend": # three claw marks raked across
			return [[Vector2(-9, -9), Vector2(-6, -2), Vector2(-5, 9)], [Vector2(-3, -10), Vector2(0, -2), Vector2(1, 9)],
				[Vector2(3, -9), Vector2(6, -2), Vector2(7, 8)]]
		"bulwark": # a guard shield with a raised spine
			return [[Vector2(0, -10), Vector2(9, -6), Vector2(8, 3), Vector2(0, 10), Vector2(-8, 3), Vector2(-9, -6), Vector2(0, -10)],
				[Vector2(0, -6), Vector2(0, 6)], [Vector2(-4, -2), Vector2(4, -2)]]
		"breaker": # a rail lance punching through a crack
			return [[Vector2(-10, 9), Vector2(8, -9)], [Vector2(3, -10), Vector2(9, -10), Vector2(9, -4)],
				[Vector2(-7, -5), Vector2(-3, -3), Vector2(-5, 0), Vector2(-1, 2)], [Vector2(2, 4), Vector2(6, 3), Vector2(5, 7)]]
		"overdrive": # a vortex spiralling in
			return [[Vector2(9, 0), Vector2(6, 7), Vector2(-2, 9), Vector2(-8, 3), Vector2(-7, -5), Vector2(0, -8),
				Vector2(6, -4), Vector2(5, 2), Vector2(0, 4), Vector2(-3, 1), Vector2(-1, -2)]]
		"acid": # a flask, its liquid line and a drip
			return [[Vector2(-4, -10), Vector2(4, -10)],
				[Vector2(-2, -10), Vector2(-2, -4), Vector2(-8, 5), Vector2(-6, 8), Vector2(6, 8), Vector2(8, 5), Vector2(2, -4), Vector2(2, -10)],
				[Vector2(-6, 2), Vector2(6, 2)], [Vector2(0, 10), Vector2(0, 11)]]
		"flare": # a blinding burst: rays round a bright core
			return [[Vector2(0, -10), Vector2(0, -5)], [Vector2(0, 5), Vector2(0, 10)], [Vector2(-10, 0), Vector2(-5, 0)],
				[Vector2(5, 0), Vector2(10, 0)], [Vector2(-7, -7), Vector2(-4, -4)], [Vector2(4, 4), Vector2(7, 7)],
				[Vector2(-7, 7), Vector2(-4, 4)], [Vector2(4, -4), Vector2(7, -7)],
				[Vector2(0, -2), Vector2(2, 0), Vector2(0, 2), Vector2(-2, 0), Vector2(0, -2)]]
		"shrapnel": # shell splinters flying apart
			return [[Vector2(-9, -8), Vector2(-3, -6), Vector2(-6, -2), Vector2(-9, -8)],
				[Vector2(3, -9), Vector2(9, -5), Vector2(4, -4), Vector2(3, -9)],
				[Vector2(-9, 4), Vector2(-4, 3), Vector2(-6, 9), Vector2(-9, 4)],
				[Vector2(4, 3), Vector2(9, 6), Vector2(5, 9), Vector2(4, 3)],
				[Vector2(-1, -1), Vector2(1, -1), Vector2(0, 1), Vector2(-1, -1)]]
		"ward": # a warding sigil: a ring round a diamond
			var ring: Array = []
			for i in range(13):
				ring.append(Vector2.from_angle(TAU * float(i) / 12.0) * 9.0)
			return [ring, [Vector2(0, -5), Vector2(5, 0), Vector2(0, 5), Vector2(-5, 0), Vector2(0, -5)]]
	return []


static func draw_diamond(canvas: CanvasItem, center: Vector2, radius: float, fill: Color, border: Color = Color.TRANSPARENT) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0, -radius),
		center + Vector2(radius, 0),
		center + Vector2(0, radius),
		center + Vector2(-radius, 0),
	])
	canvas.draw_colored_polygon(pts, fill)
	if border.a > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		canvas.draw_polyline(loop, border, 1.0, true)


class GothicPanel extends PanelContainer:
	var padding_x: int = 28
	var padding_y: int = 24
	var accent_color: Color = Color.TRANSPARENT
	var corner_cut: float = 8.0
	var fill_color: Color = BG_OBSIDIAN

	func _init(pad_x: int = 28, pad_y: int = 24, accent: Color = Color.TRANSPARENT) -> void:
		padding_x = pad_x
		padding_y = pad_y
		accent_color = accent
		var box := StyleBoxEmpty.new()
		box.content_margin_left = padding_x
		box.content_margin_right = padding_x
		box.content_margin_top = padding_y
		box.content_margin_bottom = padding_y
		add_theme_stylebox_override("panel", box)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 24.0 or r.size.y < 24.0:
			return
		var outer := GothicUI.draw_chamfer_poly(r.grow(-1.0), corner_cut)
		draw_colored_polygon(outer, fill_color)

		# Subtle top interior sheen or state accent wash
		var wash_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.08) if accent_color.a > 0.0 else Color(GOLD_MID.r, GOLD_MID.g, GOLD_MID.b, 0.035)
		var wash_rect := Rect2(r.position + Vector2(corner_cut, 2.0), Vector2(r.size.x - corner_cut * 2.0, minf(90.0, r.size.y * 0.28)))
		draw_rect(wash_rect, wash_col)

		# Outer metallic border
		var outer_loop := outer.duplicate()
		outer_loop.append(outer[0])
		draw_polyline(outer_loop, GOLD_MID, 1.5, true)

		# Inset secondary hairline
		var inner_rect := r.grow(-6.0)
		var inner := GothicUI.draw_chamfer_poly(inner_rect, maxf(3.0, corner_cut - 3.0))
		var inner_loop := inner.duplicate()
		inner_loop.append(inner[0])
		draw_polyline(inner_loop, GOLD_HAIRLINE, 1.0, true)

		# 4 Corner Filigree Scrollwork
		var arm: float = minf(22.0, minf(r.size.x, r.size.y) * 0.14)
		var corners := [
			[Vector2(6, 6), Vector2(1, 0), Vector2(0, 1)],
			[Vector2(size.x - 6, 6), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(6, size.y - 6), Vector2(1, 0), Vector2(0, -1)],
			[Vector2(size.x - 6, size.y - 6), Vector2(-1, 0), Vector2(0, -1)],
		]
		for c in corners:
			var p: Vector2 = c[0]
			var dx: Vector2 = c[1]
			var dy: Vector2 = c[2]
			draw_line(p + dx * 3.0, p + dx * arm, GOLD_MID, 1.2, true)
			draw_line(p + dy * 3.0, p + dy * arm, GOLD_MID, 1.2, true)
			draw_line(p + dx * 3.0 + dy * 3.0, p + dx * (arm * 0.55) + dy * (arm * 0.55), GOLD_DIM, 1.0, true)
			GothicUI.draw_diamond(self, p + (dx + dy) * 3.5, 2.5, GOLD_MID)


class GothicButton extends Button:
	var variant: String = "standard" # "standard" | "primary_gold" | "primary_crimson" | "menu_gold" | "menu_crimson"
	var _hovered: bool = false
	var _pressed_state: bool = false

	func _init(caption: String = "", callback: Callable = Callable(), button_variant: String = "standard", use_display_font: bool = false) -> void:
		text = caption
		variant = button_variant
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(148, 46)
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		add_theme_font_override("font", GothicUI.display_tracked(2) if use_display_font else UI_FONT)
		add_theme_font_size_override("font_size", 18 if use_display_font else 16)
		# Keep native Button text transparent so _draw() paints crisp text ABOVE our custom polygon fill
		for ck in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ck, Color.TRANSPARENT)
		if callback.is_valid():
			pressed.connect(func() -> void:
				GothicUI.play_cue(self)
				callback.call()
			)
		mouse_entered.connect(func() -> void:
			_hovered = true
			if not disabled and focus_mode != Control.FOCUS_NONE:
				grab_focus()
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		button_down.connect(func() -> void:
			_pressed_state = true
			queue_redraw()
		)
		button_up.connect(func() -> void:
			_pressed_state = false
			queue_redraw()
		)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DISABLED or what == NOTIFICATION_ENABLED:
			mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if disabled else Control.CURSOR_POINTING_HAND
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 30.0 or r.size.y < 20.0:
			return
		var y_shift: float = 1.0 if _pressed_state else 0.0
		var body_rect := Rect2(r.position + Vector2(1.0, 1.0 + y_shift), r.size - Vector2(2.0, 2.0))
		var tip: float = clampf(body_rect.size.y * 0.36, 12.0, 20.0)
		var outer := GothicUI.draw_hex_button_poly(body_rect, tip)
		var inner := GothicUI.draw_hex_button_poly(body_rect.grow(-3.5), maxf(8.0, tip - 3.0))

		var focused: bool = has_focus()
		var top_col: Color = SURFACE_DARK
		var bot_col: Color = Color("#0D1018")
		var rim_col: Color = GOLD_DIM
		var inner_rim: Color = GOLD_HAIRLINE
		var is_crimson_menu: bool = variant == "menu_crimson"
		var is_crimson: bool = variant == "primary_crimson" or is_crimson_menu

		if disabled:
			top_col = Color("#111319")
			bot_col = Color("#0C0E13")
			rim_col = Color("#3A352C")
			inner_rim = Color("#26221C")
		elif focused:
			if is_crimson:
				top_col = CRIMSON_TOP
				bot_col = CRIMSON_BOT
				rim_col = Color("#E05A60") if is_crimson_menu else GOLD_BRIGHT
				inner_rim = Color("#C27E6D")
			else:
				top_col = BRONZE_TOP
				bot_col = BRONZE_BOT
				rim_col = GOLD_BRIGHT
				inner_rim = Color("#D9BA7B")
		elif _hovered:
			if is_crimson_menu:
				top_col = Color("#5E1E22")
				bot_col = Color("#3A1114")
				rim_col = Color("#C94F56")
				inner_rim = Color("#873439")
			else:
				top_col = SURFACE_HOVER
				bot_col = SURFACE_DARK
				rim_col = GOLD_MID
				inner_rim = GOLD_DIM
		elif variant == "primary_crimson":
			top_col = Color("#4D1A1E")
			bot_col = Color("#311013")
			rim_col = GOLD_MID
			inner_rim = GOLD_DIM
		elif variant == "primary_gold":
			top_col = Color("#574323")
			bot_col = Color("#362814")
			rim_col = GOLD_MID
			inner_rim = GOLD_DIM
		elif variant == "menu_gold":
			top_col = SURFACE_DARK
			bot_col = Color("#0D1018")
			rim_col = GOLD_MID
			inner_rim = GOLD_HAIRLINE
		elif variant == "menu_crimson":
			top_col = SURFACE_DARK
			bot_col = Color("#0D1018")
			rim_col = Color("#633538")
			inner_rim = Color("#3B2123")

		if _pressed_state and not disabled:
			top_col = top_col.darkened(0.22)
			bot_col = bot_col.darkened(0.22)

		var cols := PackedColorArray([top_col, top_col, top_col.lerp(bot_col, 0.5), bot_col, bot_col, top_col.lerp(bot_col, 0.5)])
		draw_polygon(outer, cols)

		var inner_loop := inner.duplicate()
		inner_loop.append(inner[0])
		draw_polyline(inner_loop, inner_rim, 1.0, true)

		var outer_loop := outer.duplicate()
		outer_loop.append(outer[0])
		draw_polyline(outer_loop, rim_col, 1.8 if focused else 1.3, true)

		# Side bracket ear accents on outer tips
		var ym: float = body_rect.position.y + body_rect.size.y * 0.5
		draw_line(Vector2(body_rect.position.x + 2.0, ym), Vector2(body_rect.position.x + tip * 0.45, ym - tip * 0.42), rim_col, 1.0, true)
		draw_line(Vector2(body_rect.position.x + 2.0, ym), Vector2(body_rect.position.x + tip * 0.45, ym + tip * 0.42), rim_col, 1.0, true)
		draw_line(Vector2(body_rect.end.x - 2.0, ym), Vector2(body_rect.end.x - tip * 0.45, ym - tip * 0.42), rim_col, 1.0, true)
		draw_line(Vector2(body_rect.end.x - 2.0, ym), Vector2(body_rect.end.x - tip * 0.45, ym + tip * 0.42), rim_col, 1.0, true)

		# Left lock glyph when disabled, or diamond focus reticle when focused (R-32 / R-39)
		if disabled:
			var lp := Vector2(body_rect.position.x + tip + 10.0, ym + 1.0)
			draw_arc(lp + Vector2(0, -3.5), 3.2, PI, TAU, 10, INK_LOCKED, 1.3, true)
			draw_rect(Rect2(lp + Vector2(-4.5, -2.5), Vector2(9.0, 7.0)), Color("#1A1D24"), true)
			draw_rect(Rect2(lp + Vector2(-4.5, -2.5), Vector2(9.0, 7.0)), INK_LOCKED, false, 1.1)
		elif focused:
			var gem_fill := Color("#FF8A8E") if is_crimson_menu else GOLD_BRIGHT
			var gem_rim := Color("#4A1418") if is_crimson_menu else Color("#33230F")
			GothicUI.draw_diamond(self, Vector2(body_rect.position.x + tip + 9.0, ym), 4.0, gem_fill, gem_rim)

		# Render crisp carved button text on top of the polygon fill
		var text_col := INK_LOCKED if disabled else (Color("#FFF8E8") if focused else (Color("#FFF2D8") if _hovered else INK_PRIMARY))
		var fnt := get_theme_font("font")
		var fsz := get_theme_font_size("font_size")
		var ascent := fnt.get_ascent(fsz)
		var descent := fnt.get_descent(fsz)
		var text_y := ym + (ascent - descent) * 0.5
		GothicUI.draw_crisp_text(self, fnt, Vector2(0.0, text_y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsz, text_col, 2, Vector2(0.0, 1.5))


class GothicDivider extends Control:
	var mode: String = "diamond" # "diamond" | "winged" | "plain"
	var line_color: Color = GOLD_DIM

	func _init(divider_mode: String = "diamond", min_height: float = 16.0) -> void:
		mode = divider_mode
		custom_minimum_size = Vector2(0, min_height)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cy: float = size.y * 0.5
		var cx: float = size.x * 0.5
		if mode == "plain":
			draw_line(Vector2(0, cy), Vector2(size.x, cy), GOLD_HAIRLINE, 1.0, true)
			return

		var gap: float = 16.0 if mode == "diamond" else 22.0
		draw_line(Vector2(0, cy), Vector2(cx - gap, cy), line_color, 1.0, true)
		draw_line(Vector2(cx + gap, cy), Vector2(size.x, cy), line_color, 1.0, true)
		GothicUI.draw_diamond(self, Vector2(cx, cy), 4.5, GOLD_MID, GOLD_HAIRLINE)
		GothicUI.draw_diamond(self, Vector2(cx, cy), 1.8, GOLD_BRIGHT)
		if mode == "winged":
			draw_polyline(PackedVector2Array([
				Vector2(cx - gap - 18.0, cy),
				Vector2(cx - gap - 8.0, cy - 3.5),
				Vector2(cx - gap, cy),
				Vector2(cx - gap - 8.0, cy + 3.5),
			]), GOLD_MID, 1.1, true)
			draw_polyline(PackedVector2Array([
				Vector2(cx + gap + 18.0, cy),
				Vector2(cx + gap + 8.0, cy - 3.5),
				Vector2(cx + gap, cy),
				Vector2(cx + gap + 8.0, cy + 3.5),
			]), GOLD_MID, 1.1, true)


class GothicCrest extends Control:
	var kind: String = "victory" # "victory" | "game_over" | "frey" | "kyle" | "shirou" | "world_1" | "world_2" | "world_3"
	var locked: bool = false

	func _init(crest_kind: String = "victory", min_size: Vector2 = Vector2(64, 64), is_locked: bool = false) -> void:
		kind = crest_kind
		locked = is_locked
		custom_minimum_size = min_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_state(crest_kind: String, is_locked: bool) -> void:
		kind = crest_kind
		locked = is_locked
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var s: float = minf(size.x, size.y) * 0.42
		var gold := Color("#6E7178") if locked else GOLD_MID
		var bright := Color("#8B8E96") if locked else GOLD_BRIGHT
		var accent := Color("#5A5D66") if locked else Color("#5FA8F5")

		match kind:
			"victory":
				# Radiant winged dawnblade crest with outstretched horizontal wings
				for dir in [-1.0, 1.0]:
					draw_polyline(PackedVector2Array([
						c + Vector2(dir * s * 0.25, -s * 0.05),
						c + Vector2(dir * s * 1.15, -s * 0.35),
						c + Vector2(dir * s * 0.85, -s * 0.02),
						c + Vector2(dir * s * 1.0, s * 0.15),
						c + Vector2(dir * s * 0.35, s * 0.22),
					]), gold, 1.8, true)
					draw_line(c + Vector2(dir * s * 0.4, 0), c + Vector2(dir * s * 2.2, 0), GOLD_DIM, 1.1, true)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-s * 0.42, -s * 0.38),
					c + Vector2(0, -s * 0.62),
					c + Vector2(s * 0.42, -s * 0.38),
					c + Vector2(s * 0.34, s * 0.25),
					c + Vector2(0, s * 0.58),
					c + Vector2(-s * 0.34, s * 0.25),
				]), Color("#1A1E29"))
				draw_polyline(PackedVector2Array([
					c + Vector2(0, -s * 0.85),
					c + Vector2(0, s * 0.72),
				]), bright, 2.4, true)
				draw_line(c + Vector2(-s * 0.36, -s * 0.22), c + Vector2(s * 0.36, -s * 0.22), bright, 2.0, true)
			"game_over":
				# Thorned eclipse shield & broken/crossed blade
				var shield := PackedVector2Array([
					c + Vector2(-s * 0.52, -s * 0.48),
					c + Vector2(0, -s * 0.66),
					c + Vector2(s * 0.52, -s * 0.48),
					c + Vector2(s * 0.42, s * 0.28),
					c + Vector2(0, s * 0.68),
					c + Vector2(-s * 0.42, s * 0.28),
				])
				draw_colored_polygon(shield, Color("#18151C"))
				var loop := shield.duplicate()
				loop.append(shield[0])
				draw_polyline(loop, gold, 1.8, true)
				draw_line(c + Vector2(0, -s * 0.86), c + Vector2(0, s * 0.84), bright, 2.4, true)
				draw_line(c + Vector2(-s * 0.40, -s * 0.25), c + Vector2(s * 0.40, -s * 0.25), gold, 1.8, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-s * 0.75, -s * 0.15),
					c + Vector2(-s * 0.50, -s * 0.32),
					c + Vector2(-s * 0.68, s * 0.12),
				]), gold, 1.4, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(s * 0.75, -s * 0.15),
					c + Vector2(s * 0.50, -s * 0.32),
					c + Vector2(s * 0.68, s * 0.12),
				]), gold, 1.4, true)
			"frey":
				# Winged sword shield
				var sh := PackedVector2Array([
					c + Vector2(-s * 0.48, -s * 0.42), c + Vector2(0, -s * 0.58), c + Vector2(s * 0.48, -s * 0.42),
					c + Vector2(s * 0.36, s * 0.28), c + Vector2(0, s * 0.62), c + Vector2(-s * 0.36, s * 0.28),
				])
				draw_colored_polygon(sh, Color("#171C28"))
				var sloop := sh.duplicate()
				sloop.append(sh[0])
				draw_polyline(sloop, gold, 1.6, true)
				draw_line(c + Vector2(0, -s * 0.78), c + Vector2(0, s * 0.72), bright, 2.2, true)
				draw_line(c + Vector2(-s * 0.32, -s * 0.16), c + Vector2(s * 0.32, -s * 0.16), bright, 1.8, true)
			"kyle":
				# Azure gauntlet / spectral hand flame
				draw_circle(c, s * 0.72, Color(accent.r, accent.g, accent.b, 0.14 if not locked else 0.06))
				draw_arc(c, s * 0.72, 0.0, TAU, 24, accent if not locked else gold, 1.4, true)
				for idx in [-2, -1, 0, 1, 2]:
					var fx: float = float(idx) * s * 0.18
					var fy: float = -s * (0.58 - absf(float(idx)) * 0.12)
					draw_line(c + Vector2(fx * 0.6, s * 0.28), c + Vector2(fx, fy), accent if not locked else bright, 2.2, true)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-s * 0.32, 0), c + Vector2(s * 0.32, 0),
					c + Vector2(s * 0.24, s * 0.44), c + Vector2(-s * 0.24, s * 0.44),
				]), accent if not locked else gold)
			"shirou":
				# Golden sanctuary lantern with wings
				var lantern_col := bright if not locked else gold
				for dir in [-1.0, 1.0]:
					draw_polyline(PackedVector2Array([
						c + Vector2(dir * s * 0.24, -s * 0.12),
						c + Vector2(dir * s * 0.85, -s * 0.35),
						c + Vector2(dir * s * 0.72, s * 0.08),
						c + Vector2(dir * s * 0.24, s * 0.18),
					]), gold, 1.4, true)
				draw_rect(Rect2(c - Vector2(s * 0.24, s * 0.38), Vector2(s * 0.48, s * 0.72)), Color("#252014"), true)
				draw_rect(Rect2(c - Vector2(s * 0.24, s * 0.38), Vector2(s * 0.48, s * 0.72)), lantern_col, false, 1.5)
				draw_circle(c, s * 0.14, lantern_col)
			"world_1":
				# Crimson Eclipse Sun
				var crim := Color("#B83B44") if not locked else gold
				draw_circle(c, s * 0.42, Color("#130C10"))
				draw_arc(c, s * 0.42, 0.0, TAU, 24, crim, 2.2, true)
				for i in 8:
					var ang := float(i) * TAU / 8.0
					draw_line(c + Vector2.from_angle(ang) * (s * 0.46), c + Vector2.from_angle(ang) * (s * 0.76), crim, 1.6, true)
			"world_2":
				# Light in the Fog (Seraphim beacon)
				var glow_c := Color("#EAD08B") if not locked else gold
				draw_circle(c, s * 0.56, Color(glow_c.r, glow_c.g, glow_c.b, 0.16))
				GothicUI.draw_diamond(self, c, s * 0.34, glow_c, bright)
				for dir in [-1.0, 1.0]:
					draw_polyline(PackedVector2Array([
						c + Vector2(dir * s * 0.26, 0),
						c + Vector2(dir * s * 0.82, -s * 0.38),
						c + Vector2(dir * s * 0.65, s * 0.22),
					]), gold, 1.5, true)
			_:
				# Abyssal Flame ("world_3")
				var flame := Color("#9AA3B5") if locked else Color("#D4B87C")
				draw_arc(c, s * 0.58, 0.0, TAU, 24, Color("#4D5361"), 1.2, true)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0, -s * 0.68), c + Vector2(s * 0.38, s * 0.08),
					c + Vector2(0, s * 0.55), c + Vector2(-s * 0.38, s * 0.08),
				]), flame)

		if locked:
			# Crisp padlock overlay in bottom-right corner
			var lp := c + Vector2(s * 0.48, s * 0.46)
			draw_arc(lp + Vector2(0, -4.5), 4.0, PI, TAU, 12, Color("#B4B8C2"), 1.5, true)
			draw_rect(Rect2(lp + Vector2(-5.5, -3.5), Vector2(11, 9)), Color("#252932"), true)
			draw_rect(Rect2(lp + Vector2(-5.5, -3.5), Vector2(11, 9)), Color("#9AA0AD"), false, 1.2)


class GothicSliderRow extends Control:
	signal value_changed(new_value: float)

	var label_text: String = ""
	var value: float = 0.85
	var step: float = 0.05
	var _dragging: bool = false
	var _hovered: bool = false

	func _init(title: String = "", initial: float = 0.85) -> void:
		label_text = title
		value = clampf(initial, 0.0, 1.0)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(0, 38)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_entered.connect(func() -> void:
			_hovered = true
			grab_focus()
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _track_rect() -> Rect2:
		var track_left: float = maxf(142.0, size.x * 0.42)
		var track_right: float = size.x - 52.0
		return Rect2(track_left, size.y * 0.5 - 3.5, maxf(60.0, track_right - track_left), 7.0)

	func _set_from_mouse(x_pos: float) -> void:
		var tr := _track_rect()
		var ratio: float = clampf((x_pos - tr.position.x) / maxf(1.0, tr.size.x), 0.0, 1.0)
		var snapped: float = snappedf(ratio, step)
		if not is_equal_approx(snapped, value):
			value = clampf(snapped, 0.0, 1.0)
			value_changed.emit(value)
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_dragging = true
				grab_focus()
				_set_from_mouse(event.position.x)
			else:
				_dragging = false
			accept_event()
		elif event is InputEventMouseMotion and _dragging:
			_set_from_mouse(event.position.x)
			accept_event()
		elif event is InputEventKey and event.pressed:
			if event.is_action("ui_left") or event.keycode == KEY_LEFT or event.keycode == KEY_A:
				value = clampf(snappedf(value - step, step), 0.0, 1.0)
				value_changed.emit(value)
				GothicUI.play_cue(self)
				queue_redraw()
				accept_event()
			elif event.is_action("ui_right") or event.keycode == KEY_RIGHT or event.keycode == KEY_D:
				value = clampf(snappedf(value + step, step), 0.0, 1.0)
				value_changed.emit(value)
				GothicUI.play_cue(self)
				queue_redraw()
				accept_event()

	func _draw() -> void:
		var focused: bool = has_focus()
		var cy: float = size.y * 0.5
		if focused:
			GothicUI.draw_diamond(self, Vector2(8.0, cy), 4.0, GOLD_BRIGHT)
		var lbl_col: Color = GOLD_BRIGHT if focused else (INK_PRIMARY if _hovered else INK_SECONDARY)
		draw_string(UI_FONT, Vector2(22.0, cy + 5.5), label_text, HORIZONTAL_ALIGNMENT_LEFT, 130.0, 15, lbl_col)

		var tr := _track_rect()
		draw_rect(tr, Color("#0A0D13"))
		draw_rect(tr, GOLD_DIM if focused else GOLD_HAIRLINE, false, 1.0)
		var fill_w: float = tr.size.x * value
		if fill_w > 1.0:
			var fill_r := Rect2(tr.position + Vector2(1, 1), Vector2(maxf(0.0, fill_w - 2.0), tr.size.y - 2.0))
			draw_rect(fill_r, GOLD_MID if focused else Color("#9C8253"))

		# Metallic Thumb
		var tx: float = tr.position.x + fill_w
		var thumb := Rect2(tx - 4.5, cy - 8.5, 9.0, 17.0)
		draw_rect(thumb, GOLD_BRIGHT if focused else GOLD_MID)
		draw_rect(thumb, Color("#332713"), false, 1.2)

		var pct: String = "%d%%" % roundi(value * 100.0)
		draw_string(UI_FONT, Vector2(size.x - 46.0, cy + 5.5), pct, HORIZONTAL_ALIGNMENT_RIGHT, 44.0, 15, INK_PRIMARY if focused else INK_SECONDARY)


class GothicStepperRow extends Control:
	signal option_changed(index: int, option_text: String)

	var label_text: String = ""
	var options: Array[String] = []
	var selected_index: int = 0
	var _hovered: bool = false

	func _init(title: String = "", opts: Array[String] = [], initial_idx: int = 0) -> void:
		label_text = title
		options = opts.duplicate()
		selected_index = clampi(initial_idx, 0, maxi(0, options.size() - 1))
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(0, 38)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_entered.connect(func() -> void:
			_hovered = true
			grab_focus()
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _step(delta_idx: int) -> void:
		if options.is_empty():
			return
		selected_index = posmod(selected_index + delta_idx, options.size())
		GothicUI.play_cue(self)
		option_changed.emit(selected_index, options[selected_index])
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			grab_focus()
			var right_zone_start: float = maxf(160.0, size.x * 0.50)
			if event.position.x >= right_zone_start and event.position.x < right_zone_start + 36.0:
				_step(-1)
			else:
				_step(1)
			accept_event()
		elif event is InputEventKey and event.pressed:
			if event.is_action("ui_left") or event.keycode == KEY_LEFT or event.keycode == KEY_A:
				_step(-1)
				accept_event()
			elif event.is_action("ui_right") or event.keycode == KEY_RIGHT or event.keycode == KEY_D or event.is_action("ui_accept"):
				_step(1)
				accept_event()

	func _draw() -> void:
		var focused: bool = has_focus()
		var cy: float = size.y * 0.5
		if focused:
			GothicUI.draw_diamond(self, Vector2(8.0, cy), 4.0, GOLD_BRIGHT)
		var lbl_col: Color = GOLD_BRIGHT if focused else (INK_PRIMARY if _hovered else INK_SECONDARY)
		draw_string(UI_FONT, Vector2(22.0, cy + 5.5), label_text, HORIZONTAL_ALIGNMENT_LEFT, 160.0, 15, lbl_col)

		var zone_w: float = 152.0
		var zx: float = size.x - zone_w
		var chevron_col: Color = GOLD_BRIGHT if focused else GOLD_MID
		draw_string(UI_FONT, Vector2(zx, cy + 5.5), "<", HORIZONTAL_ALIGNMENT_LEFT, 20.0, 15, chevron_col)
		var val_text: String = options[selected_index] if not options.is_empty() else ""
		draw_string(UI_FONT, Vector2(zx + 16.0, cy + 5.5), val_text, HORIZONTAL_ALIGNMENT_CENTER, zone_w - 32.0, 14, INK_PRIMARY if focused else INK_SECONDARY)
		draw_string(UI_FONT, Vector2(size.x - 20.0, cy + 5.5), ">", HORIZONTAL_ALIGNMENT_RIGHT, 20.0, 15, chevron_col)


class GothicSectionHeader extends Control:
	var title_text: String = ""
	var line_color: Color = GOLD_DIM

	func _init(heading: String = "", accent: Color = GOLD_DIM) -> void:
		title_text = heading
		line_color = accent
		custom_minimum_size = Vector2(0, 24)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_title(heading: String, accent: Color = GOLD_DIM) -> void:
		title_text = heading
		line_color = accent
		queue_redraw()

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.5
		var fsz: int = 15
		var fnt := GothicUI.display_tracked(2)
		var text_sz := fnt.get_string_size(title_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
		var half_w: float = text_sz.x * 0.5 + 14.0
		var left_end: float = maxf(6.0, cx - half_w)
		var right_start: float = minf(size.x - 6.0, cx + half_w)

		if left_end > 8.0:
			draw_line(Vector2(0.0, cy), Vector2(left_end - 6.0, cy), line_color, 1.0, true)
			GothicUI.draw_diamond(self, Vector2(left_end, cy), 3.0, GOLD_MID, GOLD_HAIRLINE)
		if right_start < size.x - 8.0:
			GothicUI.draw_diamond(self, Vector2(right_start, cy), 3.0, GOLD_MID, GOLD_HAIRLINE)
			draw_line(Vector2(right_start + 6.0, cy), Vector2(size.x, cy), line_color, 1.0, true)

		var ascent := fnt.get_ascent(fsz)
		var descent := fnt.get_descent(fsz)
		GothicUI.draw_crisp_text(self, fnt, Vector2(0.0, cy + (ascent - descent) * 0.5), title_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsz, GOLD_BRIGHT, 2, Vector2(0.0, 1.2))


class GothicLoadoutTitle extends Control:
	var title_text: String = "CHOOSE YOUR LOADOUT"
	var subtitle_text: String = "STANDARD  ·  15:00"
	var is_endless: bool = false

	func _init(endless_mode: bool = false) -> void:
		is_endless = endless_mode
		subtitle_text = "ENDLESS  ·  ABYSS" if endless_mode else "STANDARD  ·  15:00"
		custom_minimum_size = Vector2(0, 64)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_mode(endless_mode: bool) -> void:
		is_endless = endless_mode
		subtitle_text = "ENDLESS  ·  ABYSS" if endless_mode else "STANDARD  ·  15:00"
		queue_redraw()

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var title_fsz: int = 29
		var sub_fsz: int = 14
		var title_fnt := GothicUI.display_tracked(2)
		var sub_fnt := GothicUI.display_tracked(2, 600)
		var title_col := Color("#F4DDA8")
		var sub_col := Color("#F0A59E") if is_endless else INK_PRIMARY
		var accent := Color("#C95157") if is_endless else GOLD_MID

		# Subtle top crest flourish
		draw_line(Vector2(cx - 120.0, 4.0), Vector2(cx - 14.0, 4.0), GOLD_DIM, 1.0, true)
		draw_line(Vector2(cx + 14.0, 4.0), Vector2(cx + 120.0, 4.0), GOLD_DIM, 1.0, true)
		GothicUI.draw_diamond(self, Vector2(cx, 4.0), 3.4, accent, GOLD_HAIRLINE)

		GothicUI.draw_crisp_text(self, title_fnt, Vector2(0.0, 34.0), title_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, title_fsz, title_col, 3, Vector2(0.0, 2.0))

		var sub_sz := sub_fnt.get_string_size(subtitle_text, HORIZONTAL_ALIGNMENT_CENTER, -1, sub_fsz)
		var half_sub: float = sub_sz.x * 0.5 + 14.0
		var sy: float = 53.0
		if cx - half_sub > 18.0:
			draw_line(Vector2(cx - half_sub - 44.0, sy), Vector2(cx - half_sub, sy), accent, 1.1, true)
			draw_polyline(PackedVector2Array([
				Vector2(cx - half_sub - 14.0, sy),
				Vector2(cx - half_sub - 7.0, sy - 3.0),
				Vector2(cx - half_sub, sy),
			]), accent, 1.0, true)
		if cx + half_sub < size.x - 18.0:
			draw_line(Vector2(cx + half_sub, sy), Vector2(cx + half_sub + 44.0, sy), accent, 1.1, true)
			draw_polyline(PackedVector2Array([
				Vector2(cx + half_sub + 14.0, sy),
				Vector2(cx + half_sub + 7.0, sy - 3.0),
				Vector2(cx + half_sub, sy),
			]), accent, 1.0, true)
		GothicUI.draw_crisp_text(self, sub_fnt, Vector2(0.0, sy + 5.0), subtitle_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, sub_fsz, sub_col, 2, Vector2(0.0, 1.2))


class GothicWeaponEmblem extends Control:
	var weapon_id: String = ""
	var accent: Color = GOLD_MID
	var selected: bool = false

	func _init(wid: String = "", col: Color = GOLD_MID) -> void:
		weapon_id = wid
		accent = col
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func configure(wid: String, col: Color, is_sel: bool) -> void:
		weapon_id = wid
		accent = col
		selected = is_sel
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var s: float = minf(size.x, size.y) * 0.34
		if s < 6.0:
			return
		var steel := Color("#E2E6EE") if selected else Color("#BCC3CF")
		var edge := Color("#FFFFFF") if selected else Color("#DCE2EC")
		var bronze := GOLD_BRIGHT if selected else GOLD_MID
		var wood := Color("#8A5C38")
		var glow := Color(accent.r, accent.g, accent.b, 0.36 if selected else 0.16)
		var glint := accent.lightened(0.35) if selected else accent

		match weapon_id:
			"sword_dawnblade":
				draw_circle(c, s * 0.72, glow)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(s * 0.72, -s * 0.72),
					c + Vector2(s * 0.58, -s * 0.32),
					c + Vector2(-s * 0.22, s * 0.42),
					c + Vector2(-s * 0.42, s * 0.22),
					c + Vector2(s * 0.32, -s * 0.58),
				]), steel)
				draw_line(c + Vector2(s * 0.68, -s * 0.68), c + Vector2(-s * 0.30, s * 0.30), edge, 1.5, true)
				draw_line(c + Vector2(-s * 0.52, -s * 0.04), c + Vector2(s * 0.04, s * 0.52), bronze, 3.2, true)
				draw_line(c + Vector2(-s * 0.32, s * 0.32), c + Vector2(-s * 0.65, s * 0.65), wood, 3.0, true)
				GothicUI.draw_diamond(self, c + Vector2(-s * 0.70, s * 0.70), 3.2, glint, bronze)
			"sword_cinderfang":
				draw_circle(c, s * 0.74, glow)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(s * 0.74, -s * 0.68),
					c + Vector2(s * 0.64, -s * 0.22),
					c + Vector2(s * 0.18, s * 0.18),
					c + Vector2(-s * 0.14, s * 0.44),
					c + Vector2(-s * 0.40, s * 0.20),
					c + Vector2(s * 0.02, -s * 0.28),
					c + Vector2(s * 0.38, -s * 0.56),
				]), Color("#D8B8A8").lerp(glint, 0.35))
				draw_line(c + Vector2(s * 0.70, -s * 0.64), c + Vector2(-s * 0.26, s * 0.32), glint, 1.8, true)
				draw_line(c + Vector2(-s * 0.50, -s * 0.02), c + Vector2(s * 0.04, s * 0.52), Color("#5E3D28"), 3.4, true)
				draw_line(c + Vector2(-s * 0.30, s * 0.30), c + Vector2(-s * 0.66, s * 0.66), wood, 3.2, true)
			"sword_veilrapier":
				draw_circle(c, s * 0.66, glow)
				draw_line(c + Vector2(s * 0.78, -s * 0.78), c + Vector2(-s * 0.36, s * 0.36), edge, 2.2, true)
				draw_arc(c + Vector2(-s * 0.30, s * 0.30), s * 0.28, -PI * 0.25, PI * 0.75, 14, bronze, 2.0, true)
				draw_line(c + Vector2(-s * 0.52, s * 0.06), c + Vector2(-s * 0.06, s * 0.52), bronze, 2.2, true)
				draw_line(c + Vector2(-s * 0.36, s * 0.36), c + Vector2(-s * 0.68, s * 0.68), glint, 2.8, true)
			"bow_galerecurve":
				draw_circle(c, s * 0.66, glow)
				var bow_pts := PackedVector2Array([
					c + Vector2(-s * 0.42, -s * 0.78),
					c + Vector2(-s * 0.18, -s * 0.52),
					c + Vector2(s * 0.26, -s * 0.22),
					c + Vector2(s * 0.34, 0.0),
					c + Vector2(s * 0.26, s * 0.22),
					c + Vector2(-s * 0.18, s * 0.52),
					c + Vector2(-s * 0.42, s * 0.78),
				])
				draw_polyline(bow_pts, bronze, 3.0, true)
				draw_line(bow_pts[0], bow_pts[bow_pts.size() - 1], Color("#D5CFC2"), 1.1, true)
				draw_line(c + Vector2(-s * 0.48, 0.0), c + Vector2(s * 0.68, 0.0), glint, 1.8, true)
				draw_polyline(PackedVector2Array([c + Vector2(s * 0.48, -s * 0.16), c + Vector2(s * 0.72, 0.0), c + Vector2(s * 0.48, s * 0.16)]), glint, 1.8, true)
			"bow_obsidianwarbow":
				draw_circle(c, s * 0.68, glow)
				var wbow := PackedVector2Array([
					c + Vector2(-s * 0.32, -s * 0.80),
					c + Vector2(s * 0.22, -s * 0.42),
					c + Vector2(s * 0.38, 0.0),
					c + Vector2(s * 0.22, s * 0.42),
					c + Vector2(-s * 0.32, s * 0.80),
				])
				draw_polyline(wbow, Color("#4D495C"), 4.2, true)
				draw_polyline(wbow, glint, 1.5, true)
				draw_line(wbow[0], wbow[4], Color("#CFC9DC"), 1.2, true)
				draw_line(c + Vector2(-s * 0.44, s * 0.26), c + Vector2(s * 0.72, -s * 0.38), steel, 2.2, true)
			"bow_splitbow":
				draw_circle(c, s * 0.68, glow)
				draw_arc(c + Vector2(-s * 0.15, 0.0), s * 0.72, -PI * 0.42, PI * 0.42, 16, bronze, 2.8, true)
				draw_line(c + Vector2(s * 0.05, -s * 0.68), c + Vector2(s * 0.05, s * 0.68), Color("#D5CFC2"), 1.1, true)
				for ang in [-0.28, 0.0, 0.28]:
					var dir := Vector2.from_angle(ang)
					draw_line(c - dir * (s * 0.18), c + dir * (s * 0.72), glint, 1.6, true)
			"aura_nocturneclaw":
				draw_circle(c, s * 0.74, glow)
				for idx in [-1, 0, 1]:
					var off := float(idx) * s * 0.28
					draw_polyline(PackedVector2Array([
						c + Vector2(-s * 0.56, s * 0.48 + off * 0.4),
						c + Vector2(s * 0.05, off * 0.55 - s * 0.12),
						c + Vector2(s * 0.68, off - s * 0.42),
					]), glint, 2.4, true)
			"aura_greatsword":
				draw_circle(c, s * 0.76, glow)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(s * 0.76, -s * 0.76),
					c + Vector2(s * 0.66, -s * 0.24),
					c + Vector2(-s * 0.12, s * 0.52),
					c + Vector2(-s * 0.52, s * 0.12),
					c + Vector2(s * 0.24, -s * 0.66),
				]), glint.lerp(steel, 0.45))
				draw_line(c + Vector2(-s * 0.60, -s * 0.10), c + Vector2(s * 0.10, s * 0.60), bronze, 4.0, true)
				draw_line(c + Vector2(-s * 0.34, s * 0.34), c + Vector2(-s * 0.72, s * 0.72), wood, 3.4, true)
			"aura_phantompalm":
				draw_circle(c, s * 0.78, glow)
				draw_arc(c, s * 0.66, 0.0, TAU, 24, glint, 1.8, true)
				draw_arc(c, s * 0.38, 0.0, TAU, 18, edge, 1.6, true)
				GothicUI.draw_diamond(self, c, s * 0.22, glint, edge)
			"proj_riftgrasp":
				draw_circle(c, s * 0.72, glow)
				draw_arc(c, s * 0.56, PI * 0.2, PI * 1.4, 16, glint, 2.6, true)
				draw_arc(c, s * 0.56, -PI * 0.8, PI * 0.1, 16, edge, 2.2, true)
				GothicUI.draw_diamond(self, c, s * 0.18, glint)
			"proj_veillash":
				draw_circle(c, s * 0.70, glow)
				draw_arc(c + Vector2(-s * 0.16, -s * 0.12), s * 0.54, -PI * 0.35, PI * 0.55, 16, glint, 2.6, true)
				draw_arc(c + Vector2(s * 0.16, s * 0.14), s * 0.54, PI * 0.65, PI * 1.55, 16, edge, 2.2, true)
			"proj_soullance":
				draw_circle(c, s * 0.70, glow)
				draw_line(c + Vector2(-s * 0.72, s * 0.72), c + Vector2(s * 0.72, -s * 0.72), glint, 2.6, true)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(s * 0.78, -s * 0.78),
					c + Vector2(s * 0.44, -s * 0.14),
					c + Vector2(s * 0.14, -s * 0.44),
				]), edge)
			"spear_vanguardpike":
				draw_circle(c, s * 0.66, glow)
				draw_line(c + Vector2(-s * 0.72, s * 0.72), c + Vector2(s * 0.38, -s * 0.38), wood, 2.6, true)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(s * 0.78, -s * 0.78),
					c + Vector2(s * 0.46, -s * 0.24),
					c + Vector2(s * 0.24, -s * 0.46),
				]), steel)
				draw_line(c + Vector2(s * 0.20, -s * 0.42), c + Vector2(s * 0.42, -s * 0.20), glint, 2.2, true)
			"spear_halberd":
				draw_circle(c, s * 0.72, glow)
				draw_line(c + Vector2(-s * 0.72, s * 0.72), c + Vector2(s * 0.58, -s * 0.58), wood, 2.8, true)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(s * 0.76, -s * 0.76),
					c + Vector2(s * 0.50, -s * 0.30),
					c + Vector2(s * 0.30, -s * 0.50),
				]), steel)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(s * 0.38, -s * 0.38),
					c + Vector2(s * 0.68, -s * 0.04),
					c + Vector2(s * 0.28, s * 0.18),
					c + Vector2(s * 0.12, -s * 0.12),
				]), glint.lerp(steel, 0.55))
			"spear_javelin":
				draw_circle(c, s * 0.66, glow)
				draw_line(c + Vector2(-s * 0.70, s * 0.70), c + Vector2(s * 0.44, -s * 0.44), wood, 2.2, true)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(s * 0.78, -s * 0.78),
					c + Vector2(s * 0.44, -s * 0.16),
					c + Vector2(s * 0.32, -s * 0.32),
					c + Vector2(s * 0.16, -s * 0.44),
				]), glint)
			"kit_volatileflask":
				draw_circle(c + Vector2(0, s * 0.12), s * 0.66, glow)
				draw_rect(Rect2(c + Vector2(-s * 0.16, -s * 0.66), Vector2(s * 0.32, s * 0.30)), Color("#252B36"), true)
				draw_rect(Rect2(c + Vector2(-s * 0.22, -s * 0.72), Vector2(s * 0.44, s * 0.12)), bronze, true)
				draw_circle(c + Vector2(0, s * 0.16), s * 0.48, Color("#19202B"))
				draw_arc(c + Vector2(0, s * 0.16), s * 0.48, 0.1, PI - 0.1, 18, glint, 6.0, true)
				draw_arc(c + Vector2(0, s * 0.16), s * 0.48, 0.0, TAU, 24, steel, 1.8, true)
			"kit_aegisbuckler":
				draw_circle(c, s * 0.72, glow)
				draw_circle(c, s * 0.62, Color("#242B38"))
				draw_arc(c, s * 0.62, 0.0, TAU, 24, bronze, 3.0, true)
				draw_arc(c, s * 0.42, 0.0, TAU, 20, steel, 1.4, true)
				GothicUI.draw_diamond(self, c, s * 0.22, glint, bronze)
			"kit_wardscroll":
				draw_circle(c, s * 0.70, glow)
				draw_rect(Rect2(c + Vector2(-s * 0.42, -s * 0.56), Vector2(s * 0.84, s * 1.12)), Color("#D8CEB8"), true)
				draw_rect(Rect2(c + Vector2(-s * 0.42, -s * 0.56), Vector2(s * 0.84, s * 1.12)), bronze, false, 1.6)
				draw_rect(Rect2(c + Vector2(-s * 0.52, -s * 0.62), Vector2(s * 1.04, s * 0.16)), wood, true)
				draw_rect(Rect2(c + Vector2(-s * 0.52, s * 0.46), Vector2(s * 1.04, s * 0.16)), wood, true)
				draw_arc(c, s * 0.24, 0.0, TAU, 18, glint, 1.6, true)
				GothicUI.draw_diamond(self, c, s * 0.12, glint)
			_:
				GothicUI.draw_diamond(self, c, s * 0.46, glint, edge)


class GothicLoadoutTile extends Button:
	var card_kind: String = "weapon" # "portrait" | "weapon"
	var tile_label: String = ""
	var is_selected: bool = false
	var is_endless: bool = false
	var portrait_texture: Texture2D
	var _hovered: bool = false
	var _emblem: GothicWeaponEmblem

	func _init(kind: String = "weapon", caption: String = "", callback: Callable = Callable()) -> void:
		card_kind = kind
		tile_label = caption
		texture_filter = Control.TEXTURE_FILTER_LINEAR
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for ck in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ck, Color.TRANSPARENT)

		if card_kind == "portrait":
			custom_minimum_size = Vector2(104, 128)
		else:
			custom_minimum_size = Vector2(90, 72)
			_emblem = GothicWeaponEmblem.new()
			add_child(_emblem)

		if callback.is_valid():
			pressed.connect(func() -> void:
				GothicUI.play_cue(self)
				callback.call()
			)
		mouse_entered.connect(func() -> void:
			_hovered = true
			if not disabled and focus_mode != Control.FOCUS_NONE:
				grab_focus()
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func set_portrait(tex: Texture2D, caption: String) -> void:
		portrait_texture = tex
		tile_label = caption
		queue_redraw()

	func set_weapon(wid: String, accent: Color, caption: String) -> void:
		tile_label = caption
		if _emblem:
			_emblem.configure(wid, accent, is_selected)
		queue_redraw()

	func set_selected_state(selected_flag: bool, endless_flag: bool) -> void:
		is_selected = selected_flag
		is_endless = endless_flag
		if _emblem:
			_emblem.selected = is_selected
			_emblem.queue_redraw()
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 24.0 or r.size.y < 24.0:
			return
		var focused: bool = has_focus()
		var body := r.grow(-2.0)
		var cut: float = 6.0 if card_kind == "portrait" else 5.0
		var outer := GothicUI.draw_chamfer_poly(body, cut)
		var inner := GothicUI.draw_chamfer_poly(body.grow(-3.5), maxf(2.0, cut - 2.5))

		var bg_col := Color("#121620")
		var border_col := GOLD_HAIRLINE
		var inner_col := Color("#232734")
		var active_rim := Color("#E26A6F") if is_endless else GOLD_BRIGHT

		if is_selected:
			bg_col = Color("#261719") if is_endless else SURFACE_SELECTED
			border_col = active_rim
			inner_col = Color("#B55256") if is_endless else GOLD_MID
		elif _hovered:
			bg_col = SURFACE_HOVER
			border_col = GOLD_MID
			inner_col = GOLD_DIM

		draw_colored_polygon(outer, bg_col)

		if card_kind == "portrait" and portrait_texture != null:
			var name_h: float = 26.0
			var art_rect := Rect2(body.position + Vector2(5.0, 5.0), Vector2(body.size.x - 10.0, maxf(16.0, body.size.y - name_h - 8.0)))
			draw_rect(art_rect, Color("#0C1018"))
			draw_circle(art_rect.position + Vector2(art_rect.size.x * 0.5, art_rect.size.y * 0.45), art_rect.size.x * 0.48, Color("#1A2233", 0.72))
			var tex_sz := portrait_texture.get_size()
			if tex_sz.x > 0.0 and tex_sz.y > 0.0:
				var src_aspect := tex_sz.x / tex_sz.y
				var dst_aspect := art_rect.size.x / art_rect.size.y
				var src_rect := Rect2(Vector2.ZERO, tex_sz)
				if src_aspect > dst_aspect:
					var crop_w := tex_sz.y * dst_aspect
					src_rect.position.x = (tex_sz.x - crop_w) * 0.5
					src_rect.size.x = crop_w
				else:
					var crop_h := tex_sz.x / dst_aspect
					src_rect.size.y = crop_h
				draw_texture_rect_region(portrait_texture, art_rect, src_rect)
			# Bottom nameplate strip
			var plate_rect := Rect2(body.position.x + 3.0, body.end.y - name_h - 2.0, body.size.x - 6.0, name_h)
			draw_rect(plate_rect, Color("#12141B") if not is_selected else (Color("#2B1618") if is_endless else Color("#241D12")))
			draw_line(plate_rect.position, Vector2(plate_rect.end.x, plate_rect.position.y), inner_col, 1.0, true)
			var lbl_col := active_rim if is_selected else (INK_PRIMARY if _hovered or focused else INK_SECONDARY)
			var fsz: int = 14
			var name_fnt := GothicUI.display_tracked(1)
			var ascent := name_fnt.get_ascent(fsz)
			var descent := name_fnt.get_descent(fsz)
			var ly := plate_rect.position.y + plate_rect.size.y * 0.5 + (ascent - descent) * 0.5
			GothicUI.draw_crisp_text(self, name_fnt, Vector2(plate_rect.position.x, ly), tile_label, HORIZONTAL_ALIGNMENT_CENTER, plate_rect.size.x, fsz, lbl_col, 2, Vector2(0.0, 1.0))

		var inner_loop := inner.duplicate()
		inner_loop.append(inner[0])
		draw_polyline(inner_loop, inner_col, 1.0, true)

		var outer_loop := outer.duplicate()
		outer_loop.append(outer[0])
		draw_polyline(outer_loop, border_col, 2.0 if is_selected else 1.2, true)

		# Non-color equipped marker: top-center bright diamond pip
		if is_selected:
			GothicUI.draw_diamond(self, Vector2(r.size.x * 0.5, body.position.y), 4.0, active_rim, Color("#1A130A"))

		# Unmistakable keyboard/gamepad focus reticle distinct from both hover and selected
		if focused:
			var ret := GothicUI.draw_chamfer_poly(r.grow(-0.5), cut + 1.0)
			var ret_loop := ret.duplicate()
			ret_loop.append(ret[0])
			draw_polyline(ret_loop, Color("#FFF3D1"), 1.6, true)

