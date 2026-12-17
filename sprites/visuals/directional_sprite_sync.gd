extends Node2D
## Plays idle / walk / attack animations on the child "Sprite" to match the parent body.
## core/ calls play() and flip_h on the same sprite every tick, so this node keeps its own clock
## and has the last word each physics frame (children tick after their parent).

## Same order as the spritesheet rows, starting at north and going clockwise.
const DIRS: PackedStringArray = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
const MOVE_THRESHOLD: float = 10.0
## Frame where each attack lands. core/ deals damage on release, so attacks start here;
## the wind-up frames before it are shown while the player holds a charge.
const STRIKE_FRAME: Dictionary = {"sword1": 4, "sword2": 7, "sword3": 4, "bow1": 7, "bow2": 11, "bow3": 9}
const MIN_ATTACK_TIME: float = 0.4
## Fully drawn shot: the last wind-up frames repeat so the orb and sparkles keep moving while it is held.
const BOW_HOLD_COUNT: int = 3
const BOW_HOLD_FPS: float = 12.0

## Frey keeps moving while he attacks, so each attack has a "_move" strip with the run cycle's
## stride in it, plus a head-first "dash" strip. Both are derived from his other frames by
## adult_mc/source/gen_motion.py and registered here rather than baked into the visual scene.
const DERIVED_ROOT: String = "res://sprites/characters/adult_mc/"
const DERIVED_FRAME: int = 256
const DASH_FPS: float = 22.0
## Charge sheets hold one wind-up pose per row and one stride phase per column: while a charge
## is held the pose is pinned to the charge level, so the legs need a clock of their own.
const CHARGE_POSES: PackedStringArray = ["sword3", "bow3"]
const CHARGE_PHASES: int = 4
const STRIDE_FPS: float = 12.0
const MOVE_STRIPS: Dictionary = {
	"sword1": "attacks/sword/strips/sword1_twin_crescent",
	"sword2": "attacks/sword/strips/sword2_earthsplitter",
	"sword3": "attacks/sword/strips/sword3_piercing_tempest",
	"bow1": "attacks/bow/strips/bow1_normal_shot",
	"bow2": "attacks/bow/strips/bow2_spin_slide_volley",
	"bow3": "attacks/bow/strips/bow3_charged_heavy_shot",
}
## Frey's cast poses (adult_mc/source/gen_casts.py); Kyle's and Shirou's are baked into their visual scenes.
const FREY_CASTS: PackedStringArray = ["starfall_cast", "convergence_cast", "lightning_cast"]
const FREY_CAST_STRIPS: String = "attacks/magic/cast/strips/"
const CAST_FPS: float = 16.0
## The cast each character plays when F (tactical) or E (ultimate) fires; the first one the sprite has wins.
const F_CASTS: PackedStringArray = ["starfall_cast", "aura_implosion", "catalyst_concoction"]
const E_CASTS: PackedStringArray = ["convergence_cast", "sovereign_overdrive", "transmutation_circle"]

## Element sets: a character's same frames redone per element, in <root>elements/<element>/ mirroring <root>.
## Swapped in with the active element. Each root is listed with a sheet every one of its element folders has.
const ELEMENT_SETS: Dictionary = {
	"res://sprites/characters/shirou/": "combat/bow3_s.png", # Shirou's throw effects (shirou/source/element_fx.py)
}
const ELEMENTS: PackedStringArray = ["fire", "ice", "wind", "lightning"]
## Weapon sets: a character's frames redone with each weapon, in <root>weapons/<weapon id>/ mirroring <root>.
## Frey's swords and bows come from adult_mc/source/weapon_sprites.py, Kyle's aura arms from
## mentor/source/build_weapon_arms.sh. A weapon with no set (Kyle's claw) keeps the plain frames.
const WEAPON_ROOTS: PackedStringArray = [DERIVED_ROOT, "res://sprites/characters/mentor/", SHIROU_ROOT]
## Shirou carries both weapons in every frame, so his sets are per pair: <root>weapons/<primary>__<secondary>/
## (shirou/source/build_weapon_sets.sh). Vanguard Pike + Volatile Flask is his plain art and has no folder.
const SHIROU_ROOT: String = "res://sprites/characters/shirou/"
## Frey's weapon glow and attack FX are key pixels that this shader paints along the active element's
## ramp: deep, mid, pale.
const ELEMENT_TINT_SHADER: Shader = preload("res://sprites/visuals/element_tint.gdshader")
const ELEMENT_TINT: Dictionary = {
	"fire": [Color8(150, 34, 12), Color8(255, 107, 43), Color8(255, 226, 150)],
	"wind": [Color8(20, 120, 80), Color8(110, 255, 184), Color8(226, 255, 240)],
	"lightning": [Color8(150, 110, 10), Color8(255, 232, 83), Color8(255, 252, 214)],
	"ice": [Color8(28, 96, 160), Color8(92, 225, 255), Color8(222, 250, 255)],
}

## Characters whose attacks are cut differently from Frey's override this in their visual scene.
@export var strike_frame: Dictionary = STRIKE_FRAME

