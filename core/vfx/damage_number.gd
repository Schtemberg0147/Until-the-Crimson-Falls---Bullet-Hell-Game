class_name DamageNumber
extends Node2D

const SANS_BOLD: Font = preload("res://screens/assets/fonts/ui_sans_bold.ttf")
const COLOR_NORMAL: Color = Color(0.98, 0.96, 1.0, 1.0)
const COLOR_CRIT: Color = Color("#ffd95a") # Antique gold for Perfect Parry / Awakening crits
const COLOR_DOT: Color = Color(1.0, 0.58, 0.28, 0.92)

var _label: Label = null
var _vel: Vector2 = Vector2.ZERO
var _life: float = 0.0
var _max_life: float = 0.52
var _active: bool = false

static var _shared_mat: CanvasItemMaterial = null


func _ready() -> void:
	z_index = 15
	visible = false
	set_process(false)
	if _shared_mat == null:
		_shared_mat = CanvasItemMaterial.new()
		_shared_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_label = Label.new()
	_label.material = _shared_mat
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.position = Vector2(-44.0, -14.0)
	_label.size = Vector2(88.0, 28.0)
	_label.add_theme_font_override("font", SANS_BOLD)
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.08, 0.95))
	_label.add_theme_font_size_override("font_size", 19)
	_label.add_theme_color_override("font_color", Color.WHITE)
	add_child(_label)


func is_available() -> bool:
	return not _active


func popup(world_pos: Vector2, amount: float, is_crit: bool = false, is_dot: bool = false) -> void:
	if _label == null:
		return
	_active = true
	visible = true
	global_position = world_pos + Vector2(randf_range(-10.0, 10.0), randf_range(-18.0, -8.0))
	var rounded: int = maxi(1, roundi(amount))
	_label.text = ("%d!" % rounded) if is_crit else str(rounded)
	_label.modulate = COLOR_CRIT if is_crit else (COLOR_DOT if is_dot else COLOR_NORMAL)

	_max_life = 0.62 if is_crit else 0.48
	_life = _max_life
	_vel = Vector2(randf_range(-46.0, 46.0), -118.0 if is_crit else -92.0)
	modulate = Color.WHITE
	scale = Vector2(1.42, 1.42) if is_crit else (Vector2(0.82, 0.82) if is_dot else Vector2(1.06, 1.06))
	set_process(true)


func _process(delta: float) -> void:
	if not _active:
		set_process(false)
		return
	var dt: float = minf(delta / maxf(Engine.time_scale, 0.05), 0.04)
	_life -= dt
	if _life <= 0.0:
		_active = false
		visible = false
		set_process(false)
		return

	_vel.y += 260.0 * dt
	global_position += _vel * dt
	scale = scale.lerp(Vector2.ONE, minf(1.0, dt * 14.0))

	var progress: float = 1.0 - (_life / _max_life)
	if progress > 0.55:
		modulate.a = clampf(1.0 - ((progress - 0.55) / 0.45), 0.0, 1.0)
