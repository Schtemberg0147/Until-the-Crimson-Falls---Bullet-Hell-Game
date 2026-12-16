extends CanvasLayer

const PREFS = preload("res://screens/screen_preferences.gd")
const GOTHIC = preload("res://screens/gothic_ui.gd")
const SANS: Font = preload("res://screens/assets/fonts/ui_sans.ttf")
const WEAPON_DIR := "res://screens/assets/menu/characters/weapons/"

const PANEL := Color("#0E121A")
const IRON := Color("#161B26")
const BRASS := Color("#A98D5C")
const GOLD := Color("#D8BE84")
const READY_GOLD := Color("#E8C872")
const INK := Color("#EFEAE0")
const MUTED := Color("#A8A194")
const CRIMSON := Color("#C4333C")

const ELEMENTS := ["fire", "ice", "wind", "lightning"]
const KIT_NAMES := {
	"frey": ["Fire", "Ice", "Wind", "Volt"],
	"kyle": ["Rend", "Guard", "Break", "Surge"],
	"shirou": ["Acid", "Flare", "Shard", "Ward"],
}
const KIT_COLORS := {
	"frey": [Color("#d46b45"), Color("#82cbd1"), Color("#73ad91"), Color("#d9b65d")],
	"kyle": [Color("#83a9bf"), Color("#6e9cc0"), Color("#a8bcc6"), Color("#8bbbd2")],
	"shirou": [Color("#73b699"), Color("#d4b968"), Color("#a98d5c"), Color("#e0dac0")],
}

const JOY_DEADZONE := 0.14
const AIM_DRAG_DEADZONE := 0.22
const MOUSE_TEST_FINGER := -99
const PARRY_COOLDOWN := 0.9

var _player: Node
var _pause_callback: Callable
var _canvas: Control
var _active: bool = false
var _ended: bool = false
var _scale: float = 1.0
var _vp_size: Vector2 = Vector2(1280.0, 720.0)
var _safe_insets: Vector4 = Vector4.ZERO # left, top, right, bottom

# Weapon & Kit state
var _primary_tex: Texture2D
var _secondary_tex: Texture2D
var _kit_character: String = "frey"
var _active_element: String = "fire"
var _guard_broken: bool = false
var _guard: float = 100.0

# Cooldown mirrors (0=Dash, 1=Parry, 2=Skill, 3=Ult)
var _skill_sweeps: Array[float] = [0.0, 0.0, 0.0, 1.0]
var _skill_ready: Array[bool] = [true, true, true, false]
var _skill_labels: Array[String] = ["", "", "", "0%"]
var _ult_energy: float = 0.0
var _ult_active: bool = false
var _ult_active_max: float = 1.0
var _pulse_time: float = 0.0

# Layout geometry (computed in viewport coordinates)
var _joy_rest_center: Vector2 = Vector2.ZERO
var _joy_center: Vector2 = Vector2.ZERO
var _joy_radius: float = 78.0
var _joy_knob_radius: float = 32.0
var _joy_finger: int = -1
var _joy_vector: Vector2 = Vector2.ZERO

# Action button definitions: id -> {center, radius, action, label, drag_aim, release_trigger, finger, drag_vec, pressed}
var _buttons: Dictionary = {}
var _kit_rects: Array[Rect2] = []
var _pause_rect: Rect2 = Rect2()
var _pause_finger: int = -1
var _aim_drag_button_id: String = ""
var _aim_clear_frames: int = 0


func setup(player: Node, pause_callback: Callable) -> void:
	_player = player
	_pause_callback = pause_callback
	if is_node_ready():
		_bind_player()


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("touch_controls_listener")

	_canvas = Control.new()
	_canvas.name = "TouchCanvas"
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)

	_init_buttons()
	get_viewport().size_changed.connect(_rebuild_layout)
	_rebuild_layout()

	if is_instance_valid(_player):
		_bind_player()
	refresh_touch_controls_visibility()


