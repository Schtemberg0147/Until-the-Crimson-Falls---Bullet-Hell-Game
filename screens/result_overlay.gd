extends Control
const UI = preload("res://screens/menu_ui.gd")
const THEME = preload("res://screens/theme/gothic_theme.tres")
@export_enum("victory", "game_over") var result_kind := "game_over"
func _ready() -> void:
	set_as_top_level(true)
	await get_tree().create_timer(0.38, true, false, true).timeout
	if not is_inside_tree(): return
	get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS; theme = THEME; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new(); shade.color = Color(0.01, 0.01, 0.015, 0.76); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(shade)
	var panel := PanelContainer.new(); panel.anchor_left = 0.26; panel.anchor_top = 0.16; panel.anchor_right = 0.74; panel.anchor_bottom = 0.84; add_child(panel)
	var box := VBoxContainer.new(); box.alignment = BoxContainer.ALIGNMENT_CENTER; box.add_theme_constant_override("separation", 12); panel.add_child(box)
	var win := result_kind == "victory"
	box.add_child(_label("THE ECLIPSE BROKEN" if win else "FALLEN TO THE ECLIPSE", 34, true, Color("#c8ab72") if win else Color("#a56a62")))
	var secs := int(GameState.run_time_sec)
	box.add_child(_label("CLEAR TIME" if win else "TIME SURVIVED", 13))
	box.add_child(_label("%02d:%02d" % [secs / 60, secs % 60], 23, true))
	box.add_child(_label("SOVEREIGN  ·  %s" % GameState.awakening_progress if win else "SLAIN BY  ·  %s" % (GameState.slain_by if not GameState.slain_by.is_empty() else "THE ECLIPSE"), 17))
	box.add_child(_label("FOES VANQUISHED  ·  %d" % GameState.foes_vanquished, 17))
	var chronicle := "No chronicle unlocked this run."
	if not GameState.newly_unlocked_chronicles.is_empty():
		var e: Dictionary = ChronicleManager.get_chronicle(GameState.newly_unlocked_chronicles.back()); chronicle = "CHRONICLE UNLOCKED  ·  " + String(e.get("title", ""))
	box.add_child(_label(chronicle, 14))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); box.add_child(row)
	var primary := _button(row, "◇  ENDLESS MODE" if win else "◇  RETRY", _endless if win else _retry)
	_button(row, "◇  CHRONICLES" if win else "◇  LOADOUT", _chronicles if win else _loadout)
	_button(row, "◇  MAIN MENU", _menu)
	primary.grab_focus()
func _label(text: String, size: int, display := false, color := Color("#eee9df")) -> Label:
	var n := UI.label(text, size, display); n.theme = THEME; n.add_theme_color_override("font_color", color); return n
func _button(parent: Container, text: String, action: Callable) -> Button:
	var b := UI.button(text, action); b.theme = THEME; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; parent.add_child(b); return b
func _retry() -> void:
	get_tree().paused = false; Engine.time_scale = 1.0; get_tree().reload_current_scene()
func _menu() -> void:
	get_tree().paused = false; get_tree().change_scene_to_file("res://screens/main_menu.tscn")
func _loadout() -> void:
	get_tree().paused = false; get_tree().change_scene_to_file("res://screens/main_menu.tscn")
func _endless() -> void:
	GameState.is_endless = true; GameState.reset_run_stats(); get_tree().paused = false; get_tree().change_scene_to_file("res://core/game_arena.tscn")
func _chronicles() -> void:
	var scene := preload("res://screens/chronicles_overlay.tscn").instantiate()
	add_child(scene)
