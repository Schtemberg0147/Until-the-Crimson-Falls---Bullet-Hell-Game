extends Node

const SFX_DIR: String = "res://assets/audio/sfx/"
const MAIN_MENU_MUSIC: String = "res://assets/audio/bg music/MAIN MENU.mp3"
const IN_GAME_MUSIC: String = "res://assets/audio/bg music/IG.mp3"
const MUSIC_VOLUME_DB: float = -6.0
const MUSIC_SILENT_DB: float = -40.0
const POOL_SIZE: int = 16
const MIN_RETRIGGER_SEC: float = 0.035
const XP_COMBO_RESET_SEC: float = 0.65
const XP_PITCH_SCALE: Array[float] = [1.0, 1.06, 1.12, 1.19, 1.26, 1.33, 1.41, 1.50]

const PACK_DIR: String = "res://assets/audio/"
# Cue -> sound-pack files (one is picked at random each play). Cues missing here fall back to SFX_DIR/<cue>.wav
const CUE_FILES: Dictionary = {
	"sfx_swing_light": ["sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Attack 1.wav", "sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Attack 2.wav", "sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Attack 3.wav"],
	"sfx_swing_heavy": ["sound pack/WAV Files/SFX/Torch/Torch Attack Strike 1.wav", "sound pack/WAV Files/SFX/Torch/Torch Attack Strike 2.wav"],
	"sfx_bow_release": ["sound pack/WAV Files/SFX/Attacks/Bow Attacks Hits and Blocks/Bow Attack 1.wav", "sound pack/WAV Files/SFX/Attacks/Bow Attacks Hits and Blocks/Bow Attack 2.wav"],
	"sfx_aura_cast": ["sound pack/WAV Files/SFX/Spells/Wave Attack 1.wav", "sound pack/WAV Files/SFX/Spells/Wave Attack 2.wav"],
	"sfx_flask_shatter": ["Materials/pottery_clang.wav"],
	"sfx_hit_flesh": ["sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Impact Hit 1.wav", "sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Impact Hit 2.wav", "sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Impact Hit 3.wav"],
	"sfx_hit_armor": ["sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Blocked 1.wav", "sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Blocked 2.wav", "sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Blocked 3.wav"],
	"sfx_crit_impact": ["Combat and Gore/crunch.wav", "Combat and Gore/crunch_quick.wav"],
	"sfx_parry_clang": ["sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Parry 1.wav", "sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Parry 2.wav", "sound pack/WAV Files/SFX/Attacks/Sword Attacks Hits and Blocks/Sword Parry 3.wav"],
	"sfx_dash_whoosh": ["Other/whoosh_1.wav", "Other/whoosh_2.wav"],
	"sfx_enemy_death_pop": ["Combat and Gore/splat_quick.wav", "Combat and Gore/crunch_splat_2.wav"],
	"sfx_xp_pickup": ["Items/coin_collect.wav"],
	"sfx_boss_spawn_horn": ["Musical Effects/horror_sting.wav"],
	"sfx_crystal_shatter": ["sound pack/WAV Files/SFX/Spells/Ice Barrage 1.wav", "sound pack/WAV Files/SFX/Spells/Ice Barrage 2.wav"],
	"sfx_relic_chest_open": ["sound pack/WAV Files/SFX/Doors Gates and Chests/Chest Open 2.wav"],
	"sfx_cast_fire": ["sound pack/WAV Files/SFX/Spells/Fireball 1.wav", "sound pack/WAV Files/SFX/Spells/Fireball 2.wav", "sound pack/WAV Files/SFX/Spells/Fireball 3.wav"],
	"sfx_cast_ice": ["sound pack/WAV Files/SFX/Spells/Ice Throw 1.wav", "sound pack/WAV Files/SFX/Spells/Ice Throw 2.wav"],
	"sfx_cast_wind": ["Environment/air_burst.wav", "Other/whoosh_2.wav"],
	"sfx_cast_lightning": ["sound pack/WAV Files/SFX/Spells/Spell Impact 1.wav", "sound pack/WAV Files/SFX/Spells/Spell Impact 2.wav", "sound pack/WAV Files/SFX/Spells/Spell Impact 3.wav"],
	"sfx_formula_acid": ["sound pack/WAV Files/SFX/Spells/Waterspray 1.wav", "sound pack/WAV Files/SFX/Spells/Waterspray 2.wav"],
	"sfx_formula_flare": ["sound pack/WAV Files/SFX/Spells/Firespray 1.wav", "sound pack/WAV Files/SFX/Spells/Firespray 2.wav"],
	"sfx_formula_shrapnel": ["sound pack/WAV Files/SFX/Spells/Rock Meteor Throw 1.wav", "sound pack/WAV Files/SFX/Spells/Rock Meteor Throw 2.wav"],
	"sfx_formula_ward": ["sound pack/WAV Files/SFX/Spells/Ice Wall 1.wav", "sound pack/WAV Files/SFX/Spells/Ice Wall 2.wav"],
	"sfx_aura_swing": ["Combat and Gore/swipe.wav"],
	"sfx_aura_shot": ["Combat and Gore/punch_2.wav", "Combat and Gore/punch_3.wav"], # Kyle's right-click palm thrust
	"sfx_spell_impact": ["sound pack/WAV Files/SFX/Spells/Spell Impact 1.wav", "sound pack/WAV Files/SFX/Spells/Spell Impact 2.wav", "sound pack/WAV Files/SFX/Spells/Spell Impact 3.wav"],
	"sfx_ult_frey": ["sound pack/WAV Files/SFX/Spells/Rock Meteor Swarm 1.wav", "sound pack/WAV Files/SFX/Spells/Rock Meteor Swarm 2.wav"],
	"sfx_ult_kyle": ["sound pack/WAV Files/SFX/Spells/Firebuff 1.wav", "sound pack/WAV Files/SFX/Spells/Firebuff 2.wav"],
	"sfx_ult_shirou": ["sound pack/WAV Files/SFX/Spells/Rock Wall 1.wav", "sound pack/WAV Files/SFX/Spells/Rock Wall 2.wav"],
	"sfx_form_switch": ["Weapons/weapon_equip_short.wav"],
	"sfx_pickup_magnet": ["Musical Effects/music_box_chime_quick.wav"],
	"sfx_pickup_heal": ["Items/heart_collect.wav"],
	"sfx_blessing_pick": ["sound pack/WAV Files/SFX/Doors Gates and Chests/Gate Open.wav"],
	"sfx_blessing_click": ["UI/select_2.wav"],
	"sfx_wave_start": ["sound pack/WAV Files/SFX/Doors Gates and Chests/Gate Close.wav"],
	"sfx_wave_start_clang": ["Materials/metal_clang.wav"],
	"sfx_wave_clear": ["Musical Effects/harpsichord_chime_quick.wav"],
}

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
	"sfx_cast_fire": -5.0,
	"sfx_cast_ice": -5.0,
	"sfx_cast_wind": -5.0,
	"sfx_cast_lightning": -5.0,
	"sfx_formula_acid": -4.0,
	"sfx_formula_flare": -4.0,
	"sfx_formula_shrapnel": -4.0,
	"sfx_formula_ward": -4.0,
	"sfx_aura_swing": -5.0,
	"sfx_aura_shot": -5.0,
	"sfx_spell_impact": -3.0,
	"sfx_ult_frey": -1.0,
	"sfx_ult_kyle": -1.0,
	"sfx_ult_shirou": -1.0,
	"sfx_form_switch": -4.0,
	"sfx_pickup_magnet": -3.0,
	"sfx_pickup_heal": -4.0,
	"sfx_blessing_pick": -3.0,
	"sfx_blessing_click": -4.0,
	"sfx_wave_start": -1.0,
	"sfx_wave_start_clang": -5.0,
	"sfx_wave_clear": -4.0,
}

