class_name VeilPrism
extends Area2D

const REFRACT_COOLDOWN: float = 0.18
const MAX_CLONES_PER_SEC: int = 10

@export var orbit_radius: float = 82.0
@export var orbit_speed: float = 1.85 # Positive or negative for counter-rotation
@export var prism_damage_mult: float = 1.20
@export var prism_size_mult: float = 1.25
@export var extra_splits: int = 1
@export var clone_damage_mult: float = 1.0

var _angle: float = 0.0
var _refract_cd: float = 0.0
var _visual: Polygon2D = null
var _core: Polygon2D = null

static var _window_start_usec: int = 0
static var _window_clones: int = 0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 16 # Layer 5 player_attacks
	monitoring = true
	monitorable = false
	z_index = 7

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 22.0
	col.shape = shape
	add_child(col)

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_visual = Polygon2D.new()
	_visual.material = mat
	_visual.color = Color(0.68, 0.48, 1.0, 0.72)
	_visual.polygon = PackedVector2Array([
		Vector2(0, -18), Vector2(14, -9), Vector2(14, 9), Vector2(0, 18), Vector2(-14, 9), Vector2(-14, -9)
	])
	add_child(_visual)

	_core = Polygon2D.new()
	_core.material = mat
	_core.color = Color(1.0, 0.94, 0.65, 0.92)
	_core.polygon = PackedVector2Array([Vector2(0, -9), Vector2(7, 0), Vector2(0, 9), Vector2(-7, 0)])
	add_child(_core)

	area_entered.connect(_on_area_entered)


func configure(start_angle: float, speed_rad: float, splits: int, dmg_mult: float = 1.20, size_mult: float = 1.25, clone_dmg_m: float = 1.0) -> void:
	_angle = start_angle
	orbit_speed = speed_rad
	extra_splits = maxi(1, splits)
	prism_damage_mult = dmg_mult
	prism_size_mult = size_mult
	clone_damage_mult = clone_dmg_m
	position = Vector2.from_angle(_angle) * orbit_radius


func _physics_process(delta: float) -> void:
	if _refract_cd > 0.0:
		_refract_cd = maxf(0.0, _refract_cd - delta)
	_angle += orbit_speed * delta
	position = Vector2.from_angle(_angle) * orbit_radius
	if is_instance_valid(_visual):
		_visual.rotation = -_angle * 1.4


func _on_area_entered(area: Area2D) -> void:
	if _refract_cd > 0.0:
		return
	if area is PooledProjectile:
		var proj := area as PooledProjectile
		if proj.active and not proj.prism_passed and proj.can_refract:
			var now_usec: int = Time.get_ticks_usec()
			if now_usec - _window_start_usec >= 1_000_000:
				_window_start_usec = now_usec
				_window_clones = 0
			if _window_clones + extra_splits > MAX_CLONES_PER_SEC:
				return
			_window_clones += extra_splits
			_refract_cd = REFRACT_COOLDOWN
			proj.apply_prism_refraction(prism_damage_mult, prism_size_mult, extra_splits, clone_damage_mult)
			_flash_refract()


func _flash_refract() -> void:
	if not is_instance_valid(_core):
		return
	_core.scale = Vector2(1.75, 1.75)
	var tw := create_tween()
	tw.tween_property(_core, "scale", Vector2.ONE, 0.12)
