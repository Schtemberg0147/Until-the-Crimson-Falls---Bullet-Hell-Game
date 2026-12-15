extends Node

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1706, 720), # 21:9 ultrawide expand equivalent
	Vector2i(1280, 960), # 4:3 tall equivalent
]

var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		push_error("[FAIL] " + msg)


func _check_bounds_and_em_dash(root_ctrl: Node, vp_size: Vector2i, label_ctx: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(vp_size))
	for node in root_ctrl.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		if _is_inside_scroll_child(c):
			continue
		var gr := c.get_global_rect()
		if gr.size.x > 0.0 and gr.size.y > 0.0:
			var check_rect := gr.grow(-1.0) if (gr.size.x >= 4.0 and gr.size.y >= 4.0) else gr
			_assert(screen.encloses(check_rect), "%s off-screen at %s: %s (%s)" % [label_ctx, vp_size, c.name, gr])
		if c is Label:
			var txt := (c as Label).text
			_assert(not txt.contains("—"), "%s contains forbidden em-dash in Label '%s': %s" % [label_ctx, c.name, txt])
		elif c is Button:
			var btxt := (c as Button).text
			_assert(not btxt.contains("—"), "%s contains forbidden em-dash in Button '%s': %s" % [label_ctx, c.name, btxt])


func _is_inside_scroll_child(c: Node) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _ready() -> void:
	print("=== UI Polish & Fog of War Headless Verification ===")
	await get_tree().process_frame

	# 1. Verify ChronicleManager has zero em-dashes in lore_text
	for entry in ChronicleManager.get_all_chronicles():
		var lore := String(entry.get("lore_text", ""))
		_assert(not lore.contains("—"), "Chronicle '%s' contains em-dash in lore_text" % entry.get("id", ""))

	# 2. Layout + Focus Sweep across all 6 screens at 3 viewport sizes
	for sz in SIZES:
		await _test_simple_screen("res://screens/chronicles_overlay.tscn", sz, "Chronicles")
		await _test_simple_screen("res://screens/settings_overlay.tscn", sz, "Settings")
		await _test_simple_screen("res://screens/pause_menu.tscn", sz, "Pause")
		await _test_result_screen("res://screens/game_over.tscn", sz, "GameOver")
		await _test_result_screen("res://screens/victory.tscn", sz, "Victory")
		await _test_blessing_modal(sz)

	# 3. Verify Stacked Modal Focus Trap & ESC Isolation (Pause -> Settings, Victory -> Chronicles)
	await _test_modal_stack_pause_to_settings()
	await _test_modal_stack_victory_to_chronicles()

	# 4. Verify Gameplay Arena Fog of War & Restyled HUD
	await _test_arena_fog_and_hud()

	print("=== Verification Complete: %d failure(s) ===" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


func _test_simple_screen(path: String, sz: Vector2i, tag: String) -> void:
	var vp := SubViewport.new()
	vp.size = sz
	get_tree().root.add_child(vp)
	var inst := (load(path) as PackedScene).instantiate() as Control
	vp.add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	_check_bounds_and_em_dash(inst, sz, tag)
	_assert(vp.gui_get_focus_owner() != null, "%s has null focus owner at %s" % [tag, sz])
	vp.free()


func _test_result_screen(path: String, sz: Vector2i, tag: String) -> void:
	GameState.run_time_sec = 684.0
	GameState.foes_vanquished = 1184
	GameState.slain_by = "HOLLOW LIEUTENANT"
	GameState.awakening_progress = "3/3"
	GameState.newly_unlocked_chronicles = ["frey_1"]
	await _test_simple_screen(path, sz, tag)


func _test_blessing_modal(sz: Vector2i) -> void:
	var vp := SubViewport.new()
	vp.size = sz
	get_tree().root.add_child(vp)
	var bm := BlessingManager.new()
	bm.reset("kyle")
	var choices := bm.roll_level_up_choices(4)
	_assert(choices.size() == 4, "BlessingManager failed to roll 4 choices")

	var modal := (load("res://screens/level_up_modal.tscn") as PackedScene).instantiate() as CanvasLayer
	vp.add_child(modal)
	await get_tree().process_frame
	modal.call("show_choices", choices, func(_id: String) -> void: pass)
	await get_tree().process_frame
	await get_tree().process_frame

	_check_bounds_and_em_dash(modal, sz, "LevelUpModal")
	_assert(vp.gui_get_focus_owner() != null, "LevelUpModal has null focus owner at %s" % sz)

	# Verify 4-node diamond skill tree icons & upfront tooltips on actual TextureButton nodes
	var tree_nodes: Array[Node] = modal.find_children("*", "TextureButton", true, false)
	_assert(tree_nodes.size() == 16, "Expected 16 skill tree TextureButton nodes (4x4), got %d" % tree_nodes.size())
	for tb_node in tree_nodes:
		var tb := tb_node as TextureButton
		_assert(tb.texture_normal != null, "Tree node TextureButton '%s' missing icon texture" % tb.name)
		_assert(tb.tooltip_text.length() > 12 and not tb.tooltip_text.contains("—"), "Invalid tree node tooltip_text: %s" % tb.tooltip_text)

	bm.free()
	vp.free()


func _test_modal_stack_pause_to_settings() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	get_tree().root.add_child(vp)
	var pause := (load("res://screens/pause_menu.tscn") as PackedScene).instantiate() as Control
	vp.add_child(pause)
	await get_tree().process_frame
	await get_tree().process_frame
	var resume_btn := vp.gui_get_focus_owner()
	_assert(resume_btn != null, "Pause initial focus missing")

	pause.call("_open_settings")
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(pause.call("has_sub_overlay") == true, "Pause.has_sub_overlay() should be true when Settings open")
	var settings_focus := vp.gui_get_focus_owner()
	_assert(settings_focus != null and settings_focus != resume_btn, "Settings did not claim focus")

	var settings_node := pause.get("_settings") as Control
	_assert(is_instance_valid(settings_node), "Settings node missing under Pause")
	settings_node.call("_dismiss")
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(pause.call("has_sub_overlay") == false, "Pause.has_sub_overlay() should be false after Settings dismissed")
	_assert(vp.gui_get_focus_owner() != null, "Pause focus not restored after Settings closed")
	vp.free()


func _test_modal_stack_victory_to_chronicles() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	get_tree().root.add_child(vp)
	var vic := (load("res://screens/victory.tscn") as PackedScene).instantiate() as Control
	vp.add_child(vic)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(vp.gui_get_focus_owner() != null, "Victory initial focus missing")

	vic.call("_chronicles")
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(vic.call("has_sub_overlay") == true, "Victory.has_sub_overlay() should be true when Chronicles open")
	var chron := vic.get("_chronicles_modal") as Control
	_assert(is_instance_valid(chron), "Chronicles modal missing under Victory")
	chron.call("close")
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(vic.call("has_sub_overlay") == false, "Victory.has_sub_overlay() should be false after Chronicles closed")
	_assert(vp.gui_get_focus_owner() != null, "Victory focus not restored after Chronicles closed")
	vp.free()


func _test_arena_fog_and_hud() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	get_tree().root.add_child(vp)
	var arena := (load("res://core/game_arena.tscn") as PackedScene).instantiate()
	vp.add_child(arena)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var eclipse := arena.find_child("EclipseLighting", true, false)
	_assert(is_instance_valid(eclipse), "EclipseLighting node missing in game_arena")
	if is_instance_valid(eclipse):
		var shroud := eclipse.get_node_or_null("FogShroudRect") as ColorRect
		_assert(is_instance_valid(shroud) and shroud.material is ShaderMaterial, "FogShroudRect ShaderMaterial missing")
		var pockets: int = eclipse.call("get_active_pocket_count")
		_assert(pockets > 0, "Expected >0 active Fog of War light pockets from crystals/pods, got %d" % pockets)
		var shroud_r: float = float(eclipse.get("_smooth_shroud_radius"))
		_assert(shroud_r >= 350.0, "Expected widened Fog of War shroud radius >= 350.0, got %.1f" % shroud_r)

	var hud := arena.find_child("HUD", true, false)
	_assert(is_instance_valid(hud), "Custom HUD missing in game_arena")
	if is_instance_valid(hud):
		_check_bounds_and_em_dash(hud, Vector2i(1280, 720), "GameplayHUD")

	vp.free()
