extends RefCounted

const FILE := "user://screen_preferences.cfg"
const BUSES := ["Master", "Music", "SFX"]
const DEFAULT_VOLUMES := {
	"Master": 0.85,
	"Music": 0.70,
	"SFX": 0.90,
}

static var data := ConfigFile.new()
static var loaded := false


static func apply() -> void:
	if not loaded:
		data.load(FILE)
		loaded = true
	for bus_name: String in BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")
		apply_volume(bus_name, float(read("audio", bus_name, DEFAULT_VOLUMES.get(bus_name, 1.0))))
	if DisplayServer.get_name() != "headless" and not is_mobile_platform() and not OS.has_feature("web"):
		apply_fullscreen(bool(read("display", "fullscreen", false)))
		apply_vsync(bool(read("display", "vsync", true)))


static func is_mobile_platform() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


static func is_touch_device() -> bool:
	if is_mobile_platform():
		return true
	if DisplayServer.get_name() != "headless" and DisplayServer.is_touchscreen_available():
		return true
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var has_touch: Variant = JavaScriptBridge.eval(
			"(typeof navigator !== 'undefined' && navigator.maxTouchPoints > 0) || (typeof window !== 'undefined' && window.matchMedia && window.matchMedia('(pointer: coarse)').matches)",
			true
		)
		if typeof(has_touch) == TYPE_BOOL and has_touch:
			return true
	return false


static func should_show_touch_controls() -> bool:
	if not loaded:
		data.load(FILE)
		loaded = true
	var mode := String(read("controls", "touch_controls", "Auto"))
	match mode:
		"On":
			return true
		"Off":
			return false
		_:
			return is_touch_device()


static func notify_touch_controls_changed(tree: SceneTree) -> void:
	if tree == null:
		return
	tree.call_group("touch_controls_listener", "refresh_touch_controls_visibility")


static func read(section: String, key: String, fallback: Variant) -> Variant:
	return data.get_value(section, key, fallback)


static func stage(section: String, key: String, value: Variant) -> void:
	data.set_value(section, key, value)


static func flush() -> void:
	var error := data.save(FILE)
	if error != OK:
		push_warning("Could not save screen preferences: %s" % error_string(error))


static func save(section: String, key: String, value: Variant) -> void:
	stage(section, key, value)
	flush()


static func notify_combat_feel(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	var feel := tree.root.get_node_or_null("CombatFeel")
	if feel != null and feel.has_method("reload_comfort_settings"):
		feel.reload_comfort_settings()


static func apply_volume(bus_name: String, value: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return
	AudioServer.set_bus_mute(bus, value <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value, 0.001)))


static func apply_fullscreen(enabled: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)


static func apply_vsync(enabled: bool) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED)
