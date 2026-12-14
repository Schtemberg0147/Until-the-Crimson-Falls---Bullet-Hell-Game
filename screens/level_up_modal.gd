extends CanvasLayer

@export var use_custom_modal: bool = true

const UI = preload("res://screens/menu_ui.gd")
const CATEGORY_ICONS := {"Elemental": "✦", "Weapon": "⚔", "Parry": "◇", "Companion": "❖"}

var _choices: Array = []
var _on_selected: Callable
var _cards: Array[Button] = []
var _details: Array[VBoxContainer] = []
var _previous_focus: Control

func _ready() -> void:
	var content := UI.frame(self, Rect2(0.048, 0.22, 0.904, 0.56))
	content.add_child(UI.label("Choose an Upgrade", 38, true))
	var row := UI.row(content)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in 3:
		var card := UI.button("", _select.bind(i))
		UI.expand(card)
		row.add_child(card)
		_cards.append(card)
		var details := VBoxContainer.new()
		card.add_child(details)
		details.anchor_left = 0.07
		details.anchor_top = 0.08
		details.anchor_right = 0.93
		details.anchor_bottom = 0.92
		details.alignment = BoxContainer.ALIGNMENT_CENTER
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.add_theme_constant_override("separation", 8)
		_details.append(details)


func show_choices(choices: Array, on_selected: Callable) -> void:
	if choices.is_empty():
		return
	_previous_focus = get_viewport().gui_get_focus_owner()
	_choices = choices.duplicate()
	_on_selected = on_selected
	for i in _cards.size():
		_cards[i].visible = i < _choices.size()
		if not _cards[i].visible:
			continue
		var choice: Dictionary = _choices[i]
		var category: String = choice.get("category", "")
		var rank := int(choice.get("current_rank", 0))
		var details := _details[i]
		for child in details.get_children():
			details.remove_child(child)
			child.queue_free()
		details.add_child(UI.label("%d  /  %s" % [i + 1, category.to_upper()], 14))
		details.add_child(UI.label(CATEGORY_ICONS.get(category, "◇"), 28, true))
		var name_label := UI.label(choice.get("name", ""), 23, true)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(name_label)
		details.add_child(UI.label("Lv %d → Lv %d" % [rank, rank + 1], 17))
		var description := UI.label(choice.get("description", ""), 14)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(description)
		_cards[i].tooltip_text = description.text
	show()
	get_tree().paused = true
	_cards[0].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var index := [KEY_1, KEY_2, KEY_3].find(event.keycode)
	if index == -1:
		index = [KEY_KP_1, KEY_KP_2, KEY_KP_3].find(event.keycode)
	if index >= 0:
		get_viewport().set_input_as_handled()
		_select(index)


func _select(index: int) -> void:
	if not visible or index < 0 or index >= mini(_cards.size(), _choices.size()):
		return
	var upgrade: String = _choices[index].get("id", "")
	var callback := _on_selected
	hide()
	_choices.clear()
	_on_selected = Callable()
	get_tree().paused = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	if callback.is_valid():
		callback.call(upgrade)