var _pool: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0
var _streams: Dictionary = {} # cue_name -> Array of AudioStream variants
var _last_played_usec: Dictionary = {} # cue_name -> int
var _xp_combo_index: int = 0
var _xp_last_usec: int = 0
var _music: AudioStreamPlayer = null
var _music_tween: Tween = null
var _web_audio_unlocked: bool = not OS.has_feature("web")
var _pending_music_path: String = ""
var _pending_music_fade: float = 1.2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(not _web_audio_unlocked)
	_ensure_audio_buses()
	_build_sfx_pool()
	_preload_all_cues()


func _input(event: InputEvent) -> void:
	if _web_audio_unlocked:
		set_process_input(false)
		return
	var is_gesture: bool = (
		(event is InputEventMouseButton and event.pressed)
		or (event is InputEventKey and event.pressed and not event.is_echo())
		or (event is InputEventScreenTouch and event.pressed)
		or (event is InputEventJoypadButton and event.pressed)
	)
	if not is_gesture:
		return
	_web_audio_unlocked = true
	set_process_input(false)
	if not _pending_music_path.is_empty() and _music != null:
		var path: String = _pending_music_path
		var fade: float = _pending_music_fade
		_pending_music_path = ""
		if not _music.playing or _music.get_playback_position() <= 0.01:
			if _music.stream == null or _music.stream.resource_path != path:
				play_music(path, fade)
			else:
				_music.volume_db = MUSIC_SILENT_DB
				_music.play()
				_fade_music(MUSIC_VOLUME_DB, fade, false)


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
	for cue in CUE_NAMES + CUE_FILES.keys():
		var variants: Array = _load_cue_variants(cue)
		if not variants.is_empty():
			_streams[cue] = variants


