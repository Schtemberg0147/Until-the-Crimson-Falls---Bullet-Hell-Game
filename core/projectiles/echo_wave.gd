class_name EchoWave
extends Area2D

const LAYER_WORLD: int = 1 << 0
const LAYER_ENEMIES: int = 1 << 2

@export var speed: float = 460.0
@export var damage: float = 14.0
@export var direction: Vector2 = Vector2.RIGHT:
	set(value):
		direction = value.normalized() if value.length_squared() > 0.0 else Vector2.RIGHT
		rotation = direction.angle()
@export var knockback_force: float = 140.0
@export var lifetime: float = 0.75
@export var wave_scale: float = 1.0
@export var wave_color: Color = Color(0.75, 0.88, 1.0, 0.75)

var owner_player: Node2D = null

@onready var wave_visual: Polygon2D = $WaveVisual

var _time_alive: float = 0.0
var _hit_bodies: Array[Node2D] = []
var _consumed: bool = false


func _ready() -> void:
	rotation = direction.angle()
	scale = Vector2.ONE * wave_scale
	if is_instance_valid(wave_visual):
		wave_visual.color = wave_color
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _consumed:
		return

	global_position += direction * speed * delta
	_time_alive += delta

	var fade: float = clampf(1.0 - (_time_alive / maxf(lifetime, 0.01)), 0.0, 1.0)
	if is_instance_valid(wave_visual):
		wave_visual.modulate.a = fade

	if _time_alive >= lifetime:
		_consume()


func _on_body_entered(body: Node2D) -> void:
	if _consumed:
		return

	if body.has_method("get_prop_root"):
		body = body.get_prop_root()
		if not is_instance_valid(body):
			return

	var is_destructible: bool = body.is_in_group("destructible_props")
	if is_destructible:
		if body.has_method("is_destructible_intact") and not body.is_destructible_intact():
			return
	elif body is CollisionObject2D and (body.collision_layer & LAYER_WORLD) != 0:
		_consume()
		return

	if body in _hit_bodies:
		return

	if is_destructible or (body is CollisionObject2D and (body.collision_layer & LAYER_ENEMIES) != 0):
		_hit_bodies.append(body)
		body.set_meta("last_hit_by", "player")
		if body is EnemyBase:
			body.take_damage(damage, direction, knockback_force)
		elif body.has_method("take_damage"):
			body.take_damage(damage)

		if is_instance_valid(owner_player):
			if owner_player.has_method("apply_on_hit_buffs"):
				owner_player.apply_on_hit_buffs(body, false)
			if owner_player.has_method("add_ult_energy"):
				owner_player.add_ult_energy(2.0)


func _consume() -> void:
	if _consumed:
		return
	_consumed = true
	queue_free()
