class_name SeraphimWisp
extends Node2D

const HOMING_BOLT_SCENE: PackedScene = preload("res://core/projectiles/homing_bolt.tscn")

@export var fire_interval: float = 1.1
@export var detection_radius: float = 420.0
@export var damage_multiplier: float = 0.75
@export var follow_radius: float = 54.0
@export var follow_lerp_speed: float = 7.5
@export var orbit_speed: float = 0.85

var owner_player: Node2D = null
var slot_index: int = 0
var total_wisps: int = 1

@onready var core_visual: Polygon2D = $CoreVisual
@onready var left_wing: Polygon2D = $LeftWing
@onready var right_wing: Polygon2D = $RightWing

var _time: float = 0.0
var _fire_timer: float = 0.4


func _ready() -> void:
	_fire_timer = 0.35 + float(slot_index) * 0.2
	var wisp_sprite := get_node_or_null("SeraphimWispVisual/Sprite") as CanvasItem
	if is_instance_valid(wisp_sprite):
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		wisp_sprite.material = mat
		if is_instance_valid(core_visual):
			core_visual.visible = false
		if is_instance_valid(left_wing):
			left_wing.visible = false
		if is_instance_valid(right_wing):
			right_wing.visible = false


func _physics_process(delta: float) -> void:
	if not is_instance_valid(owner_player) or owner_player.get("is_dead") == true:
		return

	_time += delta

	# Smooth orbiting/trailing follow offset + gentle hover bob
	var slot_angle: float = _time * orbit_speed + TAU * float(slot_index) / maxf(float(total_wisps), 1.0)
	var bob_y: float = sin(_time * 4.6 + float(slot_index) * 1.9) * 6.0
	var desired_pos: Vector2 = owner_player.global_position + Vector2.from_angle(slot_angle) * follow_radius + Vector2(0.0, bob_y)
	var weight: float = 1.0 - exp(-follow_lerp_speed * delta)
	global_position = global_position.lerp(desired_pos, weight)

	# Gentle wing flutter
	var flutter: float = sin(_time * 10.0 + float(slot_index)) * 0.22
	if is_instance_valid(left_wing):
		left_wing.rotation = -0.35 + flutter
	if is_instance_valid(right_wing):
		right_wing.rotation = 0.35 - flutter

	_fire_timer -= delta
	if _fire_timer <= 0.0:
		var target: Node2D = _find_nearest_enemy()
		if target != null:
			_fire_bolt(target)
			_fire_timer = fire_interval
		else:
			_fire_timer = 0.15


func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist_sq: float = detection_radius * detection_radius
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and not node.is_queued_for_deletion():
			var d_sq: float = global_position.distance_squared_to(node.global_position)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best = node
	return best


func _fire_bolt(target: Node2D) -> void:
	var proj_parent: Node = get_tree().get_first_node_in_group("projectiles_container")
	if proj_parent == null:
		proj_parent = get_parent()
	if proj_parent == null:
		return

	var bolt := HOMING_BOLT_SCENE.instantiate() as HomingBolt
	if bolt == null:
		return

	var base_dmg: float = float(owner_player.get("attack_damage")) if owner_player.get("attack_damage") != null else 16.0
	bolt.style = "wisp"
	bolt.global_position = global_position
	bolt.direction = (target.global_position - global_position).normalized()
	bolt.target_enemy = target
	bolt.speed = 440.0
	bolt.damage = base_dmg * damage_multiplier
	bolt.owner_player = owner_player
	proj_parent.add_child(bolt)

	# Subtle firing pulse
	if is_instance_valid(core_visual):
		core_visual.scale = Vector2(1.35, 1.35)
		var tw := create_tween()
		tw.tween_property(core_visual, "scale", Vector2.ONE, 0.14)
