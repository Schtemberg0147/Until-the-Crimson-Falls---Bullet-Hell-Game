class_name ElementVfx
extends Node2D
## Elemental orb sprite: plays its cast frames once, then loops the flight frames.
## Drawn flying right, so it follows the orb's rotation. spawn_hit() leaves the impact burst in the world.

const ORB := {
	"fire": preload("res://sprites/vfx/elements/fire_orb.png"),
	"ice": preload("res://sprites/vfx/elements/ice_orb.png"),
	"wind": preload("res://sprites/vfx/elements/wind_orb.png"),
	"lightning": preload("res://sprites/vfx/elements/lightning_orb.png"),
	"fire_arrow": preload("res://sprites/vfx/elements/fire_arrow_orb.png"), # Frey's burning bow shot
	# Frey's fully charged bow shots: bigger, with extra layers, so a full charge is obvious.
	"fire_arrow_charged": preload("res://sprites/vfx/elements/fire_arrow_charged_orb.png"),
	"ice_charged": preload("res://sprites/vfx/elements/ice_charged_orb.png"),
	"wind_charged": preload("res://sprites/vfx/elements/wind_charged_orb.png"),
	"lightning_charged": preload("res://sprites/vfx/elements/lightning_charged_orb.png"),
	# Shirou's kit shots (vfx/source/build_formulas.py): brass needles and homing ward bolts.
	"shrapnel": preload("res://sprites/vfx/formulas/shrapnel_orb.png"),
	"ward": preload("res://sprites/vfx/formulas/ward_orb.png"),
	# Kyle's projections (vfx/source/build_kyle_vfx.py), one per aura form, plus full charges:
	# Rend claw wave, Bulwark aura wall, Breaker rail lance, Overdrive vortex bolt.
	"kyle_rend": preload("res://sprites/vfx/kyle/kyle_rend_orb.png"),
	"kyle_rend_charged": preload("res://sprites/vfx/kyle/kyle_rend_charged_orb.png"),
	"kyle_bulwark": preload("res://sprites/vfx/kyle/kyle_bulwark_orb.png"),
	"kyle_bulwark_charged": preload("res://sprites/vfx/kyle/kyle_bulwark_charged_orb.png"),
	"kyle_breaker": preload("res://sprites/vfx/kyle/kyle_breaker_orb.png"),
	"kyle_breaker_charged": preload("res://sprites/vfx/kyle/kyle_breaker_charged_orb.png"),
	"kyle_vortex": preload("res://sprites/vfx/kyle/kyle_vortex_orb.png"),
	"kyle_vortex_charged": preload("res://sprites/vfx/kyle/kyle_vortex_charged_orb.png"),
}
const HIT := {
	"fire": preload("res://sprites/vfx/elements/fire_hit.png"),
	"ice": preload("res://sprites/vfx/elements/ice_hit.png"),
	"wind": preload("res://sprites/vfx/elements/wind_hit.png"),
	"lightning": preload("res://sprites/vfx/elements/lightning_hit.png"),
	"fire_arrow": preload("res://sprites/vfx/elements/fire_arrow_hit.png"),
	"fire_arrow_charged": preload("res://sprites/vfx/elements/fire_arrow_charged_hit.png"),
	# Shirou's kits: acid splash, phosphor starburst, needle burst, ward rune pulse.
	"acid": preload("res://sprites/vfx/formulas/acid_hit.png"),
	"flare": preload("res://sprites/vfx/formulas/flare_hit.png"),
	"shrapnel": preload("res://sprites/vfx/formulas/shrapnel_hit.png"),
	"ward": preload("res://sprites/vfx/formulas/ward_hit.png"),
	# Kyle: claw marks torn across the target; his projections land with the same rake.
	"kyle_hit": preload("res://sprites/vfx/kyle/kyle_hit.png"),
	"kyle_hit_charged": preload("res://sprites/vfx/kyle/kyle_hit_charged.png"),
	"kyle_bulwark_slam": preload("res://sprites/vfx/kyle/kyle_bulwark_slam.png"), # Bulwark's palm-slam shockwave
	"shirou_hit": preload("res://sprites/vfx/shirou/shirou_hit.png"), # spear puncture star
	"shirou_hit_charged": preload("res://sprites/vfx/shirou/shirou_hit_charged.png"),
	"kyle_rend": preload("res://sprites/vfx/kyle/kyle_hit.png"),
	"kyle_bulwark": preload("res://sprites/vfx/kyle/kyle_hit.png"),
	"kyle_breaker": preload("res://sprites/vfx/kyle/kyle_hit.png"),
	"kyle_vortex": preload("res://sprites/vfx/kyle/kyle_hit.png"),
}
## Frey's dash trails, drawn along +x over DASH_LENGTH sheet pixels from the start of the dash to its end.
const DASH := {
	"fire": preload("res://sprites/vfx/elements/fire_dash.png"),
	"ice": preload("res://sprites/vfx/elements/ice_dash.png"),
	"wind": preload("res://sprites/vfx/elements/wind_dash.png"),
	"lightning": preload("res://sprites/vfx/elements/lightning_dash.png"),
}
const DASH_FRAMES := 6
## Flame ring that whirls round Frey for the length of a fire dash.
const FIRE_SPIN := preload("res://sprites/vfx/elements/fire_spin.png")
const DASH_LENGTH := 108.0
## Frey's sword: a looping sheath on the blade, and the crescent each swing leaves.
const BLADE := {
	"fire": preload("res://sprites/vfx/elements/fire_blade.png"),
	"ice": preload("res://sprites/vfx/elements/ice_blade.png"),
	"wind": preload("res://sprites/vfx/elements/wind_blade.png"),
	"lightning": preload("res://sprites/vfx/elements/lightning_blade.png"),
}
const SLASH := {
	"fire": preload("res://sprites/vfx/elements/fire_slash.png"),
	"ice": preload("res://sprites/vfx/elements/ice_slash.png"),
	"wind": preload("res://sprites/vfx/elements/wind_slash.png"),
	"lightning": preload("res://sprites/vfx/elements/lightning_slash.png"),
	"kyle": preload("res://sprites/vfx/kyle/kyle_slash.png"), # Kyle's three-claw rake
	"kyle_heavy": preload("res://sprites/vfx/kyle/kyle_slam.png"), # his charged four-claw cleave
	# Shirou's spear (vfx/source/build_shirou_vfx.py): thrust and sweep alternate, a drill lance when charged.
	"shirou_thrust": preload("res://sprites/vfx/shirou/shirou_thrust.png"),
	"shirou_sweep": preload("res://sprites/vfx/shirou/shirou_sweep.png"),
	"shirou_heavy": preload("res://sprites/vfx/shirou/shirou_drive.png"),
}
const BLADE_FRAMES := 6
const SLASH_FRAMES := 6
const CAST_FRAMES := 3
const FLY_FRAMES := 6
const HIT_FRAMES := 8
## Lightning flickers fastest, ice holds steadiest.
const FPS := {"fire": 14.0, "ice": 10.0, "wind": 16.0, "lightning": 20.0, "fire_arrow": 16.0, "fire_arrow_charged": 12.0,
		"ice_charged": 10.0, "wind_charged": 16.0, "lightning_charged": 20.0,
		"acid": 12.0, "flare": 16.0, "shrapnel": 18.0, "ward": 12.0,
		"kyle_rend": 16.0, "kyle_rend_charged": 14.0, "kyle_bulwark": 12.0, "kyle_bulwark_charged": 11.0,
		"kyle_breaker": 18.0, "kyle_breaker_charged": 16.0, "kyle_vortex": 20.0, "kyle_vortex_charged": 18.0,
		"kyle_hit": 16.0, "kyle_hit_charged": 14.0, "kyle_bulwark_slam": 14.0, "shirou_hit": 18.0, "shirou_hit_charged": 15.0}
