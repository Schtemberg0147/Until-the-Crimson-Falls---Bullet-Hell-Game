extends CanvasLayer

const PREFS = preload("res://screens/screen_preferences.gd")
const GOTHIC = preload("res://screens/gothic_ui.gd")
const COMBAT = preload("res://screens/combat_visuals.gd")
const DISPLAY: Font = preload("res://screens/assets/fonts/display_serif.ttf")
const SANS: Font = preload("res://screens/assets/fonts/ui_sans.ttf")
const SANS_BOLD: Font = preload("res://screens/assets/fonts/ui_sans_bold.ttf")
const WEAPON_DIR := "res://screens/assets/menu/characters/weapons/"

const PANEL := Color("#0E121A")
const IRON := Color("#161B26")
const BRASS := Color("#A98D5C")
const BRONZE_DARK := Color("#3A3022")
const GOLD := Color("#D8BE84")
const GOLD_BRIGHT := Color("#F3DFA8")
const READY_GOLD := Color("#E8C872")
const INK := Color("#EFEAE0")
const MUTED := Color("#A8A194")
const CRIMSON := Color("#C4333C")
const GEM_CYAN := Color("#6EF6FF")
const GEM_TEAL := Color("#1FB8CC")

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
var _joy_canvas: Control
var _reticle_canvas: Control
var _active: bool = false
var _ended: bool = false
var _controls_dirty: bool = true
var _joy_dirty: bool = true
var _reticle_timer: float = 0.0
var _had_reticle: bool = false
var _is_web: bool = OS.has_feature("web")
var _scale: float = 1.0
var _vp_size: Vector2 = Vector2(1280.0, 720.0)
var _safe_insets: Vector4 = Vector4.ZERO # left, top, right, bottom

# Weapon & Kit state
var _primary_tex: Texture2D
var _secondary_tex: Texture2D
var _kit_character: String = "frey"
var _kit_slots: Array[Dictionary] = []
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
var _kit_press_index: int = -1
var _kit_press_left: float = 0.0
var _pause_rect: Rect2 = Rect2()
var _pause_finger: int = -1
var _aim_drag_button_id: String = ""
var _aim_clear_frames: int = 0
var _display_bold: FontVariation


func setup(player: Node, pause_callback: Callable) -> void:
	_player = player
	_pause_callback = pause_callback
	if is_node_ready():
		_bind_player()


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_display_bold = FontVariation.new()
	_display_bold.base_font = DISPLAY
	_display_bold.variation_opentype = {&"wght": 650}
	add_to_group("touch_controls_listener")

	_reticle_canvas = Control.new()
	_reticle_canvas.name = "ReticleCanvas"
	_reticle_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reticle_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle_canvas.draw.connect(_draw_reticle_layer)
	add_child(_reticle_canvas)

	_canvas = Control.new()
	_canvas.name = "TouchCanvas"
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)

	_joy_canvas = Control.new()
	_joy_canvas.name = "JoystickCanvas"
	_joy_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_joy_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_canvas.draw.connect(_draw_joystick_layer)
	add_child(_joy_canvas)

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
	_kit_slots = _player.get_kit_slots() if _player.has_method("get_kit_slots") else CharacterKitData.get_slots_for_character(_kit_character)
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
	_guard_broken = _player.get("is_guard_broken") == true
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
	_mark_all_dirty()


func _sync_canvas_visibility() -> void:
	var should_show := _active and not _ended and not get_tree().paused
	visible = should_show
	if not should_show:
		_release_all_touches()


func _on_player_died() -> void:
	_ended = true
	_sync_canvas_visibility()


func _mark_all_dirty() -> void:
	_controls_dirty = true
	_joy_dirty = true
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	if is_instance_valid(_joy_canvas):
		_joy_canvas.queue_redraw()
	if is_instance_valid(_reticle_canvas):
		_reticle_canvas.queue_redraw()


func _on_guard_changed(current: float, _maximum: float, broken: bool) -> void:
	var changed: bool = broken != _guard_broken or (current <= 0.0) != (_guard <= 0.0)
	_guard = current
	_guard_broken = broken
	if changed:
		_controls_dirty = true


func _on_element_changed(active: String, _previous: String) -> void:
	if active == _active_element:
		return
	_active_element = active
	_controls_dirty = true


