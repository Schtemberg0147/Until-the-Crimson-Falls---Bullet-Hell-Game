extends CanvasLayer

const UI = preload("res://screens/menu_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const SETTINGS = preload("res://screens/settings_panel.gd")
const AUDIO = preload("res://screens/screen_audio.gd")
const MAIN_MENU := "res://screens/main_menu_diorama.tscn"

var _arena: Node
var _player: Node2D
var _spawner: Node
var _audio: Node
var _panel: Control
var _settings: Control
var _modal: CanvasLayer
var _previous_focus: Control
var _settings_button: Button
var _leave_button: Button
var _pause_scene: Control
var _result_scene: Control
var _confirming := false
var _opened := false
var _ended := false
var _result_ready := false
var _leaving := false
var _was_paused := false
var _old_hp: float
var _boss_hp: Dictionary = {}
var _shake: Tween
var _camera_base := Vector2.ZERO

func setup(arena: Node, player: Node, spawner: Node) -> void:
	_arena = arena
	_player = player as Node2D
	_spawner = spawner
	_old_hp = float(player.get("current_hp"))
	player.connect("hp_changed", _on_player_hp)
	player.connect("parry_succeeded", _parry_feedback)
	player.connect("died", _schedule_result.bind(false, false))
	spawner.connect("boss_spawned", _watch_boss)
	spawner.connect("victory_achieved", _on_victory)
	var old_result := _arena.get_node_or_null("RunResultOverlay") as CanvasLayer
	if old_result:
		old_result.visibility_changed.connect(func() -> void:
			if old_result.visible:
				old_result.hide()
		)


func _ready() -> void:
	layer = 13
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_quit_on_go_back(false)
	PREFS.apply()
	_audio = AUDIO.new()
	add_child(_audio)


func request_pause() -> void:
	if _leaving or _ended or _opened or is_instance_valid(_settings):
		return
	if is_instance_valid(_pause_scene) or is_instance_valid(_result_scene):
		return
	_open_pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_pressed()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if DisplayServer.get_name() != "headless" and not get_tree().paused:
			request_pause()


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	if _handle_back_pressed():
		get_viewport().set_input_as_handled()


func _handle_back_pressed() -> bool:
	if _leaving or is_instance_valid(_settings):
		return false
	if is_instance_valid(_pause_scene) and _pause_scene.has_method("has_sub_overlay") and _pause_scene.has_sub_overlay():
		return false
	if is_instance_valid(_result_scene) and _result_scene.has_method("has_sub_overlay") and _result_scene.has_sub_overlay():
		return false
	if _result_ready:
		_go_to_menu()
	elif _ended:
		return true
	elif _opened:
		_resume()
	else:
		_open_pause()
	return true


func _open_pause() -> void:
	_previous_focus = get_viewport().gui_get_focus_owner()
	_clear_shake()
	_was_paused = get_tree().paused
	_modal = _arena.get("_custom_level_up_modal") as CanvasLayer
	if is_instance_valid(_modal) and _modal.visible:
		_modal.hide()
	else:
		_modal = null
	get_tree().paused = true
	_opened = true
	_show_pause_actions()


func _show_pause_actions(restore_leave_focus: bool = false) -> void:
	_confirming = false
	if is_instance_valid(_pause_scene): _pause_scene.queue_free()
	_pause_scene = load("res://screens/pause_menu.tscn").instantiate() as Control
	_pause_scene.dismissed.connect(_pause_dismissed)
	add_child(_pause_scene)


func _pause_dismissed() -> void:
	_pause_scene = null
	_opened = false
	if is_instance_valid(_modal): _modal.show()
	get_tree().paused = _was_paused
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree(): _previous_focus.grab_focus()


func _open_settings() -> void:
	_panel.hide()
	_settings = SETTINGS.new()
	_settings.dismissed.connect(func() -> void:
		_settings = null
		_panel.show()
		_settings_button.grab_focus()
	)
	add_child(_settings)


func _confirm_leave() -> void:
	_confirming = true
	var content := _new_panel(Rect2(0.30, 0.29, 0.40, 0.42))
	content.add_child(UI.label("Abandon this run?", 33, true))
	var row := UI.row(content)
	var cancel := UI.button("CANCEL", _show_pause_actions.bind(true))
	var leave := UI.button("MAIN MENU", _go_to_menu)
	for action: Button in [cancel, leave]:
		UI.expand(action)
		row.add_child(action)
	cancel.grab_focus()


func _resume() -> void:
	if is_instance_valid(_pause_scene):
		_pause_scene.call("_resume")
		return
	if _confirming:
		_show_pause_actions(true)
		return
	_close_panel()
	_opened = false
	if is_instance_valid(_modal):
		_modal.show()
	get_tree().paused = _was_paused
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()


func _on_victory(first_unlock: bool) -> void:
	_schedule_result(true, first_unlock)


func _schedule_result(victory: bool, first_unlock: bool) -> void:
	if _ended:
		return
	_ended = true
	_clear_shake()
	_close_panel()
	if is_instance_valid(_settings):
		_settings.hide()
		_settings.queue_free()
		_settings = null
	var delay := get_tree().create_timer(0.38, true, false, true)
	await delay.timeout
	if not is_inside_tree():
		return
	if is_instance_valid(_spawner) and _spawner.get("elapsed_time") != null:
		GameState.run_time_sec = float(_spawner.get("elapsed_time"))
	var scene_path := "res://screens/victory.tscn" if victory else "res://screens/game_over.tscn"
	_result_scene = load(scene_path).instantiate() as Control
	add_child(_result_scene)
	_result_ready = true


func _new_panel(bounds: Rect2) -> VBoxContainer:
	_close_panel()
	var content := UI.frame(self, bounds)
	_panel = content.get_parent().get_parent() as Control
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	return content


func _close_panel() -> void:
	if is_instance_valid(_panel):
		_panel.hide()
		_panel.queue_free()
	_panel = null


func _go_to_menu() -> void:
	if not _leaving:
		_leaving = true
		UI.switch_scene(get_tree(), MAIN_MENU)


func _retry() -> void:
	if _leaving:
		return
	_leaving = true
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _watch_boss(boss: Node2D) -> void:
	if boss.has_signal("boss_hp_changed"):
		var id := boss.get_instance_id()
		_boss_hp[id] = float(boss.get("current_hp"))
		boss.connect("boss_hp_changed", _on_boss_hp.bind(boss))
		boss.tree_exiting.connect(func() -> void: _boss_hp.erase(id))


func _on_boss_hp(current: float, _maximum: float, _name: String, boss: Node2D) -> void:
	var id := boss.get_instance_id()
	var damage := float(_boss_hp.get(id, current)) - current
	_boss_hp[id] = current
	if damage > 0.0:
		_damage_number(boss, damage, false)


func _on_player_hp(current: float, _maximum: float) -> void:
	var damage := _old_hp - current
	_old_hp = current
	if damage > 0.0:
		_audio.cue()
		_damage_number(_player, damage, true)
		_shake_camera(5.0)


func _parry_feedback() -> void:
	_audio.cue()
	_shake_camera(3.0)


func _damage_number(target: Node2D, damage: float, incoming: bool) -> void:
	if not bool(PREFS.read("comfort", "damage_numbers", true)):
		return
	var number := UI.label(("−" if incoming else "") + str(maxi(1, roundi(damage))), 20)
	number.theme = UI.THEME
	number.modulate = Color("#f39088") if incoming else UI.INK
	add_child(number)
	number.position = target.get_global_transform_with_canvas().origin - Vector2(number.get_minimum_size().x * 0.5, 36)
	if String(PREFS.read("comfort", "flash_intensity", "Normal")) == "Reduced":
		number.modulate.a = 0.55
	var fade := create_tween().set_parallel(true)
	fade.tween_property(number, "position:y", number.position.y - 22.0, 0.48)
	fade.tween_property(number, "modulate:a", 0.0, 0.35).set_delay(0.13)
	fade.chain().tween_callback(number.queue_free)


func _shake_camera(strength: float) -> void:
	var shake_level := String(PREFS.read("comfort", "shake_level", "Med" if bool(PREFS.read("comfort", "shake", true)) else "Off"))
	if shake_level == "Off":
		return
	strength *= 1.7 if shake_level == "High" else 0.65 if shake_level == "Med" else 0.0
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	if _shake and _shake.is_valid():
		_shake.kill()
	else:
		_camera_base = camera.offset
	camera.offset = _camera_base + Vector2(strength, -strength * 0.6)
	_shake = create_tween()
	_shake.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_shake.tween_property(camera, "offset", _camera_base - Vector2(strength * 0.45, 0), 0.06)
	_shake.tween_property(camera, "offset", _camera_base, 0.09)


func _clear_shake() -> void:
	if _shake and _shake.is_valid():
		_shake.kill()
		var camera := get_viewport().get_camera_2d()
		if camera:
			camera.offset = _camera_base