func _init_buttons() -> void:
	_buttons = {
		"melee": {"center": Vector2.ZERO, "radius": 52.0, "action": &"attack", "label": "ATK", "drag_aim": true, "release_trigger": false, "finger": -1, "drag_vec": Vector2.ZERO, "pressed": false},
		"ranged": {"center": Vector2.ZERO, "radius": 43.0, "action": &"attack_ranged", "label": "RNG", "drag_aim": true, "release_trigger": false, "finger": -1, "drag_vec": Vector2.ZERO, "pressed": false},
		"parry": {"center": Vector2.ZERO, "radius": 38.0, "action": &"parry", "label": "PARRY", "drag_aim": false, "release_trigger": false, "finger": -1, "drag_vec": Vector2.ZERO, "pressed": false},
		"dash": {"center": Vector2.ZERO, "radius": 35.0, "action": &"skill_dash", "label": "DASH", "drag_aim": false, "release_trigger": false, "finger": -1, "drag_vec": Vector2.ZERO, "pressed": false},
		"skill": {"center": Vector2.ZERO, "radius": 35.0, "action": &"skill_q", "label": "SKILL", "drag_aim": true, "release_trigger": true, "finger": -1, "drag_vec": Vector2.ZERO, "pressed": false},
		"ult": {"center": Vector2.ZERO, "radius": 40.0, "action": &"skill_ult", "label": "ULT", "drag_aim": false, "release_trigger": false, "finger": -1, "drag_vec": Vector2.ZERO, "pressed": false},
	}


func _bind_player() -> void:
	if not is_instance_valid(_player):
		return
	_kit_character = GameState.get_canonical_character_id()
	_primary_tex = _resolve_weapon_tex(GameState.selected_primary, "sword_dawnblade.png")
	_secondary_tex = _resolve_weapon_tex(GameState.selected_secondary, "bow_galerecurve.png")

	if not _player.is_connected("skills_updated", _on_skills_updated):
		_player.connect("skills_updated", _on_skills_updated)
	if not _player.is_connected("guard_changed", _on_guard_changed):
		_player.connect("guard_changed", _on_guard_changed)
	if not _player.is_connected("element_changed", _on_element_changed):
		_player.connect("element_changed", _on_element_changed)
	if not _player.is_connected("died", _on_player_died):
		_player.connect("died", _on_player_died)

	_active_element = String(_player.get("active_element"))
	_guard = float(_player.get("current_guard"))
	_guard_broken = bool(_player.get("is_guard_broken"))
	_on_skills_updated(
		float(_player.get("dash_cd_left")), float(_player.get("dash_cd_max")),
		float(_player.get("parry_cd_left")), float(_player.get("q_cd_left")),
		float(_player.get("q_cd_max")), float(_player.get("ult_energy")),
		float(_player.get("ult_active_left"))
	)
	refresh_touch_controls_visibility()


func _resolve_weapon_tex(weapon_id: String, fallback_file: String) -> Texture2D:
	var path := WEAPON_DIR + weapon_id + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if weapon_id.begins_with("sword_"):
		return load(WEAPON_DIR + "sword_dawnblade.png") as Texture2D
	if weapon_id.begins_with("bow_"):
		return load(WEAPON_DIR + "bow_galerecurve.png") as Texture2D
	return load(WEAPON_DIR + fallback_file) as Texture2D


func refresh_touch_controls_visibility() -> void:
	_active = PREFS.should_show_touch_controls()
	if is_instance_valid(_player) and _player.has_method("set_touch_aim_mode"):
		_player.set_touch_aim_mode(_active)
	if not _active:
		_release_all_touches()
	_sync_canvas_visibility()
	_rebuild_layout()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _sync_canvas_visibility() -> void:
	var should_show := _active and not _ended and not get_tree().paused
	visible = should_show
	if not should_show:
		_release_all_touches()


func _on_player_died() -> void:
	_ended = true
	_sync_canvas_visibility()


func _on_guard_changed(current: float, _maximum: float, broken: bool) -> void:
	_guard = current
	_guard_broken = broken
	if is_instance_valid(_canvas) and visible:
		_canvas.queue_redraw()


func _on_element_changed(active: String, _previous: String) -> void:
	_active_element = active
	if is_instance_valid(_canvas) and visible:
		_canvas.queue_redraw()


