extends Control
## Temporary character picker for testing sprites: open character_picker.tscn and press F6.
## shortcut: default weapons only, delete once the real loadout menu exists in screens/.

const GAME_ARENA_SCENE: String = "res://core/game_arena.tscn"


func _ready() -> void:
	for character in CharacterDatabase.get_all_characters():
		var button: Button = Button.new()
		button.text = character["name"]
		button.custom_minimum_size = Vector2(260, 56)
		button.pressed.connect(_play.bind(character))
		$Buttons.add_child(button)
	($Buttons.get_child(1) as Button).grab_focus() # child 0 is the title


func _play(character: Dictionary) -> void:
	GameState.selected_character = character["id"]
	GameState.selected_primary = character["default_primary"]
	GameState.selected_secondary = character["default_secondary"]
	GameState.is_endless = false
	GameState.reset_run_stats()
	get_tree().change_scene_to_file(GAME_ARENA_SCENE)
