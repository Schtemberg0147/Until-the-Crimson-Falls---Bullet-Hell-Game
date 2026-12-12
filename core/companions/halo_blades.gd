class_name HaloBlades
extends Node2D

const ORBIT_RADIUS: float = 95.0
const ROTATION_SPEED_DEG: float = 180.0
const HIT_COOLDOWN: float = 0.35
const DAMAGE_MULTIPLIER: float = 0.65
const KNOCKBACK_FORCE: float = 85.0

var owner_player: Node2D = null

var _blades: Array[Area2D] = []
var _blade_cooldowns: Array[Dictionary] = []


func set_blade_count(count: int, player_node: Node2D) -> void:
	owner_player = player_node
	for blade in _blades:
		if is_instance_valid(blade):
			blade.queue_free()
	_blades.clear()
	_blade_cooldowns.clear()

	if count <= 0:
		visible = false
		return

	visible = true
	for i in range(count):
		var angle: float = TAU * float(i) / float(count)
		var blade := _create_blade_node(angle)
		add_child(blade)
		_blades.append(blade)
		_blade_cooldowns.append({})


func _create_blade_node(angle: float) -> Area2D:
	var blade := Area2D.new()
	blade.collision_layer = 16 # Layer 5 player_attacks
	blade.collision_mask = 4   # Layer 3 enemies
	blade.monitorable = false
	blade.position = Vector2.from_angle(angle) * ORBIT_RADIUS
	blade.rotation = angle + PI * 0.5 # Tangent to orbit ring

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(30.0, 12.0)
	col.shape = shape
	blade.add_child(col)

	var sprite_slot := Sprite2D.new()
	sprite_slot.name = "SpriteSlot"
	blade.add_child(sprite_slot)

	var visual := Polygon2D.new()
	visual.color = Color(0.68, 0.88, 1.0, 0.9)
	visual.polygon = PackedVector2Array([
		Vector2(-14, -3.5),
		Vector2(8, -4.5),
		Vector2(18, 0),
		Vector2(8, 4.5),
		Vector2(-14, 3.5),
		Vector2(-10, 0),
	])
	blade.add_child(visual)

	var core := Polygon2D.new()
	core.color = Color(0.96, 0.92, 1.0, 1.0)
	core.polygon = PackedVector2Array([
		Vector2(-8, -1.5),
		Vector2(11, -1.5),
		Vector2(15, 0),
		Vector2(11, 1.5),
		Vector2(-8, 1.5),
	])
	blade.add_child(core)

	return blade


func _physics_process(delta: float) -> void:
	if _blades.is_empty() or not is_instance_valid(owner_player) or owner_player.get("is_dead") == true:
		return

	rotation += deg_to_rad(ROTATION_SPEED_DEG) * delta

	var base_dmg: float = float(owner_player.get("attack_damage")) if owner_player.get("attack_damage") != null else 16.0
	var dmg: float = base_dmg * DAMAGE_MULTIPLIER

	for idx in range(_blades.size()):
		var cd_map: Dictionary = _blade_cooldowns[idx]
		var expired: Array = []
		for key in cd_map.keys():
			cd_map[key] = float(cd_map[key]) - delta
			if float(cd_map[key]) <= 0.0:
				expired.append(key)
		for key in expired:
			cd_map.erase(key)

		var blade: Area2D = _blades[idx]
		if not is_instance_valid(blade):
			continue

		for body in blade.get_overlapping_bodies():
			if not is_instance_valid(body):
				continue
			var id: int = body.get_instance_id()
			if cd_map.has(id):
				continue

			cd_map[id] = HIT_COOLDOWN
			body.set_meta("last_hit_by", "companion")

			var push: Vector2 = (body.global_position - owner_player.global_position).normalized()
			if body is EnemyBase:
				body.take_damage(dmg, push, KNOCKBACK_FORCE)
			elif body.has_method("take_damage"):
				body.take_damage(dmg)

			if owner_player.has_method("apply_on_hit_buffs"):
				owner_player.apply_on_hit_buffs(body, false)