func _on_skills_updated(dash: float, dash_max: float, parry: float, tactical: float,
		tactical_max: float, energy: float, active_left: float) -> void:
	var changed: bool = false
	var s0 := clampf(dash / maxf(dash_max, 0.001), 0.0, 1.0)
	var r0 := dash <= 0.0
	var l0 := _cd_text(dash)
	if absf(s0 - _skill_sweeps[0]) >= 0.025 or r0 != _skill_ready[0] or l0 != _skill_labels[0]:
		_skill_sweeps[0] = s0
		_skill_ready[0] = r0
		_skill_labels[0] = l0
		changed = true

	var s1 := clampf(parry / PARRY_COOLDOWN, 0.0, 1.0)
	var r1 := parry <= 0.0
	var l1 := _cd_text(parry)
	if absf(s1 - _skill_sweeps[1]) >= 0.025 or r1 != _skill_ready[1] or l1 != _skill_labels[1]:
		_skill_sweeps[1] = s1
		_skill_ready[1] = r1
		_skill_labels[1] = l1
		changed = true

	var s2 := clampf(tactical / maxf(tactical_max, 0.001), 0.0, 1.0)
	var r2 := tactical <= 0.0
	var l2 := _cd_text(tactical)
	if absf(s2 - _skill_sweeps[2]) >= 0.025 or r2 != _skill_ready[2] or l2 != _skill_labels[2]:
		_skill_sweeps[2] = s2
		_skill_ready[2] = r2
		_skill_labels[2] = l2
		changed = true

	_ult_energy = energy
	var is_active := active_left > 0.0
	if is_active and not _ult_active:
		_ult_active_max = maxf(active_left, 1.0)
	if is_active != _ult_active:
		_ult_active = is_active
		changed = true
	var s3: float
	var r3: bool
	var l3: String
	if is_active:
		s3 = clampf(active_left / _ult_active_max, 0.0, 1.0)
		r3 = false
		l3 = _cd_text(active_left)
	else:
		s3 = 1.0 - clampf(energy / 100.0, 0.0, 1.0)
		r3 = energy >= 100.0
		l3 = "%d%%" % clampi(int(energy), 0, 100)
	if absf(s3 - _skill_sweeps[3]) >= 0.025 or r3 != _skill_ready[3] or l3 != _skill_labels[3]:
		_skill_sweeps[3] = s3
		_skill_ready[3] = r3
		_skill_labels[3] = l3
		changed = true

	if changed:
		_controls_dirty = true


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
		else:
			_mark_all_dirty()
		return
	if not visible:
		return

	_pulse_time += delta
	if _kit_press_left > 0.0:
		_kit_press_left = maxf(0.0, _kit_press_left - delta)
		_controls_dirty = true
	if _aim_clear_frames > 0:
		_aim_clear_frames -= 1
		if _aim_clear_frames == 0 and _aim_drag_button_id.is_empty():
			if is_instance_valid(_player) and _player.has_method("set_touch_manual_aim"):
				_player.set_touch_manual_aim(Vector2.ZERO)

	if _controls_dirty:
		_controls_dirty = false
		_canvas.queue_redraw()
	if _joy_dirty:
		_joy_dirty = false
		_joy_canvas.queue_redraw()

	# Throttle tiny target-reticle redraw to 20 Hz so mobile browsers never churn CanvasItem meshes at 60 FPS.
	_reticle_timer += delta
	if _reticle_timer >= 0.05:
		_reticle_timer = 0.0
		var has_reticle := _has_active_reticle()
		if has_reticle or _had_reticle:
			_had_reticle = has_reticle
			_reticle_canvas.queue_redraw()


