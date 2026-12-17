extends Control

signal dismissed

const GOTHIC = preload("res://screens/gothic_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const THEME = preload("res://screens/theme/gothic_theme.tres")

const SHAKE_STORED := ["Off", "Med", "High"]
const SHAKE_LABELS: Array[String] = ["OFF", "MEDIUM", "HIGH"]
const FLASH_STORED := ["Normal", "Reduced"]
const FLASH_LABELS: Array[String] = ["NORMAL", "REDUCED"]
const TOUCH_STORED := ["Auto", "On", "Off"]
const TOUCH_LABELS: Array[String] = ["AUTO", "ON", "OFF"]

const CONTROL_BINDINGS := [
	["[WASD]", "Move"],
	["[LMB]", "Primary Attack (Hold: Charge)"],
	["[RMB]", "Secondary / Ranged"],
	["[SPACE]", "Parry / Block"],
	["[SHIFT]", "Dash"],
	["[F] / [E]", "Tactical Skill / Ultimate"],
	["[1–4] / [Q]", "Kit Slot / Quick Blessing Pick"],
	["[ESC]", "Pause / Back"],
]

const TOUCH_CONTROL_BINDINGS := [
	["LEFT STICK", "Move (Floating Virtual Pad)"],
	["ATK / RNG", "Tap Attack · Hold Charge · Drag Aim"],
	["AUTO-AIM", "Targets Nearest Enemy Automatically"],
	["PARRY", "Tap Parry · Hold Block"],
	["DASH", "Evade / Veil Step / Tackle"],
	["SKILL / ULT", "Tap Auto-Cast · Hold+Drag Skill Aim"],
	["BOTTOM BAR", "Tap to Switch Kit / Element"],
	["|| / BACK", "Pause Menu"],
]

var _scrim: ColorRect
var _panel: GothicUI.GothicPanel
var _saved_badge: Label
var _save_tween: Tween
var _focus_ring: Array[Control] = []
var _back: GothicUI.GothicButton
var _controls_grid: GridContainer
var _save_debounce_timer: Timer
var _dirty_prefs: bool = false


func _ready() -> void:
	PREFS.apply()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = THEME
	mouse_filter = Control.MOUSE_FILTER_STOP

	_scrim = ColorRect.new()
	_scrim.color = Color(0.014, 0.017, 0.024, 0.86)
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var compact_margins := PREFS.is_mobile_platform()
	margin.add_theme_constant_override("margin_left", 24 if compact_margins else 64)
	margin.add_theme_constant_override("margin_right", 24 if compact_margins else 64)
	margin.add_theme_constant_override("margin_top", 16 if compact_margins else 26)
	margin.add_theme_constant_override("margin_bottom", 16 if compact_margins else 26)
	add_child(margin)

	var holder := CenterContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(holder)

	_panel = GothicUI.GothicPanel.new(30, 18)
	holder.add_child(_panel)
	get_viewport().size_changed.connect(_sync_panel_size)
	_sync_panel_size()

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	_panel.add_child(root)

	# Header
	var header := HBoxContainer.new()
	root.add_child(header)
	var heading := GothicUI.make_label("SETTINGS", 26, true, GothicUI.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)

	_saved_badge = GothicUI.make_label("SAVED AUTOMATICALLY", 13, false, GothicUI.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	header.add_child(_saved_badge)

	root.add_child(GothicUI.GothicDivider.new("plain", 6.0))

	# 2-Column Layout
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 26)
	root.add_child(columns)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.54
	left.add_theme_constant_override("separation", 4)
	columns.add_child(left)

	# AUDIO
	_save_debounce_timer = Timer.new()
	_save_debounce_timer.one_shot = true
	_save_debounce_timer.wait_time = 0.30
	_save_debounce_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_save_debounce_timer.timeout.connect(_flush_pending_prefs)
	add_child(_save_debounce_timer)

	left.add_child(_section_heading("AUDIO"))
	for bus_name: String in PREFS.BUSES:
		var title := "Master Volume" if bus_name == "Master" else bus_name
		var def_val: float = float(PREFS.DEFAULT_VOLUMES.get(bus_name, 1.0))
		var cur_val: float = float(PREFS.read("audio", bus_name, def_val))
		var slider := GothicUI.GothicSliderRow.new(title, cur_val)
		slider.value_changed.connect(func(v: float) -> void:
			PREFS.apply_volume(bus_name, v)
			PREFS.stage("audio", bus_name, v)
			_dirty_prefs = true
			if is_instance_valid(_save_debounce_timer):
				_save_debounce_timer.start()
			if bus_name == "SFX":
				GothicUI.play_cue(self)
			_flash_saved()
		)
		left.add_child(slider)
		_focus_ring.append(slider)

	if not PREFS.is_mobile_platform() and not OS.has_feature("web"):
		left.add_child(_spacer(4))
		left.add_child(_section_heading("DISPLAY"))
		var fs_idx := 1 if bool(PREFS.read("display", "fullscreen", false)) else 0
		var fs_row := GothicUI.GothicStepperRow.new("Display Mode", ["WINDOWED", "FULLSCREEN"], fs_idx)
		fs_row.option_changed.connect(func(idx: int, _lbl: String) -> void:
			var enabled := idx == 1
			if DisplayServer.get_name() != "headless":
				PREFS.apply_fullscreen(enabled)
			PREFS.save("display", "fullscreen", enabled)
			_flash_saved()
		)
		left.add_child(fs_row)
		_focus_ring.append(fs_row)

		var vs_idx := 1 if bool(PREFS.read("display", "vsync", true)) else 0
		var vs_row := GothicUI.GothicStepperRow.new("VSync", ["OFF", "ON"], vs_idx)
		vs_row.option_changed.connect(func(idx: int, _lbl: String) -> void:
			var enabled := idx == 1
			if DisplayServer.get_name() != "headless":
				PREFS.apply_vsync(enabled)
			PREFS.save("display", "vsync", enabled)
			_flash_saved()
		)
		left.add_child(vs_row)
		_focus_ring.append(vs_row)

	left.add_child(_spacer(4))
	left.add_child(_section_heading("COMFORT & INPUT"))
	var stored_shake := String(PREFS.read("comfort", "shake_level", "Med"))
	var shake_idx := clampi(SHAKE_STORED.find(stored_shake), 0, SHAKE_LABELS.size() - 1)
	var shake_row := GothicUI.GothicStepperRow.new("Screen Shake", SHAKE_LABELS, shake_idx)
	shake_row.option_changed.connect(func(idx: int, _lbl: String) -> void:
		PREFS.save("comfort", "shake_level", SHAKE_STORED[idx])
		PREFS.save("comfort", "shake", idx > 0)
		PREFS.notify_combat_feel(get_tree())
		_flash_saved()
	)
	left.add_child(shake_row)
	_focus_ring.append(shake_row)

	var stored_flash := String(PREFS.read("comfort", "flash_intensity", "Normal"))
	var flash_idx := clampi(FLASH_STORED.find(stored_flash), 0, FLASH_LABELS.size() - 1)
	var flash_row := GothicUI.GothicStepperRow.new("Flash Intensity", FLASH_LABELS, flash_idx)
	flash_row.option_changed.connect(func(idx: int, _lbl: String) -> void:
		PREFS.save("comfort", "flash_intensity", FLASH_STORED[idx])
		PREFS.notify_combat_feel(get_tree())
		_flash_saved()
	)
	left.add_child(flash_row)
	_focus_ring.append(flash_row)

	var stored_touch := String(PREFS.read("controls", "touch_controls", "Auto"))
	var touch_idx := clampi(TOUCH_STORED.find(stored_touch), 0, TOUCH_LABELS.size() - 1)
	var touch_row := GothicUI.GothicStepperRow.new("Touch Controls", TOUCH_LABELS, touch_idx)
	touch_row.option_changed.connect(func(idx: int, _lbl: String) -> void:
		PREFS.save("controls", "touch_controls", TOUCH_STORED[idx])
		PREFS.notify_touch_controls_changed(get_tree())
		_populate_controls_grid()
		_flash_saved()
	)
	left.add_child(touch_row)
	_focus_ring.append(touch_row)

	# Vertical Divider
	var vrule := ColorRect.new()
	vrule.color = GothicUI.GOLD_HAIRLINE
	vrule.custom_minimum_size = Vector2(1, 0)
	vrule.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(vrule)

	# Right Column: Live Controls Table
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.46
	right.add_theme_constant_override("separation", 12)
	columns.add_child(right)

	right.add_child(_section_heading("CONTROLS"))

	_controls_grid = GridContainer.new()
	_controls_grid.columns = 2
	_controls_grid.add_theme_constant_override("h_separation", 18)
	_controls_grid.add_theme_constant_override("v_separation", 13)
	right.add_child(_controls_grid)
	_populate_controls_grid()

	# Footer
	root.add_child(GothicUI.GothicDivider.new("plain", 6.0))
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(footer)

	var hint_text := "TAP CONTROLS TO ADJUST" if PREFS.is_touch_device() else "[↑↓] NAVIGATE   ·   [← →] ADJUST   ·   [ESC] BACK"
	var hint := GothicUI.make_label(hint_text, 13, false, GothicUI.INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)

	_back = GothicUI.GothicButton.new("BACK", _dismiss, "standard", true)
	_back.custom_minimum_size = Vector2(156, 44)
	footer.add_child(_back)
	_focus_ring.append(_back)

	_wire_focus_neighbors()
	if not _focus_ring.is_empty():
		_focus_ring[0].grab_focus()
	GothicUI.play_entrance(_panel, _scrim)


func _populate_controls_grid() -> void:
	if not is_instance_valid(_controls_grid):
		return
	for child in _controls_grid.get_children():
		_controls_grid.remove_child(child)
		child.queue_free()
	var bindings: Array = TOUCH_CONTROL_BINDINGS if PREFS.should_show_touch_controls() else CONTROL_BINDINGS
	for pair in bindings:
		var key_lbl := GothicUI.make_label(pair[0], 14, false, GothicUI.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
		key_lbl.custom_minimum_size.x = 112
		_controls_grid.add_child(key_lbl)
		var desc_lbl := GothicUI.make_label(pair[1], 14, false, GothicUI.INK_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT)
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_controls_grid.add_child(desc_lbl)


func _sync_panel_size() -> void:
	if not is_instance_valid(_panel) or get_viewport() == null:
		return
	var vp_size := get_viewport_rect().size
	_panel.custom_minimum_size = Vector2(
		clampf(vp_size.x - 80.0, 620.0, 1040.0),
		clampf(vp_size.y - 64.0, 460.0, 610.0)
	)


func _section_heading(text: String) -> Label:
	var lbl := GothicUI.make_label(text, 15, true, GothicUI.GOLD_MID, HORIZONTAL_ALIGNMENT_LEFT)
	lbl.custom_minimum_size.y = 24
	return lbl


func _spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _wire_focus_neighbors() -> void:
	var count := _focus_ring.size()
	for i in count:
		var cur := _focus_ring[i]
		var prev := _focus_ring[posmod(i - 1, count)]
		var next := _focus_ring[posmod(i + 1, count)]
		cur.focus_neighbor_top = prev.get_path()
		cur.focus_neighbor_bottom = next.get_path()


func _flash_saved() -> void:
	if not is_instance_valid(_saved_badge):
		return
	if _save_tween and _save_tween.is_valid():
		_save_tween.kill()
	_saved_badge.add_theme_color_override("font_color", GothicUI.GOLD_BRIGHT)
	_save_tween = create_tween()
	_save_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_save_tween.tween_method(func(c: Color) -> void:
		if is_instance_valid(_saved_badge):
			_saved_badge.add_theme_color_override("font_color", c)
	, GothicUI.GOLD_BRIGHT, GothicUI.INK_MUTED, 0.45)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree():
		_dismiss()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_dismiss()


func _flush_pending_prefs() -> void:
	if not _dirty_prefs:
		return
	_dirty_prefs = false
	PREFS.flush()


func _exit_tree() -> void:
	_flush_pending_prefs()


func _dismiss() -> void:
	_flush_pending_prefs()
	hide()
	dismissed.emit()
	queue_free()
