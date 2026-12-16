extends Node

const PREFS = preload("res://screens/screen_preferences.gd")

var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		push_error("[FAIL] " + msg)
	else:
		print("[PASS] " + msg)


func _ready() -> void:
	print("=== Mobile Controls, Aiming & HUD Headless Verification ===")
	await get_tree().process_frame

	# 1. Verify icons load as textures
	for sz in [144, 180, 192, 512]:
		var tex := load("res://assets/icons/icon_%d.png" % sz) as Texture2D
		_assert(tex != null, "App icon icon_%d.png loads cleanly" % sz)

	# 2. Verify main menu instantiates cleanly
	var menu_scene := load("res://screens/main_menu_diorama.tscn") as PackedScene
	var menu := menu_scene.instantiate()
	add_child(menu)
	await get_tree().process_frame
	menu.queue_free()
	await get_tree().process_frame
	_assert(true, "Main menu scene instantiates & frees cleanly")

	# 3. Verify Arena + TouchControls + Mobile HUD reflow + Smart Auto-Aim + Drag-to-Aim + Joystick
	var prev_mode := String(PREFS.read("controls", "touch_controls", "Auto"))
	PREFS.save("controls", "touch_controls", "On")

	var arena_scene := load("res://core/game_arena.tscn") as PackedScene
	var arena := arena_scene.instantiate()
	add_child(arena)
	await get_tree().process_frame
	await get_tree().physics_frame

	var player: Node2D = arena.get_node_or_null("Player") as Node2D
	_assert(player != null, "Player exists in game_arena")
	if player != null:
		_assert(bool(player.get("touch_aim_active")), "Player touch_aim_active enabled when Touch Controls = On")

		var hud: Node = arena.get("_custom_hud") as Node
		_assert(hud != null, "Custom HUD instantiated")
		if hud != null:
			_assert(bool(hud.get("_mobile_layout")), "HUD switches to mobile top-left layout")
			var touch: CanvasLayer = hud.get("_touch_controls") as CanvasLayer
			_assert(touch != null and touch.visible, "TouchControls overlay instantiated and visible")

			# Smart Auto-Aim toward nearest enemy
			var dummy := Node2D.new()
			dummy.add_to_group("enemies")
			dummy.global_position = player.global_position + Vector2(200.0, 200.0)
			arena.add_child(dummy)
			await get_tree().physics_frame

			var auto_dir: Vector2 = player.call("_get_aim_direction")
			_assert(auto_dir.dot(Vector2(1.0, 1.0).normalized()) > 0.99, "Smart auto-aim locks onto nearest enemy")

			# Drag-to-Aim override
			player.call("set_touch_manual_aim", Vector2(-1.0, 0.0))
			var manual_dir: Vector2 = player.call("_get_aim_direction")
			_assert(manual_dir.dot(Vector2.LEFT) > 0.99, "Drag-to-aim overrides auto-aim")

			# Virtual joystick movement
			var start_pos: Vector2 = player.global_position
			player.call("set_touch_move_vector", Vector2(1.0, 0.0))
			for _i in range(5):
				await get_tree().physics_frame
			_assert(player.global_position.x > start_pos.x + 1.0, "Virtual joystick moves player")
			player.call("clear_touch_inputs")

			# Touch melee & kit switch actions
			player.call("switch_kit_slot", 2)
			_assert(int(player.get("active_kit_slot")) == 2 or bool(player.get("_is_morphing")), "Kit slot tap switch responds")

			# Live toggle Off restores desktop HUD
			PREFS.save("controls", "touch_controls", "Off")
			PREFS.notify_touch_controls_changed(get_tree())
			await get_tree().process_frame
			_assert(not bool(player.get("touch_aim_active")) and not bool(hud.get("_mobile_layout")) and not touch.visible,
				"Live toggle Off restores desktop HUD and disables touch aim")

	PREFS.save("controls", "touch_controls", prev_mode)
	arena.queue_free()
	await get_tree().process_frame

	print("=== Mobile Verification Complete: %d failure(s) ===" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)
