extends Node

signal comfort_settings_changed(shake_mult: float, flash_intensity: float, hitstop_enabled: bool)

const SETTINGS_PATHS: Array[String] = [
	"user://settings.cfg",
	"user://screen_preferences.cfg",
]

const HITSTOP_LIGHT_DURATION: float = 0.032
const HITSTOP_LIGHT_SCALE: float = 0.08
const HITSTOP_HEAVY_DURATION: float = 0.065
const HITSTOP_HEAVY_SCALE: float = 0.05
const HITSTOP_PARRY_DURATION: float = 0.095
const HITSTOP_PARRY_SCALE: float = 0.04
const HITSTOP_COOLDOWN_SEC: float = 0.14

const SHAKE_DECAY_RATE: float = 18.0
const SHAKE_MAX_OFFSET: float = 10.0
const SHAKE_MIN_INTERVAL_USEC: int = 45_000
const SHAKE_GLOBAL_SCALE: float = 0.55
const SETTINGS_POLL_INTERVAL: float = 4.0

# Comfort settings (auto-loaded from user://settings.cfg & user://screen_preferences.cfg)
var shake_multiplier: float = 0.55 # Off = 0.0, Med = 0.55, High = 0.85
var flash_intensity: float = 1.0  # Normal = 1.0, Reduced = 0.55
var hitstop_enabled: bool = true
var hitstop_multiplier: float = 1.0

var _hitstop_token: int = 0
var _hitstop_active: bool = false
var _hitstop_priority: int = 0
var _last_hitstop_usec: int = 0

var _registered_camera: Camera2D = null
var _shake_offset: Vector2 = Vector2.ZERO
var _shake_time_left: float = 0.0
var _shake_duration: float = 0.10
var _shake_amplitude: float = 0.0
var _shake_dir: Vector2 = Vector2.RIGHT
var _shake_phase: float = 0.0
var _last_shake_usec: int = 0
var _last_shake_strength: float = 0.0

var _settings_poll_timer: float = 0.0
var _settings_mtimes: Dictionary = {}
var _vfx_pool_root: Node2D = null
var _is_low_power_platform: bool = OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reload_comfort_settings()
	_connect_event_bus()


func _connect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("mini_boss_spawned"):
		bus.mini_boss_spawned.connect(_on_mini_boss_spawned)
	if bus.has_signal("mini_boss_defeated"):
		bus.mini_boss_defeated.connect(_on_mini_boss_defeated)
	if bus.has_signal("crystal_shattered"):
		bus.crystal_shattered.connect(_on_crystal_shattered)
	if bus.has_signal("signature_set_completed"):
		bus.signature_set_completed.connect(_on_signature_set_completed)


func _process(delta: float) -> void:
	if not _is_low_power_platform:
		_settings_poll_timer += delta
		if _settings_poll_timer >= SETTINGS_POLL_INTERVAL:
			_settings_poll_timer = 0.0
			_check_settings_file_changes()

	_update_camera_shake(delta)


func register_camera(cam: Camera2D) -> void:
	_registered_camera = cam


func get_active_camera() -> Camera2D:
	if is_instance_valid(_registered_camera) and _registered_camera.is_inside_tree():
		return _registered_camera
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera2D = vp.get_camera_2d()
		if is_instance_valid(cam):
			_registered_camera = cam
			return cam
	return null


func get_shake_multiplier() -> float:
	return shake_multiplier


func get_flash_intensity() -> float:
	return flash_intensity


func is_hitstop_enabled() -> bool:
	return hitstop_enabled and hitstop_multiplier > 0.0