func _has_active_reticle() -> bool:
	if not is_instance_valid(_player):
		return false
	var manual_aim: Vector2 = _player.get("touch_manual_aim_dir")
	if manual_aim.length_squared() > 0.04:
		return true
	var target: Node2D = _player.get("touch_auto_aim_target") as Node2D
	return is_instance_valid(target) and not target.is_queued_for_deletion()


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
	_set_btn_geo("melee", anchor + Vector2(-104.0 * s, -104.0 * s), 60.0 * s)
	_set_btn_geo("ranged", anchor + Vector2(-238.0 * s, -82.0 * s), 50.0 * s)
	_set_btn_geo("skill", anchor + Vector2(-218.0 * s, -206.0 * s), 46.0 * s)
	_set_btn_geo("ult", anchor + Vector2(-98.0 * s, -248.0 * s), 48.0 * s)
	_set_btn_geo("parry", anchor + Vector2(-344.0 * s, -124.0 * s), 44.0 * s)
	_set_btn_geo("dash", anchor + Vector2(-330.0 * s, -238.0 * s), 42.0 * s)

	# Bottom-center 4-slot Kit/Element tap bar (truly centered horizontally on screen, thumb-friendly sizing)
	_kit_rects.clear()
	var chip_w := 76.0 * s
	var chip_h := 68.0 * s
	var gap := 12.0 * s
	var total_w := chip_w * 4.0 + gap * 3.0
	var gap_left := _joy_rest_center.x + _joy_radius + 24.0 * s
	var gap_right := anchor.x - 344.0 * s - 44.0 * s - 16.0 * s
	var centered_x := (_vp_size.x - total_w) * 0.5
	var start_x := clampf(centered_x, gap_left, maxf(gap_left, gap_right - total_w))
	var chip_y := _vp_size.y - _safe_insets.w - chip_h - 26.0 * s
	for i in range(4):
		_kit_rects.append(Rect2(start_x + i * (chip_w + gap), chip_y, chip_w, chip_h))

	# Top-right Pause button
	var pw := 54.0 * s
	var ph := 42.0 * s
	_pause_rect = Rect2(_vp_size.x - _safe_insets.z - pw - 18.0 * s, _safe_insets.y + 16.0 * s, pw, ph)
	_controls_dirty = true
	_joy_dirty = true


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
			_controls_dirty = true
			return true

		# 2. Bottom-center Kit/Element chips
		for i in range(_kit_rects.size()):
			if _kit_rects[i].grow(4.0 * _scale).has_point(pos):
				_kit_press_index = i
				_kit_press_left = 0.14
				_controls_dirty = true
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
			_controls_dirty = true
			if _pause_rect.grow(14.0 * _scale).has_point(pos) and _pause_callback.is_valid():
				_release_all_touches()
				_pause_callback.call()
			return true

		# Release Joystick
		if _joy_finger == finger:
			_joy_finger = -1
			_joy_vector = Vector2.ZERO
			_joy_center = _joy_rest_center
			_joy_dirty = true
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
					_controls_dirty = true
					if is_instance_valid(_player) and _player.has_method("set_touch_manual_aim"):
						_player.set_touch_manual_aim(raw)
				else:
					if (btn["drag_vec"] as Vector2).length_squared() > 0.0:
						_controls_dirty = true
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
	_joy_dirty = true
	if is_instance_valid(_player) and _player.has_method("set_touch_move_vector"):
		_player.set_touch_move_vector(_joy_vector)


func _press_action_button(id: String, finger: int) -> void:
	var btn: Dictionary = _buttons[id]
	btn["finger"] = finger
	btn["pressed"] = true
	btn["drag_vec"] = Vector2.ZERO
	_controls_dirty = true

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
	_controls_dirty = true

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
func _draw_reticle_layer() -> void:
	if not visible:
		return
	var prev_canvas := _canvas
	_canvas = _reticle_canvas
	_draw_target_reticle()
	_canvas = prev_canvas


func _draw_joystick_layer() -> void:
	if not visible:
		return
	var prev_canvas := _canvas
	_canvas = _joy_canvas
	_draw_joystick()
	_canvas = prev_canvas