## How far each hit burst reaches in sheet pixels, so it can be scaled to a blast radius.
const HIT_REACH := {"fire": 55.0, "ice": 42.0, "wind": 40.0, "lightning": 42.0, "fire_arrow": 42.0, "fire_arrow_charged": 56.0,
		"acid": 40.0, "flare": 42.0, "shrapnel": 43.0, "ward": 43.0,
		"kyle_hit": 40.0, "kyle_hit_charged": 56.0, "kyle_bulwark_slam": 56.0, "shirou_hit": 40.0, "shirou_hit_charged": 56.0,
		"kyle_rend": 40.0, "kyle_bulwark": 40.0, "kyle_breaker": 40.0, "kyle_vortex": 40.0}

var _fps: float = 14.0
var _t: float = 0.0
@onready var _sprite: Sprite2D = $Sprite

static var _unshaded_mat: CanvasItemMaterial = null
static var _hit_pool: _HitPool = null
static var _hit_frame: int = -1
static var _hit_frame_count: int = 0
const MAX_HITS_PER_FRAME: int = 4


class _HitPool:
	extends Node2D

	const POOL_COUNT: int = 28
	var _slots: Array[Dictionary] = []
	var _cursor: int = 0
	var _active_count: int = 0

	func _ready() -> void:
		var mat := ElementVfx._get_unshaded_mat()
		for _i in range(POOL_COUNT):
			var sp := Sprite2D.new()
			sp.hframes = ElementVfx.HIT_FRAMES
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.material = mat
			sp.modulate.a = 0.9
			sp.visible = false
			add_child(sp)
			_slots.append({"sprite": sp, "active": false, "t": 0.0, "fps": 18.0})
		set_process(false)

	func trigger(pos: Vector2, element: String, angle: float, radius: float) -> void:
		var chosen: Dictionary = {}
		var chosen_idx: int = -1
		for i in range(POOL_COUNT):
			var idx: int = (_cursor + i) % POOL_COUNT
			if not bool(_slots[idx]["active"]):
				chosen = _slots[idx]
				chosen_idx = idx
				break
		if chosen_idx == -1:
			chosen_idx = _cursor
			chosen = _slots[chosen_idx]
		else:
			_active_count += 1
		_cursor = (chosen_idx + 1) % POOL_COUNT

		var sp := chosen["sprite"] as Sprite2D
		sp.texture = ElementVfx.HIT[element]
		sp.hframes = ElementVfx.HIT_FRAMES
		sp.frame = 0
		sp.scale = Vector2.ONE * (radius / float(ElementVfx.HIT_REACH[element])) if radius > 0.0 else Vector2.ONE
		sp.global_position = pos
		sp.rotation = angle if element in ["ice", "wind", "fire_arrow", "kyle_hit", "kyle_hit_charged", "kyle_rend", "kyle_bulwark", "kyle_breaker", "kyle_vortex", "shirou_hit", "shirou_hit_charged"] else 0.0
		sp.visible = true
		chosen["active"] = true
		chosen["t"] = 0.0
		chosen["fps"] = float(ElementVfx.FPS[element]) + 4.0
		set_process(true)

	func _process(delta: float) -> void:
		var still_active: int = 0
		for entry in _slots:
			if not bool(entry["active"]):
				continue
			var t: float = float(entry["t"]) + delta
			var f: int = int(t * float(entry["fps"]))
			var sp := entry["sprite"] as Sprite2D
			if f >= ElementVfx.HIT_FRAMES:
				entry["active"] = false
				sp.visible = false
			else:
				entry["t"] = t
				sp.frame = f
				still_active += 1
		_active_count = still_active
		if still_active == 0:
			set_process(false)


