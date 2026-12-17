extends Control

## Shown between the menu and a run: loads the target scene, plus the scenes the arena would otherwise load
## itself once it starts, one per frame while LOADING, the four element sigils, a progress bar and a tip animate.
## Then it builds the arena behind a dark cover, so its first-frame setup never shows as an empty screen.

const ARENA := "res://core/game_arena.tscn"
const DIR_SYNC_SCRIPT := preload("res://sprites/visuals/directional_sprite_sync.gd")
const MIN_SHOW_SEC: float = 0.35 # brief floor so it never flickers on cached retries
const FADE_IN_SEC: float = 0.15
const FADE_OUT_SEC: float = 0.20
const SIGIL_STEP_SEC: float = 0.55 # each element takes the spotlight this long
const WEB_LOAD_BUDGET_MS: int = 12 # max main-thread ms per frame when single-threaded (Web)
const BG := Color("#07060b")
const BONE := Color("#DFD8CA")
const MUTED := Color(0.62, 0.59, 0.66)
const ELEMENTS: Array = [
	["FIRE", Color("#ff7a3a")],
	["ICE", Color("#7fd8ff")],
	["WIND", Color("#7fffc0")],
	["LIGHTNING", Color("#ffe55a")],
]
const TIPS: Array[String] = [
	"A perfect parry restores Guard and staggers a lunging Rift Hound.",
	"Fully charged attacks share one cooldown, so pick your moment.",
	"Elites knit back together if you leave them alone. Commit to the kill.",
	"Weavers and elites always survive the first hit, however strong it is.",
	"Switching between left and right click takes a beat. Plan your openings.",
	"Every level grants a blessing. Gather the XP gems your foes leave behind.",
]

static var target_path: String = ARENA

# Static warm caches & background preloader shared between MainMenuDiorama (idle prewarm) and LoadingScreen.
static var _warm_shared_cache: Dictionary = {} # path -> Resource (pinned across runs/retries)
static var _warm_hero_cache: Dictionary = {} # path -> Resource (active hero visual + weapon/element sheets)
static var _warm_hero_key: String = "" # "cid|pri|sec"
static var _warm_hero_visual_path: String = ""
static var _warm_hero_sheets_queued: bool = false
static var _warm_shared_queued: bool = false
static var _bg_queue: Array[String] = []
static var _bg_in_flight: Array[String] = []
static var _bg_in_flight_hero: Dictionary = {} # path -> bool (whether it belongs to hero cache)
static var _bg_queue_hero: Dictionary = {} # path -> bool
static var _bg_failed: Dictionary = {} # path -> true (prevents LoadingScreen stalling on a broken asset)

var _t: float = 0.0
var _alpha: float = 0.0 # content fade; the dark backdrop always stays opaque
var _progress: float = 0.0
var _loaded_scene: PackedScene = null
var _load_started: bool = false
var _use_threaded: bool = false
var _required_paths: Dictionary = {} # path -> true (paths this LoadingScreen run is waiting on)
var _web_queue: Array[String] = [] # single-threaded Web fallback queue
var _web_is_hero: Dictionary = {} # path -> bool (for Web cache routing)
var _queued_total: int = 1
var _hero_visual_path: String = ""
var _hero_sheets_queued: bool = false
var _held: Array[Resource] = [] # extra safety refs until handover finishes
var _done: bool = false
var _tip: String = ""


## Begins quietly preloading the character-independent arena scenes, music, and early mob visuals
## while the player is on the main menu (no-op on single-threaded Web).
static func warm_shared_arena() -> void:
	if OS.has_feature("web") or _warm_shared_queued:
		return
	_warm_shared_queued = true
	for p in _get_shared_arena_paths(ARENA):
		_bg_enqueue(p, false)
	_pump_bg(4)


