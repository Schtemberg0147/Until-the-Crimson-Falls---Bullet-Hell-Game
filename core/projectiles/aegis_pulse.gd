class_name AegisPulse
extends Area2D

@export var max_radius: float = 140.0
@export var duration: float = 0.28
@export var delete_projectiles: bool = true
@export var stun_duration: float = 1.0
@export var damage: float = 0.0
@export var knockback_force: float = 220.0
@export var ring_color: Color = Color(0.95, 0.78, 0.35, 0.9)

var owner_player: Node2D = null

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var ring_line: Line2D = $RingLine
@onready var ring_fill: Polygon2D = $RingFill

var _elapsed: float = 0.0
var _hit_enemies: Array[Node2D] = []
var _circle_shape: CircleShape2D


func _ready() -> void:
	# Duplicate CircleShape2D so concurrent pulses never share a mutated radius
	_circle_shape = CircleShape2D.new()
	_circle_shape.radius = 16.0
	collision_shape.shape = _circle_shape

	ring_line.default_color = ring_color
	ring_fill.color = Color(ring_color.r, ring_color.g, ring_color.b, 0.22)

	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	_update_visual_radius(16.0, 1.0)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(duration, 0.01), 0.0, 1.0)
	var eased_t: float = 1.0 - pow(1.0 - t, 2.0)
	var current_radius: float = lerpf(16.0, max_radius, eased_t)
	_circle_shape.radius = current_radius
	_update_visual_radius(current_radius, 1.0 - t)

	if t >= 1.0:
		queue_free()


func _update_visual_radius(radius: float, alpha: float) -> void:
	var scale_factor: float = radius / 42.0
	ring_line.scale = Vector2.ONE * scale_factor
	ring_fill.scale = Vector2.ONE * scale_factor
	ring_line.modulate.a = alpha
	ring_fill.modulate.a = alpha


func _on_area_entered(area: Area2D) -> void:
	if not delete_projectiles:
		return
	if area is Projectile and not area.is_reflected:
		area.consume()


func _on_body_entered(body: Node2D) -> void:
	if body in _hit_enemies:
		return
	if body.has_method("on_parried") or body.has_method("take_damage"):
		_hit_enemies.append(body)
		if body.has_method("on_parried"):
			body.on_parried(global_position, stun_duration)
		if damage > 0.0:
			if body is EnemyBase:
				var away: Vector2 = (body.global_position - global_position).normalized()
				body.take_damage(damage, away, knockback_force)
			elif body.has_method("take_damage"):
				body.take_damage(damage)
			if is_instance_valid(owner_player):
				if owner_player.has_method("apply_on_hit_buffs"):
					owner_player.apply_on_hit_buffs(body, false)
				if owner_player.has_method("add_ult_energy"):
					owner_player.add_ult_energy(2.0)
