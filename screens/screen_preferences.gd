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
	if DisplayServer.get_name() != "headless":
		apply_fullscreen(bool(read("display", "fullscreen", false)))
		apply_vsync(bool(read("display", "vsync", true)))


static func read(section: String, key: String, fallback: Variant) -> Variant:
	return data.get_value(section, key, fallback)


static func save(section: String, key: String, value: Variant) -> void:
	data.set_value(section, key, value)
	var error := data.save(FILE)
	if error != OK:
		push_warning("Could not save screen preferences: %s" % error_string(error))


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
