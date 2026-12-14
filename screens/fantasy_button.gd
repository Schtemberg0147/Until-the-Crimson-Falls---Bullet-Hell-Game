extends Button
class_name FantasyButton


const NORMAL_ARTWORK: Texture2D = preload("res://screens/assets/main_menu/buttons/button_normal.png")
const HOVER_ARTWORK: Texture2D = preload("res://screens/assets/main_menu/buttons/button_hover.png")
const SELECTED_ARTWORK: Texture2D = preload("res://screens/assets/main_menu/buttons/button_selected.png")
const PRESSED_ARTWORK: Texture2D = preload("res://screens/assets/main_menu/buttons/button_pressed.png")
const DISABLED_ARTWORK: Texture2D = preload("res://screens/assets/main_menu/buttons/button_disabled.png")

@export var label_text: String = "Button":
	set(value):
		label_text = value
		if is_node_ready():
			_text_label.text = value

@export var button_enabled: bool = true:
	set(value):
		button_enabled = value
		if is_node_ready():
			disabled = not value
			_update_label_tint()
			_refresh_artwork()

@export var selected: bool = false:
	set(value):
		selected = value
		if is_node_ready():
			_refresh_artwork()

@export_range(0.0, 0.5, 0.01) var transition_duration: float = 0.16

@onready var _artwork_current: TextureRect = %ArtworkCurrent
@onready var _artwork_next: TextureRect = %ArtworkNext
@onready var _text_label: Label = %TextLabel

var _hovered: bool = false
var _focused: bool = false
var _button_down: bool = false
var _transition: Tween


func _ready() -> void:
	disabled = not button_enabled
	_text_label.text = label_text
	_update_label_tint()
	add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_artwork_current.texture = _get_state_artwork()
	_artwork_current.modulate = Color.WHITE
	_artwork_current.visible = true
	_artwork_next.visible = false
	_artwork_next.modulate = Color.TRANSPARENT


func _update_label_tint() -> void:
	if not is_instance_valid(_text_label):
		return
	_text_label.modulate = Color(0.55, 0.52, 0.62, 0.72) if disabled else Color.WHITE


func _on_mouse_entered() -> void:
	_hovered = true
	_refresh_artwork()


func _on_mouse_exited() -> void:
	_hovered = false
	_refresh_artwork()


func _on_focus_entered() -> void:
	_focused = true
	_refresh_artwork()


func _on_focus_exited() -> void:
	_focused = false
	_refresh_artwork()


func _on_button_down() -> void:
	_button_down = true
	_refresh_artwork()


func _on_button_up() -> void:
	_button_down = false
	_refresh_artwork()


func _get_state_artwork() -> Texture2D:
	if disabled:
		return DISABLED_ARTWORK
	if _button_down:
		return PRESSED_ARTWORK
	if _hovered:
		return HOVER_ARTWORK
	if selected:
		return SELECTED_ARTWORK
	if _focused:
		return HOVER_ARTWORK
	return NORMAL_ARTWORK


func _refresh_artwork() -> void:
	if not is_node_ready():
		return
	var target := _get_state_artwork()
	if _transition and _transition.is_running():
		_transition.kill()
		_complete_transition()
	if _artwork_current.texture == target:
		return

	_artwork_next.texture = target
	_artwork_next.modulate = Color.TRANSPARENT
	_artwork_next.visible = true
	_transition = create_tween()
	_transition.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_transition.tween_property(_artwork_current, "modulate:a", 0.0, transition_duration)
	_transition.parallel().tween_property(_artwork_next, "modulate:a", 1.0, transition_duration)
	_transition.tween_callback(_complete_transition)


func _complete_transition() -> void:
	if not is_node_ready():
		return
	var previous := _artwork_current
	_artwork_current = _artwork_next
	_artwork_next = previous
	_artwork_current.modulate = Color.WHITE
	_artwork_current.visible = true
	_artwork_next.modulate = Color.TRANSPARENT
	_artwork_next.visible = false