func _on_skills_updated(dash: float, dash_max: float, parry: float, tactical: float,
		tactical_max: float, energy: float, active_left: float) -> void:
	_skill_sweeps[0] = clampf(dash / maxf(dash_max, 0.001), 0.0, 1.0)
	_skill_ready[0] = dash <= 0.0
	_skill_labels[0] = _cd_text(dash)

	_skill_sweeps[1] = clampf(parry / PARRY_COOLDOWN, 0.0, 1.0)
	_skill_ready[1] = parry <= 0.0
	_skill_labels[1] = _cd_text(parry)

	_skill_sweeps[2] = clampf(tactical / maxf(tactical_max, 0.001), 0.0, 1.0)
	_skill_ready[2] = tactical <= 0.0
	_skill_labels[2] = _cd_text(tactical)

	_ult_energy = energy
	var is_active := active_left > 0.0
	if is_active and not _ult_active:
		_ult_active_max = maxf(active_left, 1.0)
	_ult_active = is_active
	if is_active:
		_skill_sweeps[3] = clampf(active_left / _ult_active_max, 0.0, 1.0)
		_skill_ready[3] = false
		_skill_labels[3] = _cd_text(active_left)
	else:
		_skill_sweeps[3] = 1.0 - clampf(energy / 100.0, 0.0, 1.0)
		_skill_ready[3] = energy >= 100.0
		_skill_labels[3] = "%d%%" % clampi(int(energy), 0, 100)


func _cd_text(seconds: float) -> String:
	if seconds <= 0.0:
		return ""
	if seconds < 1.0:
		return "0.%d" % clampi(ceili(seconds * 10.0), 1, 9)
	return "%ds" % ceili(seconds)


func _process(delta: float) -> void:
	var should_show := _active and not _ended and not get_tree().paused
	if visible != should_show:
		visible = should_show
		if not should_show:
			_release_all_touches()
		return
	if not visible:
		return

	_pulse_time += delta
	if _aim_clear_frames > 0:
		_aim_clear_frames -= 1
		if _aim_clear_frames == 0 and _aim_drag_button_id.is_empty():
			if is_instance_valid(_player) and _player.has_method("set_touch_manual_aim"):
				_player.set_touch_manual_aim(Vector2.ZERO)

	_canvas.queue_redraw()


func _compute_safe_insets() -> Vector4:
	if DisplayServer.get_name() == "headless":
		return Vector4.ZERO
	var win_size := Vector2(DisplayServer.window_get_size())
	if win_size.x <= 1.0 or win_size.y <= 1.0:
		return Vector4.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var sx := _vp_size.x / win_size.x
	var sy := _vp_size.y / win_size.y
	var left := clampf(float(safe.position.x) * sx, 0.0, _vp_size.x * 0.12)
	var top := clampf(float(safe.position.y) * sy, 0.0, _vp_size.y * 0.12)
	var right := clampf(float(win_size.x - safe.end.x) * sx, 0.0, _vp_size.x * 0.12)
	var bottom := clampf(float(win_size.y - safe.end.y) * sy, 0.0, _vp_size.y * 0.12)
	return Vector4(left, top, right, bottom)


func _rebuild_layout() -> void:
	if get_viewport() == null:
		return
	_vp_size = get_viewport().get_visible_rect().size
	if _vp_size.x <= 1.0 or _vp_size.y <= 1.0:
		_vp_size = Vector2(1280.0, 720.0)
	_safe_insets = _compute_safe_insets()
	_scale = clampf(minf(_vp_size.x / 1280.0, _vp_size.y / 720.0), 0.68, 1.35)
	var s := _scale

	# Left virtual joystick
	_joy_radius = 80.0 * s
	_joy_knob_radius = 32.0 * s
	_joy_rest_center = Vector2(_safe_insets.x + 142.0 * s, _vp_size.y - _safe_insets.w - 142.0 * s)
	if _joy_finger == -1:
		_joy_center = _joy_rest_center

	# Right ergonomic 2-thumb MOBA arc (Mobile Legends style: basic attack in corner,
	# Ranged / Skill / Ult fanning in a natural quarter-circle, Parry & Dash beside the arc)
	var anchor := Vector2(_vp_size.x - _safe_insets.z, _vp_size.y - _safe_insets.w)
	_set_btn_geo("melee", anchor + Vector2(-98.0 * s, -98.0 * s), 54.0 * s)
	_set_btn_geo("ranged", anchor + Vector2(-222.0 * s, -78.0 * s), 44.0 * s)
	_set_btn_geo("skill", anchor + Vector2(-202.0 * s, -188.0 * s), 40.0 * s)
	_set_btn_geo("ult", anchor + Vector2(-92.0 * s, -224.0 * s), 42.0 * s)
	_set_btn_geo("parry", anchor + Vector2(-318.0 * s, -118.0 * s), 38.0 * s)
	_set_btn_geo("dash", anchor + Vector2(-304.0 * s, -212.0 * s), 36.0 * s)

	# Bottom-center 4-slot Kit/Element tap bar (centered in open gap between joystick and Parry)
	_kit_rects.clear()
	var chip_w := 62.0 * s
	var chip_h := 46.0 * s
	var gap := 7.0 * s
	var total_w := chip_w * 4.0 + gap * 3.0
	var gap_left := _joy_rest_center.x + _joy_radius + 16.0 * s
	var gap_right := anchor.x - 318.0 * s - 38.0 * s - 16.0 * s
	var start_x := (gap_left + gap_right - total_w) * 0.5
	var chip_y := _vp_size.y - _safe_insets.w - chip_h - 18.0 * s
	for i in range(4):
		_kit_rects.append(Rect2(start_x + i * (chip_w + gap), chip_y, chip_w, chip_h))

	# Top-right Pause button
	var pw := 54.0 * s
	var ph := 42.0 * s
	_pause_rect = Rect2(_vp_size.x - _safe_insets.z - pw - 18.0 * s, _safe_insets.y + 16.0 * s, pw, ph)


