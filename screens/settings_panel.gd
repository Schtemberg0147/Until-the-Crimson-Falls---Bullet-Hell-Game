extends Control
signal dismissed
const UI = preload("res://screens/menu_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const THEME = preload("res://screens/theme/gothic_theme.tres")

func _ready() -> void:
	PREFS.apply()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = THEME
	var content := UI.frame(self, Rect2(0.08, 0.07, 0.84, 0.86))
	content.add_child(UI.label("SETTINGS", 32, true))
	var columns := HBoxContainer.new(); columns.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_child(columns)
	var left := VBoxContainer.new(); left.size_flags_horizontal = Control.SIZE_EXPAND_FILL; columns.add_child(left)
	left.add_child(UI.label("AUDIO", 20, true))
	for bus_name: String in PREFS.BUSES: _add_volume(left, bus_name)
	left.add_child(UI.label("DISPLAY", 20, true))
	_toggle(left, "Display Mode", "display", "fullscreen", false, "Fullscreen", "Windowed", PREFS.apply_fullscreen)
	_toggle(left, "VSync", "display", "vsync", true, "On", "Off", PREFS.apply_vsync)
	left.add_child(UI.label("COMFORT", 20, true))
	_choice(left, "Screen Shake", "shake_level", ["Off", "Med", "High"])
	_choice(left, "Flash Intensity", "flash_intensity", ["Normal", "Reduced"])
	var right := VBoxContainer.new(); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; columns.add_child(right)
	right.add_child(UI.label("CONTROLS", 20, true))
	right.add_child(UI.label("[WASD]  Move\n[LMB]  Primary attack\n[RMB]  Secondary attack\n[SPACE]  Parry / Block\n[1 / 2 / 3 / 4]  Active Kit Slot\n[1 / 2 / 3 / 4]  Quick Blessing Pick\n[ESC]  Pause / Back", 17))
	var done := UI.button("◇  BACK", _dismiss); done.theme = THEME; content.add_child(done); done.grab_focus()

func _add_volume(content: VBoxContainer, bus_name: String) -> void:
	var row := UI.row(content)
	var title := UI.label(bus_name, 16); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(title)
	var slider := HSlider.new(); slider.theme = THEME; slider.max_value = 1.0; slider.step = 0.05; slider.focus_mode = Control.FOCUS_ALL
	slider.set_value_no_signal(float(PREFS.read("audio", bus_name, 1.0))); slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(slider)
	var value := UI.label("%3d%%" % roundi(slider.value * 100.0), 15); row.add_child(value)
	slider.value_changed.connect(func(amount: float) -> void:
		PREFS.apply_volume(bus_name, amount); PREFS.save("audio", bus_name, amount); value.text = "%3d%%" % roundi(amount * 100.0))

func _toggle(content: VBoxContainer, title: String, section: String, key: String, initial: bool, on_text: String, off_text: String, live := Callable()) -> void:
	var row := UI.row(content); var caption := UI.label(title, 16); caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(caption)
	var control := Button.new(); control.theme = THEME; control.toggle_mode = true; control.button_pressed = bool(PREFS.read(section, key, initial)); control.text = on_text if control.button_pressed else off_text; row.add_child(control); UI.bind_hover(control)
	control.toggled.connect(func(enabled: bool) -> void:
		control.text = on_text if enabled else off_text
		if live.is_valid() and DisplayServer.get_name() != "headless": live.call(enabled)
		PREFS.save(section, key, enabled))

func _choice(content: VBoxContainer, title: String, key: String, options: Array[String]) -> void:
	var row := UI.row(content); var caption := UI.label(title, 16); caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(caption)
	var select := OptionButton.new(); select.theme = THEME
	for option in options: select.add_item(option)
	select.selected = clampi(options.find(String(PREFS.read("comfort", key, options[0]))), 0, options.size() - 1); row.add_child(select)
	select.item_selected.connect(func(index: int) -> void:
		PREFS.save("comfort", key, options[index])
		if key == "shake_level": PREFS.save("comfort", "shake", index > 0))

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo(): get_viewport().set_input_as_handled(); _dismiss()
func _dismiss() -> void:
	hide(); dismissed.emit(); queue_free()
