extends CanvasLayer

## Centre-screen wave banners in the HUD's gothic palette. "WAVE 02" slams in oversized with a crimson flare and
## a short shake, holds, then lifts away; a smaller gold "WAVE 02 CLEARED" marks the breather between waves.

const DISPLAY: Font = preload("res://screens/assets/fonts/display_serif.ttf")
const SANS_BOLD: Font = preload("res://screens/assets/fonts/ui_sans_bold.ttf")
const CRIMSON := Color("#C4333C")
const GOLD := Color("#D8BE84")
const INK := Color("#EFEAE0")
const SHADE := Color(0.02, 0.01, 0.03)

var _view: Control
var _display_bold: FontVariation
var _kicker: String = ""
var _title: String = ""
var _subtitle: String = ""
var _event_text: String = ""
var _event_color: Color = Color.WHITE
var _is_clear: bool = false
var _t: float = -1.0 # seconds since shown; < 0 = hidden
var _dur: float = 2.6


func _ready() -> void:
	layer = 20
	_display_bold = FontVariation.new()
	_display_bold.base_font = DISPLAY
	_display_bold.variation_opentype = {&"wght": 650}
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_banner)
	add_child(_view)


func announce_wave(wave: int, subtitle: String, event_text: String = "", event_color: Color = Color.WHITE) -> void:
	_show("INCOMING", "WAVE %02d" % wave, subtitle, false, 3.2 if not event_text.is_empty() else 2.6)
	_event_text = event_text
	_event_color = event_color
	AudioManager.play("sfx_wave_start", 1.0) # a gate slamming shut behind you
	AudioManager.play("sfx_wave_start_clang", 0.8) # with a low iron clang on the impact
	var feel: Node = get_node_or_null("/root/CombatFeel")
	if feel != null and feel.has_method("shake_radial"):
		feel.shake_radial(5.0, 0.16)


func announce_cleared(wave: int) -> void:
	_show("", "WAVE %02d CLEARED" % wave, "CATCH YOUR BREATH", true, 2.0)
	_event_text = ""
	AudioManager.play("sfx_wave_clear", 1.0)


func _show(kicker: String, title: String, subtitle: String, is_clear: bool, dur: float) -> void:
	_kicker = kicker
	_title = title
	_subtitle = subtitle
	_is_clear = is_clear
	_dur = dur
	_t = 0.0


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if _t >= _dur:
		_t = -1.0
	_view.queue_redraw()


func _draw_banner() -> void:
	if _t < 0.0:
		return
	var w: float = _view.size.x
	var c := Vector2(w * 0.5, _view.size.y * 0.32) # upper third, so the player in the middle stays in view
	var appear: float = clampf(_t / 0.22, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - appear, 3.0)
	var a: float = appear * (1.0 - clampf((_t - (_dur - 0.45)) / 0.45, 0.0, 1.0))
	var accent: Color = GOLD if _is_clear else CRIMSON
	var shake := Vector2.ZERO
	if not _is_clear and _t < 0.45:
		shake = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 7.0 * (1.0 - _t / 0.45)
	var lift: float = -18.0 * clampf((_t - (_dur - 0.45)) / 0.45, 0.0, 1.0) # drifts up as it leaves

	# Shaded band with accent rules that sweep out from the centre
	var band_h: float = 96.0 if _is_clear else 156.0
	var top: float = c.y - band_h * 0.5 + lift
	_view.draw_rect(Rect2(0.0, top, w, band_h), Color(SHADE, 0.58 * a))
	var half: float = w * 0.40 * eased
	for y in [top + 9.0, top + band_h - 9.0]:
		_view.draw_line(Vector2(c.x - half, y), Vector2(c.x + half, y), Color(accent, 0.9 * a), 2.0, true)
		for sx in [-1.0, 1.0]:
			var tip := Vector2(c.x + sx * half, y)
			_view.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -5), tip + Vector2(5, 0), tip + Vector2(0, 5), tip + Vector2(-5, 0)]), Color(accent, a))

	if not _kicker.is_empty():
		var spaced: String = ""
		for ch in _kicker:
			spaced += ch + " "
		_view.draw_string(SANS_BOLD, Vector2(0.0, top + 36.0) + shake, spaced.strip_edges(), HORIZONTAL_ALIGNMENT_CENTER, w, 17, Color(accent, a))

	# Title: oversized on entry, settling to size, with an accent glow and a dark outline
	var base_size: float = 46.0 if _is_clear else 86.0
	var fs: int = int(base_size * lerpf(1.55, 1.0, eased))
	var ty: float = c.y + lift + base_size * (0.18 if _is_clear else 0.28)
	var pos := Vector2(shake.x, ty + shake.y)
	for off in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3)]:
		_view.draw_string(_display_bold, pos + off, _title, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(accent, 0.32 * a))
	_view.draw_string_outline(_display_bold, pos, _title, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 8, Color(0, 0, 0, 0.85 * a))
	_view.draw_string(_display_bold, pos, _title, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(INK, a))

	_view.draw_string(SANS_BOLD, Vector2(0.0, top + band_h - 22.0) + shake * 0.5, _subtitle, HORIZONTAL_ALIGNMENT_CENTER, w, 16, Color(GOLD, 0.95 * a))

	# Wave event plate under the band, popping in just after the title
	if not _event_text.is_empty():
		var ea: float = a * clampf((_t - 0.35) / 0.2, 0.0, 1.0)
		var ey: float = top + band_h + 34.0
		_view.draw_rect(Rect2(c.x - 230.0, ey - 24.0, 460.0, 34.0), Color(SHADE, 0.62 * ea))
		_view.draw_rect(Rect2(c.x - 230.0, ey - 24.0, 460.0, 34.0), Color(_event_color, 0.8 * ea), false, 1.5)
		_view.draw_string_outline(SANS_BOLD, Vector2(0.0, ey), _event_text, HORIZONTAL_ALIGNMENT_CENTER, w, 19, 5, Color(0, 0, 0, 0.8 * ea))
		_view.draw_string(SANS_BOLD, Vector2(0.0, ey), _event_text, HORIZONTAL_ALIGNMENT_CENTER, w, 19, Color(_event_color, ea))
