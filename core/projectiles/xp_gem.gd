class_name XpGem
extends Area2D

@export var xp_value: int = 10
@export var magnet_speed: float = 360.0
@export var magnet_acceleration: float = 950.0

var _magnet_target: Node2D = null
var _current_speed: float = 0.0
var _collected: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if _collected or not is_instance_valid(_magnet_target):
		return

	var to_player: Vector2 = _magnet_target.global_position - global_position
	var dist: float = to_player.length()
	if dist <= 16.0:
		_collect(_magnet_target)
		return

	_current_speed = move_toward(_current_speed, magnet_speed, magnet_acceleration * delta)
	global_position += (to_player / dist) * _current_speed * delta


func start_magnet(target_player: Node2D) -> void:
	if _collected or _magnet_target != null:
		return
	_magnet_target = target_player
	_current_speed = 110.0


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if body.has_method("gain_xp"):
		_collect(body)


func _on_area_entered(area: Area2D) -> void:
	if _collected:
		return
	if area.name == "Hurtbox" and area.get_parent() and area.get_parent().has_method("gain_xp"):
		_collect(area.get_parent())


func _collect(player_node: Node) -> void:
	if _collected:
		return
	_collected = true
	if player_node.has_method("gain_xp"):
		player_node.gain_xp(xp_value)
	queue_free()