## Begins quietly preloading the highlighted hero's visual scene + equipped weapon/starting-element PNGs
## while the player browses Loadout or during the 0.70s launch transition (no-op on single-threaded Web).
static func warm_hero_loadout(char_id: String, primary_id: String, secondary_id: String) -> void:
	if OS.has_feature("web"):
		return
	var cid: String = CharacterDatabase.resolve_id(char_id)
	var p_wep: Dictionary = WeaponDatabase.get_weapon(primary_id, cid, "primary")
	var s_wep: Dictionary = WeaponDatabase.get_weapon(secondary_id, cid, "secondary")
	var p_id: String = String(p_wep.get("id", ""))
	var s_id: String = String(s_wep.get("id", ""))
	var key: String = "%s|%s|%s" % [cid, p_id, s_id]
	if key == _warm_hero_key:
		_pump_bg(4)
		return

	# Drop unstarted hero-specific items from the previous loadout while keeping shared arena items intact.
	_warm_hero_key = key
	_warm_hero_sheets_queued = false
	var prev_vis: String = _warm_hero_visual_path
	_warm_hero_visual_path = _resolve_hero_visual_path_for(cid)
	var keep_vis: Resource = _warm_hero_cache.get(_warm_hero_visual_path, null) if prev_vis == _warm_hero_visual_path else null
	_warm_hero_cache.clear()
	if keep_vis != null:
		_warm_hero_cache[_warm_hero_visual_path] = keep_vis

	var filtered: Array[String] = []
	for p in _bg_queue:
		if not bool(_bg_queue_hero.get(p, false)):
			filtered.append(p)
		else:
			_bg_queue_hero.erase(p)
	_bg_queue = filtered

	if not _warm_hero_visual_path.is_empty():
		if _warm_hero_cache.has(_warm_hero_visual_path):
			_bg_queue_hero_sheets(_warm_hero_cache[_warm_hero_visual_path] as PackedScene, p_id, s_id)
		else:
			_bg_enqueue(_warm_hero_visual_path, true)
	_pump_bg(4)


## Lightweight per-frame poll called from MainMenuDiorama._process() to harvest finished background loads.
static func poll_background_warm(max_concurrent_data: int = 4) -> void:
	if OS.has_feature("web"):
		return
	if _bg_in_flight.is_empty() and _bg_queue.is_empty():
		return
	var i: int = 0
	while i < _bg_in_flight.size():
		var path: String = _bg_in_flight[i]
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_bg_in_flight.remove_at(i)
			var is_hero: bool = bool(_bg_in_flight_hero.get(path, false))
			_bg_in_flight_hero.erase(path)
			var res: Resource = ResourceLoader.load_threaded_get(path)
			_store_warm_resource(path, res, is_hero)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_bg_in_flight.remove_at(i)
			var is_hero_fail: bool = bool(_bg_in_flight_hero.get(path, false))
			_bg_in_flight_hero.erase(path)
			var fallback: Resource = ResourceLoader.load(path)
			if fallback != null:
				_store_warm_resource(path, fallback, is_hero_fail)
			else:
				_bg_failed[path] = true
		else:
			i += 1
	_pump_bg(max_concurrent_data)


static func _get_shared_arena_paths(scene_path: String) -> Array[String]:
	var out: Array[String] = []
	if not scene_path.is_empty():
		out.append(scene_path)
	for p in _scenes_loaded_at_start(scene_path):
		if not (p in out):
			out.append(p)
	if scene_path == ARENA:
		if ResourceLoader.exists(AudioManager.IN_GAME_MUSIC) and not (AudioManager.IN_GAME_MUSIC in out):
			out.append(AudioManager.IN_GAME_MUSIC)
		for mob_vis in [
			"res://sprites/visuals/thrall_visual.tscn",
			"res://sprites/visuals/rift_hound_visual.tscn",
			"res://sprites/visuals/acolyte_visual.tscn",
		]:
			if ResourceLoader.exists(mob_vis) and not (mob_vis in out):
				out.append(mob_vis)
	return out


static func _resolve_hero_visual_path_for(cid: String) -> String:
	var cdata: Dictionary = CharacterDatabase.get_character(cid)
	var visual_candidates: Array = cdata.get("visual_ids", [cid])
	for vid in visual_candidates:
		var path: String = "res://sprites/visuals/%s_visual.tscn" % String(vid)
		if ResourceLoader.exists(path):
			return path
	return ""