func _draw_controls() -> void:
	if not visible:
		return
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
	var s := _scale
	var c := _joy_center
	var r := _joy_radius
	var alpha_boost := 1.0 if active else 0.78
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 2.6)

	# 1. Translucent obsidian base (lets arena floor & crystals peek through)
	_canvas.draw_circle(c, r - 2.0 * s, Color(PANEL.r, PANEL.g, PANEL.b, 0.48 if active else 0.34))

	# 2. Engraved antique-bronze outer bezel band
	var band_w := 10.5 * s
	var band_r := r - band_w * 0.5
	_canvas.draw_arc(c, band_r, 0.0, TAU, 56, Color(BRONZE_DARK.r, BRONZE_DARK.g, BRONZE_DARK.b, 0.92 * alpha_boost), band_w, true)
	_canvas.draw_arc(c, r, 0.0, TAU, 56, Color(GOLD.r, GOLD.g, GOLD.b, (0.90 if active else 0.68)), 1.9 * s, true)
	_canvas.draw_arc(c, r - band_w, 0.0, TAU, 56, Color(BRASS.r, BRASS.g, BRASS.b, (0.82 if active else 0.58)), 1.4 * s, true)

	# Subtle arcane rune ticks along the 4 diagonal quadrants of the bronze bezel
	var rune_col := Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, 0.44 if active else 0.28)
	for q in range(4):
		var q_start := float(q) * PI * 0.5 + 0.28
		for step in range(5):
			var a := q_start + float(step) * 0.24
			var dir := Vector2(cos(a), sin(a))
			var tan_v := Vector2(-dir.y, dir.x)
			var p_in := c + dir * (band_r - 2.6 * s)
			var p_out := c + dir * (band_r + 2.6 * s)
			_canvas.draw_line(p_in, p_out, rune_col, 1.1 * s, true)
			if step % 2 == 0:
				_canvas.draw_line(p_out, p_out + tan_v * (2.2 * s), rune_col, 1.0 * s, true)
			else:
				_canvas.draw_line(p_in, p_in - tan_v * (2.0 * s), rune_col, 1.0 * s, true)

	# 3. Glowing cyan inner energy ring (4 clean arcs between cardinal compass labels)
	var cyan_r := r - 13.5 * s
	var cyan_halo := Color(GEM_TEAL.r, GEM_TEAL.g, GEM_TEAL.b, (0.28 + 0.08 * pulse) if active else 0.16)
	var cyan_core := Color(GEM_CYAN.r, GEM_CYAN.g, GEM_CYAN.b, (0.88 if active else 0.58))
	for q in range(4):
		var a0 := float(q) * PI * 0.5 + 0.22
		var a1 := float(q + 1) * PI * 0.5 - 0.22
		_canvas.draw_arc(c, cyan_r, a0, a1, 18, cyan_halo, 4.4 * s, true)
		_canvas.draw_arc(c, cyan_r, a0, a1, 18, cyan_core, 1.6 * s, true)

	# 4. 4 Diagonal gold compass spikes pointing inward (NE, SE, SW, NW)
	for q in range(4):
		var a := float(q) * PI * 0.5 + PI * 0.25
		var dir := Vector2(cos(a), sin(a))
		var perp := Vector2(-dir.y, dir.x)
		var base_pt := c + dir * (cyan_r + 1.0 * s)
		var tip_pt := c + dir * (cyan_r - 9.5 * s)
		var spike := PackedVector2Array([tip_pt, base_pt + perp * (3.0 * s), base_pt - perp * (3.0 * s)])
		_canvas.draw_colored_polygon(spike, Color(GOLD.r, GOLD.g, GOLD.b, 0.85 if active else 0.62))
		_outline(spike, Color(BRONZE_DARK.r, BRONZE_DARK.g, BRONZE_DARK.b, 0.85), 0.9 * s)

	# 5. 4 Cardinal cyan crystal arrowheads mounted on the outer bezel (N, E, S, W)
	var cardinals: Array[Dictionary] = [
		{"dir": Vector2.UP, "label": "N"},
		{"dir": Vector2.RIGHT, "label": "E"},
		{"dir": Vector2.DOWN, "label": "S"},
		{"dir": Vector2.LEFT, "label": "W"},
	]
	var letter_font_sz := maxi(9, roundi(11.0 * s))
	for card: Dictionary in cardinals:
		var d: Vector2 = card["dir"]
		var perp := Vector2(-d.y, d.x)
		# Soft cyan glow under the crystal arrowhead
		_canvas.draw_circle(c + d * (r + 1.0 * s), 7.5 * s, Color(GEM_CYAN.r, GEM_CYAN.g, GEM_CYAN.b, 0.22 if active else 0.12))
		# Outer gold triangular housing
		var housing := PackedVector2Array([
			c + d * (r + 8.5 * s),
			c + d * (r - 5.5 * s) + perp * (8.5 * s),
			c + d * (r - 5.5 * s) - perp * (8.5 * s),
		])
		_canvas.draw_colored_polygon(housing, BRONZE_DARK)
		_outline(housing, GOLD_BRIGHT if active else GOLD, 1.3 * s)
		# Inner faceted cyan crystal triangle
		var gem := PackedVector2Array([
			c + d * (r + 5.2 * s),
			c + d * (r - 3.6 * s) + perp * (5.2 * s),
			c + d * (r - 3.6 * s) - perp * (5.2 * s),
		])
		_canvas.draw_colored_polygon(gem, GEM_CYAN if active else GEM_TEAL)
		# Cardinal compass letter inside the ring (Cinzel SemiBold)
		var lbl_pos := c + d * (r - 22.5 * s) + Vector2(0.0, 4.0 * s)
		_draw_centered_text(String(card["label"]), lbl_pos, letter_font_sz,
			Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, 0.92 if active else 0.72), _display_bold)

	# 6. Luminous cyan-rimmed glassy thumb knob
	var knob_pos := c + _joy_vector * (r - _joy_knob_radius * 0.58)
	var kr := _joy_knob_radius
	# Outer cyan aura halo around the knob
	_canvas.draw_circle(knob_pos, kr + 8.5 * s, Color(GEM_CYAN.r, GEM_CYAN.g, GEM_CYAN.b, (0.16 + 0.06 * pulse) if active else 0.09))
	_canvas.draw_arc(knob_pos, kr + 3.2 * s, 0.0, TAU, 36, Color(GEM_CYAN.r, GEM_CYAN.g, GEM_CYAN.b, 0.88 if active else 0.58), 2.0 * s, true)
	# Metallic antique-gold double bezel
	_canvas.draw_circle(knob_pos, kr, Color("#241F19"))
	_canvas.draw_arc(knob_pos, kr, 0.0, TAU, 36, GOLD_BRIGHT if active else GOLD, 2.2 * s, true)
	# Translucent smoked-glass center dome
	_canvas.draw_circle(knob_pos, kr - 3.2 * s, Color(0.11, 0.15, 0.21, 0.84 if active else 0.74))
	_canvas.draw_arc(knob_pos, kr - 3.2 * s, 0.0, TAU, 32, Color(GEM_TEAL.r, GEM_TEAL.g, GEM_TEAL.b, 0.45 if active else 0.28), 1.1 * s, true)
	# Soft glassy specular dome sheen (upper-left)
	_canvas.draw_circle(knob_pos - Vector2(kr * 0.16, kr * 0.20), kr * 0.46, Color(0.85, 0.92, 1.0, 0.11 if active else 0.07))

	# 4 Glowing cyan directional chevrons inside the knob (brighten toward active drag direction)
	for card: Dictionary in cardinals:
		var d: Vector2 = card["dir"]
		var perp := Vector2(-d.y, d.x)
		var align := maxf(0.0, _joy_vector.dot(d)) if active else 0.0
		var chev_alpha := clampf((0.68 if active else 0.46) + 0.32 * align, 0.0, 1.0)
		var chev_col := Color(GEM_CYAN.r, GEM_CYAN.g, GEM_CYAN.b, chev_alpha)
		var tip := knob_pos + d * (kr - 7.5 * s)
		var wing_base := knob_pos + d * (kr - 12.0 * s)
		_canvas.draw_polyline(PackedVector2Array([
			wing_base + perp * (4.5 * s),
			tip,
			wing_base - perp * (4.5 * s),
		]), chev_col, (2.0 if align > 0.35 else 1.5) * s, true)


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

	var visual_r := r * (0.95 if pressed else 1.0)
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 2.4 + float(maxi(0, skill_idx)) * 0.55)

	# Outer ready / active glow ring (matching desktop HUD)
	if skill_idx >= 0 and ready:
		var glow_color := CRIMSON if is_ult else READY_GOLD
		_canvas.draw_arc(center, visual_r + 2.5 * _scale, 0.0, TAU, 44,
			Color(glow_color.r, glow_color.g, glow_color.b, 0.14 + 0.14 * pulse), 3.2 * _scale, true)
	elif icon_tex != null and pressed:
		_canvas.draw_arc(center, visual_r + 2.5 * _scale, 0.0, TAU, 44,
			Color(READY_GOLD.r, READY_GOLD.g, READY_GOLD.b, 0.28), 3.2 * _scale, true)

	COMBAT.draw_round(_canvas, center, r, ready, pressed, is_ult)

	# Inner ready shimmer ring
	if skill_idx >= 0 and ready:
		_canvas.draw_arc(center, visual_r - 1.5 * _scale, 0.0, TAU, 44,
			Color(READY_GOLD.r, READY_GOLD.g, READY_GOLD.b, 0.22 + 0.28 * pulse), 1.5 * _scale, true)

	# Cooldown / Ult progress arc
	if is_ult and not _ult_active:
		var fill_ratio := clampf(_ult_energy / 100.0, 0.0, 1.0)
		if fill_ratio > 0.0:
			_canvas.draw_arc(center, visual_r - 7.5 * _scale, -PI * 0.5, -PI * 0.5 + TAU * fill_ratio, 36, READY_GOLD if ready else GOLD, 2.8 * _scale, true)
	elif sweep > 0.0 and skill_idx >= 0:
		_canvas.draw_arc(center, visual_r - 7.5 * _scale, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - sweep), 32, Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, 0.78) if locked else Color(BRASS.r, BRASS.g, BRASS.b, 0.78), 2.8 * _scale, true)

	if locked:
		_canvas.draw_arc(center, visual_r, 0.0, TAU, 40, CRIMSON.darkened(0.2), 1.7 * _scale, true)

	# "READY" indicator above available skill buttons (matching desktop upper row)
	if skill_idx >= 0 and ready:
		var ready_color := READY_GOLD.lerp(Color.WHITE, 0.25 + 0.15 * pulse)
		_draw_centered_text("READY", Vector2(center.x, center.y - r - 4.5 * _scale), maxi(9, roundi(10.0 * _scale)), ready_color, SANS_BOLD)

	# Weapon or skill icon centered inside the circle
	if icon_tex != null:
		var icon_sz := visual_r * 1.24
		var icon_rect := Rect2(center - Vector2(icon_sz * 0.5, icon_sz * 0.54), Vector2(icon_sz, icon_sz))
		_canvas.draw_texture_rect(icon_tex, icon_rect, false, Color.WHITE if pressed else Color(0.94, 0.92, 0.88, 0.96))
	else:
		var skill_icon: Texture2D = COMBAT.skill_icon(_kit_character, skill_idx)
		var icon_sz := visual_r * 1.12
		COMBAT.draw_icon(_canvas, skill_icon,
			Rect2(center - Vector2.ONE * icon_sz * 0.5 - Vector2(0.0, 2.0 * _scale), Vector2.ONE * icon_sz),
			Color.WHITE if ready else Color(0.42, 0.41, 0.44, 0.72))
		if not cd_label.is_empty() and (is_ult or not ready or locked):
			_canvas.draw_circle(center - Vector2(0.0, 2.0 * _scale), visual_r * 0.46, Color(0.04, 0.05, 0.08, 0.72))
			_draw_centered_text(cd_label, center + Vector2(0.0, 3.0 * _scale), maxi(11, roundi(13.0 * _scale)), READY_GOLD if ready else INK, SANS_BOLD)

	# Dark beveled nameplate pill anchored to the bottom lip of the circle (matching desktop)
	var label_text := String(btn["label"])
	var pill_h := 16.0 * _scale
	var pill_w := clampf(r * 1.55, 50.0 * _scale, 74.0 * _scale)
	var pill_rect := Rect2(center.x - pill_w * 0.5, center.y + r - 13.0 * _scale, pill_w, pill_h)
	var pill_poly := _bevel(pill_rect, 3.5 * _scale)
	_canvas.draw_colored_polygon(pill_poly, Color(PANEL.r, PANEL.g, PANEL.b, 0.92))
	var pill_rim := GOLD if (pressed or (skill_idx >= 0 and ready)) else BRASS.darkened(0.22)
	_outline(pill_poly, pill_rim, 1.1 * _scale)
	var label_col := READY_GOLD if pressed else (INK if (icon_tex != null or ready) else Color("#D6CFC2"))
	_draw_centered_text(label_text, Vector2(center.x, pill_rect.position.y + pill_h - 4.0 * _scale), maxi(9, roundi(10.5 * _scale)), label_col, SANS_BOLD)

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
	if _kit_rects.is_empty():
		return
	_draw_vintage_kit_pedestal()
	var names: Array = KIT_NAMES.get(_kit_character, KIT_NAMES["frey"])
	var colors: Array = KIT_COLORS.get(_kit_character, KIT_COLORS["frey"])
	for i in range(mini(4, _kit_rects.size())):
		var rect: Rect2 = _kit_rects[i]
		var slot: Dictionary = _kit_slots[i] if i < _kit_slots.size() else {}
		var element: String = String(slot.get("id", ELEMENTS[i]))
		var slot_name: String = String(slot.get("label", names[i])).capitalize()
		var slot_col: Color = slot.get("accent_color", colors[i])
		var active: bool = element == _active_element
		var press_amount := _kit_press_left / 0.14 if _kit_press_index == i else 0.0
		var side := rect.size.y * (1.0 - 0.06 * press_amount)
		var relic := Rect2(rect.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side)
		_draw_element_square(relic, active or press_amount > 0.0, slot_col)
		var icon_tex: Texture2D = COMBAT.icon(element)
		if icon_tex != null:
			var icon_rect := relic.grow(-7.0 * _scale)
			if active:
				COMBAT.draw_icon(_canvas, icon_tex, relic.grow(-5.0 * _scale), Color(slot_col.r, slot_col.g, slot_col.b, 0.28))
			var icon_tint := slot_col.lightened(0.22) if active else slot_col.lightened(0.05)
			icon_tint.a = 1.0 if active else 0.90
			COMBAT.draw_icon(_canvas, icon_tex, icon_rect, icon_tint)
		var name_col := slot_col.lerp(INK, 0.45) if active else Color("#D6CFC2")
		_draw_centered_text(slot_name, Vector2(relic.get_center().x, relic.end.y + 17.5 * _scale), maxi(10, roundi(12.5 * _scale)), name_col, SANS_BOLD if active else SANS)