var _time: float = 0.0
var _action: String = "idle"
var _dir: String = "s"
var _attack: String = ""
var _attack_time: float = 0.0
var _attack_length: float = 0.0
var _swings: int = 0
var _shots: int = 0
var _shot_cooldown: float = 0.0
var _charge_was_ready: bool = false
var _hold_time: float = 0.0
var _dash_time: float = 0.0
var _stride_time: float = 0.0
var _was_dashing: bool = false
var _special: String = ""
var _special_time: float = 0.0
var _special_length: float = 0.0
var _was_morphing: bool = false
var _q_cd: float = INF # INF until the first tick, so a cooldown already running at spawn plays nothing
var _ult_left: float = INF
var _element_frames: Dictionary = {} # element -> SpriteFrames; "" is the plain set
var _element: String = ""
var _weapon_set_done: bool = false
var _element_source_frames: SpriteFrames = null
var _element_base_root: String = ""
var _element_dir_root: String = ""
var _element_cache_prefix: String = ""
var _pending_element_warms: Array[String] = []
var _pending_warm_element: String = ""
var _pending_warm_paths: Array[String] = []
var _pending_warm_sheets: Dictionary = {}
var _tier2_jobs: Array[Dictionary] = [] # [{anim, path, fps, is_derived, base, root}]
var _tier2_target_frames: SpriteFrames = null
var _tier2_cache_key: String = ""
var _tier2_element_cache_key: String = ""
var _tier2_started: bool = false
var _last_pos: Vector2 = Vector2.ZERO
var _pos: Vector2 = Vector2.ZERO
var _is_player: bool = false
var _mob_anim_slot: int = 0
var _has_walk_s: bool = false
var _has_idle_s: bool = false

static var _mob_slot_counter: int = 0
static var _mob_anim_keys: Dictionary = {} # "idle" | "walk" -> Array[StringName] (len 8)
static var _weapon_frames_cache: Dictionary = {} # "base|p|s" -> SpriteFrames
static var _element_frames_cache: Dictionary = {} # "prefix|el" -> SpriteFrames

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _body: CharacterBody2D = get_parent() as CharacterBody2D
@onready var _rest_position: Vector2 = _sprite.position


static func _ensure_mob_anim_keys() -> void:
	if not _mob_anim_keys.is_empty():
		return
	var idle_arr: Array[StringName] = []
	var walk_arr: Array[StringName] = []
	for d in DIRS:
		idle_arr.append(StringName("idle_" + d))
		walk_arr.append(StringName("walk_" + d))
	_mob_anim_keys["idle"] = idle_arr
	_mob_anim_keys["walk"] = walk_arr


static func direction_suffix(dir: Vector2) -> String:
	return DIRS[wrapi(roundi(rad_to_deg(dir.angle()) / 45.0) + 2, 0, 8)]


func _ready() -> void:
	_sprite.speed_scale = 0.0
	_is_player = _body != null and _body.is_in_group("player")
	if not _is_player:
		_ensure_mob_anim_keys()
		_mob_anim_slot = _mob_slot_counter % 3
		_mob_slot_counter += 1
		set_process(false)
		set_physics_process(false)
		if _sprite.sprite_frames != null:
			_has_walk_s = _sprite.sprite_frames.has_animation(&"walk_s")
			_has_idle_s = _sprite.sprite_frames.has_animation(&"idle_s")
		return
	var ids: Array = _get_weapon_ids()
	_add_derived_animations(ids)
	_weapon_set_done = true
	_add_weapon_set(ids)
	_setup_element_sets_lazy()


func _get_weapon_ids() -> Array:
	var ids: Array = []
	if _body == null:
		return ["", ""]
	for weapon in [_body.get("primary_weapon"), _body.get("secondary_weapon")]:
		ids.append(str(weapon.get("id", "")) if weapon is Dictionary else "")
	return ids


static func _is_tier1_anim(anim: StringName) -> bool:
	var s: String = String(anim)
	return (
		s.begins_with("idle_")
		or s.begins_with("walk_")
		or s.begins_with("dash_")
		or s.begins_with("sword_idle_")
		or s.begins_with("sword_walk_")
		or s.begins_with("bow_idle_")
		or s.begins_with("bow_walk_")
		or s.begins_with("sword1_")
		or s.begins_with("bow1_")
	)


