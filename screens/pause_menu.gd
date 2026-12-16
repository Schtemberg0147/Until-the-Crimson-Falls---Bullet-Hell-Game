extends Control

signal dismissed

const GOTHIC = preload("res://screens/gothic_ui.gd")
const THEME = preload("res://screens/theme/gothic_theme.tres")
const SETTINGS = preload("res://screens/settings_panel.gd")

var _scrim: ColorRect
var _panel: GothicUI.GothicPanel
var _focus_before: Control
var _settings_return_focus: Control
var _settings: Control
var _resume_button: GothicUI.GothicButton
var _buttons: Array[GothicUI.GothicButton] = []


class PausedHeader extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 52)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.44
		var text_half_w: float = 84.0
		var wing_len: float = minf(68.0, cx - text_half_w - 10.0)
		if wing_len > 14.0:
			for dir in [-1.0, 1.0]:
				var start_x: float = cx + dir * text_half_w
				draw_line(Vector2(start_x, cy), Vector2(start_x + dir * wing_len, cy), GothicUI.GOLD_MID, 1.4, true)
				draw_polyline(PackedVector2Array([
					Vector2(start_x + dir * 10.0, cy),
					Vector2(start_x + dir * 20.0, cy - 4.5),
					Vector2(start_x + dir * 32.0, cy),
					Vector2(start_x + dir * 20.0, cy + 4.5),
					Vector2(start_x + dir * 10.0, cy),
				]), GothicUI.GOLD_DIM, 1.1, true)
				GothicUI.draw_diamond(self, Vector2(start_x + dir * 6.0, cy), 3.0, GothicUI.GOLD_BRIGHT)
		draw_string(GothicUI.DISPLAY_FONT, Vector2(0, cy + 12.0), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, size.x, 36, GothicUI.GOLD_BRIGHT)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = THEME
	_focus_before = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_scrim = ColorRect.new()
	_scrim.color = Color(0.014, 0.018, 0.026, 0.74)
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = GothicUI.GothicPanel.new(34, 26)
	_panel.custom_minimum_size = Vector2(436, 420)
	center.add_child(_panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	box.add_child(PausedHeader.new())
	box.add_child(GothicUI.GothicDivider.new("winged", 12.0))

	var run_time := _resolve_run_time()
	var player_node := get_tree().get_first_node_in_group("player")
	var player_lv := int(player_node.get("level")) if is_instance_valid(player_node) and player_node.get("level") != null else GameState.current_level
	var char_name := GameState.get_canonical_character_id().to_upper()
	var status := GothicUI.make_label(
		"%s  ·  %s  ·  LEVEL %d" % [char_name, GothicUI.format_time(run_time), maxi(1, player_lv)],
		14, false, GothicUI.INK_SECONDARY
	)
	box.add_child(status)

	var top_pad := Control.new()
	top_pad.custom_minimum_size.y = 6
	top_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top_pad)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	stack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(stack)

	_resume_button = _make_btn(stack, "RESUME", _resume, "primary_gold")
	_make_btn(stack, "SETTINGS", _open_settings, "standard")
	_make_btn(stack, "RETRY RUN", _retry, "standard")
	_make_btn(stack, "MAIN MENU", _menu, "standard")

	for i in _buttons.size():
		_buttons[i].focus_neighbor_top = _buttons[posmod(i - 1, _buttons.size())].get_path()
		_buttons[i].focus_neighbor_bottom = _buttons[posmod(i + 1, _buttons.size())].get_path()

	var bot_pad := Control.new()
	bot_pad.custom_minimum_size.y = 8
	bot_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bot_pad)

	var hint := GothicUI.make_label("[ESC] RESUME   ·   [↑↓] NAVIGATE   ·   [ENTER] SELECT", 12, false, GothicUI.INK_MUTED)
	box.add_child(hint)

	_resume_button.grab_focus()
	GothicUI.play_entrance(_panel, _scrim)


func has_sub_overlay() -> bool:
	return is_instance_valid(_settings)


func _resolve_run_time() -> float:
	if get_tree() != null and get_tree().current_scene != null:
		var spawner := get_tree().current_scene.find_child("WaveSpawner", true, false)
		if is_instance_valid(spawner) and spawner.get("elapsed_time") != null:
			return float(spawner.get("elapsed_time"))
	return GameState.run_time_sec


func _make_btn(parent: Container, caption: String, action: Callable, variant: String) -> GothicUI.GothicButton:
	var b := GothicUI.GothicButton.new(caption, action, variant, true)
	b.custom_minimum_size = Vector2(316, 48)
	parent.add_child(b)
	_buttons.append(b)
	return b


func _open_settings() -> void:
	_settings_return_focus = get_viewport().gui_get_focus_owner()
	GothicUI.set_subtree_interactive(_panel, false)
	_panel.hide()
	_scrim.hide()
	_settings = SETTINGS.new()
	_settings.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings.dismissed.connect(func() -> void:
		_settings = null
		if is_instance_valid(_scrim):
			_scrim.show()
		if is_instance_valid(_panel):
			_panel.show()
			GothicUI.set_subtree_interactive(_panel, true)
		if is_instance_valid(_settings_return_focus) and _settings_return_focus.is_visible_in_tree():
			_settings_return_focus.grab_focus()
		else:
			_focus_first()
	)
	add_child(_settings)


func _focus_first() -> void:
	if is_instance_valid(_resume_button):
		_resume_button.grab_focus()


func _resume() -> void:
	get_tree().paused = false
	dismissed.emit()
	queue_free()
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func _retry() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _menu() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://screens/main_menu_diorama.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree() and _settings == null:
		_resume()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and _settings == null:
		get_viewport().set_input_as_handled()
		_resume()