func _draw_vintage_kit_pedestal() -> void:
	var s := _scale
	var first: Rect2 = _kit_rects[0]
	var last: Rect2 = _kit_rects[mini(3, _kit_rects.size() - 1)]
	var left_x := first.position.x - 30.0 * s
	var right_x := last.end.x + 30.0 * s
	var top_y := first.position.y + first.size.y * 0.42
	var bottom_y := _vp_size.y - _safe_insets.w + 2.0 * s
	var shoulder_cut := 14.0 * s
	var flare_w := 16.0 * s
	var flare_y := bottom_y - 18.0 * s

	# Outer vintage antique-bronze pedestal silhouette with chamfered shoulders & lower flares
	var outer := PackedVector2Array([
		Vector2(left_x - flare_w, bottom_y),
		Vector2(left_x - flare_w * 0.45, flare_y),
		Vector2(left_x, flare_y - 4.0 * s),
		Vector2(left_x, top_y + shoulder_cut),
		Vector2(left_x + shoulder_cut, top_y),
		Vector2(right_x - shoulder_cut, top_y),
		Vector2(right_x, top_y + shoulder_cut),
		Vector2(right_x, flare_y - 4.0 * s),
		Vector2(right_x + flare_w * 0.45, flare_y),
		Vector2(right_x + flare_w, bottom_y),
	])
	_canvas.draw_colored_polygon(outer, Color(BRONZE_DARK.r, BRONZE_DARK.g, BRONZE_DARK.b, 0.96))
	_outline(outer, GOLD, 1.8 * s)

	# Recessed dark obsidian-navy inner bay
	var inset := 6.5 * s
	var inner_cut := 9.0 * s
	var inner := PackedVector2Array([
		Vector2(left_x + inset, bottom_y),
		Vector2(left_x + inset, top_y + inset + inner_cut),
		Vector2(left_x + inset + inner_cut, top_y + inset),
		Vector2(right_x - inset - inner_cut, top_y + inset),
		Vector2(right_x - inset, top_y + inset + inner_cut),
		Vector2(right_x - inset, bottom_y),
	])
	_canvas.draw_colored_polygon(inner, Color(PANEL.r, PANEL.g, PANEL.b, 0.95))
	_outline(inner, Color("#2A3A4E"), 1.3 * s)

	# Secondary inner pinstripe border for vintage framed depth
	var inset2 := 9.5 * s
	var inner2 := PackedVector2Array([
		Vector2(left_x + inset2, bottom_y),
		Vector2(left_x + inset2, top_y + inset2 + 7.0 * s),
		Vector2(left_x + inset2 + 7.0 * s, top_y + inset2),
		Vector2(right_x - inset2 - 7.0 * s, top_y + inset2),
		Vector2(right_x - inset2, top_y + inset2 + 7.0 * s),
		Vector2(right_x - inset2, bottom_y),
	])
	_outline(inner2, Color(BRASS.r, BRASS.g, BRASS.b, 0.36), 1.0 * s)

	# Subtle vintage engraved rune ticks along the top bar and side shoulders (skipped on Web to trim draw calls)
	if not _is_web:
		var rune_col := Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, 0.48)
		var bar_mid_y := top_y + inset * 0.5
		var x_cursor := left_x + shoulder_cut + 3.0 * s
		var tick_idx := 0
		while x_cursor < right_x - shoulder_cut - 3.0 * s:
			_canvas.draw_line(Vector2(x_cursor, bar_mid_y - 1.8 * s), Vector2(x_cursor, bar_mid_y + 1.8 * s), rune_col, 1.0 * s, true)
			if tick_idx % 2 == 0:
				_canvas.draw_line(Vector2(x_cursor, bar_mid_y - 1.8 * s), Vector2(x_cursor + 2.4 * s, bar_mid_y - 0.6 * s), rune_col, 0.9 * s, true)
			else:
				_canvas.draw_line(Vector2(x_cursor, bar_mid_y + 1.8 * s), Vector2(x_cursor + 2.4 * s, bar_mid_y + 0.4 * s), rune_col, 0.9 * s, true)
			x_cursor += 6.5 * s
			tick_idx += 1

		for side_dir: float in [-1.0, 1.0]:
			var sx := (left_x + inset * 0.5) if side_dir < 0.0 else (right_x - inset * 0.5)
			var y_cursor := top_y + shoulder_cut + 4.0 * s
			while y_cursor < bottom_y - 10.0 * s:
				_canvas.draw_line(Vector2(sx - 1.8 * s, y_cursor), Vector2(sx + 1.8 * s, y_cursor), rune_col, 1.0 * s, true)
				y_cursor += 6.5 * s