## Returns the weapon/derived/starting-element PNG paths this loadout will load, so LoadingScreen
## can warm them in the resource cache before arena handover.
## When tier1_only=true, only essential frame-1 animations (idle, walk, dash, sword1, bow1) are returned;
## heavy charge/combo2-3/cast sheets stream in background threads right after the arena opens.
static func collect_preload_paths(visual_scene: PackedScene, primary_id: String, secondary_id: String, active_element: String = "fire", tier1_only: bool = true) -> Array[String]:
	var out: Array[String] = []
	if visual_scene == null:
		return out
	var state: SceneState = visual_scene.get_state()
	var base: String = ""
	# Map each source sheet path -> bitmask (1 = used by non-bow anims, 2 = used by bow_* anims)
	var source_pngs: Dictionary = {}
	for ni in range(state.get_node_count()):
		for pi in range(state.get_node_property_count(ni)):
			if state.get_node_property_name(ni, pi) != &"sprite_frames":
				continue
			var sf := state.get_node_property_value(ni, pi) as SpriteFrames
			if sf == null:
				continue
			for anim in sf.get_animation_names():
				if tier1_only and not _is_tier1_anim(anim):
					continue
				var bit: int = 2 if String(anim).begins_with("bow") else 1
				var fc: int = sf.get_frame_count(anim)
				for fi in range(fc):
					var at := sf.get_frame_texture(anim, fi) as AtlasTexture
					if at == null or at.atlas == null:
						continue
					var rp: String = at.atlas.resource_path
					source_pngs[rp] = int(source_pngs.get(rp, 0)) | bit
					if base.is_empty():
						for root in WEAPON_ROOTS:
							if rp.begins_with(root):
								base = root
								break
	if base.is_empty():
		return out
	var seen: Dictionary = {}
	if base == SHIROU_ROOT:
		var pair: String = base + "weapons/%s__%s/" % [primary_id, secondary_id]
		var use_pair: bool = not primary_id.is_empty() and ResourceLoader.exists(pair + "combat/dash_s.png")
		var el_root: String = (pair if use_pair else base) + "elements/%s/" % active_element
		for rp in source_pngs:
			var rel: String = String(rp).trim_prefix(base)
			var ep: String = el_root + rel
			# Skip dead pair/combat sheet when active element overrides it directly.
			if ResourceLoader.exists(ep):
				if not seen.has(ep):
					seen[ep] = true
					out.append(ep)
			elif use_pair:
				var pp: String = pair + rel
				if not seen.has(pp) and ResourceLoader.exists(pp):
					seen[pp] = true
					out.append(pp)
	elif base == DERIVED_ROOT:
		var sword_root: String = base + "weapons/%s/" % primary_id
		var bow_root: String = base + "weapons/%s/" % secondary_id
		for rp in source_pngs:
			var rel: String = String(rp).trim_prefix(base)
			var mask: int = int(source_pngs[rp])
			if (mask & 1) != 0 and not primary_id.is_empty():
				var wp: String = sword_root + rel
				if not seen.has(wp) and ResourceLoader.exists(wp):
					seen[wp] = true
					out.append(wp)
			if (mask & 2) != 0 and not secondary_id.is_empty():
				var bp: String = bow_root + rel
				if not seen.has(bp) and ResourceLoader.exists(bp):
					seen[bp] = true
					out.append(bp)
		for dir in DIRS:
			for rel_info in _frey_derived_rel_paths(dir, tier1_only):
				var is_bow: bool = bool(rel_info[1])
				var rel: String = String(rel_info[0])
				var wroot: String = bow_root if is_bow else sword_root
				var chosen: String = wroot + rel if ResourceLoader.exists(wroot + rel) else (DERIVED_ROOT + rel)
				if not seen.has(chosen) and ResourceLoader.exists(chosen):
					seen[chosen] = true
					out.append(chosen)
	else:
		var sword_root: String = base + "weapons/%s/" % primary_id
		var bow_root: String = base + "weapons/%s/" % secondary_id
		for rp in source_pngs:
			var rel: String = String(rp).trim_prefix(base)
			var mask: int = int(source_pngs[rp])
			if (mask & 1) != 0 and not primary_id.is_empty():
				var wp: String = sword_root + rel
				if not seen.has(wp) and ResourceLoader.exists(wp):
					seen[wp] = true
					out.append(wp)
			if (mask & 2) != 0 and not secondary_id.is_empty():
				var bp: String = bow_root + rel
				if not seen.has(bp) and ResourceLoader.exists(bp):
					seen[bp] = true
					out.append(bp)
	return out


static func _frey_derived_rel_paths(dir: String, tier1_only: bool = false) -> Array:
	var list: Array = [["strips/dash_%s.png" % dir, false]]
	for attack in MOVE_STRIPS:
		if tier1_only and attack != "sword1" and attack != "bow1":
			continue
		list.append(["%s_move_%s.png" % [MOVE_STRIPS[attack], dir], String(attack).begins_with("bow")])
	if not tier1_only:
		for pose in CHARGE_POSES:
			list.append(["%s_charge_%s.png" % [MOVE_STRIPS[pose], dir], String(pose).begins_with("bow")])
		for cast in FREY_CASTS:
			list.append([FREY_CAST_STRIPS + "%s_%s.png" % [cast, dir], false])
	return list


## Only Frey has derived strips; the other characters and mobs share this script.
## Loads Tier 1 derived strips immediately from weapon folders; queues Tier 2 (combo 2-3, charge, casts)
## to stream on background worker threads during early gameplay.
func _add_derived_animations(ids: Array = ["", ""]) -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null or not frames.has_animation("sword1_s") or frames.has_animation("dash_s"):
		return
	var p_id: String = str(ids[0]) if ids.size() > 0 else ""
	var s_id: String = str(ids[1]) if ids.size() > 1 else ""
	var sword_root: String = DERIVED_ROOT + "weapons/%s/" % p_id if not p_id.is_empty() else ""
	var bow_root: String = DERIVED_ROOT + "weapons/%s/" % s_id if not s_id.is_empty() else ""
	var cache_key: String = "%s|%s|%s" % [DERIVED_ROOT, p_id, s_id]
	if _weapon_frames_cache.has(cache_key):
		return
	var working: SpriteFrames = frames.duplicate(false) as SpriteFrames
	for dir in DIRS:
		# Tier 1 derived strips (preloaded in LoadingScreen -> instant)
		_add_sheet_prefer(working, "dash_%s" % dir, sword_root, DERIVED_ROOT, "strips/dash_%s.png" % dir, DASH_FPS)
		for attack in ["sword1", "bow1"]:
			var pref: String = bow_root if attack == "bow1" else sword_root
			_add_sheet_prefer(working, "%s_move_%s" % [attack, dir], pref, DERIVED_ROOT,
				"%s_move_%s.png" % [MOVE_STRIPS[attack], dir],
				working.get_animation_speed("%s_%s" % [attack, dir]))
		# Tier 2 derived strips (streamed in background after arena opens)
		for attack in ["sword2", "sword3", "bow2", "bow3"]:
			var pref: String = bow_root if String(attack).begins_with("bow") else sword_root
			var rel: String = "%s_move_%s.png" % [MOVE_STRIPS[attack], dir]
			var chosen: String = pref + rel if (not pref.is_empty() and ResourceLoader.exists(pref + rel)) else (DERIVED_ROOT + rel)
			if ResourceLoader.exists(chosen):
				_tier2_jobs.append({
					"anim": "%s_move_%s" % [attack, dir],
					"path": chosen,
					"fps": working.get_animation_speed("%s_%s" % [attack, dir]),
					"is_derived": true,
				})
		for pose in CHARGE_POSES:
			var pref: String = bow_root if String(pose).begins_with("bow") else sword_root
			var rel: String = "%s_charge_%s.png" % [MOVE_STRIPS[pose], dir]
			var chosen: String = pref + rel if (not pref.is_empty() and ResourceLoader.exists(pref + rel)) else (DERIVED_ROOT + rel)
			if ResourceLoader.exists(chosen):
				_tier2_jobs.append({
					"anim": "%s_charge_%s" % [pose, dir],
					"path": chosen,
					"fps": STRIDE_FPS,
					"is_derived": true,
				})
		for cast in FREY_CASTS:
			var rel: String = FREY_CAST_STRIPS + "%s_%s.png" % [cast, dir]
			var chosen: String = sword_root + rel if (not sword_root.is_empty() and ResourceLoader.exists(sword_root + rel)) else (DERIVED_ROOT + rel)
			if ResourceLoader.exists(chosen):
				_tier2_jobs.append({
					"anim": "%s_%s" % [cast, dir],
					"path": chosen,
					"fps": CAST_FPS,
					"is_derived": true,
				})
	_sprite.sprite_frames = working