func _set_btn_geo(id: String, center: Vector2, radius: float) -> void:
	if not _buttons.has(id):
		return
	var btn: Dictionary = _buttons[id]
	btn["center"] = center
	btn["radius"] = radius


func _input(event: InputEvent) -> void:
	if not visible or not _active or _ended or get_tree().paused:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if _handle_pointer_press(touch.index, touch.position, touch.pressed):
			get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _handle_pointer_drag(drag.index, drag.position):
			get_viewport().set_input_as_handled()
		return

	# Allow mouse testing on desktop when Touch Controls is explicitly toggled ON
	if not PREFS.is_touch_device():
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var mb := event as InputEventMouseButton
			if _handle_pointer_press(MOUSE_TEST_FINGER, mb.position, mb.pressed):
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			var mm := event as InputEventMouseMotion
			if _handle_pointer_drag(MOUSE_TEST_FINGER, mm.position):
				get_viewport().set_input_as_handled()


func _handle_pointer_press(finger: int, pos: Vector2, pressed: bool) -> bool:
	if pressed:
		# 1. Top-right Pause button
		if _pause_rect.grow(8.0 * _scale).has_point(pos):
			_pause_finger = finger
			return true

		# 2. Bottom-center Kit/Element chips
		for i in range(_kit_rects.size()):
			if _kit_rects[i].grow(4.0 * _scale).has_point(pos):
				if is_instance_valid(_player) and _player.has_method("switch_kit_slot"):
					_player.switch_kit_slot(i + 1)
				return true

		# 3. Right-side Action buttons (pick closest hit within touch padding)
		var best_id := ""
		var best_dist := INF
		for id: String in _buttons.keys():
			var btn: Dictionary = _buttons[id]
			if int(btn["finger"]) != -1:
				continue
			var hit_r := float(btn["radius"]) + 10.0 * _scale
			var d := pos.distance_to(btn["center"] as Vector2)
			if d <= hit_r and d < best_dist:
				best_dist = d
				best_id = id
		if not best_id.is_empty():
			_press_action_button(best_id, finger)
			return true

		# 4. Left-half floating virtual joystick capture
		if _joy_finger == -1 and pos.x < _vp_size.x * 0.48 and pos.y > _vp_size.y * 0.28:
			_joy_finger = finger
			var min_x := _safe_insets.x + _joy_radius + 14.0 * _scale
			var max_x := _vp_size.x * 0.42
			var min_y := _vp_size.y * 0.36
			var max_y := _vp_size.y - _safe_insets.w - _joy_radius - 14.0 * _scale
			_joy_center = Vector2(clampf(pos.x, min_x, max_x), clampf(pos.y, min_y, max_y))
			_update_joystick(pos)
			return true

		return false
	else:
		# Release Pause button
		if _pause_finger == finger:
			_pause_finger = -1
			if _pause_rect.grow(14.0 * _scale).has_point(pos) and _pause_callback.is_valid():
				_release_all_touches()
				_pause_callback.call()
			return true

		# Release Joystick
		if _joy_finger == finger:
			_joy_finger = -1
			_joy_vector = Vector2.ZERO
			_joy_center = _joy_rest_center
			if is_instance_valid(_player) and _player.has_method("set_touch_move_vector"):
				_player.set_touch_move_vector(Vector2.ZERO)
			return true

		# Release Action buttons
		for id: String in _buttons.keys():
			var btn: Dictionary = _buttons[id]
			if int(btn["finger"]) == finger:
				_release_action_button(id)
				return true

		return false


