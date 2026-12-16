extends Control

const UI = preload("res://screens/menu_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const AUDIO = preload("res://screens/screen_audio.gd")
const PORTRAITS := [
	preload("res://screens/assets/menu/characters/frey_portrait.png"),
	preload("res://screens/assets/menu/characters/kyle_portrait.png")
]
const CHARACTERS := ["adult_mc", "mentor"]
const CARDS := [
	["Adult Protagonist", "Agile Hybrid", "Sword / Bow", "Elemental Convergence"],
	["One-Armed Mentor", "Azure Aura", "Aura Arm", "Sovereign Overdrive"]
]

var _character := 0
var _endless := false

func _ready() -> void:
	PREFS.apply()
	add_child(AUDIO.new())
	_endless = UI.select_endless and GameState.endless_unlocked
	_character = 1 if GameState.selected_character in ["mentor", "kyle"] else 0
	var content := UI.frame(self, Rect2(0.14, 0.13, 0.72, 0.74), false)
	content.add_child(UI.label("Choose Your Character", 40, true))
	var cards := UI.row(content)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var characters := ButtonGroup.new()
	for i in CARDS.size():
		var card: Array = CARDS[i]
		var button := UI.button("%s\n\n%s\n%s\n%s" % card, _select.bind(i))
		button.icon = PORTRAITS[i]
		button.add_theme_font_size_override("font_size", 19)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.toggle_mode = true
		button.button_group = characters
		button.button_pressed = i == _character
		UI.expand(button)
		cards.add_child(button)
	var modes := UI.row(content)
	var group := ButtonGroup.new()
	for endless: bool in [false, true]:
		var label := "ENDLESS MODE" if endless else "STANDARD 15:00"
		var mode := UI.button(label, _set_mode.bind(endless))
		mode.disabled = endless and not GameState.endless_unlocked
		if mode.disabled:
			mode.text = "ENDLESS  ·  Clear 15:00 to Unlock"
		mode.toggle_mode = true
		mode.button_group = group
		mode.button_pressed = _endless == endless
		UI.expand(mode)
		modes.add_child(mode)
	var actions := UI.row(content)
	var back := UI.button("BACK", _back)
	var start := UI.button("START RUN", _start)
	for action: Button in [back, start]:
		UI.expand(action)
		actions.add_child(action)
	start.grab_focus()


func _select(index: int) -> void:
	_character = index


func _set_mode(endless: bool) -> void:
	_endless = endless and GameState.endless_unlocked


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	UI.return_to_endless = UI.select_endless
	UI.switch_scene(get_tree(), "res://screens/main_menu_diorama.tscn")


func _start() -> void:
	GameState.selected_character = CHARACTERS[_character]
	GameState.is_endless = _endless and GameState.endless_unlocked
	GameState.reset_run_stats()
	UI.switch_scene(get_tree(), "res://core/game_arena.tscn")