func _add_sheet_prefer(frames: SpriteFrames, anim: String, pref_root: String, fallback_root: String, rel: String, fps: float) -> void:
	if frames.has_animation(anim):
		return
	if not pref_root.is_empty() and ResourceLoader.exists(pref_root + rel):
		_add_sheet(frames, anim, pref_root + rel, fps)
	else:
		_add_sheet(frames, anim, fallback_root + rel, fps)


## Frames read left to right, then top to bottom; only the charge sheets have more than one row.
func _add_sheet(frames: SpriteFrames, anim: String, path: String, fps: float) -> void:
	if frames.has_animation(anim) or not ResourceLoader.exists(path):
		return
	var sheet: Texture2D = load(path)
	frames.add_animation(anim)
	frames.set_animation_speed(anim, fps)
	frames.set_animation_loop(anim, false)
	for row in sheet.get_height() / DERIVED_FRAME:
		for col in sheet.get_width() / DERIVED_FRAME:
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(col * DERIVED_FRAME, row * DERIVED_FRAME, DERIVED_FRAME, DERIVED_FRAME)
			frames.add_frame(anim, atlas)


## Builds ONLY the active starting element (or streams its Tier 2 bow2/bow3 sheets in background)
## and queues the remaining 3 elements for gradual background warmup after Tier 2 completes.
func _setup_element_sets_lazy() -> void:
	if _element_source_frames == null or _element_dir_root.is_empty():
		return
	_element_frames[""] = _element_source_frames
	var start_el: String = str(_body.get("active_element")) if _body != null else "fire"
	if not (start_el in ELEMENTS):
		start_el = "fire"
	if not _tier2_jobs.is_empty():
		# Tier 2 is already streaming start_el's bow2/bow3 sheets directly into _element_source_frames.
		_element_frames[start_el] = _element_source_frames
	else:
		_ensure_element_frames(start_el)
	_pending_element_warms.clear()
	for el in ELEMENTS:
		if el != start_el and not _element_frames.has(el):
			var ckey: String = "%s|%s" % [_element_cache_prefix, el]
			if _element_frames_cache.has(ckey):
				_element_frames[el] = _element_frames_cache[ckey]
			else:
				_pending_element_warms.append(el)


func _ensure_element_frames(element: String) -> SpriteFrames:
	if _element_frames.has(element):
		return _element_frames[element] as SpriteFrames
	if _element_source_frames == null or _element_dir_root.is_empty():
		return _sprite.sprite_frames
	var ckey: String = "%s|%s" % [_element_cache_prefix, element]
	if _element_frames_cache.has(ckey):
		var cached: SpriteFrames = _element_frames_cache[ckey] as SpriteFrames
		_element_frames[element] = cached
		return cached
	var root: String = _element_dir_root + "%s/" % element
	var probe: String = String(ELEMENT_SETS.get(SHIROU_ROOT, "combat/bow3_s.png"))
	if not ResourceLoader.exists(root + probe):
		return _element_source_frames
	var preloaded: Dictionary = _pending_warm_sheets if _pending_warm_element == element else {}
	var built: SpriteFrames = _copy_frames(_element_source_frames, _element_base_root, root, root, preloaded)
	_element_frames_cache[ckey] = built
	_element_frames[element] = built
	if _pending_warm_element == element:
		_pending_warm_element = ""
		_pending_warm_paths.clear()
		_pending_warm_sheets.clear()
	_pending_element_warms.erase(element)
	return built


func _step_background_element_warmup() -> void:
	if _pending_warm_element.is_empty():
		while not _pending_element_warms.is_empty():
			var next_el: String = _pending_element_warms[0]
			if _element_frames.has(next_el):
				_pending_element_warms.remove_at(0)
				continue
			var ckey: String = "%s|%s" % [_element_cache_prefix, next_el]
			if _element_frames_cache.has(ckey):
				_element_frames[next_el] = _element_frames_cache[ckey]
				_pending_element_warms.remove_at(0)
				continue
			var root: String = _element_dir_root + "%s/" % next_el
			var probe: String = String(ELEMENT_SETS.get(SHIROU_ROOT, "combat/bow3_s.png"))
			if not ResourceLoader.exists(root + probe):
				_pending_element_warms.remove_at(0)
				continue
			_pending_warm_element = next_el
			_pending_warm_sheets = {}
			_pending_warm_paths = _collect_override_paths(_element_source_frames, _element_base_root, root)
			if not OS.has_feature("web"):
				for p in _pending_warm_paths:
					ResourceLoader.load_threaded_request(p, "", false)
			break
		if _pending_warm_element.is_empty():
			return

	# Pull up to 2 ready sheets per frame on desktop, or 1 per frame on single-threaded Web.
	var use_threaded: bool = not OS.has_feature("web")
	var budget: int = 2 if use_threaded else 1
	while budget > 0 and not _pending_warm_paths.is_empty():
		var path: String = _pending_warm_paths[_pending_warm_paths.size() - 1]
		if use_threaded:
			var st := ResourceLoader.load_threaded_get_status(path)
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return
			_pending_warm_paths.pop_back()
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				_pending_warm_sheets[path] = ResourceLoader.load_threaded_get(path)
			else:
				_pending_warm_sheets[path] = load(path)
		else:
			_pending_warm_paths.pop_back()
			_pending_warm_sheets[path] = load(path)
		budget -= 1

	if _pending_warm_paths.is_empty():
		_ensure_element_frames(_pending_warm_element)


