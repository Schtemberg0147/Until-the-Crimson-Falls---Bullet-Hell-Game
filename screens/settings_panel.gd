extends Control

signal dismissed

const UI = preload("res://screens/menu_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := UI.frame(self, Rect2(0.21, 0.10, 0.58, 0.80))
	content.add_child(UI.label("Settings / Controls", 32, true))
	for bus_name: String in PREFS.BUSES:
		_add_volume(content, bus_name)
	_toggle(content, "Display Mode", "display", "fullscreen", false, "Fullscreen", "Windowed", PREFS.apply_fullscreen)
	_toggle(content, "VSync", "display", "vsync", true, "On", "Off", PREFS.apply_vsync)
	_toggle(content, "Screen Shake", "comfort", "shake", true, "On", "Off")
	_toggle(content, "Damage Numbers", "comfort", "damage_numbers", true, "On", "Off")
	content.add_child(UI.label("Controls", 24, true))
	content.add_child(UI.label("WASD / Arrows  Move     •     LMB  Sword     •     RMB  Bow\nSpace  Parry / Hold to Block     •     Shift  Dash     •     F  Tactical     •     E  Ultimate\n1–4  Element     •     Q  Previous Element     •     Esc  Pause / Back\nArrows / D-pad  Navigate     •     Enter / A  Select     •     Esc / B  Back", 15))
	var done := UI.button("BACK", _dismiss)
	content.add_child(done)
	done.grab_focus()


func _add_volume(content: VBoxContainer, bus_name: String) -> void:
	var row := UI.row(content)
	var title := UI.label(bus_name, 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_stretch_ratio = 0.4
	row.add_child(title)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.focus_mode = Control.FOCUS_ALL
	slider.set_value_no_signal(float(PREFS.read("audio", bus_name, 1.0)))
	UI.expand(slider)
	row.add_child(slider)
	var value := UI.label("100%", 15)
	value.text = "%3d%%" % roundi(slider.value * 100.0)
	row.add_child(value)
	slider.value_changed.connect(func(amount: float) -> void:
		PREFS.apply_volume(bus_name, amount)
		PREFS.save("audio", bus_name, amount)
		value.text = "%3d%%" % roundi(amount * 100.0)
	)
	if bus_name == "SFX":
		slider.drag_ended.connect(func(changed: bool) -> void:
			var audio := get_tree().get_first_node_in_group("screen_audio")
			if changed and audio:
				audio.cue()
		)


func _toggle(content: VBoxContainer, title: String, section: String, key: String,
		initial: bool, on_text: String, off_text: String, live := Callable()) -> void:
	var row := UI.row(content)
	var caption := UI.label(title, 16)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.expand(caption)
	row.add_child(caption)
	var control := Button.new()
	control.toggle_mode = true
	control.button_pressed = bool(PREFS.read(section, key, initial))
	control.text = on_text if control.button_pressed else off_text
	UI.expand(control)
	UI.bind_hover(control)
	row.add_child(control)
	control.toggled.connect(func(enabled: bool) -> void:
		control.text = on_text if enabled else off_text
		if live.is_valid() and DisplayServer.get_name() != "headless":
			live.call(enabled)
		PREFS.save(section, key, enabled)
	)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_dismiss()


func _dismiss() -> void:
	hide()
	dismissed.emit()
	queue_free()
