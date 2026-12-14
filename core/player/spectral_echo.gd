class_name SpectralEcho
extends Node2D

const ECHO_POWER_RATIO: float = 0.70
const PLAYER_ARROW_SCENE: PackedScene = preload("res://core/projectiles/player_arrow.tscn")

var owner_player: Node2D = null

var _body_poly: Polygon2D
var _slash_pivot: Node2D
var _slash_area: Area2D
var _slash_col: CollisionShape2D
var _slash_vis: Polygon2D
var _swing_tween: Tween
var _hit_bodies: Array[Node2D] = []
var _current_dmg: float = 16.0
var _current_element: String = "fire"
var _bob_time: float = 0.0
var _swing_dir: int = 1


func _ready() -> void:
	z_index = 2
	_body_poly = Polygon2D.new()
	_body_poly.color = Color(0.68, 0.34, 1.0, 0.58)
	_body_poly.polygon = PackedVector2Array([
		Vector2(-12, -20), Vector2(12, -20), Vector2(14, 18), Vector2(-14, 18)
	])
	add_child(_body_poly)

	_slash_pivot = Node2D.new()
	add_child(_slash_pivot)

	_slash_area = Area2D.new()
	_slash_area.collision_layer = 16
	_slash_area.collision_mask = 4
	_slash_area.monitorable = false
	_slash_pivot.add_child(_slash_area)

	_slash_col = CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 20.0
	cap.height = 70.0
	_slash_col.shape = cap
	_slash_col.position = Vector2(36, 0)
	_slash_col.disabled = true
	_slash_area.add_child(_slash_col)

	_slash_vis = Polygon2D.new()
	_slash_vis.visible = false
	_slash_vis.color = Color(0.78, 0.45, 1.0, 0.65)
	_slash_vis.polygon = PackedVector2Array([
		Vector2(22, -30), Vector2(40, -22), Vector2(52, -10), Vector2(56, 0),
		Vector2(52, 10), Vector2(40, 22), Vector2(22, 30), Vector2(34, 14),
		Vector2(40, 0), Vector2(34, -14)
	])
	_slash_area.add_child(_slash_vis)

	_slash_area.body_entered.connect(_on_slash_body_entered)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(owner_player) or owner_player.get("is_dead") == true:
		return
	_bob_time += delta
	var target_pos: Vector2 = owner_player.global_position + Vector2(-46.0, -30.0 + sin(_bob_time * 4.2) * 6.0)
	var weight: float = 1.0 - exp(-9.0 * delta)
	global_position = global_position.lerp(target_pos, weight)


func mimic_melee(aim_angle: float, damage: float, scale_factor: float, half_deg: float, element: String) -> void:
	_hit_bodies.clear()
	_current_dmg = damage * ECHO_POWER_RATIO
	_current_element = element

	_slash_area.scale = Vector2.ONE * scale_factor
	var start_angle: float = aim_angle + deg_to_rad(half_deg * float(_swing_dir))
	var end_angle: float = aim_angle - deg_to_rad(half_deg * float(_swing_dir))
	_slash_pivot.rotation = start_angle
	_slash_vis.scale.y = -float(_swing_dir)
	_slash_vis.visible = true
	_slash_col.set_deferred("disabled", false)

	if _swing_tween and _swing_tween.is_valid():
		_swing_tween.kill()
	_swing_tween = create_tween()
	_swing_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(_slash_pivot, "rotation", end_angle, 0.16)
	_swing_tween.finished.connect(func() -> void:
		_slash_col.set_deferred("disabled", true)
		_slash_vis.visible = false
		_swing_dir *= -1
	)


func mimic_ranged(aim_dir: Vector2, weapon_data: Dictionary, base_damage: float, is_charged: bool, element: String) -> void:
	var proj_parent: Node = get_tree().get_first_node_in_group("projectiles_container")
	if proj_parent == null:
		proj_parent = get_parent()
	if proj_parent == null:
		return

	var proj := PLAYER_ARROW_SCENE.instantiate() as PlayerArrow
	if proj == null:
		return

	proj.global_position = global_position + aim_dir * 20.0
	proj.direction = aim_dir
	proj.element_type = element
	proj.is_charged = is_charged
	proj.is_spectral_wave = bool(weapon_data.get("is_spectral_wave", true))
	proj.speed = float(weapon_data.get("charged_proj_speed" if is_charged else "proj_speed", 540.0))
	proj.damage = base_damage * ECHO_POWER_RATIO * float(weapon_data.get("damage_mult", 1.0)) * (2.2 if is_charged else 0.85)
	proj.pierce_left = int(weapon_data.get("charged_pierce" if is_charged else "pierce", 2))
	proj.knockback_force = 120.0 * absf(float(weapon_data.get("knockback_mult", 1.0)))
	proj.owner_player = owner_player
	proj_parent.add_child(proj)


func _on_slash_body_entered(body: Node2D) -> void:
	if body in _hit_bodies:
		return
	_hit_bodies.append(body)
	body.set_meta("last_hit_by", "player")
	if body is EnemyBase:
		var push: Vector2 = (body.global_position - global_position).normalized()
		body.take_damage(_current_dmg, push, 110.0)
	elif body.has_method("take_damage"):
		body.take_damage(_current_dmg)
	if is_instance_valid(owner_player) and owner_player.has_method("apply_on_hit_buffs"):
		owner_player.apply_on_hit_buffs(body, false, _current_element)