func reload_comfort_settings() -> void:
	var new_shake: float = 0.55
	var new_flash: float = 1.0
	var new_hitstop_on: bool = true
	var new_hitstop_mult: float = 1.0

	# Read screen_preferences.cfg first, then user://settings.cfg (settings.cfg takes precedence if both exist)
	var ordered: Array[String] = [
		"user://screen_preferences.cfg",
		"user://settings.cfg",
	]
	for path in ordered:
		if not FileAccess.file_exists(path):
			continue
		_settings_mtimes[path] = FileAccess.get_modified_time(path)
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			continue

		# Screen Shake: supports "Off" / "Med" / "Medium" / "High", float, or bool
		if cfg.has_section_key("comfort", "shake_level"):
			new_shake = _parse_shake_value(cfg.get_value("comfort", "shake_level", "High"))
		elif cfg.has_section_key("comfort", "screen_shake"):
			new_shake = _parse_shake_value(cfg.get_value("comfort", "screen_shake", "High"))
		elif cfg.has_section_key("comfort", "shake"):
			new_shake = _parse_shake_value(cfg.get_value("comfort", "shake", true))

		# Flash Intensity: supports "Normal" (1.0) / "Reduced" (0.55) / "Off" (0.0) or float
		if cfg.has_section_key("comfort", "flash_intensity"):
			new_flash = _parse_flash_value(cfg.get_value("comfort", "flash_intensity", "Normal"))

		# Hitstop: supports bool, "On"/"Off", or float multiplier
		if cfg.has_section_key("comfort", "hitstop"):
			var raw_hs: Variant = cfg.get_value("comfort", "hitstop", true)
			if raw_hs is bool:
				new_hitstop_on = raw_hs
				new_hitstop_mult = 1.0 if raw_hs else 0.0
			elif raw_hs is float or raw_hs is int:
				new_hitstop_mult = clampf(float(raw_hs), 0.0, 1.5)
				new_hitstop_on = new_hitstop_mult > 0.0
			elif raw_hs is String:
				var s: String = raw_hs.strip_edges().to_lower()
				if s in ["off", "false", "0", "none", "disabled"]:
					new_hitstop_on = false
					new_hitstop_mult = 0.0
				elif s in ["reduced", "low", "med", "medium"]:
					new_hitstop_on = true
					new_hitstop_mult = 0.65
				else:
					new_hitstop_on = true
					new_hitstop_mult = 1.0

	var changed: bool = (
		not is_equal_approx(shake_multiplier, new_shake)
		or not is_equal_approx(flash_intensity, new_flash)
		or hitstop_enabled != new_hitstop_on
		or not is_equal_approx(hitstop_multiplier, new_hitstop_mult)
	)
	shake_multiplier = new_shake
	flash_intensity = new_flash
	hitstop_enabled = new_hitstop_on
	hitstop_multiplier = new_hitstop_mult

	if shake_multiplier <= 0.001:
		_clear_camera_shake()
	if changed:
		comfort_settings_changed.emit(shake_multiplier, flash_intensity, hitstop_enabled)


func set_comfort_settings(shake_val: Variant, flash_val: Variant, hitstop_val: Variant = true) -> void:
	shake_multiplier = _parse_shake_value(shake_val)
	flash_intensity = _parse_flash_value(flash_val)
	if hitstop_val is bool:
		hitstop_enabled = hitstop_val
		hitstop_multiplier = 1.0 if hitstop_val else 0.0
	else:
		hitstop_multiplier = clampf(float(hitstop_val), 0.0, 1.5)
		hitstop_enabled = hitstop_multiplier > 0.0
	if shake_multiplier <= 0.001:
		_clear_camera_shake()
	comfort_settings_changed.emit(shake_multiplier, flash_intensity, hitstop_enabled)


func _check_settings_file_changes() -> void:
	var dirty: bool = false
	for path in SETTINGS_PATHS:
		var exists: bool = FileAccess.file_exists(path)
		if not exists:
			if _settings_mtimes.has(path):
				_settings_mtimes.erase(path)
				dirty = true
			continue
		var mtime: int = FileAccess.get_modified_time(path)
		if int(_settings_mtimes.get(path, -1)) != mtime:
			dirty = true
	if dirty:
		reload_comfort_settings()


func _parse_shake_value(val: Variant) -> float:
	if val is bool:
		return 0.55 if val else 0.0
	if val is float or val is int:
		return clampf(float(val), 0.0, 1.0)
	var s: String = String(val).strip_edges().to_lower()
	match s:
		"off", "none", "0", "false":
			return 0.0
		"low":
			return 0.30
		"med", "medium":
			return 0.55
		_:
			return 0.85


func _parse_flash_value(val: Variant) -> float:
	if val is bool:
		return 1.0 if val else 0.55
	if val is float or val is int:
		return clampf(float(val), 0.0, 1.0)
	var s: String = String(val).strip_edges().to_lower()
	match s:
		"off", "none", "0", "false":
			return 0.0
		"reduced", "low", "soft":
			return 0.55
		_:
			return 1.0


# --- Scaled Hitstop (with 0.06s anti-spam cooldown) ---

func hitstop_light() -> bool:
	return request_hitstop(HITSTOP_LIGHT_DURATION, HITSTOP_LIGHT_SCALE, 1)


func hitstop_heavy() -> bool:
	return request_hitstop(HITSTOP_HEAVY_DURATION, HITSTOP_HEAVY_SCALE, 2)


func hitstop_parry() -> bool:
	return request_hitstop(HITSTOP_PARRY_DURATION, HITSTOP_PARRY_SCALE, 3)


func request_hitstop(duration: float, slow_scale: float = 0.05, priority: int = 1) -> bool:
	if not is_hitstop_enabled() or duration <= 0.0:
		return false
	if get_tree().paused:
		return false

	var now_usec: int = Time.get_ticks_usec()
	var since_last_sec: float = float(now_usec - _last_hitstop_usec) / 1_000_000.0

	# Anti-spam cooldown: hitting a crowd triggers ONE crisp freeze instead of stacking into lag.
	# Only a strictly higher-priority hitstop (e.g., Perfect Parry upgrading a light hit) can override.
	if _hitstop_active and priority <= _hitstop_priority:
		return false
	if not _hitstop_active and since_last_sec < HITSTOP_COOLDOWN_SEC and priority <= _hitstop_priority:
		return false

	var effective_duration: float = duration * hitstop_multiplier
	if effective_duration <= 0.004:
		return false

	_last_hitstop_usec = now_usec
	_hitstop_token += 1
	var my_token: int = _hitstop_token
	_hitstop_active = true
	_hitstop_priority = priority

	Engine.time_scale = clampf(slow_scale, 0.01, 1.0)
	_run_hitstop_release(my_token, effective_duration)
	return true


