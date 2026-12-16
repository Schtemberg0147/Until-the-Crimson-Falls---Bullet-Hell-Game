extends Control

signal closed

const GOTHIC = preload("res://screens/gothic_ui.gd")
const THEME = preload("res://screens/theme/gothic_theme.tres")

var _scrim: ColorRect
var _panel: GothicUI.GothicPanel
var _scroll: ScrollContainer
var _items: VBoxContainer
var _back: GothicUI.GothicButton
var _entries: Array[Dictionary] = []
var _rows: Array[Button] = []
var _selected_index: int = 0

var _detail_crest: GothicUI.GothicCrest
var _detail_title: Label
var _detail_status: Label
var _detail_condition: Label
var _detail_lore: Label
var _detail_empty: Label


class ChronicleRow extends Button:
	var row_index: int = 0
	var selected: bool = false
	var unlocked: bool = false
	var _hovered: bool = false
	var _crest: GothicUI.GothicCrest
	var _title_lbl: Label
	var _sub_lbl: Label

	func _init(idx: int, entry: Dictionary, crest_kind: String, on_pick: Callable) -> void:
		row_index = idx
		unlocked = bool(entry.get("unlocked", false))
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(0, 68)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 22)
		margin.add_theme_constant_override("margin_right", 14)
		margin.add_theme_constant_override("margin_top", 8)
		margin.add_theme_constant_override("margin_bottom", 8)
		add_child(margin)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 12)
		margin.add_child(hbox)

		_crest = GothicUI.GothicCrest.new(crest_kind, Vector2(44, 44), not unlocked)
		_crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hbox.add_child(_crest)

		var vbox := VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 2)
		hbox.add_child(vbox)

		var title_col := GothicUI.INK_PRIMARY if unlocked else GothicUI.INK_LOCKED
		_title_lbl = GothicUI.make_label(String(entry.get("title", "")).to_upper(), 15, true, title_col, HORIZONTAL_ALIGNMENT_LEFT)
		_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_child(_title_lbl)

		var cat: String = String(entry.get("category", "World"))
		var cond: String = String(entry.get("condition_text", ""))
		var sub_text: String = "%s  ·  %s" % [cat, cond]
		var sub_col := GothicUI.INK_SECONDARY if unlocked else GothicUI.INK_LOCKED
		_sub_lbl = GothicUI.make_label(sub_text, 12, false, sub_col, HORIZONTAL_ALIGNMENT_LEFT)
		_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_child(_sub_lbl)

		pressed.connect(func() -> void:
			GothicUI.play_cue(self)
			on_pick.call(row_index)
		)
		focus_entered.connect(func() -> void:
			on_pick.call(row_index)
			queue_redraw()
		)
		focus_exited.connect(queue_redraw)
		mouse_entered.connect(func() -> void:
			_hovered = true
			grab_focus()
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)

	func set_selected(is_sel: bool) -> void:
		selected = is_sel
		if is_instance_valid(_title_lbl):
			var col := GothicUI.GOLD_BRIGHT if selected else (GothicUI.INK_PRIMARY if unlocked else GothicUI.INK_LOCKED)
			_title_lbl.add_theme_color_override("font_color", col)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(6, 0), size - Vector2(6, 0))
		if r.size.x < 20.0 or r.size.y < 20.0:
			return
		var focused: bool = has_focus()
		var active: bool = selected or focused
		var bg := GothicUI.SURFACE_SELECTED if active else (GothicUI.SURFACE_HOVER if _hovered else Color("#121620"))
		var border := GothicUI.GOLD_BRIGHT if focused else (GothicUI.GOLD_MID if active else Color("#2C3240"))
		draw_rect(r, bg)
		draw_rect(r, border, false, 1.5 if active else 1.0)
		if active:
			draw_rect(r.grow(-3.0), Color(GothicUI.GOLD_DIM.r, GothicUI.GOLD_DIM.g, GothicUI.GOLD_DIM.b, 0.35), false, 1.0)
			GothicUI.draw_diamond(self, Vector2(6.0, size.y * 0.5), 4.5, GothicUI.GOLD_BRIGHT, Color("#2B1F0E"))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_scrim = ColorRect.new()
	_scrim.color = Color(0.014, 0.017, 0.024, 0.86)
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)

	var center_margin := MarginContainer.new()
	center_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_margin.add_theme_constant_override("margin_left", 64)
	center_margin.add_theme_constant_override("margin_right", 64)
	center_margin.add_theme_constant_override("margin_top", 44)
	center_margin.add_theme_constant_override("margin_bottom", 44)
	add_child(center_margin)

	var frame_holder := CenterContainer.new()
	frame_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_margin.add_child(frame_holder)

	_panel = GothicUI.GothicPanel.new(30, 24)
	_panel.custom_minimum_size = Vector2(960, 560)
	frame_holder.add_child(_panel)
	get_viewport().size_changed.connect(_sync_panel_size)
	_sync_panel_size()

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	_panel.add_child(root)

	# Header
	var header := HBoxContainer.new()
	root.add_child(header)
	var heading := GothicUI.make_label("ACHIEVEMENTS & CHRONICLES", 26, true, GothicUI.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)

	var count_lbl := GothicUI.make_label("", 14, false, GothicUI.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	count_lbl.name = "UnlockCount"
	header.add_child(count_lbl)

	root.add_child(GothicUI.GothicDivider.new("plain", 6.0))

	# 2-Column Content Split
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 22)
	root.add_child(columns)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_stretch_ratio = 0.48
	columns.add_child(_scroll)

	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 10)
	_scroll.add_child(list_pad)

	_items = VBoxContainer.new()
	_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items.add_theme_constant_override("separation", 8)
	list_pad.add_child(_items)

	var vrule := ColorRect.new()
	vrule.color = GothicUI.GOLD_HAIRLINE
	vrule.custom_minimum_size = Vector2(1, 0)
	vrule.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(vrule)

	var reader_margin := MarginContainer.new()
	reader_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reader_margin.size_flags_stretch_ratio = 0.52
	reader_margin.add_theme_constant_override("margin_left", 14)
	reader_margin.add_theme_constant_override("margin_right", 14)
	columns.add_child(reader_margin)

	var reader := VBoxContainer.new()
	reader.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reader.alignment = BoxContainer.ALIGNMENT_CENTER
	reader.add_theme_constant_override("separation", 10)
	reader_margin.add_child(reader)

	_detail_crest = GothicUI.GothicCrest.new("frey", Vector2(94, 94), false)
	_detail_crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reader.add_child(_detail_crest)

	_detail_title = GothicUI.make_label("", 26, true, GothicUI.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reader.add_child(_detail_title)

	_detail_status = GothicUI.make_label("", 13, false, GothicUI.INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	reader.add_child(_detail_status)

	_detail_condition = GothicUI.make_label("", 15, false, GothicUI.INK_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER)
	_detail_condition.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reader.add_child(_detail_condition)

	var inner_div := GothicUI.GothicDivider.new("diamond", 18.0)
	reader.add_child(inner_div)

	_detail_lore = GothicUI.make_label("", 15, false, GothicUI.INK_SECONDARY, HORIZONTAL_ALIGNMENT_LEFT)
	_detail_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_lore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader.add_child(_detail_lore)

	_detail_empty = GothicUI.make_label("No chronicles unlocked or registered.", 15, false, GothicUI.INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_detail_empty.visible = false
	reader.add_child(_detail_empty)

	# Footer
	root.add_child(GothicUI.GothicDivider.new("plain", 6.0))
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(footer)

	var hint := GothicUI.make_label("[↑↓] SELECT   ·   [ESC] BACK", 13, false, GothicUI.INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)

	_back = GothicUI.GothicButton.new("BACK", close, "standard", true)
	_back.custom_minimum_size = Vector2(156, 44)
	footer.add_child(_back)

	_entries = ChronicleManager.get_all_chronicles()
	count_lbl.text = "%d / %d UNLOCKED" % [ChronicleManager.get_unlocked_count(), ChronicleManager.get_total_count()]

	_populate_rows()
	GothicUI.play_entrance(_panel, _scrim)


func _sync_panel_size() -> void:
	if not is_instance_valid(_panel) or get_viewport() == null:
		return
	var vp_size := get_viewport_rect().size
	_panel.custom_minimum_size = Vector2(
		clampf(vp_size.x - 140.0, 740.0, 1080.0),
		clampf(vp_size.y - 100.0, 500.0, 620.0)
	)


func _populate_rows() -> void:
	_rows.clear()
	if _entries.is_empty():
		_detail_crest.visible = false
		_detail_title.visible = false
		_detail_status.visible = false
		_detail_condition.visible = false
		_detail_lore.visible = false
		_detail_empty.visible = true
		_back.grab_focus()
		return

	for i in _entries.size():
		var e: Dictionary = _entries[i]
		var row := ChronicleRow.new(i, e, _crest_kind_for(e), _select)
		_items.add_child(row)
		_rows.append(row)

	for i in _rows.size():
		var row := _rows[i]
		if i > 0:
			row.focus_neighbor_top = _rows[i - 1].get_path()
		else:
			row.focus_neighbor_top = _back.get_path()
		if i < _rows.size() - 1:
			row.focus_neighbor_bottom = _rows[i + 1].get_path()
		else:
			row.focus_neighbor_bottom = _back.get_path()
		row.focus_neighbor_right = _back.get_path()

	_back.focus_neighbor_top = _rows[_rows.size() - 1].get_path()
	_back.focus_neighbor_bottom = _rows[0].get_path()
	_back.focus_neighbor_left = _rows[0].get_path()

	_select(0)
	_rows[0].grab_focus()


func _select(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	_selected_index = index
	for i in _rows.size():
		(_rows[i] as ChronicleRow).set_selected(i == index)
	if is_instance_valid(_scroll) and index < _rows.size():
		_scroll.ensure_control_visible(_rows[index])
	if is_instance_valid(_back) and index < _rows.size():
		_back.focus_neighbor_left = _rows[index].get_path()

	var e := _entries[index]
	var unlocked: bool = bool(e.get("unlocked", false))
	_detail_crest.set_state(_crest_kind_for(e), not unlocked)
	_detail_title.text = String(e.get("title", "")).to_upper()
	_detail_title.add_theme_color_override("font_color", GothicUI.GOLD_BRIGHT if unlocked else GothicUI.INK_LOCKED)

	var cid: String = String(e.get("id", ""))
	var parts := cid.split("_")
	var roman := ""
	if parts.size() >= 2 and parts[1].is_valid_int():
		roman = " " + GothicUI.roman_numeral(int(parts[1]))
	var state_str := "UNLOCKED" if unlocked else "LOCKED"
	var cat_str := String(e.get("category", "World")).to_upper()
	_detail_status.text = "%s  ·  %s CHRONICLE%s" % [state_str, cat_str, roman]
	_detail_status.add_theme_color_override("font_color", GothicUI.GOLD_MID if unlocked else GothicUI.INK_LOCKED)

	_detail_condition.text = "Condition: " + String(e.get("condition_text", ""))
	_detail_lore.text = String(e.get("lore_text", "")) if unlocked else "Fulfill the condition above during a run to unseal this chronicle."
	_detail_lore.add_theme_color_override("font_color", GothicUI.INK_SECONDARY if unlocked else GothicUI.INK_MUTED)


func _crest_kind_for(entry: Dictionary) -> String:
	var cid: String = String(entry.get("id", ""))
	var char_id: String = String(entry.get("character_id", ""))
	if not char_id.is_empty():
		return char_id
	if cid in ["world_1", "world_2", "world_3"]:
		return cid
	return "frey"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree():
		close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()
