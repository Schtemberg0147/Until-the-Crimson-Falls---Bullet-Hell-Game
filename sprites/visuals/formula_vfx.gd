class_name FormulaVfx
extends Sprite2D
## Shirou's right-click art, one set per kit: Acid, Flare, Shrapnel, Ward (vfx/source/build_formulas.py).
## throw() flies the flask (quick) or the bomb (full charge), attach() puts the landing and the looping zone on a
## deployable, charge_aura() / clear_aura() keep the charge-up round Shirou while the throw is held.

const SHEETS := {
	"acid": "res://sprites/vfx/formulas/acid_flask.png", "acid_charged": "res://sprites/vfx/formulas/acid_charged_flask.png",
	"flare": "res://sprites/vfx/formulas/flare_flask.png", "flare_charged": "res://sprites/vfx/formulas/flare_charged_flask.png",
	"shrapnel": "res://sprites/vfx/formulas/shrapnel_flask.png", "shrapnel_charged": "res://sprites/vfx/formulas/shrapnel_charged_flask.png",
	"ward": "res://sprites/vfx/formulas/ward_flask.png", "ward_charged": "res://sprites/vfx/formulas/ward_charged_flask.png",
}
const ZONE := {
	"acid": "res://sprites/vfx/formulas/acid_zone.png", "acid_charged": "res://sprites/vfx/formulas/acid_charged_zone.png",
	"flare": "res://sprites/vfx/formulas/flare_zone.png", "flare_charged": "res://sprites/vfx/formulas/flare_charged_zone.png",
	"shrapnel": "res://sprites/vfx/formulas/shrapnel_zone.png", "shrapnel_charged": "res://sprites/vfx/formulas/shrapnel_charged_zone.png",
	"ward": "res://sprites/vfx/formulas/ward_zone.png", "ward_charged": "res://sprites/vfx/formulas/ward_charged_zone.png",
}
const AURA := {
	"acid": "res://sprites/vfx/formulas/acid_aura.png",
	"flare": "res://sprites/vfx/formulas/flare_aura.png",
	"shrapnel": "res://sprites/vfx/formulas/shrapnel_aura.png",
	"ward": "res://sprites/vfx/formulas/ward_aura.png",
}
const FLASK_FRAMES := 6
const AURA_FRAMES := 6
## Landing frames, then loop frames (0: the zone only bursts).
const ZONE_FRAMES := {
	"acid": [8, 6], "flare": [8, 6], "shrapnel": [8, 0], "ward": [8, 6],
	"acid_charged": [8, 6], "flare_charged": [8, 6], "shrapnel_charged": [20, 0], "ward_charged": [8, 6],
}
## How far each zone's art reaches in sheet pixels, so it can be scaled to the deployable's radius.
const REACH := {
	"acid": 76.0, "flare": 84.0, "shrapnel": 84.0, "ward": 78.0,
	"acid_charged": 104.0, "flare_charged": 110.0, "shrapnel_charged": 100.0, "ward_charged": 100.0,
}
const FPS := {
	"acid": 12.0, "flare": 16.0, "shrapnel": 18.0, "ward": 12.0,
	"acid_charged": 12.0, "flare_charged": 15.0, "shrapnel_charged": 16.0, "ward_charged": 12.0,
}
const AURA_NAME := &"FormulaChargeAura"

var _fps: float = 12.0
var _land: int = 8
var _loop: int = 6
var _t: float = 0.0

static var _unshaded_mat: CanvasItemMaterial = null
static var _tex_cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var t := load(path) as Texture2D
	_tex_cache[path] = t
	return t


static func get_sheet_texture(key: String) -> Texture2D:
	if not SHEETS.has(key):
		return null
	return _tex(String(SHEETS[key]))


static func _get_unshaded_mat() -> CanvasItemMaterial:
	if _unshaded_mat == null:
		_unshaded_mat = CanvasItemMaterial.new()
		_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_mat


## "flask" is the old name of acid; anything unknown falls back to acid too.
static func key_of(formula: String) -> String:
	return formula if AURA.has(formula) else "acid"


## Flies the flask (or, on a full charge, the heavier bomb, thrown higher) from `from` to `to`, turned along its arc,
## then calls on_land.
static func throw(parent: Node, from: Vector2, to: Vector2, formula: String, charged: bool, on_land: Callable) -> void:
	var s := Sprite2D.new()
	s.texture = _tex(String(SHEETS[key_of(formula) + ("_charged" if charged else "")]))
	s.hframes = FLASK_FRAMES
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = _get_unshaded_mat()
	s.z_index = 5
	parent.add_child(s)
	s.global_position = from
	var dist: float = from.distance_to(to)
	var lift: float = minf(110.0, dist * 0.5) if charged else minf(60.0, dist * 0.3)
	var time: float = clampf(dist / 650.0, 0.22, 0.45) if charged else clampf(dist / 900.0, 0.12, 0.32)
	var fly := func(t: float) -> void:
		s.global_position = from.lerp(to, t) + Vector2(0.0, -sin(t * PI) * lift)
		var vel: Vector2 = (to - from) + Vector2(0.0, -cos(t * PI) * PI * lift)
		if not vel.is_zero_approx():
			s.rotation = vel.angle()
		s.frame = int(t * time * 18.0) % FLASK_FRAMES
	var land := func() -> void:
		if on_land.is_valid():
			on_land.call()
		s.queue_free()
	var tw := s.create_tween()
	tw.tween_method(fly, 0.0, 1.0, time)
	tw.tween_callback(land)


## Adds the landing + zone loop under host, scaled so the art covers radius.
static func attach(host: Node2D, formula: String, radius: float, charged: bool = false) -> void:
	var key: String = key_of(formula) + ("_charged" if charged else "")
	var s := FormulaVfx.new()
	s.texture = _tex(String(ZONE[key]))
	s._land = ZONE_FRAMES[key][0]
	s._loop = ZONE_FRAMES[key][1]
	s.hframes = s._land + s._loop
	s._fps = FPS[key]
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = _get_unshaded_mat()
	s.scale = Vector2.ONE * (radius / float(REACH[key]))
	host.add_child(s)


## Keeps the kit's charge-up aura on host, growing and brightening with ratio (0..1); full charge glows hot.
static func charge_aura(host: Node2D, formula: String, ratio: float) -> void:
	var s := host.get_node_or_null(NodePath(AURA_NAME)) as FormulaVfx
	if s == null:
		s = FormulaVfx.new()
		s.name = AURA_NAME
		s.hframes = AURA_FRAMES
		s._land = 0
		s._loop = AURA_FRAMES
		s._fps = 14.0
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.material = _get_unshaded_mat()
		s.z_index = 1
		host.add_child(s)
	s.texture = _tex(String(AURA[key_of(formula)])) # follows a kit switch mid-charge
	s.scale = Vector2.ONE * lerpf(0.65, 1.0, ratio)
	s.modulate = Color(1.4, 1.3, 1.15, 1.0) if ratio >= 1.0 else Color(1.0, 1.0, 1.0, lerpf(0.35, 0.95, ratio))


static func clear_aura(host: Node) -> void:
	var s: Node = host.get_node_or_null(NodePath(AURA_NAME))
	if s != null:
		host.remove_child(s)
		s.queue_free()


func _process(delta: float) -> void:
	_t += delta
	var f: int = int(_t * _fps)
	if f < _land:
		frame = f
	elif _loop > 0:
		frame = _land + (f - _land) % _loop
	else:
		visible = false