static func _is_cached(path: String) -> bool:
	return _warm_shared_cache.has(path) or _warm_hero_cache.has(path)


static func _get_cached(path: String) -> Resource:
	if _warm_shared_cache.has(path):
		return _warm_shared_cache[path] as Resource
	if _warm_hero_cache.has(path):
		return _warm_hero_cache[path] as Resource
	return null


static func _bg_enqueue(path: String, is_hero: bool) -> void:
	if path.is_empty() or _is_cached(path) or (path in _bg_queue) or (path in _bg_in_flight):
		return
	_bg_queue.append(path)
	if is_hero:
		_bg_queue_hero[path] = true


static func _bg_queue_hero_sheets(hero_scene: PackedScene, p_id: String, s_id: String) -> void:
	if _warm_hero_sheets_queued or hero_scene == null:
		return
	_warm_hero_sheets_queued = true
	var sheets: Array[String] = DIR_SYNC_SCRIPT.collect_preload_paths(hero_scene, p_id, s_id, "fire")
	for p in sheets:
		_bg_enqueue(p, true)


static func _store_warm_resource(path: String, res: Resource, is_hero: bool) -> void:
	if res == null:
		return
	if is_hero:
		# Ignore stale hero assets if the player switched loadouts while in flight.
		var parts: PackedStringArray = _warm_hero_key.split("|")
		if path == _warm_hero_visual_path:
			_warm_hero_cache[path] = res
			if res is PackedScene and parts.size() >= 3:
				_bg_queue_hero_sheets(res as PackedScene, parts[1], parts[2])
		elif path.ends_with(".png"):
			_warm_hero_cache[path] = res
	else:
		_warm_shared_cache[path] = res


static func _has_gameplay_scene_in_flight() -> bool:
	for p in _bg_in_flight:
		if p.ends_with(".tscn") and not p.ends_with("_visual.tscn"):
			return true
	return false


static func _pump_bg(max_concurrent: int) -> void:
	# Gameplay .tscn scenes run 1 at a time with use_sub_threads=false (zero GDScript preload race).
	# Pure-texture *_visual.tscn scenes use_sub_threads=true so their 80-160 PNGs decode across CPU cores!
	# Individual .png/.mp3/.ogg data assets decode in parallel up to max_concurrent.
	var i: int = 0
	while _bg_in_flight.size() < max_concurrent and i < _bg_queue.size():
		var path: String = _bg_queue[i]
		if _is_cached(path):
			_bg_queue.remove_at(i)
			_bg_queue_hero.erase(path)
			continue
		var is_visual_scene: bool = path.ends_with("_visual.tscn")
		var is_gameplay_scene: bool = path.ends_with(".tscn") and not is_visual_scene
		if is_gameplay_scene and _has_gameplay_scene_in_flight():
			i += 1
			continue
		_bg_queue.remove_at(i)
		var is_hero: bool = bool(_bg_queue_hero.get(path, false))
		_bg_queue_hero.erase(path)
		var err: Error = ResourceLoader.load_threaded_request(path, "", is_visual_scene)
		if err == OK:
			_bg_in_flight.append(path)
			if is_hero:
				_bg_in_flight_hero[path] = true
		else:
			var res: Resource = ResourceLoader.load(path)
			_store_warm_resource(path, res, is_hero)


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip = TIPS[randi() % TIPS.size()]
	_use_threaded = not OS.has_feature("web")
	create_tween().tween_property(self, "_alpha", 1.0, FADE_IN_SEC)
	if _use_threaded:
		_begin_loading()