func _handle_pointer_drag(finger: int, pos: Vector2) -> bool:
	if _joy_finger == finger:
		_update_joystick(pos)
		return true

	for id: String in _buttons.keys():
		var btn: Dictionary = _buttons[id]
		if int(btn["finger"]) == finger:
			if bool(btn["drag_aim"]):
				var drag_max := 78.0 * _scale
				var delta := pos - (btn["center"] as Vector2)
				var raw := (delta / maxf(drag_max, 1.0)).limit_length(1.0)
				if raw.length() >= AIM_DRAG_DEADZONE:
					btn["drag_vec"] = raw
					_aim_drag_button_id = id
					_aim_clear_frames = 0
					if is_instance_valid(_player) and _player.has_method("set_touch_manual_aim"):
						_player.set_touch_manual_aim(raw)
				else:
					btn["drag_vec"] = Vector2.ZERO
					if _aim_drag_button_id == id:
						_aim_drag_button_id = ""
						if is_instance_valid(_player) and _player.has_method("set_touch_manual_aim"):
							_player.set_touch_manual_aim(Vector2.ZERO)
			return true

	return false


func _update_joystick(pos: Vector2) -> void:
	var offset := pos - _joy_center
	var raw := (offset / maxf(_joy_radius, 1.0)).limit_length(1.0)
	if raw.length() < JOY_DEADZONE:
		_joy_vector = Vector2.ZERO
	else:
		var scaled := (raw.length() - JOY_DEADZONE) / (1.0 - JOY_DEADZONE)
		_joy_vector = raw.normalized() * clampf(scaled, 0.0, 1.0)
	if is_instance_valid(_player) and _player.has_method("set_touch_move_vector"):
		_player.set_touch_move_vector(_joy_vector)


func _press_action_button(id: String, finger: int) -> void:
	var btn: Dictionary = _buttons[id]
	btn["finger"] = finger
	btn["pressed"] = true
	btn["drag_vec"] = Vector2.ZERO

	if not is_instance_valid(_player):
		return
	if bool(btn["release_trigger"]):
		# Tactical skill (F): tap or hold-drag-aim, fires on release so players can aim AoE zones!
		return
	var action: StringName = btn["action"]
	if action == &"skill_dash" or action == &"skill_ult":
		if _player.has_method("pulse_touch_action"):
			_player.pulse_touch_action(action)
	else:
		if _player.has_method("set_touch_action"):
			_player.set_touch_action(action, true)


func _release_action_button(id: String) -> void:
	var btn: Dictionary = _buttons[id]
	var action: StringName = btn["action"]
	var drag_vec: Vector2 = btn["drag_vec"]
	var was_release_trigger := bool(btn["release_trigger"])
	btn["finger"] = -1
	btn["pressed"] = false
	btn["drag_vec"] = Vector2.ZERO

	if is_instance_valid(_player):
		if was_release_trigger:
			if drag_vec.length() >= AIM_DRAG_DEADZONE and _player.has_method("set_touch_manual_aim"):
				_player.set_touch_manual_aim(drag_vec)
				_aim_clear_frames = 2
			if _player.has_method("pulse_touch_action"):
				_player.pulse_touch_action(action)
		elif action != &"skill_dash" and action != &"skill_ult":
			if _player.has_method("set_touch_action"):
				_player.set_touch_action(action, false)

	if _aim_drag_button_id == id:
		_aim_drag_button_id = ""
		if _aim_clear_frames == 0:
			_aim_clear_frames = 2


func _release_all_touches() -> void:
	_joy_finger = -1
	_joy_vector = Vector2.ZERO
	_joy_center = _joy_rest_center
	_pause_finger = -1
	_aim_drag_button_id = ""
	_aim_clear_frames = 0
	for id: String in _buttons.keys():
		var btn: Dictionary = _buttons[id]
		btn["finger"] = -1
		btn["pressed"] = false
		btn["drag_vec"] = Vector2.ZERO
	if is_instance_valid(_player) and _player.has_method("clear_touch_inputs"):
		_player.clear_touch_inputs()


