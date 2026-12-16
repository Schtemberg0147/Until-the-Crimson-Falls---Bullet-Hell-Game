class_name TransmutationCircle
extends Node2D

const TETHER_INTERVAL: float = 0.45
const RAIN_INTERVAL: float = 0.65
const ULT_AOE_STRIKE_SCENE: PackedScene = preload("res://core/projectiles/ult_aoe_strike.tscn")
const ALCHEMY_CYCLE: Array[String] = ["alchemy_acid", "alchemy_flare", "alchemy_shrapnel", "alchemy_ward"]
const COLOR_GOLD: Color = Color("#ffd24c")
const COLOR_EMERALD: Color = Color("#4ce8b4")

var radius: float = 320.0
var duration: float = 7.5
var owner_player: Node2D = null

var _elapsed: float = 0.0
var _tether_timer: float = 0.25
var _rain_timer: float = 0.20
var _rain_idx: int = 0
var _vapor_spark_cd: float = 0.0
var _fading: bool = false

var _outer_ring: Line2D
var _inner_ring: Line2D
var _hex_a: Line2D
var _hex_b: Line2D
var _nodes_pivot: Node2D
var _node_offsets: Array[Vector2] = []
var _tether_layer: Node2D
var _circle_light: PointLight2D


func _ready() -> void:
	z_index = -2
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var fill := Polygon2D.new()
	fill.material = mat
	fill.color = Color(0.30, 0.91, 0.70, 0.08)
	fill.polygon = _circle_points(radius, 36)
	add_child(fill)

	_outer_ring = Line2D.new()
	_outer_ring.material = mat
	_outer_ring.closed = true
	_outer_ring.width = 4.0
	_outer_ring.default_color = COLOR_GOLD
	_outer_ring.points = _circle_points(radius, 40)
	add_child(_outer_ring)

	_inner_ring = Line2D.new()
	_inner_ring.material = mat
	_inner_ring.closed = true
	_inner_ring.width = 2.4
	_inner_ring.default_color = COLOR_EMERALD
	_inner_ring.points = _circle_points(radius * 0.72, 32)
	add_child(_inner_ring)

	_hex_a = Line2D.new()
	_hex_a.material = mat
	_hex_a.closed = true
	_hex_a.width = 2.2
	_hex_a.default_color = Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.75)
	_hex_a.points = _triangle_points(radius * 0.92, 0.0)
	add_child(_hex_a)

	_hex_b = Line2D.new()
	_hex_b.material = mat
	_hex_b.closed = true
	_hex_b.width = 2.2
	_hex_b.default_color = Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, 0.75)
	_hex_b.points = _triangle_points(radius * 0.92, PI / 3.0)
	add_child(_hex_b)

	_nodes_pivot = Node2D.new()
	add_child(_nodes_pivot)
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		var local_pos: Vector2 = Vector2.from_angle(a) * (radius * 0.92)
		_node_offsets.append(local_pos)
		var diamond := Polygon2D.new()
		diamond.material = mat
		diamond.color = COLOR_GOLD if i % 2 == 0 else COLOR_EMERALD
		diamond.polygon = PackedVector2Array([
			Vector2(0, -8), Vector2(8, 0), Vector2(0, 8), Vector2(-8, 0),
		])
		diamond.position = local_pos
		_nodes_pivot.add_child(diamond)

	_tether_layer = Node2D.new()
	_tether_layer.z_index = 2
	add_child(_tether_layer)

	_circle_light = PointLight2D.new()
	_circle_light.texture = SanctumDeployable.create_radial_light_texture(256)
	_circle_light.color = Color(1.0, 0.94, 0.64, 1.0)
	_circle_light.energy = 1.65
	_circle_light.texture_scale = (radius / 64.0) * 1.25
	add_child(_circle_light)


func _physics_process(delta: float) -> void:
	if _fading:
		return

	_elapsed += delta
	if _elapsed >= duration:
		begin_fade_out()
		return

	_hex_a.rotation += 0.42 * delta
	_hex_b.rotation -= 0.42 * delta
	_nodes_pivot.rotation += 0.30 * delta

	if _vapor_spark_cd > 0.0:
		_vapor_spark_cd = maxf(0.0, _vapor_spark_cd - delta)
	_vaporize_enemy_bullets()

	_tether_timer -= delta
	if _tether_timer <= 0.0:
		_tether_timer = TETHER_INTERVAL
		_pulse_tethers()

	_rain_timer -= delta
	if _rain_timer <= 0.0:
		_rain_timer = RAIN_INTERVAL
		_drop_alchemical_strike()


func _vaporize_enemy_bullets() -> void:
	var r_sq: float = radius * radius
	var spawned_spark: bool = false
	for container in get_tree().get_nodes_in_group("projectiles_container"):
		for child in container.get_children():
			if child is Projectile and not child.is_reflected and not child.is_consumed():
				if child.global_position.distance_squared_to(global_position) <= r_sq:
					var hit_pos: Vector2 = child.global_position
					child.consume()
					if not spawned_spark and _vapor_spark_cd <= 0.0:
						spawned_spark = true
						_vapor_spark_cd = 0.06
						CombatVfx.spawn_hit_sparks(get_tree(), hit_pos, Vector2.UP, COLOR_GOLD, false)