func _begin_loading() -> void:
	if _load_started:
		return
	_load_started = true
	_required_paths.clear()
	_web_queue.clear()
	_web_is_hero.clear()
	_hero_sheets_queued = false

	var shared_paths: Array[String] = _get_shared_arena_paths(target_path)
	if _use_threaded:
		for p in shared_paths:
			_register_required(p, false)
		if target_path == ARENA:
			var cid: String = CharacterDatabase.resolve_id(GameState.selected_character)
			warm_hero_loadout(cid, GameState.selected_primary, GameState.selected_secondary)
			_hero_visual_path = _resolve_hero_visual_path_for(cid)
			if not _hero_visual_path.is_empty():
				_register_required(_hero_visual_path, true)
				if _is_cached(_hero_visual_path):
					_register_hero_sheets_from_scene(_get_cached(_hero_visual_path) as PackedScene)
		_queued_total = maxi(1, _required_paths.size())
		_pump_bg(12)
	else:
		for p in shared_paths:
			_web_enqueue_with_deps(p, false)
		if target_path == ARENA:
			var cid: String = CharacterDatabase.resolve_id(GameState.selected_character)
			var p_wep: Dictionary = WeaponDatabase.get_weapon(GameState.selected_primary, cid, "primary")
			var s_wep: Dictionary = WeaponDatabase.get_weapon(GameState.selected_secondary, cid, "secondary")
			var web_key: String = "%s|%s|%s" % [cid, String(p_wep.get("id", "")), String(s_wep.get("id", ""))]
			_hero_visual_path = _resolve_hero_visual_path_for(cid)
			if web_key != _warm_hero_key:
				var keep_vis: Resource = _warm_hero_cache.get(_hero_visual_path, null) if _warm_hero_visual_path == _hero_visual_path else null
				_warm_hero_cache.clear()
				if keep_vis != null:
					_warm_hero_cache[_hero_visual_path] = keep_vis
				_warm_hero_key = web_key
				_warm_hero_sheets_queued = false
			_warm_hero_visual_path = _hero_visual_path
			if not _hero_visual_path.is_empty():
				_web_enqueue_with_deps(_hero_visual_path, true)
				if _is_cached(_hero_visual_path):
					_register_hero_sheets_from_scene(_get_cached(_hero_visual_path) as PackedScene)
		_queued_total = maxi(1, _required_paths.size())


func _register_required(path: String, is_hero: bool) -> void:
	if path.is_empty() or _required_paths.has(path):
		return
	_required_paths[path] = true
	if _is_cached(path):
		var res := _get_cached(path)
		if res != null:
			_held.append(res)
		if path == target_path:
			_loaded_scene = res as PackedScene
	else:
		_bg_enqueue(path, is_hero)


static func _extract_texture_dependencies(scene_path: String) -> Array[String]:
	var out: Array[String] = []
	if not scene_path.ends_with("_visual.tscn") or not ResourceLoader.exists(scene_path):
		return out
	var seen: Dictionary = {}
	for raw_dep in ResourceLoader.get_dependencies(scene_path):
		var dep_path: String = String(raw_dep)
		if "::" in dep_path:
			dep_path = dep_path.get_slice("::", 2)
		if dep_path.ends_with(".png") and not seen.has(dep_path) and ResourceLoader.exists(dep_path):
			seen[dep_path] = true
			out.append(dep_path)
	return out


func _web_enqueue_with_deps(path: String, is_hero: bool) -> void:
	if path.is_empty():
		return
	if path.ends_with("_visual.tscn") and not _is_cached(path):
		for dep_path in _extract_texture_dependencies(path):
			_web_enqueue(dep_path, is_hero)
	_web_enqueue(path, is_hero)


func _web_enqueue(path: String, is_hero: bool = false) -> void:
	if path.is_empty() or _required_paths.has(path):
		return
	_required_paths[path] = true
	_web_is_hero[path] = is_hero
	if _is_cached(path):
		var res := _get_cached(path)
		if res != null:
			_held.append(res)
		if path == target_path:
			_loaded_scene = res as PackedScene
	else:
		_web_queue.append(path)


