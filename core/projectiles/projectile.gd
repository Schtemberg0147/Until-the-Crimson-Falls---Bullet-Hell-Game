class_name Projectile
extends Area2D

const LAYER_WORLD: int = 1 << 0
const LAYER_PLAYER: int = 1 << 1
const LAYER_ENEMIES: int = 1 << 2
const LAYER_ENEMY_PROJECTILES: int = 1 << 3
const LAYER_PLAYER_ATTACKS: int = 1 << 4

const COLOR_ENEMY: Color = Color(0.95, 0.12, 0.24, 1.0)
const COLOR_REFLECTED: Color = Color("#ffd95a")

@export var speed: float = 240.0
@export var damage: float = 12.0
@export var direction: Vector2 = Vector2.RIGHT:
	set(value):
		direction = value.normalized() if value.length_squared() > 0.0 else Vector2.RIGHT
		rotation = direction.angle()
@export var is_reflected: bool = false
@export var lifetime: float = 5.0

@onready var outer_visual: Polygon2D = $OuterVisual
@onready var core_visual: Polygon2D = $CoreVisual

var _time_alive: float = 0.0
var _consumed: bool = false


func _ready() -> void:
	rotation = direction.angle()
	if is_reflected:
		_apply_reflected_state()
	else:
		collision_layer = LAYER_ENEMY_PROJECTILES
		collision_mask = LAYER_WORLD | LAYER_PLAYER
		outer_visual.color = COLOR_ENEMY

	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if _consumed:
		return

	global_position += direction * speed * delta
	_time_alive += delta
	if _time_alive >= lifetime:
		consume()


func reflect(new_direction: Vector2, damage_multiplier: float = 2.5, speed_multiplier: float = 1.6) -> void:
	if is_reflected or _consumed:
		return

	is_reflected = true
	direction = new_direction if new_direction.length_squared() > 0.0 else -direction
	speed *= speed_multiplier
	damage *= damage_multiplier
	_time_alive = 0.0
	_apply_reflected_state()


func _apply_reflected_state() -> void:
	set_deferred("collision_layer", LAYER_PLAYER_ATTACKS)
	set_deferred("collision_mask", LAYER_WORLD | LAYER_ENEMIES)
	if is_instance_valid(outer_visual):
		outer_visual.color = COLOR_REFLECTED
	if is_instance_valid(core_visual):
		core_visual.color = Color(1.0, 1.0, 1.0, 1.0)


func is_consumed() -> bool:
	return _consumed


func consume() -> void:
	if _consumed:
		return
	_consumed = true
	queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _consumed:
		return

	if body is CollisionObject2D and (body.collision_layer & LAYER_WORLD) != 0:
		consume()
		return

	if not is_reflected:
		if body.has_method("receive_projectile"):
			body.receive_projectile(self)
	else:
		if body is CollisionObject2D and (body.collision_layer & LAYER_ENEMIES) != 0:
			if body is EnemyBase:
				body.take_damage(damage, direction, 180.0)
			elif body.has_method("take_damage"):
				body.take_damage(damage)
			consume()


func _on_area_entered(area: Area2D) -> void:
	if _consumed:
		return

	if (area.collision_layer & LAYER_WORLD) != 0:
		consume()
		return

	if not is_reflected:
		if area.has_method("receive_projectile"):
			area.receive_projectile(self)
		elif area.get_parent() and area.get_parent().has_method("receive_projectile"):
			area.get_parent().receive_projectile(self)
	else:
		if (area.collision_layer & LAYER_ENEMIES) != 0:
			if area.has_method("take_damage"):
				area.take_damage(damage)
			elif area.get_parent() and area.get_parent().has_method("take_damage"):
				area.get_parent().take_damage(damage)
			consume()