func _collect_override_paths(frames: SpriteFrames, base: String, root: String) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for anim in frames.get_animation_names():
		var fc: int = frames.get_frame_count(anim)
		for fi in range(fc):
			var at := frames.get_frame_texture(anim, fi) as AtlasTexture
			if at == null or at.atlas == null or not at.atlas.resource_path.begins_with(base):
				continue
			var rel: String = _strip_element_prefix(at.atlas.resource_path.trim_prefix(base))
			var path: String = root + rel
			if not seen.has(path) and ResourceLoader.exists(path):
				seen[path] = true
				out.append(path)
	return out


static func _strip_element_prefix(rel: String) -> String:
	if rel.begins_with("elements/"):
		var slash2: int = rel.find("/", 9)
		if slash2 != -1:
			return rel.substr(slash2 + 1)
	return rel


func _detect_base_root(frames: SpriteFrames) -> String:
	if frames == null:
		return ""
	for anim_name in [&"dash_s", &"sword1_s", &"idle_s"]:
		if frames.has_animation(anim_name) and frames.get_frame_count(anim_name) > 0:
			var at := frames.get_frame_texture(anim_name, 0) as AtlasTexture
			if at != null and at.atlas != null:
				for root in WEAPON_ROOTS:
					if at.atlas.resource_path.begins_with(root):
						return root
	return ""


## The primary's set draws the sword_* (LMB) slots and the stances, the secondary's the bow_* (RMB) slots;
## applies Tier 1 (preloaded) animations immediately in _ready() and streams Tier 2 animations in background.
func _add_weapon_set(ids: Array = []) -> void:
	if ids.is_empty():
		ids = _get_weapon_ids()
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null:
		return
	var base: String = _detect_base_root(frames)
	if base.is_empty():
		return
	var p_id: String = str(ids[0]) if ids.size() > 0 else ""
	var s_id: String = str(ids[1]) if ids.size() > 1 else ""
	if base == SHIROU_ROOT:
		var start_el: String = str(_body.get("active_element")) if _body != null else "fire"
		if not (start_el in ELEMENTS):
			start_el = "fire"
		var pair: String = base + "weapons/%s__%s/" % [p_id, s_id]
		var use_pair: bool = not p_id.is_empty() and ResourceLoader.exists(pair + "combat/dash_s.png")
		var active_root: String = pair if use_pair else base
		var el_root: String = active_root + "elements/%s/" % start_el
		var pair_key: String = "%s|%s|%s" % [base, p_id, s_id]
		var el_cache_key: String = "%s|%s" % [active_root, start_el]
		if _element_frames_cache.has(el_cache_key):
			var cached_el: SpriteFrames = _element_frames_cache[el_cache_key] as SpriteFrames
			_element_source_frames = cached_el
			_element_base_root = active_root
			_element_dir_root = active_root + "elements/"
			_element_cache_prefix = active_root
			_set_frames(cached_el)
			return
		var partial: SpriteFrames = _copy_frames_staged(frames, base, active_root, active_root, el_root)
		_tier2_target_frames = partial
		_tier2_cache_key = pair_key if use_pair else ""
		_tier2_element_cache_key = el_cache_key
		_element_source_frames = partial
		_element_base_root = active_root
		_element_dir_root = active_root + "elements/"
		_element_cache_prefix = active_root
		_set_frames(partial)
		return

	var cache_key: String = "%s|%s|%s" % [base, p_id, s_id]
	if _weapon_frames_cache.has(cache_key):
		_set_frames(_weapon_frames_cache[cache_key] as SpriteFrames)
	else:
		var partial: SpriteFrames = _copy_frames_staged(frames, base, base + "weapons/%s/" % p_id, base + "weapons/%s/" % s_id)
		_tier2_target_frames = partial
		_tier2_cache_key = cache_key
		if _tier2_jobs.is_empty():
			_weapon_frames_cache[cache_key] = partial
		_set_frames(partial)
	if base == DERIVED_ROOT:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = ELEMENT_TINT_SHADER
		_sprite.material = mat


## Copies frames immediately for Tier 1 animations (already cached by LoadingScreen), while deferring
## Tier 2 (combo 2-3, charge, casts) sheet overrides to background worker threads.
func _copy_frames_staged(frames: SpriteFrames, base: String, sword_root: String, bow_root: String, element_root: String = "") -> SpriteFrames:
	var copy: SpriteFrames = SpriteFrames.new()
	copy.remove_animation(&"default")
	var sheets: Dictionary = {}
	var seen_tier2_paths: Dictionary = {}
	for anim in frames.get_animation_names():
		copy.add_animation(anim)
		copy.set_animation_speed(anim, frames.get_animation_speed(anim))
		copy.set_animation_loop(anim, frames.get_animation_loop(anim))
		var root: String = bow_root if String(anim).begins_with("bow") else sword_root
		var is_t1: bool = _is_tier1_anim(anim)
		var fc: int = frames.get_frame_count(anim)
		if is_t1:
			for i in range(fc):
				copy.add_frame(anim, _element_texture(frames.get_frame_texture(anim, i), base, root, sheets),
					frames.get_frame_duration(anim, i))
		else:
			var anim_needs_patch: bool = false
			var patch_paths: Dictionary = {} # source_rp -> override_path
			for i in range(fc):
				var tex: Texture2D = frames.get_frame_texture(anim, i)
				copy.add_frame(anim, tex, frames.get_frame_duration(anim, i))
				var at := tex as AtlasTexture
				if at != null and at.atlas != null and at.atlas.resource_path.begins_with(base):
					var rp: String = at.atlas.resource_path
					if not patch_paths.has(rp):
						var rel: String = _strip_element_prefix(rp.trim_prefix(base))
						var chosen: String = ""
						if not element_root.is_empty() and ResourceLoader.exists(element_root + rel):
							chosen = element_root + rel
						elif root != base and ResourceLoader.exists(root + rel):
							chosen = root + rel
						patch_paths[rp] = chosen
						if not chosen.is_empty():
							anim_needs_patch = true
							seen_tier2_paths[chosen] = true
			if anim_needs_patch:
				_tier2_jobs.append({
					"anim": anim,
					"is_derived": false,
					"patch_paths": patch_paths,
				})
	return copy


