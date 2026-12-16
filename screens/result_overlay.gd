extends Control

const GOTHIC = preload("res://screens/gothic_ui.gd")
const UI = preload("res://screens/menu_ui.gd")
const THEME = preload("res://screens/theme/gothic_theme.tres")

@export_enum("victory", "game_over") var result_kind := "game_over"

var _scrim: ResultVignette
var _main_stack: VBoxContainer
var _panel: GothicUI.GothicPanel
var _chronicles_modal: Control
var _chronicles_return_focus: Control
var _buttons: Array[GothicUI.GothicButton] = []


class ResultVignette extends Control:
	var is_victory: bool = false

	func _init(win: bool) -> void:
		is_victory = win
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var base_col := Color(0.025, 0.032, 0.042, 0.74) if is_victory else Color(0.065, 0.012, 0.018, 0.80)
		draw_rect(Rect2(Vector2.ZERO, size), base_col)
		# Subtle vignette edge accents
		var edge_col := Color(0.28, 0.22, 0.12, 0.14) if is_victory else Color(0.32, 0.03, 0.05, 0.26)
		var bar_h: float = size.y * 0.16
		draw_rect(Rect2(0, 0, size.x, bar_h), edge_col)
		draw_rect(Rect2(0, size.y - bar_h, size.x, bar_h), edge_col)


class ResultCrestHeader extends Control:
	var is_victory: bool = false

	func _init(win: bool) -> void:
		is_victory = win
		custom_minimum_size = Vector2(0, 72)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		var gold := GothicUI.GOLD_MID
		var bright := GothicUI.GOLD_BRIGHT

		if is_victory:
			# Outstretched golden wing flourishes flanking dawn sword emblem
			for dir in [-1.0, 1.0]:
				draw_line(c + Vector2(dir * 38.0, 0), c + Vector2(dir * 165.0, 0), GothicUI.GOLD_DIM, 1.1, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(dir * 18.0, -4.0),
					c + Vector2(dir * 52.0, -18.0),
					c + Vector2(dir * 40.0, 0.0),
					c + Vector2(dir * 48.0, 10.0),
					c + Vector2(dir * 20.0, 12.0),
				]), gold, 1.6, true)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-18, -16), c + Vector2(0, -28), c + Vector2(18, -16),
				c + Vector2(14, 12), c + Vector2(0, 26), c + Vector2(-14, 12),
			]), Color("#161A24"))
			draw_line(c + Vector2(0, -34), c + Vector2(0, 32), bright, 2.5, true)
			draw_line(c + Vector2(-14, -10), c + Vector2(14, -10), bright, 2.0, true)
		else:
			# Thorned eclipse shield & vertical blade
			var sh := PackedVector2Array([
				c + Vector2(-21, -20), c + Vector2(0, -28), c + Vector2(21, -20),
				c + Vector2(17, 12), c + Vector2(0, 28), c + Vector2(-17, 12),
			])
			draw_colored_polygon(sh, Color("#1A141A"))
			var loop := sh.duplicate()
			loop.append(sh[0])
			draw_polyline(loop, gold, 1.7, true)
			draw_line(c + Vector2(0, -34), c + Vector2(0, 34), bright, 2.4, true)
			draw_line(c + Vector2(-16, -10), c + Vector2(16, -10), gold, 1.8, true)
			for dir in [-1.0, 1.0]:
				draw_polyline(PackedVector2Array([
					c + Vector2(dir * 32.0, -8.0),
					c + Vector2(dir * 21.0, -14.0),
					c + Vector2(dir * 29.0, 6.0),
				]), gold, 1.3, true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = THEME
	get_tree().paused = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var win := result_kind == "victory"

	_scrim = ResultVignette.new(win)
	add_child(_scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_main_stack = VBoxContainer.new()
	_main_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	_main_stack.add_theme_constant_override("separation", 18)
	center.add_child(_main_stack)

	var accent := GothicUI.GOLD_MID if win else Color("#A9363D")
	_panel = GothicUI.GothicPanel.new(40, 28, accent)
	_panel.custom_minimum_size = Vector2(780, 420)
	_main_stack.add_child(_panel)
	get_viewport().size_changed.connect(_sync_panel_size)
	_sync_panel_size()

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)

	box.add_child(ResultCrestHeader.new(win))

	var title_text := "THE ECLIPSE BROKEN" if win else "FALLEN TO THE ECLIPSE"
	var title_col := Color("#ECD092") if win else Color("#E2C384")
	box.add_child(GothicUI.make_label(title_text, 36, true, title_col))

	var mode_str := "ENDLESS MODE" if GameState.is_endless else "STANDARD MODE"
	var char_str := GameState.get_canonical_character_id().to_upper()
	var sub_text := ("VICTORY  ·  %s  ·  %s" if win else "%s  ·  %s") % [mode_str, char_str]
	box.add_child(GothicUI.make_label(sub_text, 14, false, GothicUI.INK_SECONDARY))

	box.add_child(GothicUI.GothicDivider.new("diamond", 14.0))

	# 3-Column Stat Strip
	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 0)
	box.add_child(stats_row)

	var time_val := GothicUI.format_time(GameState.run_time_sec)
	_add_stat_col(stats_row, "CLEAR TIME" if win else "TIME SURVIVED", time_val)
	_add_stat_sep(stats_row)

	if win:
		var prog := GameState.awakening_progress.strip_edges()
		var awake_val := prog.to_upper() if prog.to_upper().begins_with("SOVEREIGN") else ("SOVEREIGN " + prog)
		_add_stat_col(stats_row, "AWAKENING", awake_val)
	else:
		var killer := GameState.slain_by.strip_edges().to_upper()
		if killer.is_empty():
			killer = "THE ECLIPSE"
		_add_stat_col(stats_row, "SLAIN BY", killer)

	_add_stat_sep(stats_row)
	_add_stat_col(stats_row, "FOES VANQUISHED", GothicUI.format_number(GameState.foes_vanquished))

	box.add_child(GothicUI.GothicDivider.new("diamond", 14.0))

	# Chronicle Unlock Ribbon
	var chron_lbl := GothicUI.make_label(_build_chronicle_text(), 14, false, GothicUI.INK_SECONDARY if not GameState.newly_unlocked_chronicles.is_empty() else GothicUI.INK_MUTED)
	box.add_child(chron_lbl)

	var btn_spacer := Control.new()
	btn_spacer.custom_minimum_size.y = 4
	btn_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(btn_spacer)

	# Action Row
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)

	var primary := _add_action(row, "ENDLESS MODE" if win else "RETRY", _endless if win else _retry, "primary_gold" if win else "primary_crimson")
	_add_action(row, "CHRONICLES" if win else "LOADOUT", _chronicles if win else _loadout, "standard")
	_add_action(row, "MAIN MENU", _menu, "standard")

	for i in _buttons.size():
		_buttons[i].focus_neighbor_left = _buttons[posmod(i - 1, _buttons.size())].get_path()
		_buttons[i].focus_neighbor_right = _buttons[posmod(i + 1, _buttons.size())].get_path()

	# External Footer Bar below the panel
	var footer_text := "[ENTER] ENTER ENDLESS   ·   [← →] SELECT   ·   [ESC] MAIN MENU" if win else "[ENTER] RETRY   ·   [← →] SELECT   ·   [ESC] MAIN MENU"
	var footer := GothicUI.make_label(footer_text, 13, false, GothicUI.INK_SECONDARY)
	_main_stack.add_child(footer)

	primary.grab_focus()
	GothicUI.play_entrance(_panel, _scrim)


