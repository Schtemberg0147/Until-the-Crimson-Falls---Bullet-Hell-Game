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
	var layout := VBoxContainer.new(); layout.anchor_left = 0.06; layout.anchor_top = 0.10; layout.anchor_right = 0.94; layout.anchor_bottom = 0.90; layout.add_theme_constant_override("separation", 12); add_child(layout)
	var title := UI.label("CHOOSE A BLESSING", 34, true); title.theme = THEME; layout.add_child(title)
	var player := get_tree().get_first_node_in_group("player")
	var player_level := int(player.get("level")) if player and player.get("level") != null else 1
	var level := UI.label("LEVEL %d REACHED" % player_level, 14); level.theme = THEME; level.name = "LevelLabel"; layout.add_child(level)
	var row := HBoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; row.add_theme_constant_override("separation", 14); layout.add_child(row)
	for i in 4:
		var card := UI.button("", _select.bind(i)); card.theme = THEME; card.size_flags_horizontal = Control.SIZE_EXPAND_FILL; card.size_flags_vertical = Control.SIZE_EXPAND_FILL; row.add_child(card); _cards.append(card)
		var body := VBoxContainer.new(); body.theme = THEME; body.anchor_left = 0.08; body.anchor_top = 0.06; body.anchor_right = 0.92; body.anchor_bottom = 0.94; body.alignment = BoxContainer.ALIGNMENT_CENTER; body.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_theme_constant_override("separation", 9); card.add_child(body); _details.append(body)
	var footer := UI.label("[1–4] QUICK PICK  ·  [← →] NAVIGATE  ·  [HOVER TREE NODE] INSPECT  ·  [ENTER] CONFIRM", 13)
	footer.theme = THEME
	layout.add_child(footer)
func show_choices(choices: Array, on_selected: Callable) -> void:
	if choices.is_empty(): return
	_previous_focus = get_viewport().gui_get_focus_owner(); _choices = choices.duplicate(); _on_selected = on_selected
	var player := get_tree().get_first_node_in_group("player")
	var player_level := int(player.get("level")) if player and player.get("level") != null else 1
	var level_label := find_child("LevelLabel", true, false) as Label
	if level_label: level_label.text = "LEVEL %d REACHED" % player_level
	for i in 4:
		_cards[i].visible = i < _choices.size()
		if i >= _choices.size(): continue
		var choice: Dictionary = _choices[i]; var rank := int(choice.get("current_rank", 0)); var body := _details[i]
		for c in body.get_children(): body.remove_child(c); c.queue_free()
		for line in ["[%d]  ·  %s" % [i + 1, String(choice.get("category", "Blessing")).to_upper()], String(choice.get("name", "")), String(choice.get("tier_label", "NEW" if rank == 0 else "LV %d → LV %d" % [rank, rank + 1]))]:
			var label := UI.label(String(line), 20 if line == String(choice.get("name", "")) else 15, line == String(choice.get("name", ""))); label.theme = THEME; body.add_child(label)
		var icon := TextureRect.new()
		icon.texture = choice.get("icon") as Texture2D
		icon.custom_minimum_size = Vector2(52, 52)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(icon)
		var desc := UI.label(String(choice.get("short_desc", choice.get("description", ""))), 15); desc.theme = THEME; desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; body.add_child(desc)
		var delta := String(choice.get("stat_delta_text", choice.get("stat_delta", "")))
		var nodes: Array = choice.get("tree_nodes", [])
		if nodes.size() == 4:
			_add_tree(body, nodes)
		elif choice.has("mastery_stack"):
			body.add_child(UI.label("STACK ×%d · UNLIMITED" % int(choice["mastery_stack"]), 13))
		if not delta.is_empty():
			var stat := UI.label(delta, 14); stat.theme = THEME; body.add_child(stat)
		var penalty := String(choice.get("penalty_text", ""))
		if not penalty.is_empty():
			var pen_lbl := UI.label("TRADE-OFF: " + penalty, 13)
			pen_lbl.theme = THEME
			pen_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pen_lbl.add_theme_color_override("font_color", Color("#f0786c"))
			body.add_child(pen_lbl)
			_cards[i].tooltip_text = desc.text + "\nTrade-Off: " + penalty
		else:
			_cards[i].tooltip_text = desc.text
	show(); get_tree().paused = true; _cards[0].grab_focus()
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo: return
	var index := [KEY_1, KEY_2, KEY_3, KEY_4].find(event.keycode)
	if index < 0: index = [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4].find(event.keycode)
	if index >= 0: get_viewport().set_input_as_handled(); _select(index)
	elif event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
		var focus := get_viewport().gui_get_focus_owner()
		var current := _cards.find(focus)
		if current < 0: current = 0
		current = clampi(current + (-1 if event.keycode == KEY_LEFT else 1), 0, mini(3, _choices.size() - 1))
		_cards[current].grab_focus(); get_viewport().set_input_as_handled()
func _select(index: int) -> void:
	if not visible or index < 0 or index >= mini(4, _choices.size()): return
	AudioManager.play("sfx_blessing_click", 1.0) # the card click itself; the gate follows when it's applied
	var id := String(_choices[index].get("id", "")); var callback := _on_selected
	hide(); _choices.clear(); _on_selected = Callable(); get_tree().paused = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree(): _previous_focus.grab_focus()
	if callback.is_valid(): callback.call(id)

func _add_tree(body: VBoxContainer, nodes: Array) -> void:
	var plot := Control.new()
	plot.custom_minimum_size.y = 106
	plot.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(plot)
	plot.draw.connect(func() -> void:
		var points := _tree_points(plot.size.x)
		for edge in [[0, 1], [0, 2], [1, 3], [2, 3]]:
			plot.draw_line(points[edge[0]], points[edge[1]], Color("#a98d5c"), 1.5, true)
	)
	for index in 4:
		var data: Dictionary = nodes[index]
		var node := TextureButton.new()
		node.texture_normal = data.get("icon") as Texture2D
		node.ignore_texture_size = true
		node.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		node.custom_minimum_size = Vector2(28, 28)
		node.size = Vector2(28, 28)
		node.mouse_filter = Control.MOUSE_FILTER_STOP
		var slot_str := String(data.get("node_slot", data.get("tier", "")))
		var title_str := String(data.get("title", data.get("name", "")))
		var state_str := String(data.get("state", "locked")).to_upper()
		var note := "\nCan be collected alongside sibling branch" if slot_str.begins_with("T2") else ""
		var tip_text := "%s · %s\n%s\n%s%s" % [slot_str, title_str, state_str, String(data.get("short_desc", "")), note]
		node.tooltip_text = tip_text
		node.pressed.connect(func() -> void: get_viewport().set_input_as_handled())
		node.mouse_entered.connect(func() -> void:
			node.tooltip_text = tip_text
		)
		plot.add_child(node)
		plot.resized.connect(func() -> void: node.position = _tree_points(plot.size.x)[index] - node.size * 0.5)
		node.position = _tree_points(plot.size.x)[index] - node.size * 0.5
		var state := String(data.get("state", "locked"))
		node.modulate = Color.WHITE if state == "owned" or state == "offered" else Color("#a98d5c") if state == "available" else Color("#555861")

func _tree_points(width: float) -> Array[Vector2]:
	return [Vector2(width * 0.5, 14), Vector2(width * 0.27, 50), Vector2(width * 0.73, 50), Vector2(width * 0.5, 92)]
