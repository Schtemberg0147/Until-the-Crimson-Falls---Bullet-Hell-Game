extends SceneTree

const CHAR_DB := preload("res://core/data/weapons/character_database.gd")
const WEAPON_DB := preload("res://core/data/weapons/weapon_database.gd")
var _main_menu_scene: PackedScene

const SIZES: Array[Vector2i] = [
	Vector2i(960, 540),
	Vector2i(1280, 720),
	Vector2i(1536, 720),
	Vector2i(1280, 960),
]

var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _initialize() -> void:
	_main_menu_scene = load("res://screens/main_menu.tscn") as PackedScene
	var game_state := root.get_node_or_null("GameState")
	if game_state == null:
		push_error("FAIL: GameState autoload not found")
		quit(1)
		return
	var orig_endless_unlocked: bool = game_state.endless_unlocked
	var orig_char: String = game_state.selected_character
	var orig_pri: String = game_state.selected_primary
	var orig_sec: String = game_state.selected_secondary
	var orig_is_endless: bool = game_state.is_endless

	for size in SIZES:
		await _test_size(size, game_state)

	await _test_interactive_flows(game_state)

	game_state.endless_unlocked = orig_endless_unlocked
	game_state.selected_character = orig_char
	game_state.selected_primary = orig_pri
	game_state.selected_secondary = orig_sec
	game_state.is_endless = orig_is_endless

	print("Main Menu UI Test Summary: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)


func _test_size(size: Vector2i, game_state: Node) -> void:
	game_state.endless_unlocked = false
	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var menu := _main_menu_scene.instantiate() as Control
	vp.add_child(menu)
	await process_frame
	await process_frame

	var screen := Rect2(Vector2.ZERO, Vector2(size))
	_assert(vp.gui_get_focus_owner() != null, "Title initial focus present at %s" % size)
	_assert(not menu.stage.visible, "CharacterStage hidden on Title at %s" % size)
	_check_bounds_and_overlaps(menu, menu.main_layout, screen, "Title %s" % size)

	menu._open_loadout(false)
	await process_frame
	await process_frame

	_assert(menu.stage.visible, "CharacterStage visible on Loadout at %s" % size)
	_assert(vp.gui_get_focus_owner() != null, "Loadout initial focus present at %s" % size)
	_check_bounds_and_overlaps(menu, menu.main_layout, screen, "Loadout %s" % size)

	vp.free()


func _check_bounds_and_overlaps(menu: Node, root_ctrl: Control, screen: Rect2, label: String) -> void:
	for node in root_ctrl.find_children("*", "Control", true, false):
		var c := node as Control
		if c.is_visible_in_tree():
			var gr := c.get_global_rect()
			if gr.size.x > 0.0 and gr.size.y > 0.0:
				_assert(screen.encloses(gr), "%s: %s fits viewport (%s in %s)" % [label, menu.get_path_to(c), gr, screen])
	for container in root_ctrl.find_children("*", "BoxContainer", true, false):
		var box := container as BoxContainer
		if not box.is_visible_in_tree():
			continue
		var rects: Array[Rect2] = []
		for child in box.get_children():
			if child is Button and (child as Button).is_visible_in_tree():
				var r := (child as Control).get_global_rect()
				for prev in rects:
					_assert(not r.intersects(prev), "%s: sibling buttons do not overlap in %s" % [label, box.name])
				rects.append(r)


func _test_interactive_flows(game_state: Node) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	# 1. Locked endless navigation check
	game_state.endless_unlocked = false
	var menu := _main_menu_scene.instantiate() as Control
	vp.add_child(menu)
	await process_frame
	await process_frame

	_assert(menu._endless_btn.disabled, "Endless button disabled when locked")
	var next_from_play: Control = menu._play_btn.find_valid_focus_neighbor(SIDE_BOTTOM)
	_assert(next_from_play == menu._chronicles_btn, "Play skips disabled Endless button when navigating down")

	# 2. Unlocked endless preview & loadout check
	game_state.endless_unlocked = true
	menu._build_title_buttons()
	await process_frame
	_assert(not menu._endless_btn.disabled, "Endless button enabled when unlocked")
	menu._endless_btn.grab_focus()
	await process_frame
	_assert(menu._endless_preview, "Focusing unlocked Endless previews crimson courtyard")

	menu._open_loadout(true)
	await process_frame
	_assert(game_state.is_endless, "Endless loadout sets GameState.is_endless = true")

	# 3. Verify all 3 characters & all 18 real weapons wire into GameState
	for char_data in CHAR_DB.get_all_characters():
		var cid: String = String(char_data["id"])
		menu._pick_character(cid)
		menu._pick_weapon_index("primary", 2)
		menu._pick_weapon_index("secondary", 1)
		await process_frame

		_assert(game_state.selected_character == cid, "Selected character synced: %s" % cid)
		var pri_w: Dictionary = WEAPON_DB.WEAPONS.get(game_state.selected_primary, {})
		var sec_w: Dictionary = WEAPON_DB.WEAPONS.get(game_state.selected_secondary, {})
		_assert(not pri_w.is_empty() and String(pri_w.get("character_id", "")) == cid and String(pri_w.get("slot", "")) == "primary", "Valid primary weapon for %s: %s" % [cid, game_state.selected_primary])
		_assert(not sec_w.is_empty() and String(sec_w.get("character_id", "")) == cid and String(sec_w.get("slot", "")) == "secondary", "Valid secondary weapon for %s: %s" % [cid, game_state.selected_secondary])
		_assert(not menu._primary_summary.get_parsed_text().contains("—") and not menu._secondary_summary.get_parsed_text().contains("—"), "No em dash in weapon summaries for %s" % cid)

	# 4. Return to Title and test all 3 Modals (focus trap + focus restore)
	menu._back()
	await process_frame
	_assert(not menu.loadout and not menu.stage.visible, "Back returns to Title and hides CharacterStage")

	# Chronicles modal
	menu._chronicles_btn.grab_focus()
	menu._open_chronicles()
	await process_frame
	await process_frame
	_assert(menu.main_layout.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED, "MainLayout focus trapped while Chronicles open")
	_assert(vp.gui_get_focus_owner() != null and menu._active_modal.is_ancestor_of(vp.gui_get_focus_owner()), "Focus moves into Chronicles modal")
	menu._active_modal.close()
	await process_frame
	await process_frame
	_assert(menu.main_layout.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_INHERITED, "MainLayout focus restored after Chronicles")
	_assert(vp.gui_get_focus_owner() == menu._chronicles_btn, "Focus returns to Achievements button")

	# Settings modal
	menu._settings_btn.grab_focus()
	menu._open_settings()
	await process_frame
	await process_frame
	_assert(menu.main_layout.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED, "MainLayout focus trapped while Settings open")
	_assert(vp.gui_get_focus_owner() != null and menu._active_modal.is_ancestor_of(vp.gui_get_focus_owner()), "Focus moves into Settings modal")
	menu._active_modal._dismiss()
	await process_frame
	await process_frame
	_assert(vp.gui_get_focus_owner() == menu._settings_btn, "Focus returns to Settings button")

	# Exit confirmation modal
	menu._exit_btn.grab_focus()
	menu._open_confirm_exit()
	await process_frame
	await process_frame
	_assert(menu.main_layout.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED, "MainLayout focus trapped while ExitConfirm open")
	var exit_focus := vp.gui_get_focus_owner()
	_assert(exit_focus != null and menu._active_modal.is_ancestor_of(exit_focus), "Focus moves into ExitConfirm modal")
	(exit_focus as Button).pressed.emit() # CANCEL is initially focused
	await process_frame
	await process_frame
	_assert(menu._active_modal == null and vp.gui_get_focus_owner() == menu._exit_btn, "Canceling ExitConfirm restores focus to Exit button")

	vp.free()