static func _get_unshaded_mat() -> CanvasItemMaterial:
	if _unshaded_mat == null:
		_unshaded_mat = CanvasItemMaterial.new()
		_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_mat


static func _ensure_hit_pool(parent: Node) -> _HitPool:
	if is_instance_valid(_hit_pool) and _hit_pool.is_inside_tree():
		return _hit_pool
	var host: Node = parent
	var tree := parent.get_tree() if parent != null else null
	if tree != null:
		var pc := tree.get_first_node_in_group("projectiles_container")
		if pc != null:
			host = pc
	if host == null:
		return null
	_hit_pool = _HitPool.new()
	_hit_pool.name = "ElementVfxHitPool"
	host.add_child(_hit_pool)
	return _hit_pool


func _ready() -> void:
	if is_instance_valid(_sprite):
		_sprite.material = _get_unshaded_mat()
	set_process(visible)


func setup(element: String) -> void:
	var key: String = element if ORB.has(element) else "fire"
	$Sprite.texture = ORB[key]
	_fps = FPS[key]
	_t = 0.0 # pooled shots reuse this node, so every launch replays the cast


func _process(delta: float) -> void:
	_t += delta
	var f: int = int(_t * _fps)
	_sprite.frame = f if f < CAST_FRAMES else CAST_FRAMES + (f - CAST_FRAMES) % FLY_FRAMES


