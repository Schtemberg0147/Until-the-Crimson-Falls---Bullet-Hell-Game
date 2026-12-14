extends Control

const GAME_ARENA_SCENE: String = "res://core/game_arena.tscn"

@onready var new_game_button: FantasyButton = %NewGameButton
@onready var continue_button: FantasyButton = %ContinueButton
@onready var settings_button: FantasyButton = %SettingsButton
@onready var credits_button: FantasyButton = %CreditsButton
@onready var exit_game_button: FantasyButton = %ExitGameButton
@onready var menu_layout: VBoxContainer = %MenuLayout

@onready var settings_overlay: ColorRect = %SettingsOverlay
@onready var volume_slider: HSlider = %VolumeSlider
@onready var volume_value_label: Label = %VolumeValueLabel
@onready var close_settings_button: Button = %CloseSettingsButton

@onready var credits_overlay: ColorRect = %CreditsOverlay
@onready var close_credits_button: Button = %CloseCreditsButton

@onready var menu_buttons: Array[FantasyButton] = [
	new_game_button,
	continue_button,
	settings_button,
	credits_button,
	exit_game_button,
]


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0

	get_viewport().size_changed.connect(_layout_menu_buttons)
	_layout_menu_buttons()

	# Configure Endless Mode button state from persistent save data
	continue_button.label_text = "Endless Mode"
	continue_button.button_enabled = GameState.endless_unlocked

	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_endless_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	exit_game_button.pressed.connect(_on_quit_button_pressed)

	close_settings_button.pressed.connect(_close_overlays)
	close_credits_button.pressed.connect(_close_overlays)
	volume_slider.value_changed.connect(_on_volume_changed)

	_sync_volume_slider()
	settings_overlay.visible = false
	credits_overlay.visible = false
	new_game_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and (settings_overlay.visible or credits_overlay.visible):
			_close_overlays()


func _layout_menu_buttons() -> void:
	var viewport_size := get_viewport_rect().size
	var spacing := viewport_size.y * 0.011
	var max_row_height := (viewport_size.y * 0.64 - spacing * 4.0) / 5.0
	var button_width := minf(viewport_size.x * 0.32, max_row_height * 5.13)
	var button_height := button_width / 5.13
	var layout_minimum := menu_layout.custom_minimum_size
	layout_minimum.x = button_width
	menu_layout.custom_minimum_size = layout_minimum
	menu_layout.add_theme_constant_override("separation", roundi(spacing))
	for button in menu_buttons:
		button.custom_minimum_size = Vector2(button_width, button_height)


func _on_new_game_pressed() -> void:
	GameState.is_endless = false
	GameState.reset_run_stats()
	get_tree().change_scene_to_file(GAME_ARENA_SCENE)


func _on_endless_pressed() -> void:
	if not GameState.endless_unlocked:
		return
	GameState.is_endless = true
	GameState.reset_run_stats()
	get_tree().change_scene_to_file(GAME_ARENA_SCENE)


func _on_settings_pressed() -> void:
	credits_overlay.visible = false
	_sync_volume_slider()
	settings_overlay.visible = true
	close_settings_button.grab_focus()


func _on_credits_pressed() -> void:
	settings_overlay.visible = false
	credits_overlay.visible = true
	close_credits_button.grab_focus()


func _close_overlays() -> void:
	settings_overlay.visible = false
	credits_overlay.visible = false
	new_game_button.grab_focus()


func _sync_volume_slider() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return
	var linear_vol: float = 0.0 if AudioServer.is_bus_mute(master_idx) else db_to_linear(AudioServer.get_bus_volume_db(master_idx))
	linear_vol = clampf(linear_vol, 0.0, 1.0)
	volume_slider.set_value_no_signal(linear_vol)
	volume_value_label.text = "%d%%" % int(round(linear_vol * 100.0))


func _on_volume_changed(value: float) -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return
	if value <= 0.001:
		AudioServer.set_bus_mute(master_idx, true)
	else:
		AudioServer.set_bus_mute(master_idx, false)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(value))
	volume_value_label.text = "%d%%" % int(round(value * 100.0))


func _on_quit_button_pressed() -> void:
	get_tree().quit()
