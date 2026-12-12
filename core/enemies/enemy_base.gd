class_name EnemyBase
extends CharacterBody2D

const COLOR_STUNNED: Color = Color(1.0, 0.88, 0.45, 1.0)

@export var max_hp: float = 35.0
@export var move_speed: float = 95.0
@export var contact_damage: float = 10.0
@export var xp_drop: int = 10
@export var knockback_decay: float = 650.0
@export var parry_knockback_force: float = 340.0
@export var contact_cooldown_duration: float = 0.6
@export var xp_gem_scene: PackedScene = preload("res://core/projectiles/xp_gem.tscn")

@onready var body_visual: Polygon2D = $BodyVisual
@onready var contact_area: Area2D = $ContactArea

var current_hp: float = 35.0
var target_player: Node2D = null

var _move_velocity: Vector2 = Vector2.ZERO
var _knockback_velocity: Vector2 = Vector2.ZERO
var _stun_timer: float = 0.0
var _contact_cooldown: float = 0.0
var _is_dead: bool = false
var _default_body_color: Color = Color.WHITE
var _hit_flash_tween: Tween


func _ready() -> void:
	current_hp = max_hp
	if is_instance_valid(body_visual):
		_default_body_color = body_visual.color
	_acquire_player()


func _acquire_player() -> void:
	target_player = get_tree().get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	if not is_instance_valid(target_player):
		_acquire_player()

	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)

	if _contact_cooldown > 0.0:
		_contact_cooldown = maxf(0.0, _contact_cooldown - delta)

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		velocity = _knockback_velocity
		move_and_slide()
		if _stun_timer <= 0.0 and is_instance_valid(body_visual):
			body_visual.color = _default_body_color
		return

	_update_ai(delta)
	velocity = _move_velocity + _knockback_velocity
	move_and_slide()
	_process_contact_damage()


func _update_ai(_delta: float) -> void:
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return
	var dir: Vector2 = (target_player.global_position - global_position).normalized()
	_move_velocity = dir * move_speed


func _process_contact_damage() -> void:
	if _contact_cooldown > 0.0 or not is_instance_valid(contact_area):
		return

	for body in contact_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(contact_damage, self)
			_contact_cooldown = contact_cooldown_duration
			return

	for area in contact_area.get_overlapping_areas():
		if area.name == "Hurtbox" and area.get_parent() and area.get_parent().is_in_group("player"):
			var player_node: Node = area.get_parent()
			if player_node.has_method("take_damage"):
				player_node.take_damage(contact_damage, self)
				_contact_cooldown = contact_cooldown_duration
				return


func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 120.0) -> void:
	if _is_dead or amount <= 0.0:
		return

	current_hp = maxf(0.0, current_hp - amount)
	if knockback_dir.length_squared() > 0.0:
		_knockback_velocity = knockback_dir.normalized() * knockback_force

	_flash_white()

	if current_hp <= 0.0:
		_die()


func on_parried(source_pos: Vector2, stun_duration: float = 1.0) -> void:
	if _is_dead:
		return

	var away_dir: Vector2 = global_position - source_pos
	if away_dir.length_squared() < 0.001:
		away_dir = Vector2.RIGHT
	_knockback_velocity = away_dir.normalized() * parry_knockback_force
	_move_velocity = Vector2.ZERO
	_stun_timer = maxf(_stun_timer, stun_duration)

	if _hit_flash_tween and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
	if is_instance_valid(body_visual):
		body_visual.color = COLOR_STUNNED

	_on_stunned()


func _on_stunned() -> void:
	pass


func _flash_white() -> void:
	if not is_instance_valid(body_visual):
		return
	if _hit_flash_tween and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()

	var restore_color: Color = COLOR_STUNNED if _stun_timer > 0.0 else _default_body_color
	body_visual.color = Color(1.0, 1.0, 1.0, 1.0)
	_hit_flash_tween = create_tween()
	_hit_flash_tween.tween_property(body_visual, "color", restore_color, 0.1)


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	GameState.kills += 1
	_spawn_xp_gem()
	queue_free()


func _spawn_xp_gem() -> void:
	if xp_gem_scene == null or xp_drop <= 0:
		return
	var gem := xp_gem_scene.instantiate() as XpGem
	if gem == null:
		return
	gem.global_position = global_position
	gem.xp_value = xp_drop

	var pickups_parent: Node = get_tree().get_first_node_in_group("pickups_container")
	if pickups_parent == null:
		pickups_parent = get_parent()
	if pickups_parent != null:
		pickups_parent.call_deferred("add_child", gem)
