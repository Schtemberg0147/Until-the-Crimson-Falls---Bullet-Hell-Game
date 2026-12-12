class_name BossChest
extends Area2D

@export var bonus_levels: int = 2
@export var magnet_delay: float = 0.45
@export var magnet_speed: float = 340.0

var _elapsed: float = 0.0
var _collected: bool = false
var _target_player: Node2D = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_target_player = get_tree().get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	if _collected:
		return

	_elapsed += delta
	if not is_instance_valid(_target_player):
		_target_player = get_tree().get_first_node_in_group("player") as Node2D
		return

	if _elapsed >= magnet_delay:
		var to_player: Vector2 = _target_player.global_position - global_position
		var dist: float = to_player.length()
		if dist <= 22.0:
			_collect(_target_player)
			return
		global_position += (to_player / dist) * magnet_speed * delta


func start_magnet(target_player: Node2D) -> void:
	_target_player = target_player
	_elapsed = maxf(_elapsed, magnet_delay)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_collect(body)


func _on_area_entered(area: Area2D) -> void:
	if area.name == "Hurtbox" and area.get_parent() and area.get_parent().is_in_group("player"):
		_collect(area.get_parent())


func _collect(player_node: Node) -> void:
	if _collected:
		return
	_collected = true
	if player_node.has_method("full_heal"):
		player_node.full_heal()
	if player_node.has_method("grant_free_level_ups"):
		player_node.grant_free_level_ups(bonus_levels)
	print("[BossChest] Collected! Full Heal + %d Free Level-Ups!" % bonus_levels)
	queue_free()