func _step_tier2_stream() -> void:
	if _tier2_jobs.is_empty() or _tier2_target_frames == null:
		return
	var use_threaded: bool = not OS.has_feature("web")
	if not _tier2_started:
		_tier2_started = true
		if use_threaded:
			var req_seen: Dictionary = {}
			for job in _tier2_jobs:
				if bool(job["is_derived"]):
					var p: String = String(job["path"])
					if not req_seen.has(p):
						req_seen[p] = true
						ResourceLoader.load_threaded_request(p, "", false)
				else:
					var pm: Dictionary = job["patch_paths"]
					for rp in pm:
						var p: String = String(pm[rp])
						if not p.is_empty() and not req_seen.has(p):
							req_seen[p] = true
							ResourceLoader.load_threaded_request(p, "", false)

	var budget: int = 4 if use_threaded else 1
	var idx: int = 0
	while budget > 0 and idx < _tier2_jobs.size():
		var job: Dictionary = _tier2_jobs[idx]
		if bool(job["is_derived"]):
			var p: String = String(job["path"])
			var sheet: Texture2D = null
			if use_threaded:
				var st := ResourceLoader.load_threaded_get_status(p)
				if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					idx += 1
					continue
				sheet = ResourceLoader.load_threaded_get(p) as Texture2D if st == ResourceLoader.THREAD_LOAD_LOADED else load(p) as Texture2D
			else:
				sheet = load(p) as Texture2D
			_tier2_jobs.remove_at(idx)
			if sheet != null:
				_add_loaded_sheet(_tier2_target_frames, String(job["anim"]), sheet, float(job["fps"]))
			budget -= 1
		else:
			var pm: Dictionary = job["patch_paths"]
			var ready_all: bool = true
			var loaded_map: Dictionary = {}
			for rp in pm:
				var p: String = String(pm[rp])
				if p.is_empty():
					continue
				if use_threaded:
					var st := ResourceLoader.load_threaded_get_status(p)
					if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
						ready_all = false
						break
					loaded_map[rp] = ResourceLoader.load_threaded_get(p) as Texture2D if st == ResourceLoader.THREAD_LOAD_LOADED else load(p) as Texture2D
				else:
					loaded_map[rp] = load(p) as Texture2D
			if not ready_all:
				idx += 1
				continue
			_tier2_jobs.remove_at(idx)
			var anim: StringName = job["anim"]
			var fc: int = _tier2_target_frames.get_frame_count(anim)
			for fi in range(fc):
				var old_at := _tier2_target_frames.get_frame_texture(anim, fi) as AtlasTexture
				if old_at != null and old_at.atlas != null and loaded_map.has(old_at.atlas.resource_path):
					var new_sheet: Texture2D = loaded_map[old_at.atlas.resource_path] as Texture2D
					if new_sheet != null:
						var swapped := AtlasTexture.new()
						swapped.atlas = new_sheet
						swapped.region = old_at.region
						_tier2_target_frames.set_frame(anim, fi, swapped, _tier2_target_frames.get_frame_duration(anim, fi))
			budget -= 1

	if _tier2_jobs.is_empty():
		if not _tier2_cache_key.is_empty():
			_weapon_frames_cache[_tier2_cache_key] = _tier2_target_frames
		if not _tier2_element_cache_key.is_empty():
			_element_frames_cache[_tier2_element_cache_key] = _tier2_target_frames


func _add_loaded_sheet(frames: SpriteFrames, anim: String, sheet: Texture2D, fps: float) -> void:
	if frames.has_animation(anim) or sheet == null:
		return
	frames.add_animation(anim)
	frames.set_animation_speed(anim, fps)
	frames.set_animation_loop(anim, false)
	for row in sheet.get_height() / DERIVED_FRAME:
		for col in sheet.get_width() / DERIVED_FRAME:
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(col * DERIVED_FRAME, row * DERIVED_FRAME, DERIVED_FRAME, DERIVED_FRAME)
			frames.add_frame(anim, atlas)


## Every animation kept, its frames read from the root's copy of the same sheet where there is one, from the
## plain sheet otherwise: bow_* animations from bow_root, the rest from sword_root.
func _copy_frames(frames: SpriteFrames, base: String, sword_root: String, bow_root: String, preloaded_sheets: Dictionary = {}) -> SpriteFrames:
	var copy: SpriteFrames = SpriteFrames.new()
	copy.remove_animation(&"default")
	var sheets: Dictionary = preloaded_sheets
	for anim in frames.get_animation_names():
		copy.add_animation(anim)
		copy.set_animation_speed(anim, frames.get_animation_speed(anim))
		copy.set_animation_loop(anim, frames.get_animation_loop(anim))
		var root: String = bow_root if String(anim).begins_with("bow") else sword_root
		for i in frames.get_frame_count(anim):
			copy.add_frame(anim, _element_texture(frames.get_frame_texture(anim, i), base, root, sheets),
				frames.get_frame_duration(anim, i))
	return copy