func _draw_element_square(rect: Rect2, active: bool, accent: Color) -> void:
	var outer := COMBAT.bevel(rect, minf(rect.size.x, rect.size.y) * 0.15)
	var inner_rect := rect.grow(-2.8 * _scale)
	var inner := COMBAT.bevel(inner_rect, minf(inner_rect.size.x, inner_rect.size.y) * 0.11)
	if active:
		var glow_poly := COMBAT.bevel(rect.grow(1.5 * _scale), minf(rect.size.x, rect.size.y) * 0.16)
		_outline(glow_poly, Color(accent.r, accent.g, accent.b, 0.42), 2.8 * _scale)
	_canvas.draw_colored_polygon(outer, Color("#29251f"))
	_outline(outer, GOLD if active else BRASS, (1.8 if active else 1.3) * _scale)
	var fill_color := PANEL.lerp(accent.darkened(0.55), 0.72 if active else 0.46)
	_canvas.draw_colored_polygon(inner, fill_color)
	var center := rect.get_center()
	_canvas.draw_circle(center, rect.size.x * 0.37, Color(accent.r, accent.g, accent.b, 0.24 if active else 0.14))
	_canvas.draw_circle(center, rect.size.x * 0.22, Color(accent.lightened(0.25), 0.26 if active else 0.14))
	var inner_rim := accent.lightened(0.18) if active else Color(accent.r, accent.g, accent.b, 0.80)
	_outline(inner, inner_rim, (1.9 if active else 1.4) * _scale)
	if active:
		_canvas.draw_rect(Rect2(rect.position + Vector2(8.0 * _scale, 3.0 * _scale), Vector2(rect.size.x - 16.0 * _scale, 1.5 * _scale)),
			Color(accent.lightened(0.35), 0.85))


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


func _draw_centered_text(text: String, center_baseline: Vector2, font_size: int, color: Color, font: Font = SANS) -> void:
	var w := 120.0 * _scale
	var pos := Vector2(center_baseline.x - w * 0.5, center_baseline.y)
	var outline_sz := 2 if font_size <= 12 else 3
	_canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, w, font_size, outline_sz, Color(0.02, 0.03, 0.05, 0.96))
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, w, font_size, color)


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