func has_sub_overlay() -> bool:
	return is_instance_valid(_chronicles_modal)


func _sync_panel_size() -> void:
	if not is_instance_valid(_panel) or get_viewport() == null:
		return
	var vp_size := get_viewport_rect().size
	_panel.custom_minimum_size.x = clampf(vp_size.x - 160.0, 660.0, 820.0)


func _add_stat_col(parent: HBoxContainer, caption: String, value: String) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	parent.add_child(col)
	col.add_child(GothicUI.make_label(caption, 12, false, GothicUI.INK_MUTED))
	col.add_child(GothicUI.make_label(value, 24, true, GothicUI.INK_PRIMARY))


func _add_stat_sep(parent: HBoxContainer) -> void:
	var holder := MarginContainer.new()
	holder.add_theme_constant_override("margin_top", 6)
	holder.add_theme_constant_override("margin_bottom", 6)
	parent.add_child(holder)
	var line := ColorRect.new()
	line.color = GothicUI.GOLD_HAIRLINE
	line.custom_minimum_size = Vector2(1, 38)
	holder.add_child(line)


func _build_chronicle_text() -> String:
	if GameState.newly_unlocked_chronicles.is_empty():
		return "NO NEW CHRONICLE UNLOCKED THIS RUN"
	var cid := String(GameState.newly_unlocked_chronicles.back())
	var e: Dictionary = ChronicleManager.get_chronicle(cid)
	var title := String(e.get("title", "")).to_upper()
	var cat := String(e.get("category", "")).to_upper()
	var parts := cid.split("_")
	var roman := ""
	if parts.size() >= 2 and parts[1].is_valid_int():
		roman = " " + GothicUI.roman_numeral(int(parts[1]))
	var prefix := ("%s%s: " % [cat, roman]) if not cat.is_empty() else ""
	var extra := ("  (+%d MORE)" % (GameState.newly_unlocked_chronicles.size() - 1)) if GameState.newly_unlocked_chronicles.size() > 1 else ""
	return "CHRONICLE UNLOCKED  ·  %s%s%s" % [prefix, title, extra]


func _add_action(parent: Container, caption: String, action: Callable, variant: String) -> GothicUI.GothicButton:
	var b := GothicUI.GothicButton.new(caption, action, variant, true)
	b.custom_minimum_size = Vector2(196, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	_buttons.append(b)
	return b


func _retry() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _menu() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://screens/main_menu_diorama.tscn")


func _loadout() -> void:
	UI.open_loadout_on_menu = true
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://screens/main_menu_diorama.tscn")


func _endless() -> void:
	GameState.is_endless = true
	GameState.reset_run_stats()
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://core/game_arena.tscn")


func _chronicles() -> void:
	if is_instance_valid(_chronicles_modal):
		return
	_chronicles_return_focus = get_viewport().gui_get_focus_owner()
	GothicUI.set_subtree_interactive(_main_stack, false)
	_main_stack.hide()
	var scene := preload("res://screens/chronicles_overlay.tscn").instantiate() as Control
	_chronicles_modal = scene
	scene.closed.connect(func() -> void:
		_chronicles_modal = null
		if is_instance_valid(_main_stack):
			_main_stack.show()
			GothicUI.set_subtree_interactive(_main_stack, true)
		if is_instance_valid(_chronicles_return_focus) and _chronicles_return_focus.is_visible_in_tree():
			_chronicles_return_focus.grab_focus()
		elif not _buttons.is_empty():
			_buttons[0].grab_focus()
	)
	add_child(scene)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree() and not has_sub_overlay():
		_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and not has_sub_overlay():
		get_viewport().set_input_as_handled()
		_menu()