func _element_texture(texture: Texture2D, base: String, root: String, sheets: Dictionary) -> Texture2D:
	if root == base:
		return texture
	var atlas: AtlasTexture = texture as AtlasTexture
	if atlas == null or atlas.atlas == null or not atlas.atlas.resource_path.begins_with(base):
		return texture
	var rel: String = _strip_element_prefix(atlas.atlas.resource_path.trim_prefix(base))
	var path: String = root + rel
	if not sheets.has(path):
		sheets[path] = load(path) if ResourceLoader.exists(path) else null
	if sheets[path] == null:
		return texture
	var swapped: AtlasTexture = AtlasTexture.new()
	swapped.atlas = sheets[path]
	swapped.region = atlas.region
	return swapped


## Frey's weapon glow and FX are tinted to the active element; Shirou's throw effects are its own set.
func _sync_element() -> void:
	if not _weapon_set_done:
		_weapon_set_done = true
		_add_weapon_set()
		_setup_element_sets_lazy()
	var element: String = str(_body.get("active_element"))
	if element == _element:
		return
	_element = element
	var mat: ShaderMaterial = _sprite.material as ShaderMaterial
	if mat != null and mat.shader == ELEMENT_TINT_SHADER:
		var ramp: Array = ELEMENT_TINT.get(element, ELEMENT_TINT["fire"])
		mat.set_shader_parameter("deep", ramp[0])
		mat.set_shader_parameter("mid", ramp[1])
		mat.set_shader_parameter("pale", ramp[2])
	if _element_source_frames == null:
		return
	var frames: SpriteFrames = _ensure_element_frames(element)
	if _sprite.sprite_frames != frames:
		_set_frames(frames)


func _set_frames(frames: SpriteFrames) -> void:
	var anim: StringName = _sprite.animation
	var frame: int = _sprite.frame
	_sprite.sprite_frames = frames
	_sprite.animation = anim
	_sprite.frame = frame


## Bodies move in physics ticks but the camera moves every rendered frame, which makes the sprite shake.
## Draw it between the last two ticks instead.
func _process(_delta: float) -> void:
	var behind: float = 1.0 - Engine.get_physics_interpolation_fraction()
	_sprite.global_position = to_global(_rest_position) + (_last_pos - _pos) * behind
	if not _tier2_jobs.is_empty():
		_step_tier2_stream()
	elif not _pending_element_warms.is_empty() or not _pending_warm_element.is_empty():
		_step_background_element_warmup()


func step_mob_anim(step_dt: float) -> void:
	if _body == null or _sprite.sprite_frames == null or not _sprite.is_playing():
		return
	var eb := _body as EnemyBase
	var move: Vector2 = _body.velocity - (eb._knockback_velocity if eb != null else Vector2.ZERO)
	var moving: bool = move.length_squared() > (MOVE_THRESHOLD * MOVE_THRESHOLD)
	var facing: Vector2 = move
	if not moving and eb != null and is_instance_valid(eb.target_player):
		facing = eb.target_player.global_position - eb.global_position
	var dir_idx: int = wrapi(roundi(rad_to_deg(facing.angle()) / 45.0) + 2, 0, 8) if not facing.is_zero_approx() else 4
	var action_name: String = "walk" if (moving and _has_walk_s) else "idle"
	if action_name != _action:
		_action = action_name
		_time = 0.0
	_time += step_dt
	var keys: Array[StringName] = _mob_anim_keys.get(action_name, _mob_anim_keys["idle"])
	var key: StringName = keys[dir_idx]
	var sf: SpriteFrames = _sprite.sprite_frames
	if sf.has_animation(key):
		var fc: int = sf.get_frame_count(key)
		if fc > 0:
			_sprite.flip_h = false
			_sprite.animation = key
			_sprite.frame = int(_time * sf.get_animation_speed(key)) % fc