# =============================================================================
# DRAWING (Gothic Obsidian & Antique Gold Touch Controls)
# =============================================================================
func _draw_controls() -> void:
	if not visible:
		return
	_draw_target_reticle()
	_draw_joystick()
	_draw_action_buttons()
	_draw_kit_bar()
	_draw_pause_button()


func _draw_target_reticle() -> void:
	if not is_instance_valid(_player):
		return
	var manual_aim: Vector2 = _player.get("touch_manual_aim_dir")
	if manual_aim.length_squared() > 0.04:
		# Subtle directional aim guide from player while dragging attack/skill
		var p_screen: Vector2 = _player.get_global_transform_with_canvas().origin
		var dir := manual_aim.normalized()
		var length := lerpf(70.0, 180.0, clampf(manual_aim.length(), 0.25, 1.0)) * _scale
		var tip := p_screen + dir * length
		_canvas.draw_line(p_screen + dir * (28.0 * _scale), tip, Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 2.0 * _scale, true)
		_canvas.draw_arc(tip, 10.0 * _scale, 0.0, TAU, 20, Color(READY_GOLD.r, READY_GOLD.g, READY_GOLD.b, 0.78), 1.8 * _scale, true)
		return

	var target: Node2D = _player.get("touch_auto_aim_target") as Node2D
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	var screen_pos: Vector2 = target.get_global_transform_with_canvas().origin
	var r := (22.0 + sin(_pulse_time * 5.0) * 2.5) * _scale
	var col := Color(READY_GOLD.r, READY_GOLD.g, READY_GOLD.b, 0.65)
	for i in range(4):
		var a := float(i) * PI * 0.5 + PI * 0.25
		_canvas.draw_arc(screen_pos, r, a - 0.28, a + 0.28, 8, col, 2.0 * _scale, true)


func _draw_joystick() -> void:
	var active := _joy_finger != -1
	var ring_alpha := 0.78 if active else 0.42
	_canvas.draw_circle(_joy_center, _joy_radius, Color(PANEL.r, PANEL.g, PANEL.b, 0.42 if active else 0.26))
	_canvas.draw_arc(_joy_center, _joy_radius, 0.0, TAU, 40, Color(BRASS.r, BRASS.g, BRASS.b, ring_alpha), 2.2 * _scale, true)
	_canvas.draw_arc(_joy_center, _joy_radius * 0.52, 0.0, TAU, 28, Color(BRASS.r, BRASS.g, BRASS.b, ring_alpha * 0.35), 1.0 * _scale, true)

	# Cardinal diamond pips
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var pip := _joy_center + dir * (_joy_radius - 8.0 * _scale)
		GOTHIC.draw_diamond(_canvas, pip, 3.0 * _scale, Color(GOLD.r, GOLD.g, GOLD.b, ring_alpha * 0.7))

	var knob_pos := _joy_center + _joy_vector * (_joy_radius - _joy_knob_radius * 0.55)
	_canvas.draw_circle(knob_pos, _joy_knob_radius, Color(IRON.r, IRON.g, IRON.b, 0.88 if active else 0.66))
	_canvas.draw_arc(knob_pos, _joy_knob_radius, 0.0, TAU, 32, GOLD if active else BRASS, (2.4 if active else 1.6) * _scale, true)
	_canvas.draw_circle(knob_pos, 6.0 * _scale, READY_GOLD if active else Color(BRASS.r, BRASS.g, BRASS.b, 0.65))


func _draw_action_buttons() -> void:
	_draw_circle_button("melee", _primary_tex, -1, false)
	_draw_circle_button("ranged", _secondary_tex, -1, false)
	_draw_circle_button("parry", null, 1, _guard_broken or _guard <= 0.0)
	_draw_circle_button("dash", null, 0, false)
	_draw_circle_button("skill", null, 2, false)
	_draw_circle_button("ult", null, 3, false)


