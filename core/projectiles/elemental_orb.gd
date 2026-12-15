class_name ElementalOrb
extends Area2D

const LAYER_WORLD: int = 1 << 0
const LAYER_ENEMIES: int = 1 << 2

const COLOR_FIRE: Color = Color("#ff6b2b")
const COLOR_LIGHTNING: Color = Color("#ffe853")
const COLOR_ICE: Color = Color("#5ce1ff")
const COLOR_WIND: Color = Color("#6effb8")

const FIRE_SPLASH_RADIUS: float = 65.0
const LIGHTNING_CHAIN_RADIUS: float = 260.0

@export var element_type: String = "fire"
@export var speed: float = 540.0
@export var turn_speed: float = 9.0
@export var seek_radius: float = 650.0
@export var damage: float = 16.0
@export var direction: Vector2 = Vector2.RIGHT:
	set(value):
		direction = value.normalized() if value.length_squared() > 0.0 else Vector2.RIGHT
		rotation = direction.angle()
@export var lifetime: float = 2.2

var target_enemy: Node2D = null
var owner_player: Node2D = null

@onready var orb_visual: Polygon2D = $OrbVisual
@onready var core_visual: Polygon2D = $CoreVisual
@onready var wind_visual: Polygon2D = $WindVisual

var _time_alive: float = 0.0
var _pierce_left: int = 0
var _hit_bodies: Array[Node2D] = []
var _consumed: bool = false


func _ready() -> void:
	rotation = direction.angle()
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	orb_visual.material = mat
	core_visual.material = mat
	wind_visual.material = mat
	_configure_element()
	if not is_instance_valid(target_enemy):
		target_enemy = _find_nearest_enemy()
	body_entered.connect(_on_body_entered)


func _configure_element() -> void:
	orb_visual.visible = true
	core_visual.visible = true
	wind_visual.visible = false

	match element_type:
		"fire":
			speed = 540.0
			_pierce_left = 0
			orb_visual.color = COLOR_FIRE
			core_visual.color = Color(1.0, 0.92, 0.55, 1.0)
		"lightning":
			speed = 680.0
			_pierce_left = 0
			orb_visual.color = COLOR_LIGHTNING
			core_visual.color = Color(1.0, 1.0, 1.0, 1.0)
		"ice":
			speed = 560.0
			_pierce_left = 0
			orb_visual.color = COLOR_ICE
			core_visual.color = Color(0.92, 0.98, 1.0, 1.0)
		"wind":
			speed = 720.0
			_pierce_left = 4
			orb_visual.visible = false
			core_visual.visible = false
			wind_visual.visible = true
			wind_visual.color = COLOR_WIND
		_:
			orb_visual.color = COLOR_FIRE


func _physics_process(delta: float) -> void:
	if _consumed:
		return

	if not is_instance_valid(target_enemy) or target_enemy.is_queued_for_deletion():
		target_enemy = _find_nearest_enemy()

	if is_instance_valid(target_enemy):
		var desired_dir: Vector2 = (target_enemy.global_position - global_position).normalized()
		if desired_dir.length_squared() > 0.0:
			direction = direction.lerp(desired_dir, clampf(turn_speed * delta, 0.0, 1.0)).normalized()

	global_position += direction * speed * delta
	_time_alive += delta
	if _time_alive >= lifetime:
		_consume()


func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist_sq: float = seek_radius * seek_radius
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

	if body is CollisionObject2D and (body.collision_layer & LAYER_WORLD) != 0:
		_consume()
		return

	if body in _hit_bodies:
		return

	if body is CollisionObject2D and (body.collision_layer & LAYER_ENEMIES) != 0:
		_hit_bodies.append(body)
		_apply_element_hit(body)

		_pierce_left -= 1
		if _pierce_left < 0:
			_consume()


