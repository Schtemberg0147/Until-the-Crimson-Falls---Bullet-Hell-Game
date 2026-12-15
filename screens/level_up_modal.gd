extends CanvasLayer
@export var use_custom_modal: bool = true
const UI = preload("res://screens/menu_ui.gd")
const THEME = preload("res://screens/theme/gothic_theme.tres")
const CATEGORY_ICONS := {"Elemental": "✧", "Weapon": "⚔", "Parry": "◇", "Companion": "❖"}
var _choices: Array = []
var _on_selected: Callable
var _cards: Array[Button] = []
var _details: Array[VBoxContainer] = []
var _previous_focus: Control
var _overlay: Control
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new(); shade.name = "Dim"; shade.color = Color(0.01, 0.01, 0.015, 0.74); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(shade)
	var layout := VBoxContainer.new(); layout.anchor_left = 0.06; layout.anchor_top = 0.17; layout.anchor_right = 0.94; layout.anchor_bottom = 0.83; layout.add_theme_constant_override("separation", 10); add_child(layout)
	var title := UI.label("CHOOSE A BLESSING", 34, true); title.theme = THEME; layout.add_child(title)
	var player := get_tree().get_first_node_in_group("player")
	var player_level := int(player.get("level")) if player and player.get("level") != null else 1
	var level := UI.label("LEVEL %d REACHED" % player_level, 14); level.theme = THEME; level.name = "LevelLabel"; layout.add_child(level)
	var row := HBoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; row.add_theme_constant_override("separation", 14); layout.add_child(row)
	for i in 3:
		var card := UI.button("", _select.bind(i)); card.theme = THEME; card.size_flags_horizontal = Control.SIZE_EXPAND_FILL; card.size_flags_vertical = Control.SIZE_EXPAND_FILL; row.add_child(card); _cards.append(card)
		var body := VBoxContainer.new(); body.theme = THEME; body.anchor_left = 0.08; body.anchor_top = 0.06; body.anchor_right = 0.92; body.anchor_bottom = 0.94; body.alignment = BoxContainer.ALIGNMENT_CENTER; body.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_theme_constant_override("separation", 9); card.add_child(body); _details.append(body)
func show_choices(choices: Array, on_selected: Callable) -> void:
	if choices.is_empty(): return
	_previous_focus = get_viewport().gui_get_focus_owner(); _choices = choices.duplicate(); _on_selected = on_selected
	var player := get_tree().get_first_node_in_group("player")
	var player_level := int(player.get("level")) if player and player.get("level") != null else 1
	var level_label := find_child("LevelLabel", true, false) as Label
	if level_label: level_label.text = "LEVEL %d REACHED" % player_level
	for i in 3:
		_cards[i].visible = i < _choices.size()
		if i >= _choices.size(): continue
		var choice: Dictionary = _choices[i]; var rank := int(choice.get("current_rank", 0)); var body := _details[i]
		for c in body.get_children(): body.remove_child(c); c.queue_free()
		for line in ["[%d]  ·  %s" % [i + 1, String(choice.get("category", "Blessing")).to_upper()], CATEGORY_ICONS.get(choice.get("category", ""), "◇"), String(choice.get("name", "")), ("LV %d → LV %d" % [rank, rank + 1]) if rank > 0 else "NEW"]:
			var label := UI.label(String(line), 20 if line == String(choice.get("name", "")) else 15, line == String(choice.get("name", ""))); label.theme = THEME; body.add_child(label)
		var desc := UI.label(String(choice.get("description", "")), 15); desc.theme = THEME; desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; body.add_child(desc)
		var delta := String(choice.get("stat_delta", choice.get("delta_text", "")))
		if not delta.is_empty():
			var stat := UI.label(delta, 14); stat.theme = THEME; body.add_child(stat)
		_cards[i].tooltip_text = desc.text
	show(); get_tree().paused = true; _cards[0].grab_focus()
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo: return
	var index := [KEY_1, KEY_2, KEY_3].find(event.keycode)
	if index < 0: index = [KEY_KP_1, KEY_KP_2, KEY_KP_3].find(event.keycode)
	if index >= 0: get_viewport().set_input_as_handled(); _select(index)
	elif event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
		var focus := get_viewport().gui_get_focus_owner()
		var current := _cards.find(focus)
		if current < 0: current = 0
		current = clampi(current + (-1 if event.keycode == KEY_LEFT else 1), 0, mini(2, _choices.size() - 1))
		_cards[current].grab_focus(); get_viewport().set_input_as_handled()
func _select(index: int) -> void:
	if not visible or index < 0 or index >= mini(3, _choices.size()): return
	var id := String(_choices[index].get("id", "")); var callback := _on_selected
	hide(); _choices.clear(); _on_selected = Callable(); get_tree().paused = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree(): _previous_focus.grab_focus()
	if callback.is_valid(): callback.call(id)
