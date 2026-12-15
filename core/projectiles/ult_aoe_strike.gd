class_name UltAoeStrike
extends Node2D

const COLOR_FIRE: Color = Color("#ff6b2b")
const COLOR_LIGHTNING: Color = Color("#ffe853")
const COLOR_ICE: Color = Color("#5ce1ff")
const COLOR_WIND: Color = Color("#6effb8")
const COLOR_IRON: Color = Color("#ffd95a")

@export var element_type: String = "fire" # "fire", "lightning", "ice", "wind", "iron"
@export var damage: float = 16.0
@export var radius: float = 95.0
@export var telegraph_duration: float = 0.25

@onready var hit_area: Area2D = $HitArea
@onready var hit_collision: CollisionShape2D = $HitArea/CollisionShape2D
@onready var warning_ring: Line2D = $WarningRing
@onready var warning_fill: Polygon2D = $WarningFill
@onready var burst_ring: Polygon2D = $BurstRing
@onready var burst_outline: Line2D = $BurstOutline

var _timer: float = 0.25
var _detonated: bool = false
var _element_color: Color = COLOR_FIRE


func _ready() -> void:
	_timer = telegraph_duration
	_element_color = _get_element_color()

	var circle := CircleShape2D.new()
	circle.radius = radius
	hit_collision.shape = circle

	var visual_scale: float = radius / 95.0
	scale = Vector2.ONE * visual_scale

	warning_ring.default_color = _element_color
	warning_fill.color = Color(_element_color.r, _element_color.g, _element_color.b, 0.22)
	burst_ring.color = Color(_element_color.r, _element_color.g, _element_color.b, 0.65)
	burst_outline.default_color = Color(1.0, 1.0, 1.0, 0.95).lerp(_element_color, 0.35)

	burst_ring.visible = false
	burst_outline.visible = false


func _get_element_color() -> Color:
	match element_type:
		"fire":
			return COLOR_FIRE
		"lightning":
			return COLOR_LIGHTNING
		"ice":
			return COLOR_ICE
		"wind":
			return COLOR_WIND
		"iron":
			return COLOR_IRON
		_:
			return COLOR_FIRE


func _physics_process(delta: float) -> void:
	if _detonated:
		return

	_timer -= delta
	var t: float = clampf(1.0 - (_timer / maxf(telegraph_duration, 0.01)), 0.0, 1.0)
	warning_ring.scale = Vector2.ONE * (0.72 + 0.28 * t)
	warning_fill.modulate.a = 0.25 + 0.55 * t

	if _timer <= 0.0:
		_detonate()


func _detonate() -> void:
	_detonated = true
	warning_ring.visible = false
	warning_fill.visible = false
	burst_ring.visible = true
	burst_outline.visible = true
	burst_ring.scale = Vector2(0.3, 0.3)
	burst_outline.scale = Vector2(0.3, 0.3)

	# Mentor "iron" deletes enemy projectiles inside the 95px radius
	if element_type == "iron":
		for area in hit_area.get_overlapping_areas():
			if area is Projectile and not area.is_reflected:
				area.consume()

	for body in hit_area.get_overlapping_bodies():
		if not is_instance_valid(body):
			continue
		_apply_strike_to_enemy(body)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(burst_ring, "scale", Vector2(1.12, 1.12), 0.22)
	tw.tween_property(burst_outline, "scale", Vector2(1.22, 1.22), 0.28)
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(queue_free)


func _apply_strike_to_enemy(target: Node2D) -> void:
	var outward: Vector2 = (target.global_position - global_position).normalized()
	if outward.length_squared() < 0.001:
		outward = Vector2.RIGHT

	match element_type:
		"fire":
			_deal_damage(target, damage * 2.0, outward, 120.0)
			if target.has_method("apply_burn"):
				target.apply_burn(24.0, 3.0)
		"lightning":
			_deal_damage(target, damage * 1.8, outward, 90.0)
			if target.has_method("apply_stun"):
				target.apply_stun(0.6)
		"ice":
			_deal_damage(target, damage * 1.6, outward, 90.0)
			if target.has_method("apply_frost"):
				target.apply_frost(0.65, 3.0)
			if target.has_method("apply_freeze"):
				target.apply_freeze(2.2, 0.55)
		"wind":
			_deal_damage(target, damage * 1.6, outward, 420.0)
		"iron":
			_deal_damage(target, damage * 2.2, outward, 240.0)
			if target.has_method("apply_stun"):
				target.apply_stun(0.8)
		_:
			_deal_damage(target, damage * 1.8, outward, 120.0)


func _deal_damage(target: Node2D, amount: float, kb_dir: Vector2, kb_force: float) -> void:
	if target is EnemyBase:
		target.take_damage(amount, kb_dir, kb_force)
	elif target.has_method("take_damage"):
		target.take_damage(amount)