func _load_cue_variants(cue_name: String) -> Array:
	var out: Array = []
	for rel in CUE_FILES.get(cue_name, []):
		var path: String = PACK_DIR + String(rel)
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is AudioStream:
				out.append(res)
	if out.is_empty():
		var fallback: AudioStream = _load_cue_stream(cue_name)
		if fallback != null:
			out.append(fallback)
	return out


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
	var variants: Array = _streams.get(cue_name, [])
	if variants.is_empty():
		variants = _load_cue_variants(cue_name)
		if variants.is_empty():
			return false
		_streams[cue_name] = variants
	var stream: AudioStream = variants[randi() % variants.size()]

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


func play_music(path: String, fade_sec: float = 1.2) -> void:
	# Looping track on the Music bus (its volume slider applies); the same track already playing is left alone
	if _music == null:
		_music = AudioStreamPlayer.new()
		_music.name = "MusicPlayer"
		_music.bus = &"Music"
		_music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		_music.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_music)
	if _music.playing and _music.stream != null and _music.stream.resource_path == path:
		_fade_music(MUSIC_VOLUME_DB, fade_sec, false)
		return
	if not ResourceLoader.exists(path):
		push_warning("[AudioManager] Music not found: %s" % path)
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	if "loop" in stream:
		stream.set("loop", true)
	if not _web_audio_unlocked:
		_pending_music_path = path
		_pending_music_fade = fade_sec
	_music.stream = stream
	_music.volume_db = MUSIC_SILENT_DB
	_music.play()
	_fade_music(MUSIC_VOLUME_DB, fade_sec, false)


func play_stream(stream: AudioStream, volume_db: float = 0.0) -> void:
	# One-off sound on the shared SFX voices; lives on the autoload, so it keeps playing through a scene change
	var voice: AudioStreamPlayer = _acquire_voice()
	if voice == null or stream == null:
		return
	voice.stream = stream
	voice.pitch_scale = 1.0
	voice.volume_db = volume_db
	voice.play()


func stop_music(fade_sec: float = 0.8) -> void:
	_pending_music_path = ""
	if _music != null and _music.playing:
		_fade_music(MUSIC_SILENT_DB, fade_sec, true)


func _fade_music(target_db: float, fade_sec: float, stop_after: bool) -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_property(_music, "volume_db", target_db, maxf(fade_sec, 0.01))
	if stop_after:
		_music_tween.tween_callback(_music.stop)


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