func _draw_circle_button(id: String, icon_tex: Texture2D, skill_idx: int, locked: bool) -> void:
	var btn: Dictionary = _buttons[id]
	var center: Vector2 = btn["center"]
	var r: float = float(btn["radius"])
	var pressed: bool = bool(btn["pressed"])
	var drag_vec: Vector2 = btn["drag_vec"]

	var is_ult := id == "ult"
	var ready := true
	var sweep := 0.0
	var cd_label := ""
	if skill_idx >= 0:
		ready = _skill_ready[skill_idx] and not locked
		sweep = 1.0 if locked else _skill_sweeps[skill_idx]
		cd_label = "LOCK" if locked else _skill_labels[skill_idx]

	var bg_alpha := 0.88 if pressed else (0.76 if ready else 0.58)
	var bg_col := Color(IRON.r, IRON.g, IRON.b, bg_alpha) if ready else Color(PANEL.r, PANEL.g, PANEL.b, bg_alpha)
	if is_ult and ready:
		var glow := 0.5 + 0.5 * sin(_pulse_time * 6.0)
		bg_col = bg_col.lerp(Color(0.32, 0.24, 0.10, 0.88), glow * 0.45)
	_canvas.draw_circle(center, r, bg_col)

	# Cooldown / Ult progress arc
	if is_ult and not _ult_active:
		var fill_ratio := clampf(_ult_energy / 100.0, 0.0, 1.0)
		if fill_ratio > 0.0:
			_canvas.draw_arc(center, r - 3.5 * _scale, -PI * 0.5, -PI * 0.5 + TAU * fill_ratio, 36, READY_GOLD if ready else GOLD, 3.6 * _scale, true)
	elif sweep > 0.0 and skill_idx >= 0:
		_canvas.draw_arc(center, r - 3.0 * _scale, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - sweep), 32, Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, 0.7) if locked else Color(BRASS.r, BRASS.g, BRASS.b, 0.6), 3.0 * _scale, true)

	# Outer rim
	var rim_col := READY_GOLD if (pressed or (is_ult and ready)) else (GOLD if ready else BRASS.darkened(0.42))
	if locked:
		rim_col = CRIMSON.darkened(0.2)
	_canvas.draw_arc(center, r, 0.0, TAU, 36, rim_col, (2.6 if pressed or (is_ult and ready) else 1.8) * _scale, true)

	# Weapon texture or text label
	if icon_tex != null:
		var icon_sz := r * 1.25
		var icon_rect := Rect2(center - Vector2(icon_sz * 0.5, icon_sz * 0.56), Vector2(icon_sz, icon_sz))
		_canvas.draw_texture_rect(icon_tex, icon_rect, false, Color.WHITE if pressed else Color(0.92, 0.90, 0.86, 0.95))
		_draw_centered_text(String(btn["label"]), Vector2(center.x, center.y + r * 0.58), maxi(9, roundi(10.0 * _scale)), GOLD if pressed else MUTED)
	else:
		var title_col := READY_GOLD if (ready and (id == "parry" or is_ult)) else (INK if ready else MUTED)
		var main_size := maxi(10, roundi(11.5 * _scale))
		if cd_label.is_empty():
			_draw_centered_text(String(btn["label"]), center + Vector2(0.0, 3.0 * _scale), main_size, title_col)
		else:
			_draw_centered_text(String(btn["label"]), center - Vector2(0.0, 6.0 * _scale), maxi(9, roundi(10.0 * _scale)), MUTED)
			_draw_centered_text(cd_label, center + Vector2(0.0, 12.0 * _scale), maxi(10, roundi(12.0 * _scale)), READY_GOLD if ready else INK)

	# Drag-to-aim directional indicator around button
	if pressed and bool(btn["drag_aim"]) and drag_vec.length() >= AIM_DRAG_DEADZONE:
		var dir := drag_vec.normalized()
		var aim_ring_r := r + 14.0 * _scale
		_canvas.draw_arc(center, aim_ring_r, 0.0, TAU, 32, Color(GOLD.r, GOLD.g, GOLD.b, 0.35), 1.4 * _scale, true)
		var tip := center + dir * (aim_ring_r + 12.0 * _scale)
		var side := dir.orthogonal() * (7.0 * _scale)
		var base := center + dir * (aim_ring_r - 2.0 * _scale)
		_canvas.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), READY_GOLD)


