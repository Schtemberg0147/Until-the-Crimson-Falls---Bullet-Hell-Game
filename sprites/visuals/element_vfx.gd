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
}
const HIT := {
	"fire": preload("res://sprites/vfx/elements/fire_hit.png"),
	"ice": preload("res://sprites/vfx/elements/ice_hit.png"),
	"wind": preload("res://sprites/vfx/elements/wind_hit.png"),
	"lightning": preload("res://sprites/vfx/elements/lightning_hit.png"),
	"fire_arrow": preload("res://sprites/vfx/elements/fire_arrow_hit.png"),
	"fire_arrow_charged": preload("res://sprites/vfx/elements/fire_arrow_charged_hit.png"),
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
}
const BLADE_FRAMES := 6
const SLASH_FRAMES := 6
const CAST_FRAMES := 3
const FLY_FRAMES := 6
const HIT_FRAMES := 8
## Lightning flickers fastest, ice holds steadiest.
const FPS := {"fire": 14.0, "ice": 10.0, "wind": 16.0, "lightning": 20.0, "fire_arrow": 16.0, "fire_arrow_charged": 12.0,
		"ice_charged": 10.0, "wind_charged": 16.0, "lightning_charged": 20.0}
## How far each hit burst reaches in sheet pixels, so it can be scaled to a blast radius.
const HIT_REACH := {"fire": 55.0, "ice": 42.0, "wind": 40.0, "lightning": 42.0, "fire_arrow": 42.0, "fire_arrow_charged": 56.0}

var _fps: float = 14.0
var _t: float = 0.0
@onready var _sprite: Sprite2D = $Sprite

static var _unshaded_mat: CanvasItemMaterial = null


static func _get_unshaded_mat() -> CanvasItemMaterial:
	if _unshaded_mat == null:
		_unshaded_mat = CanvasItemMaterial.new()
		_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_mat


func _ready() -> void:
	if is_instance_valid(_sprite):
		_sprite.material = _get_unshaded_mat()


func setup(element: String) -> void:
	var key: String = element if ORB.has(element) else "fire"
	$Sprite.texture = ORB[key]
	_fps = FPS[key]
	_t = 0.0 # pooled shots reuse this node, so every launch replays the cast


func _process(delta: float) -> void:
	_t += delta
	var f: int = int(_t * _fps)
	_sprite.frame = f if f < CAST_FRAMES else CAST_FRAMES + (f - CAST_FRAMES) % FLY_FRAMES


## radius > 0 scales the burst to cover that blast radius.
static func spawn_hit(parent: Node, pos: Vector2, element: String, angle: float = 0.0, radius: float = 0.0) -> void:
	if parent == null or not HIT.has(element):
		return
	var s := Sprite2D.new()
	s.texture = HIT[element]
	s.hframes = HIT_FRAMES
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = _get_unshaded_mat()
	s.modulate.a = 0.9 # keeps enemies readable under the burst
	if radius > 0.0:
		s.scale = Vector2.ONE * (radius / float(HIT_REACH[element]))
	parent.add_child(s)
	s.global_position = pos
	# Fire smoke and embers rise and lightning is radial, so only these turn with the shot.
	s.rotation = angle if element in ["ice", "wind", "fire_arrow"] else 0.0
	var fps: float = FPS[element] + 4.0
	var step := func(v: float) -> void:
		s.frame = int(v)
	var tw := s.create_tween()
	tw.tween_method(step, 0.0, HIT_FRAMES - 0.01, HIT_FRAMES / fps)
	tw.tween_callback(s.queue_free)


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
