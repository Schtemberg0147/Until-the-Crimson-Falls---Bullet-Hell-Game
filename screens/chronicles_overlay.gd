extends Control

const UI = preload("res://screens/menu_ui.gd")
const THEME = preload("res://screens/theme/gothic_theme.tres")
signal closed
var _items: VBoxContainer
var _reader: VBoxContainer
var _back: Button
var _entries: Array[Dictionary] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.016, 0.02, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.06
	panel.anchor_top = 0.07
	panel.anchor_right = 0.94
	panel.anchor_bottom = 0.93
	add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)
	root.add_child(_label("ACHIEVEMENTS & CHRONICLES", 32, true))
	var count := _label("", 14)
	count.name = "UnlockCount"
	root.add_child(count)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.x = 420
	columns.add_child(scroll)
	_items = VBoxContainer.new()
	_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items.add_theme_constant_override("separation", 3)
	scroll.add_child(_items)
	var rule := ColorRect.new()
	rule.color = Color("#a98d5c")
	rule.custom_minimum_size.x = 1
	columns.add_child(rule)
	_reader = VBoxContainer.new()
	_reader.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reader.add_theme_constant_override("separation", 12)
	columns.add_child(_reader)
	var footer := HBoxContainer.new()
	root.add_child(footer)
	footer.add_child(_label("[↑↓] SELECT  ·  [ESC] BACK", 13))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	_back = UI.button("◇  BACK", close)
	footer.add_child(_back)
	_entries = ChronicleManager.get_all_chronicles()
	count.text = "%d / %d UNLOCKED" % [ChronicleManager.get_unlocked_count(), ChronicleManager.get_total_count()]
	for i in _entries.size():
		var e: Dictionary = _entries[i]
		var row := UI.button(("◆ " if e.unlocked else "LOCK  ") + String(e.title) + ("" if e.unlocked else "  ·  " + String(e.condition_text)), _select.bind(i))
		row.theme = THEME
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.custom_minimum_size.y = 44
		row.focus_entered.connect(_select.bind(i))
		_items.add_child(row)
	(_items.get_child(0) as Control).grab_focus()
	_select(0)

func _select(index: int) -> void:
	if index < 0 or index >= _entries.size(): return
	for i in _items.get_child_count():
		var row := _items.get_child(i) as Button
		row.text = ("◆ " if i == index and _entries[i].unlocked else "◇ " if i == index else "LOCK  " if not _entries[i].unlocked else "·  ") + String(_entries[i].title) + ("" if _entries[i].unlocked else "  ·  " + String(_entries[i].condition_text))
	for c in _reader.get_children(): c.queue_free()
	var e := _entries[index]
	_reader.add_child(_label("✧", 44, true))
	_reader.add_child(_label(String(e.title), 28, true))
	_reader.add_child(_label(("UNLOCKED" if e.unlocked else "LOCKED") + "  ·  " + String(e.category).to_upper(), 14))
	_reader.add_child(_label("CONDITION  ·  " + String(e.condition_text), 16))
	var lore := String(e.lore_text) if e.unlocked else "Complete condition to unlock chronicle."
	var text := _label(lore, 18)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_reader.add_child(text)

func _label(value: String, size: int, display := false) -> Label:
	var n := UI.label(value, size, display)
	n.theme = THEME
	return n

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	closed.emit()
	queue_free()