func _register_hero_sheets_from_scene(hero_scene: PackedScene) -> void:
	if _hero_sheets_queued or hero_scene == null:
		return
	_hero_sheets_queued = true
	var cid: String = CharacterDatabase.resolve_id(GameState.selected_character)
	var p_wep: Dictionary = WeaponDatabase.get_weapon(GameState.selected_primary, cid, "primary")
	var s_wep: Dictionary = WeaponDatabase.get_weapon(GameState.selected_secondary, cid, "secondary")
	var p_id: String = String(p_wep.get("id", ""))
	var s_id: String = String(s_wep.get("id", ""))
	var sheets: Array[String] = DIR_SYNC_SCRIPT.collect_preload_paths(hero_scene, p_id, s_id, "fire")
	for p in sheets:
		if _use_threaded:
			_register_required(p, true)
		else:
			_web_enqueue(p, true)
	_queued_total = maxi(1, _required_paths.size())
	if _use_threaded:
		_pump_bg(12)


func _count_ready_required() -> int:
	var ready: int = 0
	for path in _required_paths:
		var p: String = String(path)
		if _is_cached(p) or _bg_failed.has(p):
			ready += 1
	return ready


func _process(delta: float) -> void:
	_t += delta
	if not _done:
		if not _load_started and _t >= FADE_IN_SEC:
			_begin_loading()
		elif _load_started:
			if _use_threaded:
				poll_background_warm(12)
				if _loaded_scene == null and _is_cached(target_path):
					_loaded_scene = _get_cached(target_path) as PackedScene
				if not _hero_sheets_queued and not _hero_visual_path.is_empty() and _is_cached(_hero_visual_path):
					_register_hero_sheets_from_scene(_get_cached(_hero_visual_path) as PackedScene)
			else:
				# Single-threaded Web fallback: load within a tight per-frame ms budget so the UI keeps drawing.
				var frame_start: int = Time.get_ticks_msec()
				while not _web_queue.is_empty():
					var next_path: String = _web_queue.pop_front()
					var res: Resource = ResourceLoader.load(next_path)
					var is_hero: bool = bool(_web_is_hero.get(next_path, false))
					if res != null:
						_store_warm_resource(next_path, res, is_hero)
						_held.append(res)
					else:
						_bg_failed[next_path] = true
					if next_path == target_path:
						_loaded_scene = res as PackedScene
					elif next_path == _hero_visual_path and res is PackedScene:
						_register_hero_sheets_from_scene(res as PackedScene)
					if Time.get_ticks_msec() - frame_start >= WEB_LOAD_BUDGET_MS:
						break

		var ready_count: int = _count_ready_required() if _load_started else 0
		var all_ready: bool = _load_started and ready_count >= _required_paths.size() and (
			_hero_sheets_queued or _hero_visual_path.is_empty()
		)
		var loaded_ratio: float = float(ready_count) / float(maxi(1, _queued_total)) if _load_started else 0.0
		_progress = maxf(_progress, minf(loaded_ratio, clampf(_t / MIN_SHOW_SEC, 0.0, 1.0)))
		if all_ready and _t >= MIN_SHOW_SEC:
			_progress = 1.0
			_finish()
	queue_redraw()


## Scene paths the target's script loads by itself in _ready (its *_PATH string constants), so they load here
## instead of after the handover.
static func _scenes_loaded_at_start(path: String) -> Array[String]:
	var out: Array[String] = []
	var root_script: Script = load(path.get_basename() + ".gd") as Script if ResourceLoader.exists(path.get_basename() + ".gd") else null
	if root_script == null:
		return out
	var consts: Dictionary = root_script.get_script_constant_map()
	for key in consts:
		var value: Variant = consts[key]
		if String(key).ends_with("_PATH") and value is String and String(value).ends_with(".tscn") and ResourceLoader.exists(value):
			out.append(value)
	return out


