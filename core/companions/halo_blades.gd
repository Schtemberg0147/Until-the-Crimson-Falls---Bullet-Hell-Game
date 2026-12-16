class_name HaloBlades
extends Node2D

const ORBIT_RADIUS: float = 95.0
const ROTATION_SPEED_DEG: float = 180.0
const HIT_COOLDOWN: float = 0.45
const DAMAGE_MULTIPLIER: float = 0.45
const KNOCKBACK_FORCE: float = 85.0

var owner_player: Node2D = null

var _blades: Array[Area2D] = []
var _blade_cooldowns: Array[Dictionary] = []
var _expired_keys: Array = []
var _query_candidates: Array[EnemyBase] = []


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
	blade.monitoring = false
	blade.monitorable = false
	blade.position = Vector2.from_angle(angle) * ORBIT_RADIUS
	blade.rotation = angle + PI * 0.5 # Tangent to orbit ring

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(30.0, 12.0)
	col.shape = shape
	col.disabled = true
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
		_expired_keys.clear()
		for key in cd_map.keys():
			cd_map[key] = float(cd_map[key]) - delta
			if float(cd_map[key]) <= 0.0:
				_expired_keys.append(key)
		for key in _expired_keys:
			cd_map.erase(key)

	if (Engine.get_physics_frames() & 1) != 0:
		return

	var pool := PlayerProjectilePool.get_or_create(get_tree())
	if pool == null:
		return
	var orbit_r: float = ORBIT_RADIUS * scale.x + 28.0
	var hit_r: float = 24.0 * scale.x
	var hit_r_sq: float = hit_r * hit_r
	pool.query_enemies_radius(owner_player.global_position, orbit_r, _query_candidates)
	var props: Array[Node] = get_tree().get_nodes_in_group("destructible_props")
	if _query_candidates.is_empty() and props.is_empty():
		return

	var prop_hit_r_sq: float = (hit_r + 18.0) * (hit_r + 18.0)
	for idx in range(_blades.size()):
		var blade: Area2D = _blades[idx]
		if not is_instance_valid(blade):
			continue
		var cd_map: Dictionary = _blade_cooldowns[idx]
		var b_pos: Vector2 = blade.global_position
		for body in _query_candidates:
			if body == null or not is_instance_valid(body) or body._is_dead:
				continue
			var id: int = body.get_instance_id()
			if cd_map.has(id):
				continue
			if b_pos.distance_squared_to(body.global_position) > hit_r_sq:
				continue

			cd_map[id] = HIT_COOLDOWN
			body.set_meta("last_hit_by", "companion")
			body.set_meta("last_hit_proc_depth", 1)

			var push: Vector2 = (body.global_position - owner_player.global_position).normalized()
			body.take_damage(dmg, push, KNOCKBACK_FORCE)

			if owner_player.has_method("apply_on_hit_buffs"):
				owner_player.apply_on_hit_buffs(body, false)

		for prop_n in props:
			var prop := prop_n as Node2D
			if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
				continue
			if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
				continue
			var pid: int = prop.get_instance_id()
			if cd_map.has(pid):
				continue
			if b_pos.distance_squared_to(prop.global_position) > prop_hit_r_sq:
				continue
			cd_map[pid] = HIT_COOLDOWN
			if prop.has_method("take_damage"):
				prop.take_damage(dmg)