func _pulse_tethers() -> void:
	var base_dmg: float = float(owner_player.get("attack_damage")) if is_instance_valid(owner_player) and owner_player.get("attack_damage") != null else 20.0
	var tick_dmg: float = base_dmg * 0.75
	var r_sq: float = radius * radius
	var shred_until: int = Time.get_ticks_usec() + 1_500_000

	var world_anchors: Array[Vector2] = []
	for offset in _node_offsets:
		world_anchors.append(global_position + offset.rotated(_nodes_pivot.rotation))
	for dep in get_tree().get_nodes_in_group("sanctum_deployables"):
		if dep is SanctumDeployable and is_instance_valid(dep) and not dep.is_queued_for_deletion():
			if dep.owner_player == owner_player and dep.global_position.distance_squared_to(global_position) <= r_sq * 1.4:
				world_anchors.append(dep.global_position)

	var beams_drawn: int = 0
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if e.global_position.distance_squared_to(global_position) > r_sq:
			continue

		e.set_meta("last_hit_by", "player")
		e.set_meta("armor_shred_until", shred_until)
		e.set_meta("armor_shred_mult", 1.20)
		if e is EnemyBase:
			e.take_damage(tick_dmg, Vector2.ZERO, 20.0, false, true)
		elif e.has_method("take_damage"):
			e.take_damage(tick_dmg)
		if e.has_method("apply_burn"):
			e.apply_burn(14.0, 2.5)

		if beams_drawn < 6 and not world_anchors.is_empty():
			var anchor: Vector2 = _nearest_anchor(e.global_position, world_anchors)
			_spawn_tether_beam(anchor, e.global_position)
			beams_drawn += 1

	# Also damage destructible props inside the circle
	for prop_n in get_tree().get_nodes_in_group("destructible_props"):
		var prop := prop_n as Node2D
		if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
			continue
		if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
			continue
		if prop.global_position.distance_squared_to(global_position) <= r_sq and prop.has_method("take_damage"):
			prop.take_damage(tick_dmg)

	# Ambient links from circle center to active SanctumDeployables
	for dep in get_tree().get_nodes_in_group("sanctum_deployables"):
		if dep is SanctumDeployable and is_instance_valid(dep) and not dep.is_queued_for_deletion():
			if dep.owner_player == owner_player and dep.global_position.distance_squared_to(global_position) <= r_sq * 1.4:
				_spawn_tether_beam(global_position, dep.global_position, 0.55)


func _nearest_anchor(pos: Vector2, anchors: Array[Vector2]) -> Vector2:
	var best: Vector2 = anchors[0]
	var best_sq: float = pos.distance_squared_to(best)
	for i in range(1, anchors.size()):
		var d_sq: float = pos.distance_squared_to(anchors[i])
		if d_sq < best_sq:
			best_sq = d_sq
			best = anchors[i]
	return best


func _spawn_tether_beam(from_world: Vector2, to_world: Vector2, alpha: float = 0.92) -> void:
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var beam := Line2D.new()
	beam.material = mat
	beam.points = PackedVector2Array([to_local(from_world), to_local(to_world)])
	beam.width = 3.8
	beam.default_color = Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, alpha)
	_tether_layer.add_child(beam)

	var core := Line2D.new()
	core.material = mat
	core.points = beam.points
	core.width = 1.8
	core.default_color = Color(COLOR_EMERALD.r, COLOR_EMERALD.g, COLOR_EMERALD.b, alpha)
	beam.add_child(core)

	var tw := beam.create_tween()
	tw.tween_property(beam, "modulate:a", 0.0, 0.24)
	tw.tween_callback(beam.queue_free)


func _drop_alchemical_strike() -> void:
	var host: Node = get_parent()
	if host == null:
		return

	var seek_origin: Vector2 = owner_player.global_position if is_instance_valid(owner_player) else global_position
	var max_seek_sq: float = 540.0 * 540.0
	var r_sq: float = radius * radius
	var in_circle: Array[Node2D] = []
	var nearby: Array[Node2D] = []

	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if e.global_position.distance_squared_to(seek_origin) <= max_seek_sq:
			nearby.append(e)
			if e.global_position.distance_squared_to(global_position) <= r_sq:
				in_circle.append(e)

	if nearby.is_empty():
		return

	var pool_list: Array[Node2D] = in_circle if not in_circle.is_empty() else nearby
	var chosen: Node2D = pool_list[randi() % pool_list.size()]

	var strike := ULT_AOE_STRIKE_SCENE.instantiate() as UltAoeStrike
	if strike == null:
		return
	var base_dmg: float = float(owner_player.get("attack_damage")) if is_instance_valid(owner_player) and owner_player.get("attack_damage") != null else 20.0
	var aoe_mult: float = float(owner_player.get("aoe_size_multiplier")) if is_instance_valid(owner_player) and owner_player.get("aoe_size_multiplier") != null else 1.0

	strike.element_type = ALCHEMY_CYCLE[_rain_idx % ALCHEMY_CYCLE.size()]
	_rain_idx += 1
	strike.global_position = chosen.global_position
	strike.damage = base_dmg
	strike.radius = 100.0 * aoe_mult
	strike.owner_player = owner_player
	var drop_origin: Vector2 = chosen.global_position + Vector2(randf_range(-40.0, 40.0), -130.0)
	FormulaVfx.throw(host, drop_origin, chosen.global_position, strike.element_type.trim_prefix("alchemy_"), false, Callable())
	host.add_child(strike)


func begin_fade_out() -> void:
	if _fading:
		return
	_fading = true
	set_physics_process(false)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	if is_instance_valid(_circle_light):
		tw.tween_property(_circle_light, "energy", 0.0, 0.35)
	tw.chain().tween_callback(queue_free)


static func _circle_points(r: float, count: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(count):
		pts.append(Vector2.from_angle(TAU * float(i) / float(count)) * r)
	return pts


static func _triangle_points(r: float, angle_offset: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(3):
		pts.append(Vector2.from_angle(angle_offset + TAU * float(i) / 3.0) * r)
	return pts