func set_externally_driven() -> void:
	set_process(false)


func reset_anim() -> void:
	_t = 0.0
	if is_instance_valid(_sprite):
		_sprite.frame = 0


func tick_anim(delta: float) -> void:
	_t += delta
	var f: int = int(_t * _fps)
	_sprite.frame = f if f < CAST_FRAMES else CAST_FRAMES + (f - CAST_FRAMES) % FLY_FRAMES


## radius > 0 scales the burst to cover that blast radius.
static func spawn_hit(parent: Node, pos: Vector2, element: String, angle: float = 0.0, radius: float = 0.0) -> void:
	if parent == null or not HIT.has(element):
		return
	var frame: int = Engine.get_physics_frames()
	if frame != _hit_frame:
		_hit_frame = frame
		_hit_frame_count = 0
	if _hit_frame_count >= MAX_HITS_PER_FRAME:
		return
	_hit_frame_count += 1
	var pool := _ensure_hit_pool(parent)
	if pool != null:
		pool.trigger(pos, element, angle, radius)


## Lays the element's trail along the dash path, stretched to its length; it burns / thaws / blows / fizzles out from the start end.
static func spawn_dash(parent: Node, from: Vector2, to: Vector2, element: String) -> void:
	if parent == null or not DASH.has(element) or from.distance_squared_to(to) < 1.0:
		return
	var s := Sprite2D.new()
	s.texture = DASH[element]
	s.hframes = DASH_FRAMES
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = _get_unshaded_mat()
	s.z_index = -1 # under the player and the mobs
	s.modulate.a = 0.9
	s.scale = Vector2(from.distance_to(to) / DASH_LENGTH, 1.0)
	parent.add_child(s)
	s.global_position = from.lerp(to, 0.5)
	s.rotation = (to - from).angle()
	var step := func(v: float) -> void:
		s.frame = int(v)
	var tw := s.create_tween()
	tw.tween_method(step, 0.0, DASH_FRAMES - 0.01, DASH_FRAMES / 14.0)
	tw.tween_callback(s.queue_free)


## Whirls the fire ring round host for `duration` seconds, then fades it out.
static func attach_fire_spin(host: Node2D, duration: float) -> void:
	var s := Sprite2D.new()
	s.texture = FIRE_SPIN
	s.hframes = DASH_FRAMES
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = _get_unshaded_mat()
	s.z_index = 1 # over the character, so the front of the ring reads; its back half is drawn thinner
	s.modulate.a = 0.9
	host.add_child(s)
	var step := func(v: float) -> void:
		s.frame = int(v) % DASH_FRAMES
	var tw := s.create_tween()
	tw.tween_method(step, 0.0, duration * 24.0, duration)
	tw.tween_property(s, "modulate:a", 0.0, 0.1)
	tw.tween_callback(s.queue_free)


static func make_blade_sprite() -> Sprite2D:
	var s := Sprite2D.new()
	s.hframes = BLADE_FRAMES
	s.texture = BLADE["fire"]
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = _get_unshaded_mat()
	s.z_index = 1
	return s


## The swing's crescent, laid like SlashSmear: turned to the aim, flipped to the swing side.
static func spawn_slash(parent: Node, pos: Vector2, aim: float, element: String, swing_dir: int, size: float) -> void:
	if parent == null or not SLASH.has(element):
		return
	var s := Sprite2D.new()
	s.texture = SLASH[element]
	s.hframes = SLASH_FRAMES
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = _get_unshaded_mat()
	s.z_index = 7
	s.scale = Vector2(size, size * float(swing_dir))
	parent.add_child(s)
	s.global_position = pos
	s.rotation = aim
	var step := func(v: float) -> void:
		s.frame = int(v)
	var tw := s.create_tween()
	tw.tween_method(step, 0.0, SLASH_FRAMES - 0.01, SLASH_FRAMES / 22.0)
	tw.tween_callback(s.queue_free)
