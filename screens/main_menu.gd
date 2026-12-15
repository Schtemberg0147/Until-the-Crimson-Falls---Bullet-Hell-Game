extends Control

const UI = preload("res://screens/menu_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const AUDIO = preload("res://screens/screen_audio.gd")
const SETTINGS = preload("res://screens/settings_panel.gd")
const ART := "res://screens/assets/menu/"
const ARENA := "res://core/game_arena.tscn"
const IDS := [
	["frey", "kyle", "shirou"],
	["sword_dawnblade", "greatsword", "ward_staff"],
	["bow_galerecurve", "crossbow", "ward_focus"]
]
const NAMES := [["Frey", "Kyle", "Shirou"], ["Dawnblade", "Greatsword", "Ward Staff"], ["Galerecurve", "Crossbow", "Ward Focus"]]
const NOTES := [
	["Agile hybrid   ·   100 HP   ·   210 speed", "Heavy bruiser   ·   140 HP   ·   150 guard", "Ward scholar   ·   110 HP   ·   115 guard"],
	["Slash on tap. Hold to charge the blade.", "A broad iron blade for the charged cleave.", "Channel the melee strike through a ward."],
	["Tap to shoot. Hold for a piercing shot.", "Aim the charged shot along the crossbow rail.", "Release the ranged shot through a focus."]
]
const ROWS := ["CHARACTER", "PRIMARY   /   LMB", "SECONDARY   /   RMB"]

@onready var column: VBoxContainer = $Column
@onready var game_logo: TextureRect = $GameLogo
@onready var stage: Node2D = $CharacterStage
@onready var endless_background: TextureRect = $Courtyard/EndlessBackground
@onready var animator: AnimationPlayer = $CharacterStage/AnimationPlayer
var picks: Array[int] = [0, 0, 0]
var tiles: Array = []
var notes: Array[Label] = []
var skins: Dictionary = {}
var loadout := false
var endless := false
var launching := false
var overlay: Control
var restore: Control
var settings_open := false
var slide: Tween
var tint: Tween
var flash: Tween
var stage_scale := 1.0
var body_height := 90.0
var hovering_endless := false
var endless_preview := false
var transparent_focus := StyleBoxEmpty.new()
const STAGE_POSITION := Vector2(0.735, 0.88)

func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	PREFS.apply()
	add_child(AUDIO.new())
	for state: String in ["idle", "hover", "focused", "pressed", "disabled", "normal_mode", "endless_mode"]:
		var box := StyleBoxTexture.new()
		var source := load(ART + "buttons/button_" + state + ".png") as Texture2D
		var cropped := AtlasTexture.new()
		cropped.atlas = source
		cropped.region = source.get_image().get_used_rect()
		box.texture = cropped
		for side in [SIDE_LEFT, SIDE_RIGHT]:
			box.set_texture_margin(side, 88)
			box.set_content_margin(side, 18)
		for side in [SIDE_TOP, SIDE_BOTTOM]:
			box.set_texture_margin(side, 14)
			box.set_content_margin(side, 6)
		skins[state] = box
	picks[0] = maxi(0, IDS[0].find(GameState.get_canonical_character_id()))
	picks[1] = maxi(0, IDS[1].find(GameState.selected_primary))
	picks[2] = maxi(0, IDS[2].find(GameState.selected_secondary))
	resized.connect(_layout_stage)
	_layout_stage()
	_update_stage(false)
	$CharacterStage/PrimaryHandSocket.position = Vector2(21, -53)
	$CharacterStage/SecondaryBackSocket.position = Vector2(-16, -65)
	animator.play("idle")
	_main()


func _layout_stage() -> void:
	if launching:
		return
	stage_scale = minf(size.y * 0.86, size.x * 0.52) / 1536.0
	stage.scale = Vector2.ONE * stage_scale
	stage.position = size * Vector2(0.75, 0.52)
	if not loadout and column.get_child_count() > 0:
		_size_menu_buttons()


func _size_menu_buttons() -> void:
	var available_height := size.y * (column.anchor_bottom - column.anchor_top)
	var button_height := minf(size.x * 0.358 / 5.2, (available_height - 65.0) / 5.0)
	for child in column.get_children():
		if child is Button:
			child.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			child.custom_minimum_size = Vector2(button_height * 5.2, button_height)


func _clear_column() -> void:
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	tiles.clear()
	notes.clear()


func _main() -> void:
	loadout = false
	_set_weapon_preview(false)
	_clear_column()
	game_logo.show()
	$MenuRule.show()
	column.anchor_top = $MenuRule.anchor_bottom
	hovering_endless = false
	var play := _action(column, "PLAY", _open_loadout.bind(false), "normal_mode")
	var abyss := _action(column, "ENDLESS MODE", _open_loadout.bind(true), "endless_mode")
	abyss.disabled = not GameState.endless_unlocked
	abyss.mouse_entered.connect(func() -> void:
		hovering_endless = true
		_refresh_preview(abyss)
	)
	abyss.mouse_exited.connect(func() -> void:
		hovering_endless = false
		if not loadout and column.visible:
			_tint(false)
	)
	abyss.focus_entered.connect(_refresh_preview.bind(abyss))
	abyss.focus_exited.connect(_refresh_preview.bind(abyss))
	if abyss.disabled:
		column.add_child(UI.label("Clear 15:00 to Unlock", 13))
	_action(column, "ACHIEVEMENTS", _achievements)
	_action(column, "SETTINGS", _settings)
	_action(column, "EXIT", _confirm_exit)
	for child in column.get_children():
		if child is Button:
			child.custom_minimum_size.y = 54
			child.add_theme_font_size_override("font_size", 17)
	play.grab_focus()
	_tint(false)
	_size_menu_buttons()

func _refresh_preview(abyss: Button) -> void:
	if not loadout and column.visible and not abyss.is_queued_for_deletion():
		_tint(hovering_endless or abyss.has_focus())

func _action(parent: Container, caption: String, callback: Callable, idle_skin: String = "idle") -> Button:
	var button := UI.button(caption, callback)
	button.add_theme_stylebox_override("normal", skins[idle_skin])
	button.add_theme_stylebox_override("hover", skins["endless_mode" if idle_skin == "endless_mode" else "hover"])
	button.add_theme_stylebox_override("pressed", skins["pressed"])
	button.add_theme_stylebox_override("disabled", skins["disabled"])
	button.add_theme_stylebox_override("focus", transparent_focus)
	button.focus_entered.connect(func() -> void:
		button.add_theme_stylebox_override("normal", skins["endless_mode" if idle_skin == "endless_mode" else "focused"])
	)
	button.focus_exited.connect(func() -> void:
		button.add_theme_stylebox_override("normal", skins[idle_skin])
	)
	parent.add_child(button)
	UI.expand(button)
	if parent == column and not loadout:
		var artwork := TextureRect.new()
		artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		artwork.stretch_mode = TextureRect.STRETCH_SCALE
		artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
		artwork.show_behind_parent = true
		button.add_child(artwork)
		for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.draw.connect(func() -> void:
			var texture_state := idle_skin
			if button.disabled:
				texture_state = "disabled"
			elif button.is_pressed():
				texture_state = "pressed"
			elif button.has_focus():
				texture_state = "endless_mode" if idle_skin == "endless_mode" else "focused"
			elif button.is_hovered():
				texture_state = "hover"
			artwork.texture = skins[texture_state].texture
		)
		# Focus changes must preserve the aspect-fitted artwork.
		for connection in button.focus_entered.get_connections():
			button.focus_entered.disconnect(connection.callable)
		for connection in button.focus_exited.get_connections():
			button.focus_exited.disconnect(connection.callable)
		button.focus_entered.connect(button.queue_redraw)
		button.focus_exited.connect(button.queue_redraw)
	return button


func _open_loadout(is_endless: bool) -> void:
	if launching or (is_endless and not GameState.endless_unlocked):
		return
	endless = is_endless
	GameState.is_endless = endless
	loadout = true
	_set_weapon_preview(true)
	game_logo.hide()
	$MenuRule.hide()
	column.anchor_top = game_logo.anchor_top
	_clear_column()
	column.add_child(UI.label("CHOOSE YOUR LOADOUT", 31, true))
	column.add_child(UI.label("ENDLESS · ABYSS" if endless else "STANDARD · 15:00", 14))
	for group in 3:
		var heading := UI.label(ROWS[group], 13)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(heading)
		var row := UI.row(column)
		var buttons: Array[Button] = []
		for index in 3:
			var tile := _action(row, NAMES[group][index], _pick.bind(group, index))
			tile.icon = load(_texture_path(group, index, true))
			tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tile.add_theme_constant_override("icon_max_width", 32)
			tile.add_theme_font_size_override("font_size", 14)
			buttons.append(tile)
		tiles.append(buttons)
		var description := UI.label("", 14)
		column.add_child(description)
		notes.append(description)
	var actions := UI.row(column)
	_action(actions, "BACK", _back)
	var start := _action(actions, "START", _start)
	_sync_loadout()
	start.grab_focus()
	_enter_column()
	_tint(endless)


func _pick(group: int, index: int) -> void:
	if launching:
		return
	picks[group] = index
	_sync_loadout()
	_update_stage(true)


func _sync_loadout() -> void:
	GameState.selected_character = IDS[0][picks[0]]
	GameState.selected_primary = IDS[1][picks[1]]
	GameState.selected_secondary = IDS[2][picks[2]]
	for group in 3:
		notes[group].text = NOTES[group][picks[group]]
		for index in 3:
			var tile: Button = tiles[group][index]
			tile.text = ("◆ " if index == picks[group] else "") + String(NAMES[group][index])


func _texture_path(group: int, index: int, portrait: bool = false) -> String:
	var id: String = IDS[group][index]
	if group == 0:
		return ART + "characters/" + id + ("_portrait.png" if portrait else ".png")
	return ART + "characters/weapons/" + id + ".png"

func _set_weapon_preview(enabled: bool) -> void:
	$CharacterStage/MenuProtagonist.visible = not enabled
	$CharacterStage/CharacterBodySocket.visible = enabled
	$CharacterStage/SecondaryBackSocket.visible = enabled
	$CharacterStage/PrimaryHandSocket.visible = enabled


func _update_stage(highlight: bool) -> void:
	var sockets := [$CharacterStage/CharacterBodySocket, $CharacterStage/PrimaryHandSocket, $CharacterStage/SecondaryBackSocket]
	for group in 3:
		sockets[group].texture = load(_texture_path(group, picks[group]))
	var body := $CharacterStage/CharacterBodySocket as Sprite2D
	var bounds := body.texture.get_image().get_used_rect()
	if bounds.has_area():
		body_height = float(bounds.size.y)
		body.offset = body.texture.get_size() * 0.5 - Vector2(bounds.get_center().x, bounds.end.y)
	_layout_stage()
	if highlight:
		if flash:
			flash.kill()
		stage.modulate = Color(1.28, 1.22, 1.12)
		flash = create_tween()
		flash.tween_property(stage, "modulate", Color.WHITE, 0.12)


func _enter_column() -> void:
	if slide:
		slide.kill()
	column.modulate.a = 0.15
	column.offset_left = -size.x * 0.018
	slide = create_tween().set_parallel(true)
	slide.tween_property(column, "offset_left", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	slide.tween_property(column, "modulate:a", 1.0, 0.18)


func _tint(abyss: bool) -> void:
	if endless_preview == abyss:
		return
	endless_preview = abyss
	if tint:
		tint.kill()
	tint = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tint.tween_property(endless_background, "modulate:a", 1.0 if abyss else 0.0, 0.5)


func _back() -> void:
	_main()
	_enter_column()


func _start() -> void:
	if launching:
		return
	launching = true
	for b: Button in column.find_children("*", "Button", true, false):
		b.disabled = true
	if slide:
		slide.kill()
	if flash:
		flash.kill()
	animator.play("leap_to_castle")
	var leap := create_tween().set_parallel(true)
	leap.tween_property(column, "offset_left", -size.x * 0.05, 0.20)
	leap.tween_property(column, "modulate:a", 0.0, 0.20)
	leap.tween_property($Footer, "modulate:a", 0.0, 0.20)
	leap.tween_property(stage, "scale", Vector2(1.09, 0.80) * stage_scale, 0.10)
	leap.tween_method(_leap_pose, 0.0, 1.0, 0.60).set_delay(0.10)
	leap.tween_property($Blackout, "modulate:a", 1.0, 0.26).set_delay(0.44)
	await leap.finished
	GameState.reset_run_stats()
	UI.switch_scene(get_tree(), "res://core/game_arena.tscn")


func _leap_pose(t: float) -> void:
	var point := STAGE_POSITION.lerp(Vector2(0.71, 0.215), t)
	point.y -= 0.19 * sin(PI * t)
	stage.position = point * size
	stage.scale = Vector2(1.09, 0.80).lerp(Vector2.ONE * 0.045, t) * stage_scale


func _open_overlay() -> void:
	restore = get_viewport().gui_get_focus_owner()
	game_logo.hide()
	$MenuRule.hide()
	column.hide()
	$Footer.hide()


func _restore_column() -> void:
	overlay = null
	settings_open = false
	game_logo.visible = not loadout
	$MenuRule.visible = not loadout
	column.show()
	$Footer.show()
	if is_instance_valid(restore):
		restore.grab_focus()


func _close_dialog() -> void:
	overlay.hide()
	overlay.queue_free()
	_restore_column()


func _dialog(bounds: Rect2) -> VBoxContainer:
	_open_overlay()
	var content := UI.frame(self, bounds)
	overlay = content.get_parent().get_parent()
	return content


func _settings() -> void:
	_open_overlay()
	settings_open = true
	var settings := SETTINGS.new()
	settings.dismissed.connect(_restore_column)
	add_child(settings)


func _achievements() -> void:
	_open_overlay()
	var chronicles := load("res://screens/chronicles_overlay.tscn").instantiate() as Control
	overlay = chronicles
	chronicles.closed.connect(_restore_column)
	add_child(chronicles)


func _confirm_exit() -> void:
	var content := _dialog(Rect2(0.32, 0.35, 0.36, 0.30))
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(UI.label("Exit the game?", 30, true))
	var row := UI.row(content)
	var cancel := _action(row, "CANCEL", _close_dialog)
	_action(row, "EXIT", get_tree().quit)
	cancel.grab_focus()


func _input(event: InputEvent) -> void:
	if launching:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		var focused_button := get_viewport().gui_get_focus_owner() as Button
		if focused_button and column.is_ancestor_of(focused_button) and not focused_button.disabled:
			get_viewport().set_input_as_handled()
			focused_button.pressed.emit()
			return
	if event is InputEventKey and event.pressed:
		var nav := {KEY_W: SIDE_TOP, KEY_A: SIDE_LEFT, KEY_S: SIDE_BOTTOM, KEY_D: SIDE_RIGHT}
		if nav.has(event.physical_keycode) or nav.has(event.keycode):
			get_viewport().set_input_as_handled()
			var focused := get_viewport().gui_get_focus_owner()
			if focused:
				var direction: int = nav.get(event.physical_keycode, nav.get(event.keycode, SIDE_BOTTOM))
				var next := focused.find_valid_focus_neighbor(direction)
				if next:
					next.grab_focus()
			return
	var pad_back: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
	if settings_open or event.is_echo() or not (event.is_action_pressed("ui_cancel") or pad_back):
		return
	get_viewport().set_input_as_handled()
	if is_instance_valid(overlay):
		_close_dialog()
	elif loadout:
		_back()
	else:
		_confirm_exit()