func _physics_process(delta: float) -> void:
	if not _is_player:
		return

	_last_pos = _pos
	_pos = global_position
	if _last_pos.distance_to(_pos) > 100.0: # spawned or teleported
		_last_pos = _pos

	# core/ stops the sprite on death: hold that frame.
	if _body == null or _sprite.sprite_frames == null or not _sprite.is_playing():
		return

	# Knockback pushes a body without turning it around.
	var knockback: Variant = _body.get("_knockback_velocity")
	var move: Vector2 = _body.velocity - (knockback if knockback is Vector2 else Vector2.ZERO)
	var moving: bool = move.length() > MOVE_THRESHOLD

	var armed: bool = _sprite.sprite_frames.has_animation("sword_idle_s")
	var charge: float = -1.0
	if armed:
		_body.weapon_visual.visible = false # the weapon is drawn in the sprites
		_body.bow_visual.visible = false
		_sync_element()
		_track_attacks(delta)
		_track_casts()
		if _body.charge_bar.visible:
			charge = _body.charge_bar.value

	var facing: Vector2 = _get_aim()
	if _attack.is_empty() and _special.is_empty() and charge < 0.0: # casts face the cursor too
		if moving:
			facing = move
		elif armed and not (_body.is_blocking or _body.is_parrying):
			facing = Vector2.ZERO # a resting player keeps the last direction; mobs keep watching the player
	if not facing.is_zero_approx():
		_dir = direction_suffix(facing)

	# A dash outranks every other pose: head-first, leaning towards where it goes.
	var dashing: bool = _body.get("_is_dashing") == true
	_dash_time = _dash_time + delta if dashing and _was_dashing else 0.0
	_was_dashing = dashing
	if dashing:
		var dash_dir: Variant = _body.get("_dash_dir")
		if dash_dir is Vector2 and not (dash_dir as Vector2).is_zero_approx():
			_dir = direction_suffix(dash_dir)
		var dash_key: String = "dash_%s" % _dir
		if _sprite.sprite_frames.has_animation(dash_key):
			_show("dash", mini(int(_dash_time * DASH_FPS), _sprite.sprite_frames.get_frame_count(dash_key) - 1))
			return

	# Kyle's form switch: core/ sets _is_morphing for the morph delay and clears it early on a dash.
	var morphing: bool = _body.get("_is_morphing") == true
	if morphing and not _was_morphing:
		var morph_time: Variant = _body.get("_morph_timer")
		play_action("form_switch", morph_time if morph_time is float else 0.22)
	elif not morphing and _special == "form_switch":
		_special = ""
	_was_morphing = morphing
	if not _special.is_empty():
		_special_time += delta
		var special_key: String = "%s_%s" % [_special, _dir]
		if _special_time < _special_length and _sprite.sprite_frames.has_animation(special_key):
			var count: int = _sprite.sprite_frames.get_frame_count(special_key)
			_show(_special, mini(int(_special_time / _special_length * count), count - 1))
			return
		_special = ""

	if charge >= 0.0:
		var pose: String = "bow3" if _body._charging_ranged else "sword3"
		var wind_up: int
		if pose == "bow3" and _body._charge_ready_flashed:
			_hold_time += delta
			wind_up = strike_frame[pose] - BOW_HOLD_COUNT + int(_hold_time * BOW_HOLD_FPS) % BOW_HOLD_COUNT
		else:
			_hold_time = 0.0
			wind_up = int(charge * (strike_frame[pose] - 1))
		_stride_time = _stride_time + delta if moving else 0.0
		if moving and _sprite.sprite_frames.has_animation("%s_charge_%s" % [pose, _dir]):
			_show(pose + "_charge",
				wind_up * CHARGE_PHASES + int(_stride_time * STRIDE_FPS) % CHARGE_PHASES)
		else:
			_show(pose, wind_up)
		return
	if not _attack.is_empty():
		var strip: String = _with_stride(_attack, moving)
		var first: int = strike_frame[_attack]
		var count: int = _sprite.sprite_frames.get_frame_count("%s_%s" % [strip, _dir]) - first
		_show(strip, first + mini(int(_attack_time / _attack_length * count), count - 1))
		return

	var action: String = "walk" if moving else "idle"
	if action != _action:
		_action = action
		_time = 0.0
	_time += delta
	var anim: String = action
	if armed:
		anim = ("bow_" if _body._active_weapon_mode == "ranged" else "sword_") + action
	var key: String = "%s_%s" % [anim, _dir]
	if _sprite.sprite_frames.has_animation(key): # otherwise leave core's walk/idle + flip_h in charge
		_show(anim, int(_time * _sprite.sprite_frames.get_animation_speed(key)) % _sprite.sprite_frames.get_frame_count(key))


## Plays "<action>_<dir>" once, stretched over duration seconds, until it ends or a dash cuts in.
func play_action(action: String, duration: float) -> void:
	_special = action
	_special_time = 0.0
	_special_length = maxf(duration, 0.05)


## While the feet are carrying him, swap in the strip that strides instead of standing planted.
func _with_stride(anim: String, moving: bool) -> String:
	return anim + "_move" if moving and _sprite.sprite_frames.has_animation("%s_move_%s" % [anim, _dir]) else anim


## Taps alternate patterns 1 and 2; a full charge plays pattern 3.
func _track_attacks(delta: float) -> void:
	_attack_time += delta
	if _attack_time >= _attack_length:
		_attack = ""
	if _body.swing_counter != _swings:
		_swings = _body.swing_counter
		_start_attack("sword3" if _body._current_swing_is_heavy else ("sword1" if _swings % 2 == 1 else "sword2"), _body._attack_cooldown)
	if _body._ranged_cooldown > _shot_cooldown: # it only goes up when a shot is fired
		_shots += 1
		_start_attack("bow3" if _charge_was_ready else ("bow1" if _shots % 2 == 1 else "bow2"), _body._ranged_cooldown)
	_shot_cooldown = _body._ranged_cooldown
	_charge_was_ready = _body._charge_ready_flashed


## F and E reset their timers when they fire (q_cd_left to the cooldown, ult_active_left to the duration):
## a jump up in either one plays that skill's cast.
func _track_casts() -> void:
	var q_cd: float = float(_body.get("q_cd_left"))
	var ult_left: float = float(_body.get("ult_active_left"))
	if q_cd > _q_cd + 0.01:
		_play_cast(F_CASTS)
	if ult_left > _ult_left + 0.01:
		_play_cast(E_CASTS)
	_q_cd = q_cd
	_ult_left = ult_left


func _play_cast(casts: PackedStringArray) -> void:
	for cast in casts:
		var key: String = "%s_s" % cast
		if _sprite.sprite_frames.has_animation(key):
			play_action(cast, _sprite.sprite_frames.get_frame_count(key) / _sprite.sprite_frames.get_animation_speed(key))
			return


func _start_attack(attack: String, length: float) -> void:
	_attack = attack
	_attack_time = 0.0
	_attack_length = maxf(length, MIN_ATTACK_TIME)


func _get_aim() -> Vector2:
	var aim_angle: Variant = _body.get("_aim_angle")
	if aim_angle is float:
		return Vector2.from_angle(aim_angle)
	var target: Variant = _body.get("target_player")
	if is_instance_valid(target) and target is Node2D:
		return (target as Node2D).global_position - _body.global_position
	return Vector2.ZERO


func _show(anim: String, frame: int) -> void:
	_sprite.flip_h = false
	_sprite.animation = "%s_%s" % [anim, _dir]
	_sprite.frame = frame