func _draw_kit_bar() -> void:
	var names: Array = KIT_NAMES.get(_kit_character, KIT_NAMES["frey"])
	var colors: Array = KIT_COLORS.get(_kit_character, KIT_COLORS["frey"])
	for i in range(mini(4, _kit_rects.size())):
		var rect: Rect2 = _kit_rects[i]
		var element: String = ELEMENTS[i]
		var slot_name: String = str(names[i])
		var slot_col: Color = colors[i]
		var active: bool = element == _active_element or slot_name.to_lower().replace(" ", "_") == _active_element
		var poly := _bevel(rect, 8.0 * _scale)
		_canvas.draw_colored_polygon(poly, Color(IRON.r, IRON.g, IRON.b, 0.90) if active else Color(PANEL.r, PANEL.g, PANEL.b, 0.74))
		_outline(poly, slot_col if active else BRASS.darkened(0.4), (2.0 if active else 1.2) * _scale)
		_draw_element_icon(element, rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.36), slot_col if active else MUTED, 0.62 * _scale)
		_draw_centered_text(slot_name, Vector2(rect.position.x + rect.size.x * 0.5, rect.end.y - 7.0 * _scale), maxi(9, roundi(10.0 * _scale)), INK if active else MUTED)


func _draw_pause_button() -> void:
	var pressed := _pause_finger != -1
	var poly := _bevel(_pause_rect, 8.0 * _scale)
	_canvas.draw_colored_polygon(poly, Color(IRON.r, IRON.g, IRON.b, 0.92) if pressed else Color(PANEL.r, PANEL.g, PANEL.b, 0.84))
	_outline(poly, READY_GOLD if pressed else BRASS, (1.8 if pressed else 1.3) * _scale)
	var cx := _pause_rect.position.x + _pause_rect.size.x * 0.5
	var cy := _pause_rect.position.y + _pause_rect.size.y * 0.5
	var bar_w := 4.5 * _scale
	var bar_h := 16.0 * _scale
	var gap := 4.5 * _scale
	var col := READY_GOLD if pressed else GOLD
	_canvas.draw_rect(Rect2(cx - gap - bar_w, cy - bar_h * 0.5, bar_w, bar_h), col)
	_canvas.draw_rect(Rect2(cx + gap, cy - bar_h * 0.5, bar_w, bar_h), col)


func _draw_centered_text(text: String, center_baseline: Vector2, font_size: int, color: Color) -> void:
	var w := 120.0 * _scale
	_canvas.draw_string(SANS, Vector2(center_baseline.x - w * 0.5, center_baseline.y), text, HORIZONTAL_ALIGNMENT_CENTER, w, font_size, color)


func _bevel(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([
		a + Vector2(cut, 0), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut),
		b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x + cut, b.y),
		Vector2(a.x, b.y - cut), a + Vector2(0, cut),
	])


func _outline(polygon: PackedVector2Array, color: Color, width: float = 1.0) -> void:
	var closed := polygon.duplicate()
	closed.append(polygon[0])
	_canvas.draw_polyline(closed, color, width, true)


func _draw_element_icon(kind: String, center: Vector2, color: Color, sc: float) -> void:
	var paths: Array = []
	match kind:
		"fire":
			paths = [[Vector2(-8, 4), Vector2(-7, -2), Vector2(-2, 0), Vector2(2, -10),
				Vector2(8, -1), Vector2(8, 5), Vector2(4, 9), Vector2(-4, 9), Vector2(-8, 4)]]
		"ice":
			paths = [[Vector2(0, -10), Vector2(0, 10)], [Vector2(-9, -5), Vector2(9, 5)],
				[Vector2(-9, 5), Vector2(9, -5)]]
		"wind":
			paths = [[Vector2(-10, -4), Vector2(3, -4), Vector2(7, -7), Vector2(4, -10)],
				[Vector2(-10, 1), Vector2(8, 1), Vector2(11, -2)],
				[Vector2(-7, 6), Vector2(3, 6), Vector2(6, 9)]]
		"lightning":
			paths = [[Vector2(2, -10), Vector2(-7, 1), Vector2(1, 1), Vector2(-2, 10), Vector2(8, -2), Vector2(1, -2), Vector2(2, -10)]]
	for path: Array in paths:
		var line := PackedVector2Array()
		for pt: Vector2 in path:
			line.append(center + pt * sc)
		_canvas.draw_polyline(line, color, 1.5 * _scale, true)