func _finish() -> void:
	_done = true
	var tw := create_tween()
	tw.tween_property(self, "_alpha", 0.0, FADE_OUT_SEC)
	await tw.finished
	if _loaded_scene == null:
		get_tree().change_scene_to_file(target_path)
		return
	# A plain scene change leaves one frame with no scene at all. Instead the arena is built right here, under a
	# backdrop-coloured cover that outlives this screen and fades once the arena has drawn its first frames.
	var tree: SceneTree = get_tree()
	var cover := CanvasLayer.new()
	cover.layer = 128
	cover.process_mode = Node.PROCESS_MODE_ALWAYS # still fades if the run opens paused
	var shade := ColorRect.new()
	shade.color = BG
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(shade)
	tree.root.add_child(cover)
	var scene: Node = _loaded_scene.instantiate()
	tree.root.add_child(scene) # the arena's _ready runs now, behind the cover
	tree.current_scene = scene
	# Prewarm first-combat pools behind the opaque cover so first shot/hit never stutters.
	if target_path == ARENA:
		PlayerProjectilePool.get_or_create(tree)
		CombatVfx.prewarm(tree)
	# Ensure at least 2 rendered frames land behind the opaque cover so WebGL 2 finishes compiling shaders.
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(cover):
		queue_free()
		return
	var reveal := cover.create_tween()
	reveal.tween_interval(0.04)
	reveal.tween_property(shade, "modulate:a", 0.0, FADE_OUT_SEC)
	reveal.tween_callback(cover.queue_free)
	queue_free()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var font: Font = get_theme_font("font", "Label")
	var c := size * 0.5
	var a := _alpha

	var dots := ".".repeat(int(_t * 2.5) % 4)
	draw_string(font, Vector2(0.0, c.y - 64.0), "LOADING" + dots, HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, Color(BONE, a))

	# Four sigils in a row; the spotlight walks along them, each glowing up then easing back
	var step := _t / SIGIL_STEP_SEC
	var active := int(step) % ELEMENTS.size()
	for i in range(ELEMENTS.size()):
		var col: Color = ELEMENTS[i][1]
		var phase := fposmod(step - float(i), float(ELEMENTS.size()))
		var glow := 0.0
		if phase < 1.0:
			glow = sin(phase * PI)
		var p := Vector2(c.x + (float(i) - 1.5) * 96.0, c.y + 8.0)
		draw_circle(p, 30.0 + 6.0 * glow, Color(col, 0.10 * glow * a))
		draw_arc(p, 24.0, 0.0, TAU, 40, Color(col, (0.25 + 0.75 * glow) * a), 2.0, true)
		_draw_sigil(i, p, Color(col.lerp(Color.WHITE, 0.35 * glow), (0.35 + 0.65 * glow) * a))
		draw_string(font, Vector2(p.x - 60.0, p.y + 46.0), String(ELEMENTS[i][0]), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11, Color(col, (0.2 + 0.8 * glow) * a))

	# Progress bar tinted by whichever element is lit
	var bar := Rect2(c.x - 170.0, c.y + 82.0, 340.0, 4.0)
	draw_rect(bar, Color(1, 1, 1, 0.08 * a))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _progress, bar.size.y)), Color(ELEMENTS[active][1], 0.9 * a))

	draw_string(font, Vector2(0.0, c.y + 124.0), _tip, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(MUTED, a))


func _draw_sigil(idx: int, p: Vector2, col: Color) -> void:
	match idx:
		0: # fire: a flame teardrop
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(0, -15), p + Vector2(7, -3), p + Vector2(8, 6), p + Vector2(0, 13),
				p + Vector2(-8, 6), p + Vector2(-7, -3),
			]), col)
		1: # ice: a six-armed crystal
			for k in range(3):
				var d := Vector2.from_angle(PI / 3.0 * float(k) + PI / 2.0) * 13.0
				draw_line(p - d, p + d, col, 2.0, true)
			draw_circle(p, 3.0, col)
		2: # wind: three nested gusts
			for k in range(3):
				var r := 5.0 + 4.5 * float(k)
				draw_arc(p + Vector2(-2.0 + 1.5 * float(k), 0.0), r, -PI * 0.85, PI * 0.15, 14, col, 2.0, true)
		3: # lightning: a bolt
			draw_polyline(PackedVector2Array([
				p + Vector2(-4, -14), p + Vector2(4, -3), p + Vector2(-3, -1), p + Vector2(5, 14),
			]), col, 3.0, true)
