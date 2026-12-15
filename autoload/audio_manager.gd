extends Node

const SFX_DIR: String = "res://assets/audio/sfx/"
const POOL_SIZE: int = 16
const MIN_RETRIGGER_SEC: float = 0.035
const XP_COMBO_RESET_SEC: float = 0.65
const XP_PITCH_SCALE: Array[float] = [1.0, 1.06, 1.12, 1.19, 1.26, 1.33, 1.41, 1.50]

const CUE_NAMES: Array[String] = [
	"sfx_swing_light",
	"sfx_swing_heavy",
	"sfx_bow_release",
	"sfx_aura_cast",
	"sfx_flask_shatter",
	"sfx_hit_flesh",
	"sfx_hit_armor",
	"sfx_crit_impact",
	"sfx_parry_clang",
	"sfx_dash_whoosh",
	"sfx_enemy_death_pop",
	"sfx_xp_pickup",
	"sfx_boss_spawn_horn",
	"sfx_crystal_shatter",
	"sfx_relic_chest_open",
]

const CUE_BASE_DB: Dictionary = {
	"sfx_swing_light": -5.0,
	"sfx_swing_heavy": -2.5,
	"sfx_bow_release": -4.0,
	"sfx_aura_cast": -4.0,
	"sfx_flask_shatter": -3.5,
	"sfx_hit_flesh": -4.0,
	"sfx_hit_armor": -3.5,
	"sfx_crit_impact": -1.5,
	"sfx_parry_clang": -0.5,
	"sfx_dash_whoosh": -4.5,
	"sfx_enemy_death_pop": -4.0,
	"sfx_xp_pickup": -6.5,
	"sfx_boss_spawn_horn": -1.0,
	"sfx_crystal_shatter": -2.0,
	"sfx_relic_chest_open": -1.5,
}

var _pool: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0
var _streams: Dictionary = {} # cue_name -> AudioStream
var _last_played_usec: Dictionary = {} # cue_name -> int
var _xp_combo_index: int = 0
var _xp_last_usec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_build_sfx_pool()
	_preload_all_cues()


func _ensure_audio_buses() -> void:
	for bus_name in ["Master", "Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			if bus_name != "Master":
				AudioServer.set_bus_send(idx, "Master")

	# Apply persisted audio volumes if present
	for path in ["user://screen_preferences.cfg", "user://settings.cfg"]:
		if not FileAccess.file_exists(path):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			continue
		for bus_name in ["Master", "Music", "SFX"]:
			if cfg.has_section_key("audio", bus_name):
				var v: float = clampf(float(cfg.get_value("audio", bus_name, 1.0)), 0.0, 1.0)
				var bus_idx: int = AudioServer.get_bus_index(bus_name)
				if bus_idx != -1:
					AudioServer.set_bus_mute(bus_idx, v <= 0.001)
					AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(v, 0.001)))


func _build_sfx_pool() -> void:
	for i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxVoice_%02d" % i
		player.bus = &"SFX"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_pool.append(player)


func _preload_all_cues() -> void:
	for cue in CUE_NAMES:
		var stream: AudioStream = _load_cue_stream(cue)
		if stream != null:
			_streams[cue] = stream


func _load_cue_stream(cue_name: String) -> AudioStream:
	# Support drop-in 1:1 replacement with .ogg or .wav
	for ext in [".ogg", ".wav"]:
		var path: String = SFX_DIR + cue_name + ext
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is AudioStream:
				return res as AudioStream
	return null


func has_cue(cue_name: String) -> bool:
	return _streams.has(cue_name)


func play(cue_name: String, pitch_override: float = -1.0, volume_offset_db: float = 0.0) -> bool:
	var stream: AudioStream = _streams.get(cue_name) as AudioStream
	if stream == null:
		stream = _load_cue_stream(cue_name)
		if stream == null:
			return false
		_streams[cue_name] = stream

	# Minimum retrigger window prevents multi-enemy cleaves from clipping/distorting
	var now_usec: int = Time.get_ticks_usec()
	var prev_usec: int = int(_last_played_usec.get(cue_name, 0))
	if prev_usec > 0 and float(now_usec - prev_usec) / 1_000_000.0 < MIN_RETRIGGER_SEC:
		return false
	_last_played_usec[cue_name] = now_usec

	var voice: AudioStreamPlayer = _acquire_voice()
	if voice == null:
		return false

	voice.stream = stream
	var base_db: float = float(CUE_BASE_DB.get(cue_name, -4.0))
	var jitter_db: float = randf_range(-1.5, 0.5)
	voice.volume_db = base_db + volume_offset_db + jitter_db
	voice.pitch_scale = pitch_override if pitch_override > 0.0 else randf_range(0.90, 1.12)
	voice.play()
	return true


func play_xp_pickup() -> bool:
	var now_usec: int = Time.get_ticks_usec()
	var elapsed: float = float(now_usec - _xp_last_usec) / 1_000_000.0
	if elapsed > XP_COMBO_RESET_SEC:
		_xp_combo_index = 0
	else:
		_xp_combo_index = mini(_xp_combo_index + 1, XP_PITCH_SCALE.size() - 1)
	_xp_last_usec = now_usec

	var pitch: float = XP_PITCH_SCALE[_xp_combo_index]
	return play("sfx_xp_pickup", pitch)


func _acquire_voice() -> AudioStreamPlayer:
	if _pool.is_empty():
		return null
	# Prefer a free (non-playing) voice first
	for i in range(_pool.size()):
		var idx: int = (_pool_cursor + i) % _pool.size()
		if not _pool[idx].playing:
			_pool_cursor = (idx + 1) % _pool.size()
			return _pool[idx]
	# All 16 voices busy: steal oldest round-robin voice cleanly
	var stolen: AudioStreamPlayer = _pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _pool.size()
	return stolen
