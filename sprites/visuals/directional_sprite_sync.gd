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
var _last_pos: Vector2 = Vector2.ZERO
var _pos: Vector2 = Vector2.ZERO
var _is_player: bool = false
var _mob_anim_slot: int = 0
var _has_walk_s: bool = false
var _has_idle_s: bool = false

static var _mob_slot_counter: int = 0
static var _mob_anim_keys: Dictionary = {} # "idle" | "walk" -> Array[StringName] (len 8)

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
	_add_derived_animations()
	_add_element_sets()


## Only Frey has derived strips; the other characters and mobs share this script.
func _add_derived_animations() -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null or not frames.has_animation("sword1_s") or frames.has_animation("dash_s"):
		return
	for dir in DIRS:
		_add_sheet(frames, "dash_%s" % dir, DERIVED_ROOT + "strips/dash_%s.png" % dir, DASH_FPS)
		for attack in MOVE_STRIPS:
			_add_sheet(frames, "%s_move_%s" % [attack, dir],
				DERIVED_ROOT + "%s_move_%s.png" % [MOVE_STRIPS[attack], dir],
				frames.get_animation_speed("%s_%s" % [attack, dir]))
		for pose in CHARGE_POSES:
			_add_sheet(frames, "%s_charge_%s" % [pose, dir],
				DERIVED_ROOT + "%s_charge_%s.png" % [MOVE_STRIPS[pose], dir], STRIDE_FPS)
		for cast in FREY_CASTS:
			_add_sheet(frames, "%s_%s" % [cast, dir], DERIVED_ROOT + FREY_CAST_STRIPS + "%s_%s.png" % [cast, dir], CAST_FPS)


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


## One SpriteFrames per element: every animation kept, its frames read from the element's copy of
## the same sheet where there is one, from the plain sheet otherwise.
func _add_element_sets() -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null or not frames.has_animation("dash_s"): # Frey's only once her derived strips are in
		return
	var dash: AtlasTexture = frames.get_frame_texture(&"dash_s", 0) as AtlasTexture
	var base: String = ""
	for candidate in ELEMENT_SETS:
		if dash != null and dash.atlas != null and dash.atlas.resource_path.begins_with(candidate):
			base = candidate
	if base.is_empty():
		return
	for element in ELEMENTS:
		var root: String = base + "elements/%s/" % element
		if ResourceLoader.exists(root + String(ELEMENT_SETS[base])):
			_element_frames[element] = _copy_frames(frames, base, root, root)
	if not _element_frames.is_empty():
		_element_frames[""] = frames


## The primary's set draws the sword_* (LMB) slots and the stances, the secondary's the bow_* (RMB) slots;
## read once the player has its loadout.
func _add_weapon_set() -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	var dash: AtlasTexture = frames.get_frame_texture(&"dash_s", 0) as AtlasTexture if frames.has_animation(&"dash_s") else null
	var base: String = ""
	for root in WEAPON_ROOTS:
		if dash != null and dash.atlas != null and dash.atlas.resource_path.begins_with(root):
			base = root
	if base.is_empty():
		return
	var ids: Array = []
	for weapon in [_body.get("primary_weapon"), _body.get("secondary_weapon")]:
		ids.append(str(weapon.get("id", "")) if weapon is Dictionary else "")
	if base == SHIROU_ROOT:
		var pair: String = base + "weapons/%s__%s/" % ids
		if not ResourceLoader.exists(pair + "combat/dash_s.png"):
			return
		var pair_frames: SpriteFrames = _copy_frames(frames, base, pair, pair)
		if not _element_frames.is_empty(): # his kit-coloured throw effects, redone over this pair's gear
			for element in ELEMENTS:
				var root: String = pair + "elements/%s/" % element
				_element_frames[element] = _copy_frames(pair_frames, pair, root, root)
			_element_frames[""] = pair_frames
		_set_frames(pair_frames)
		return
	_set_frames(_copy_frames(frames, base, base + "weapons/%s/" % ids[0], base + "weapons/%s/" % ids[1]))
	if base == DERIVED_ROOT:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = ELEMENT_TINT_SHADER
		_sprite.material = mat


## Every animation kept, its frames read from the root's copy of the same sheet where there is one, from the
## plain sheet otherwise: bow_* animations from bow_root, the rest from sword_root.
func _copy_frames(frames: SpriteFrames, base: String, sword_root: String, bow_root: String) -> SpriteFrames:
	var copy: SpriteFrames = SpriteFrames.new()
	copy.remove_animation(&"default")
	var sheets: Dictionary = {}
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
	var atlas: AtlasTexture = texture as AtlasTexture
	if atlas == null or atlas.atlas == null or not atlas.atlas.resource_path.begins_with(base):
		return texture
	var path: String = root + atlas.atlas.resource_path.trim_prefix(base)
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
	if _element_frames.is_empty():
		return
	var frames: SpriteFrames = _element_frames.get(element, _element_frames[""])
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
