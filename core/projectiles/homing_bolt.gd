class_name HomingBolt
extends Area2D

const LAYER_WORLD: int = 1 << 0
const LAYER_ENEMIES: int = 1 << 2

@export var style: String = "wisp" # "wisp" or "feather"
@export var speed: float = 440.0
@export var turn_speed: float = 9.0
@export var damage: float = 12.0
@export var knockback_force: float = 80.0
@export var direction: Vector2 = Vector2.RIGHT:
	set(value):
		direction = value.normalized() if value.length_squared() > 0.0 else Vector2.RIGHT
		rotation = direction.angle()
@export var lifetime: float = 3.0
@export var reacquire_radius: float = 520.0

var target_enemy: Node2D = null
var owner_player: Node2D = null

@onready var wisp_visual: Polygon2D = $WispVisual
@onready var wisp_core: Polygon2D = $WispCore
@onready var feather_visual: Polygon2D = $FeatherVisual

var _time_alive: float = 0.0
var _consumed: bool = false


func _ready() -> void:
	rotation = direction.angle()
	_apply_style()
	body_entered.connect(_on_body_entered)


func _apply_style() -> void:
	if style == "feather":
		wisp_visual.visible = false
		wisp_core.visible = false
		feather_visual.visible = true
	else:
		wisp_visual.visible = true
		wisp_core.visible = true
		feather_visual.visible = false


func _physics_process(delta: float) -> void:
	if _consumed:
		return

	if not is_instance_valid(target_enemy) or target_enemy.is_queued_for_deletion():
		target_enemy = _find_nearest_enemy()

	if is_instance_valid(target_enemy):
		var desired_angle: float = (target_enemy.global_position - global_position).angle()
		var current_angle: float = direction.angle()
		var angle_diff: float = angle_difference(current_angle, desired_angle)
		var max_step: float = turn_speed * delta
		var new_angle: float = current_angle + clampf(angle_diff, -max_step, max_step)
		direction = Vector2.from_angle(new_angle)

	global_position += direction * speed * delta
	_time_alive += delta
	if _time_alive >= lifetime:
		_consume()


func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist_sq: float = reacquire_radius * reacquire_radius
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and not node.is_queued_for_deletion():
			var d_sq: float = global_position.distance_squared_to(node.global_position)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best = node
	return best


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

	if is_destructible or (body is CollisionObject2D and (body.collision_layer & LAYER_ENEMIES) != 0):
		body.set_meta("last_hit_by", "companion")
		if body is EnemyBase:
			body.take_damage(damage, direction, knockback_force)
		elif body.has_method("take_damage"):
			body.take_damage(damage)

		if is_instance_valid(owner_player) and owner_player.has_method("apply_on_hit_buffs"):
			owner_player.apply_on_hit_buffs(body, false)

		_consume()


func _consume() -> void:
	if _consumed:
		return
	_consumed = true
	queue_free()