func _run_hitstop_release(token: int, duration: float) -> void:
	await get_tree().create_timer(duration, true, false, true).timeout
	if token == _hitstop_token:
		Engine.time_scale = 1.0
		_hitstop_active = false
		_hitstop_priority = 0


# --- Directional Screen Shake (Unconditionally Stable Exponential Decay) ---

func shake_directional(dir: Vector2, strength: float, duration: float = 0.10) -> void:
	if shake_multiplier <= 0.001 or strength <= 0.0:
		return
	var scaled: float = minf(strength * SHAKE_GLOBAL_SCALE * shake_multiplier, SHAKE_MAX_OFFSET * shake_multiplier)
	if scaled < 0.25:
		return
	# Anti-spam gate: prevent multi-enemy cleaves/projectiles from stacking into continuous earthquake jitter.
	var now_usec: int = Time.get_ticks_usec()
	if (now_usec - _last_shake_usec) < SHAKE_MIN_INTERVAL_USEC and scaled <= _last_shake_strength * 1.15:
		return
	_last_shake_usec = now_usec
	_last_shake_strength = scaled

	var kick_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.from_angle(randf() * TAU)
	var perp: Vector2 = Vector2(-kick_dir.y, kick_dir.x) * randf_range(-0.18, 0.18)
	_shake_dir = (kick_dir + perp).normalized()
	# Take the stronger of the current envelope or the new impulse (never unboundedly accumulate).
	_shake_amplitude = minf(maxf(_shake_amplitude, scaled), SHAKE_MAX_OFFSET * shake_multiplier)
	_shake_duration = clampf(duration, 0.06, 0.18)
	_shake_time_left = maxf(_shake_time_left, _shake_duration)
	_shake_phase = 0.0
	_shake_offset = _shake_dir * _shake_amplitude
	var cam: Camera2D = get_active_camera()
	if is_instance_valid(cam):
		cam.offset = _shake_offset


func shake_radial(strength: float, duration: float = 0.12) -> void:
	shake_directional(Vector2.from_angle(randf() * TAU), strength, duration)


func _clear_camera_shake() -> void:
	_shake_offset = Vector2.ZERO
	_shake_amplitude = 0.0
	_shake_time_left = 0.0
	_last_shake_strength = 0.0
	var cam: Camera2D = get_active_camera()
	if is_instance_valid(cam):
		cam.offset = Vector2.ZERO


func _update_camera_shake(delta: float) -> void:
	if shake_multiplier <= 0.001:
		return
	var cam: Camera2D = get_active_camera()
	if not is_instance_valid(cam):
		return

	if _shake_time_left <= 0.0 or _shake_amplitude < 0.08:
		if cam.offset != Vector2.ZERO:
			cam.offset = Vector2.ZERO
		_shake_offset = Vector2.ZERO
		_shake_amplitude = 0.0
		_shake_time_left = 0.0
		_last_shake_strength = 0.0
		return

	# Use unscaled real delta (clamped); pure exponential decay is unconditionally stable at any FPS.
	var real_delta: float = minf(delta / maxf(Engine.time_scale, 0.04), 0.05)
	_shake_time_left = maxf(0.0, _shake_time_left - real_delta)
	_shake_amplitude *= exp(-SHAKE_DECAY_RATE * real_delta)
	_shake_phase += real_delta * 38.0
	# Single smooth damped rebound along kick vector (no violent multi-frame oscillation).
	var wave: float = cos(_shake_phase)
	_shake_offset = _shake_dir * (_shake_amplitude * wave)
	cam.offset = _shake_offset


# --- EventBus Global Juice Triggers ---

func _on_mini_boss_spawned(_boss_name: String, _subtitle: String) -> void:
	shake_radial(9.0, 0.22)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_boss_spawn_horn", 1.0, 0.0)


func _on_mini_boss_defeated(_boss_id: String, _drop_pos: Vector2) -> void:
	hitstop_parry()
	shake_radial(12.0, 0.20)


func _on_crystal_shattered(_remaining: int) -> void:
	hitstop_heavy()
	shake_radial(8.5, 0.18)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_crystal_shatter")


func _on_signature_set_completed(_character_id: String) -> void:
	hitstop_parry()
	shake_radial(10.0, 0.20)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_relic_chest_open", 1.0, 1.0)
