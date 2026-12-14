extends Control
signal dismissed
const UI = preload("res://screens/menu_ui.gd")
const THEME = preload("res://screens/theme/gothic_theme.tres")
const SETTINGS = preload("res://screens/settings_panel.gd")
var _focus_before: Control
var _settings_return_focus: Control
var _settings: Control
var _resume_button: Button
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_as_top_level(true)
	theme = THEME
	_focus_before = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new(); shade.color = Color(0.01, 0.01, 0.015, 0.78); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(shade)
	var panel := PanelContainer.new(); panel.anchor_left = 0.32; panel.anchor_top = 0.20; panel.anchor_right = 0.68; panel.anchor_bottom = 0.80; add_child(panel)
	var box := VBoxContainer.new(); box.alignment = BoxContainer.ALIGNMENT_CENTER; box.add_theme_constant_override("separation", 12); panel.add_child(box)
	box.add_child(_label("PAUSED", 38, true))
	box.add_child(_label("%s  ·  %s  ·  LEVEL %d" % [GameState.selected_character.to_upper(), _time(GameState.run_time_sec), int(get_tree().get_first_node_in_group("player").get("level")) if get_tree().get_first_node_in_group("player") else 1], 14))
	_resume_button = _button(box, "◇  RESUME", _resume)
	_button(box, "◇  SETTINGS", _open_settings)
	_button(box, "◇  RETRY RUN", _retry)
	_button(box, "◇  MAIN MENU", _menu)
	_resume_button.grab_focus()
func _button(parent: Container, text: String, action: Callable) -> Button:
	var b := UI.button(text, action); b.theme = THEME; parent.add_child(b); return b
func _label(text: String, size: int, display := false) -> Label:
	var n := UI.label(text, size, display); n.theme = THEME; return n
func _open_settings() -> void:
	_settings_return_focus = get_viewport().gui_get_focus_owner()
	hide(); _settings = SETTINGS.new(); _settings.process_mode = Node.PROCESS_MODE_ALWAYS; _settings.dismissed.connect(func(): _settings = null; show(); if is_instance_valid(_settings_return_focus): _settings_return_focus.grab_focus()); add_child(_settings)
func _focus_first() -> void:
	if is_instance_valid(_resume_button): _resume_button.grab_focus()
func _resume() -> void:
	get_tree().paused = false; dismissed.emit(); queue_free()
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree(): _focus_before.grab_focus()
func _retry() -> void:
	Engine.time_scale = 1.0; get_tree().paused = false; get_tree().reload_current_scene()
func _menu() -> void:
	get_tree().paused = false; get_tree().change_scene_to_file("res://screens/main_menu.tscn")
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _settings == null: get_viewport().set_input_as_handled(); _resume()
func _time(value: float) -> String:
	var sec := int(value); return "%02d:%02d" % [sec / 60, sec % 60]