func _apply_element_hit(target: Node2D) -> void:
	target.set_meta("last_hit_by", "player")
	match element_type:
		"fire":
			var fire_dmg: float = damage * 1.2
			_deal_damage(target, fire_dmg, 110.0)
			if target.has_method("apply_burn"):
				target.apply_burn(20.0, 3.0)
			_trigger_fire_splash(target, fire_dmg)

		"lightning":
			_deal_damage(target, damage, 80.0)
			if target.has_method("apply_stun"):
				target.apply_stun(0.35)
			_trigger_lightning_chain(target)

		"ice":
			_deal_damage(target, damage, 90.0)
			if target.has_method("apply_frost"):
				target.apply_frost(0.65, 3.0)
			if target.has_method("apply_freeze"):
				target.apply_freeze(2.0, 0.45)

		"wind":
			_deal_damage(target, damage, 360.0)

		_:
			_deal_damage(target, damage, 100.0)


func _deal_damage(target: Node2D, amount: float, kb_force: float) -> void:
	if not is_instance_valid(target):
		return
	if target is EnemyBase:
		target.take_damage(amount, direction, kb_force)
	elif target.has_method("take_damage"):
		target.take_damage(amount)


func _trigger_fire_splash(primary_target: Node2D, splash_dmg: float) -> void:
	var burst_pos: Vector2 = primary_target.global_position
	var enemies_container: Node = get_tree().get_first_node_in_group("enemies_container")
	if enemies_container != null:
		for child in enemies_container.get_children():
			if child is Node2D and child != primary_target and is_instance_valid(child):
				if child.global_position.distance_to(burst_pos) <= FIRE_SPLASH_RADIUS:
					child.set_meta("last_hit_by", "player")
					var push: Vector2 = (child.global_position - burst_pos).normalized()
					if child is EnemyBase:
						child.take_damage(splash_dmg, push, 110.0)
					elif child.has_method("take_damage"):
						child.take_damage(splash_dmg)
					if child.has_method("apply_burn"):
						child.apply_burn(20.0, 3.0)

	# Quick expanding orange splash burst visual
	var fx_parent: Node = get_parent()
	if fx_parent != null:
		var burst := Polygon2D.new()
		burst.global_position = burst_pos
		burst.color = Color(1.0, 0.42, 0.17, 0.55)
		var pts := PackedVector2Array()
		for i in range(16):
			var a: float = TAU * float(i) / 16.0
			pts.append(Vector2.from_angle(a) * FIRE_SPLASH_RADIUS)
		burst.polygon = pts
		burst.scale = Vector2(0.25, 0.25)
		fx_parent.add_child(burst)
		var tw := burst.create_tween().set_parallel(true)
		tw.tween_property(burst, "scale", Vector2.ONE, 0.16)
		tw.tween_property(burst, "modulate:a", 0.0, 0.16)
		tw.chain().tween_callback(burst.queue_free)


func _trigger_lightning_chain(primary_target: Node2D) -> void:
	var enemies_container: Node = get_tree().get_first_node_in_group("enemies_container")
	var candidates: Array[Node2D] = []
	if enemies_container != null:
		for child in enemies_container.get_children():
			if child is Node2D and child != primary_target and is_instance_valid(child) and child.has_method("take_damage"):
				if child.global_position.distance_to(primary_target.global_position) <= LIGHTNING_CHAIN_RADIUS:
					candidates.append(child)

	candidates.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(primary_target.global_position) < b.global_position.distance_squared_to(primary_target.global_position)
	)

	var bolt_points: Array[Vector2] = [primary_target.global_position]
	var chain_dmg: float = damage * 0.75
	var hit_count: int = 0
	for enemy in candidates:
		if hit_count >= 3:
			break
		bolt_points.append(enemy.global_position)
		enemy.set_meta("last_hit_by", "player")
		if enemy is EnemyBase:
			enemy.take_damage(chain_dmg, Vector2.ZERO, 30.0)
		else:
			enemy.take_damage(chain_dmg)
		if enemy.has_method("apply_stun"):
			enemy.apply_stun(0.35)
		hit_count += 1

	var fx_parent: Node = get_parent()
	if fx_parent != null and bolt_points.size() >= 2:
		LightningBolt.spawn_arc(fx_parent, bolt_points, COLOR_LIGHTNING)


func _consume() -> void:
	if _consumed:
		return
	_consumed = true
	queue_free()
