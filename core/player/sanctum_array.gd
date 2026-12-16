class_name SanctumArray
extends Node2D

const TETHER_WIDTH_CHECK: float = 22.0
const TETHER_TICK_COOLDOWN: float = 0.35

var owner_player: Node2D = null

var _tether_container: Node2D
var _polygon_fill: Polygon2D
var _perimeter_light: PointLight2D
var _enemy_cooldowns: Dictionary = {}
var _outer_lines: Array[Line2D] = []
var _inner_lines: Array[Line2D] = []
var _last_points: PackedVector2Array = PackedVector2Array()
var _line_mat: CanvasItemMaterial = null


func _ready() -> void:
	z_index = -1
	_polygon_fill = Polygon2D.new()
	_polygon_fill.color = Color(0.85, 0.95, 0.48, 0.12)
	add_child(_polygon_fill)

	_tether_container = Node2D.new()
	add_child(_tether_container)

	_line_mat = CanvasItemMaterial.new()
	_line_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_perimeter_light = PointLight2D.new()
	_perimeter_light.texture = SanctumDeployable.create_radial_light_texture(256)
	_perimeter_light.color = Color(1.0, 0.94, 0.62, 1.0)
	_perimeter_light.energy = 1.25
	_perimeter_light.enabled = false
	add_child(_perimeter_light)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(owner_player) or owner_player.get("is_dead") == true:
		_clear_visuals()
		return

	# Decay per-enemy tether burn cooldowns
	var expired: Array = []
	for k in _enemy_cooldowns.keys():
		_enemy_cooldowns[k] = float(_enemy_cooldowns[k]) - delta
		if float(_enemy_cooldowns[k]) <= 0.0:
			expired.append(k)
	for k in expired:
		_enemy_cooldowns.erase(k)

	var points: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group("sanctum_deployables"):
		if node is SanctumDeployable and is_instance_valid(node) and node.owner_player == owner_player:
			points.append(node.global_position)

	if points.size() < 2:
		_clear_visuals()
		return

	# Sort points clockwise around centroid so 3+ nodes form a clean non-crossing polygon
	var centroid: Vector2 = Vector2.ZERO
	for pt in points:
		centroid += pt
	centroid /= float(points.size())

	if points.size() >= 3:
		points.sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return (a - centroid).angle() < (b - centroid).angle()
		)

	_rebuild_tethers(points, centroid)
	_process_tether_burns(points)

	if points.size() >= 3:
		var poly := PackedVector2Array(points)
		_erase_bullets_in_polygon(poly)


func _clear_visuals() -> void:
	for line in _outer_lines:
		if is_instance_valid(line):
			line.visible = false
	for inner in _inner_lines:
		if is_instance_valid(inner):
			inner.visible = false
	_last_points = PackedVector2Array()
	_polygon_fill.polygon = PackedVector2Array()
	_perimeter_light.enabled = false


func _rebuild_tethers(points: Array[Vector2], centroid: Vector2) -> void:
	var changed: bool = _last_points.size() != points.size()
	if not changed:
		for i in range(points.size()):
			if _last_points[i].distance_squared_to(points[i]) > 0.25:
				changed = true
				break
	if not changed:
		return

	_last_points = PackedVector2Array(points)
	var edge_count: int = points.size() if points.size() >= 3 else points.size() - 1
	while _outer_lines.size() < edge_count:
		var line := Line2D.new()
		line.material = _line_mat
		line.width = 4.5
		line.default_color = Color(0.95, 0.90, 0.38, 0.88)
		_tether_container.add_child(line)
		_outer_lines.append(line)

		var inner := Line2D.new()
		inner.material = _line_mat
		inner.width = 2.0
		inner.default_color = Color(0.45, 1.0, 0.72, 0.95)
		_tether_container.add_child(inner)
		_inner_lines.append(inner)

	for i in range(_outer_lines.size()):
		var active_edge: bool = i < edge_count
		_outer_lines[i].visible = active_edge
		_inner_lines[i].visible = active_edge
		if active_edge:
			var a: Vector2 = points[i]
			var b: Vector2 = points[(i + 1) % points.size()]
			var seg_pts := PackedVector2Array([to_local(a), to_local(b)])
			_outer_lines[i].points = seg_pts
			_inner_lines[i].points = seg_pts

	if points.size() >= 3:
		var local_poly := PackedVector2Array()
		var max_dist: float = 80.0
		for pt in points:
			local_poly.append(to_local(pt))
			max_dist = maxf(max_dist, pt.distance_to(centroid))
		_polygon_fill.polygon = local_poly
		_perimeter_light.enabled = true
		_perimeter_light.global_position = centroid
		_perimeter_light.texture_scale = maxf(1.5, (max_dist / 90.0) * 1.4)
	else:
		_polygon_fill.polygon = PackedVector2Array()
		_perimeter_light.enabled = true
		_perimeter_light.global_position = centroid
		_perimeter_light.texture_scale = 1.6


func _process_tether_burns(points: Array[Vector2]) -> void:
	var base_dmg: float = float(owner_player.get("attack_damage")) if owner_player.get("attack_damage") != null else 20.0
	var tick_dmg: float = base_dmg * 0.75
	var edge_count: int = points.size() if points.size() >= 3 else points.size() - 1

	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node2D) or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var eid: int = node.get_instance_id()
		if _enemy_cooldowns.has(eid):
			continue

		var pos: Vector2 = node.global_position
		var hit_tether: bool = false
		for i in range(edge_count):
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(pos, points[i], points[(i + 1) % points.size()])
			if pos.distance_to(closest) <= TETHER_WIDTH_CHECK:
				hit_tether = true
				break

		if hit_tether:
			_enemy_cooldowns[eid] = TETHER_TICK_COOLDOWN
			node.set_meta("last_hit_by", "player")
			if node is EnemyBase:
				node.take_damage(tick_dmg, Vector2.ZERO, 30.0)
			elif node.has_method("take_damage"):
				node.take_damage(tick_dmg)
			if node.has_method("apply_burn"):
				node.apply_burn(18.0, 3.0)

	for prop_n in get_tree().get_nodes_in_group("destructible_props"):
		var prop := prop_n as Node2D
		if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
			continue
		if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
			continue
		var pid: int = prop.get_instance_id()
		if _enemy_cooldowns.has(pid):
			continue
		var ppos: Vector2 = prop.global_position
		var hit_prop: bool = false
		for i in range(edge_count):
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(ppos, points[i], points[(i + 1) % points.size()])
			if ppos.distance_to(closest) <= TETHER_WIDTH_CHECK + 16.0:
				hit_prop = true
				break
		if hit_prop and prop.has_method("take_damage"):
			_enemy_cooldowns[pid] = TETHER_TICK_COOLDOWN
			prop.take_damage(tick_dmg)


func _erase_bullets_in_polygon(poly: PackedVector2Array) -> void:
	var proj_container: Node = get_tree().get_first_node_in_group("projectiles_container")
	if proj_container == null:
		return
	for child in proj_container.get_children():
		if child is Projectile and not child.is_reflected and not child.is_consumed():
			if Geometry2D.is_point_in_polygon(child.global_position, poly):
				child.consume()
