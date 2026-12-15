class_name BossHazards
extends RefCounted

## Reusable UNSHADED boss attack telegraphs, floor hazards, spears, Key Orbs,
## Cross-Grid lines, and Sovereign Singularity effects for Briar Stalker,
## Censer Warden, The Hollow Lieutenant, and The Red-Eyed Architect.

const PROJECTILE_SCENE: PackedScene = preload("res://core/projectiles/projectile.tscn")
const COLOR_CRIMSON: Color = Color(1.0, 0.14, 0.28, 1.0)
const COLOR_GOLD: Color = Color("#ffd95a")
const COLOR_OBSIDIAN: Color = Color(0.58, 0.14, 0.72, 1.0)


static func _make_unshaded_mat() -> CanvasItemMaterial:
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return mat


static func _circle_points(radius: float, segments: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		pts.append(Vector2.from_angle(TAU * float(i) / float(segments)) * radius)
	return pts


static func _get_player(tree: SceneTree) -> Node2D:
	if tree == null:
		return null
	return tree.get_first_node_in_group("player") as Node2D


# =============================================================================
# 1. BRIAR STALKER — BRAMBLE SPIKE TRAIL ZONE
# =============================================================================
static func spawn_bramble_spike_zone(
	parent: Node,
	world_pos: Vector2,
	radius: float = 42.0,
	duration: float = 3.2,
	tick_damage: float = 10.0
) -> Node2D:
	if parent == null:
		return null
	var zone := Node2D.new()
	zone.name = "BrambleSpikeZone"
	zone.global_position = world_pos
	zone.z_index = -1

	var mat: CanvasItemMaterial = _make_unshaded_mat()
	var pts := PackedVector2Array()
	for i in range(12):
		var a: float = TAU * float(i) / 12.0
		var r: float = radius * (1.08 if (i % 2 == 0) else 0.72)
		pts.append(Vector2.from_angle(a) * r)

	var fill := Polygon2D.new()
	fill.material = mat
	fill.polygon = pts
	fill.color = Color(0.46, 0.08, 0.18, 0.56)
	zone.add_child(fill)

	var rim := Line2D.new()
	rim.material = mat
	rim.points = pts
	rim.closed = true
	rim.width = 2.4
	rim.default_color = Color(0.95, 0.22, 0.36, 0.88)
	zone.add_child(rim)

	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2 # Layer 2 player
	area.monitorable = false
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius * 0.88
	col.shape = shape
	area.add_child(col)
	zone.add_child(area)

	parent.add_child(zone)

	# Tick damage every 0.45s while player stands on brambles
	var ticks: int = maxi(1, int(floor(duration / 0.45)))
	var tw := zone.create_tween()
	for _i in range(ticks):
		tw.tween_callback(func() -> void:
			if not is_instance_valid(area):
				return
			for body in area.get_overlapping_bodies():
				if body.is_in_group("player") and body.has_method("take_damage"):
					body.take_damage(tick_damage, null, false)
					break
		)
		tw.tween_interval(0.45)
	tw.tween_property(zone, "modulate:a", 0.0, 0.30)
	tw.tween_callback(zone.queue_free)
	return zone


# =============================================================================
# 2. CENSER WARDEN — GRAVITY TETHER WELL (0.75s pull warning -> detonation)
# =============================================================================
static func spawn_gravity_tether_well(
	parent: Node,
	world_pos: Vector2,
	radius: float = 115.0,
	warn_duration: float = 0.75,
	pull_speed: float = 135.0,
	blast_damage: float = 18.0
) -> Node2D:
	if parent == null:
		return null
	var well := Node2D.new()
	well.name = "GravityTetherWell"
	well.global_position = world_pos
	well.z_index = 4

	var mat: CanvasItemMaterial = _make_unshaded_mat()
	var pts: PackedVector2Array = _circle_points(radius, 28)

	var fill := Polygon2D.new()
	fill.material = mat
	fill.polygon = pts
	fill.color = Color(0.75, 0.08, 0.26, 0.24)
	well.add_child(fill)

	var outer_ring := Line2D.new()
	outer_ring.material = mat
	outer_ring.points = pts
	outer_ring.closed = true
	outer_ring.width = 3.2
	outer_ring.default_color = Color(1.0, 0.20, 0.36, 0.92)
	well.add_child(outer_ring)

	var inner_ring := Line2D.new()
	inner_ring.material = mat
	inner_ring.points = pts
	inner_ring.closed = true
	inner_ring.width = 2.6
	inner_ring.default_color = Color(1.0, 0.56, 0.64, 0.95)
	well.add_child(inner_ring)

	parent.add_child(well)

	# Gentle pull ticks across warn_duration (15 steps)
	var steps: int = 15
	var step_dt: float = warn_duration / float(steps)
	var tw := well.create_tween()
	for s in range(steps):
		var frac: float = float(s + 1) / float(steps)
		tw.tween_callback(func() -> void:
			if not is_instance_valid(well):
				return
			inner_ring.scale = Vector2.ONE * lerpf(1.0, 0.16, frac)
			fill.color.a = lerpf(0.20, 0.52, frac)
			var p: Node2D = _get_player(well.get_tree())
			if is_instance_valid(p) and p.get("is_dead") != true:
				var to_center: Vector2 = well.global_position - p.global_position
				var dist: float = to_center.length()
				if dist > 10.0 and dist <= radius * 1.45:
					p.global_position += (to_center / dist) * pull_speed * step_dt
		)
		tw.tween_interval(step_dt)

	tw.tween_callback(func() -> void:
		if not is_instance_valid(well):
			return
		fill.color = Color(1.0, 0.24, 0.38, 0.80)
		outer_ring.width = 6.0
		outer_ring.default_color = Color.WHITE
		var p: Node2D = _get_player(well.get_tree())
		if is_instance_valid(p) and p.get("is_dead") != true:
			if p.global_position.distance_to(well.global_position) <= radius:
				if p.has_method("take_damage"):
					p.take_damage(blast_damage, null, false)
	)
	tw.tween_property(well, "scale", Vector2(1.18, 1.18), 0.16)
	tw.parallel().tween_property(well, "modulate:a", 0.0, 0.20)
	tw.tween_callback(well.queue_free)
	return well


# =============================================================================
# 3. HOLLOW LIEUTENANT — DELAYED MIRAGE AFTERIMAGE SLASH
# =============================================================================
static func spawn_mirage_afterimage_slash(
	parent: Node,
	world_pos: Vector2,
	slash_dir: Vector2,
	delay: float = 0.55,
	radius: float = 68.0,
	damage: float = 18.0
) -> Node2D:
	if parent == null:
		return null
	var node := Node2D.new()
	node.name = "MirageAfterimageSlash"
	node.global_position = world_pos
	node.rotation = slash_dir.angle()
	node.z_index = 5

	var mat: CanvasItemMaterial = _make_unshaded_mat()
	var crescent := PackedVector2Array([
		Vector2(-radius * 0.45, -radius * 0.85),
		Vector2(radius * 0.35, -radius * 0.55),
		Vector2(radius * 0.92, 0.0),
		Vector2(radius * 0.35, radius * 0.55),
		Vector2(-radius * 0.45, radius * 0.85),
		Vector2(radius * 0.12, 0.0),
	])

	var fill := Polygon2D.new()
	fill.material = mat
	fill.polygon = crescent
	fill.color = Color(0.95, 0.14, 0.32, 0.28)
	node.add_child(fill)

	var rim := Line2D.new()
	rim.material = mat
	rim.points = crescent
	rim.closed = true
	rim.width = 2.6
	rim.default_color = Color(1.0, 0.32, 0.46, 0.90)
	node.add_child(rim)

	parent.add_child(node)

	var tw := node.create_tween()
	tw.tween_property(fill, "color:a", 0.62, delay * 0.85)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(node):
			return
		fill.color = Color(1.0, 0.40, 0.52, 0.92)
		rim.default_color = Color.WHITE
		rim.width = 5.0
		var p: Node2D = _get_player(node.get_tree())
		if is_instance_valid(p) and p.get("is_dead") != true:
			if p.global_position.distance_to(node.global_position) <= radius:
				if p.has_method("take_damage"):
					p.take_damage(damage, null, false)
	)
	tw.tween_property(node, "scale", Vector2(1.28, 1.28), 0.14)
	tw.parallel().tween_property(node, "modulate:a", 0.0, 0.18)
	tw.tween_callback(node.queue_free)
	return node


# =============================================================================
# 4. HOLLOW LIEUTENANT PHASE 2 — ABYSSAL CAGE PERIMETER SPEAR
# =============================================================================
static func spawn_abyssal_spear(
	parent: Node,
	spawn_pos: Vector2,
	target_pos: Vector2,
	warn_duration: float = 0.65,
	speed: float = 420.0,
	damage: float = 16.0
) -> Node2D:
	if parent == null:
		return null
	var dir: Vector2 = (target_pos - spawn_pos).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT

	var holder := Node2D.new()
	holder.name = "AbyssalCageSpear"
	holder.set_meta("is_abyssal_spear", true)
	holder.global_position = spawn_pos
	holder.rotation = dir.angle()
	holder.z_index = 6

	var mat: CanvasItemMaterial = _make_unshaded_mat()
	var spear_poly := Polygon2D.new()
	spear_poly.material = mat
	spear_poly.color = Color(0.65, 0.12, 0.34, 0.96)
	spear_poly.polygon = PackedVector2Array([
		Vector2(-24, -4), Vector2(10, -6), Vector2(28, 0), Vector2(10, 6), Vector2(-24, 4)
	])
	holder.add_child(spear_poly)

	var line := Line2D.new()
	line.material = mat
	line.width = 2.4
	line.default_color = Color(1.0, 0.20, 0.36, 0.80)
	line.points = PackedVector2Array([Vector2.ZERO, Vector2(680.0, 0.0)])
	holder.add_child(line)

	parent.add_child(holder)

	var tw := holder.create_tween()
	tw.tween_property(line, "default_color:a", 1.0, warn_duration)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(holder) or not is_instance_valid(parent):
			return
		var proj := PROJECTILE_SCENE.instantiate() as Projectile
		if proj != null:
			proj.global_position = holder.global_position
			proj.direction = dir
			proj.speed = speed
			proj.damage = damage
			proj.lifetime = 3.2
			proj.scale = Vector2(1.45, 1.0)
			parent.add_child(proj)
		holder.queue_free()
	)
	return holder


# =============================================================================
# 5. RED-EYED ARCHITECT — GOLD-RIMMED PARRYABLE KEY ORB (high-dmg reflect!)
# =============================================================================
static func spawn_astrolabe_key_orb(
	parent: Node,
	world_pos: Vector2,
	dir: Vector2,
	speed: float = 215.0,
	contact_damage: float = 16.0,
	architect_node: Node2D = null
) -> Projectile:
	if parent == null or PROJECTILE_SCENE == null:
		return null
	var proj := PROJECTILE_SCENE.instantiate() as Projectile
	if proj == null:
		return null
	proj.name = "AstrolabeKeyOrb"
	proj.global_position = world_pos
	proj.direction = dir.normalized()
	proj.speed = speed
	proj.damage = contact_damage
	proj.lifetime = 5.5
	proj.scale = Vector2(1.45, 1.45)
	proj.set_meta("is_key_orb", true)

	var mat: CanvasItemMaterial = _make_unshaded_mat()
	var halo := Line2D.new()
	halo.name = "GoldKeyHalo"
	halo.material = mat
	halo.points = _circle_points(11.0, 16)
	halo.closed = true
	halo.width = 2.8
	halo.default_color = COLOR_GOLD
	proj.add_child(halo)

	var watcher := Node.new()
	watcher.name = "KeyOrbReflectWatcher"
	watcher.set_meta("boosted", false)
	proj.add_child(watcher)
	parent.add_child(proj)

	var check_tw := proj.create_tween().set_loops(180)
	check_tw.tween_interval(0.03)
	check_tw.tween_callback(func() -> void:
		if not is_instance_valid(proj) or proj.is_consumed():
			return
		if proj.is_reflected and not bool(watcher.get_meta("boosted", false)):
			watcher.set_meta("boosted", true)
			proj.damage = maxf(proj.damage, 650.0)
			proj.speed = maxf(proj.speed, 680.0)
			proj.scale = Vector2(2.1, 2.1)
			if is_instance_valid(architect_node) and architect_node.get("_is_dead") != true:
				proj.direction = (architect_node.global_position - proj.global_position).normalized()
			halo.default_color = Color.WHITE
			halo.width = 4.2
	)
	return proj


# =============================================================================
# 6. RED-EYED ARCHITECT — ECLIPSE CROSS-GRID (0.80s rune lines -> pillar blast)
# =============================================================================
static func spawn_eclipse_cross_grid(
	parent: Node,
	center: Vector2,
	diagonal: bool = false,
	warn_duration: float = 0.80,
	damage: float = 20.0
) -> Node2D:
	if parent == null:
		return null
	var grid := Node2D.new()
	grid.name = "EclipseCrossGrid"
	grid.global_position = center
	grid.z_index = 4

	var mat: CanvasItemMaterial = _make_unshaded_mat()
	var spacing: float = 165.0
	var half_len: float = 520.0
	var line_half_width: float = 24.0
	var rot: float = deg_to_rad(45.0) if diagonal else 0.0
	grid.rotation = rot

	var offsets: Array[float] = [-spacing, 0.0, spacing]
	var lines: Array[Line2D] = []

	for off in offsets:
		var h_line := Line2D.new()
		h_line.material = mat
		h_line.width = 4.0
		h_line.default_color = Color(1.0, 0.16, 0.30, 0.78)
		h_line.points = PackedVector2Array([Vector2(-half_len, off), Vector2(half_len, off)])
		grid.add_child(h_line)
		lines.append(h_line)

		var v_line := Line2D.new()
		v_line.material = mat
		v_line.width = 4.0
		v_line.default_color = Color(1.0, 0.16, 0.30, 0.78)
		v_line.points = PackedVector2Array([Vector2(off, -half_len), Vector2(off, half_len)])
		grid.add_child(v_line)
		lines.append(v_line)

	parent.add_child(grid)

	var tw := grid.create_tween()
	tw.tween_interval(warn_duration)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(grid):
			return
		for l in lines:
			if is_instance_valid(l):
				l.width = line_half_width * 2.0
				l.default_color = Color(1.0, 0.24, 0.38, 0.92)
		var p: Node2D = _get_player(grid.get_tree())
		if is_instance_valid(p) and p.get("is_dead") != true:
			var local_p: Vector2 = grid.to_local(p.global_position)
			if absf(local_p.x) <= half_len and absf(local_p.y) <= half_len:
				var hit_line: bool = false
				for off in offsets:
					if absf(local_p.x - off) <= line_half_width or absf(local_p.y - off) <= line_half_width:
						hit_line = true
						break
				if hit_line and p.has_method("take_damage"):
					p.take_damage(damage, null, false)
	)
	tw.tween_property(grid, "modulate:a", 0.0, 0.28)
	tw.tween_callback(grid.queue_free)
	return grid


# =============================================================================
# 7. RED-EYED ARCHITECT — SANCTUM HUNTER LANCE (Parryable homing crimson spear)
# =============================================================================
static func spawn_sanctum_hunter_lance(
	parent: Node,
	origin: Vector2,
	target_node: Node2D,
	warn_duration: float = 0.60,
	speed: float = 340.0,
	damage: float = 22.0,
	architect_node: Node2D = null
) -> Node2D:
	if parent == null:
		return null
	var init_dir: Vector2 = (target_node.global_position - origin).normalized() if is_instance_valid(target_node) else Vector2.RIGHT
	if init_dir.length_squared() < 0.001:
		init_dir = Vector2.RIGHT

	var telegraph := Node2D.new()
	telegraph.name = "HunterLanceTelegraph"
	telegraph.global_position = origin
	telegraph.rotation = init_dir.angle()
	telegraph.z_index = 6

	var mat: CanvasItemMaterial = _make_unshaded_mat()
	var line := Line2D.new()
	line.material = mat
	line.width = 3.5
	line.default_color = Color(1.0, 0.18, 0.32, 0.85)
	line.points = PackedVector2Array([Vector2.ZERO, Vector2(560.0, 0.0)])
	telegraph.add_child(line)
	parent.add_child(telegraph)

	var tw := telegraph.create_tween()
	tw.tween_property(line, "width", 7.0, warn_duration)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(telegraph) or not is_instance_valid(parent):
			return
		var fire_dir: Vector2 = init_dir
		if is_instance_valid(target_node):
			var d: Vector2 = target_node.global_position - telegraph.global_position
			if d.length_squared() > 1.0:
				fire_dir = d.normalized()

		var lance := PROJECTILE_SCENE.instantiate() as Projectile
		if lance != null:
			lance.name = "SanctumHunterLance"
			lance.global_position = telegraph.global_position
			lance.direction = fire_dir
			lance.speed = speed
			lance.damage = damage
			lance.lifetime = 4.2
			lance.scale = Vector2(2.2, 1.35)
			lance.set_meta("is_hunter_lance", true)

			var spear_tip := Polygon2D.new()
			spear_tip.material = mat
			spear_tip.color = Color(1.0, 0.25, 0.38, 0.96)
			spear_tip.polygon = PackedVector2Array([Vector2(-10, -4), Vector2(6, -5), Vector2(18, 0), Vector2(6, 5), Vector2(-10, 4)])
			lance.add_child(spear_tip)
			parent.add_child(lance)

			var steer_tw := lance.create_tween().set_loops(120)
			steer_tw.tween_interval(0.03)
			steer_tw.tween_callback(func() -> void:
				if not is_instance_valid(lance) or lance.is_consumed():
					return
				if lance.is_reflected:
					lance.damage = maxf(lance.damage, 850.0)
					if is_instance_valid(architect_node) and architect_node.get("_is_dead") != true:
						var back_dir: Vector2 = (architect_node.global_position - lance.global_position).normalized()
						lance.direction = lance.direction.lerp(back_dir, 0.28).normalized()
				elif is_instance_valid(target_node):
					var desired: Vector2 = (target_node.global_position - lance.global_position).normalized()
					lance.direction = lance.direction.lerp(desired, 0.08).normalized()
					if not target_node.is_in_group("player") and lance.global_position.distance_to(target_node.global_position) <= 32.0:
						if target_node.has_method("take_damage"):
							target_node.take_damage(25.0)
						elif target_node.has_method("damage_crystal"):
							target_node.damage_crystal(25.0)
						lance.consume()
			)
		telegraph.queue_free()
	)
	return telegraph


# =============================================================================
# 8. RED-EYED ARCHITECT PHASE 2 — SOVEREIGN SINGULARITY PULL RING
# =============================================================================
static func spawn_sovereign_singularity(
	parent: Node,
	center: Vector2,
	radius: float = 240.0,
	warn_duration: float = 1.0,
	pull_speed: float = 165.0,
	on_detonate: Callable = Callable()
) -> Node2D:
	if parent == null:
		return null
	var node := Node2D.new()
	node.name = "SovereignSingularity"
	node.global_position = center
	node.z_index = 4

	var mat: CanvasItemMaterial = _make_unshaded_mat()
	var hex_pts: PackedVector2Array = _circle_points(radius, 6)

	var fill := Polygon2D.new()
	fill.material = mat
	fill.polygon = hex_pts
	fill.color = Color(0.55, 0.05, 0.22, 0.24)
	node.add_child(fill)

	var rim := Line2D.new()
	rim.material = mat
	rim.points = hex_pts
	rim.closed = true
	rim.width = 4.2
	rim.default_color = Color(1.0, 0.18, 0.34, 0.94)
	node.add_child(rim)

	var inner := Line2D.new()
	inner.material = mat
	inner.points = hex_pts
	inner.closed = true
	inner.width = 3.0
	inner.default_color = COLOR_GOLD
	node.add_child(inner)

	parent.add_child(node)

	var steps: int = 20
	var dt: float = warn_duration / float(steps)
	var tw := node.create_tween()
	for s in range(steps):
		var frac: float = float(s + 1) / float(steps)
		tw.tween_callback(func() -> void:
			if not is_instance_valid(node):
				return
			inner.scale = Vector2.ONE * lerpf(1.05, 0.14, frac)
			inner.rotation += 0.12
			rim.rotation -= 0.05
			var p: Node2D = _get_player(node.get_tree())
			if is_instance_valid(p) and p.get("is_dead") != true:
				var to_c: Vector2 = node.global_position - p.global_position
				var dist: float = to_c.length()
				if dist > 18.0 and dist <= radius * 1.65:
					p.global_position += (to_c / dist) * pull_speed * dt
		)
		tw.tween_interval(dt)

	tw.tween_callback(func() -> void:
		if is_instance_valid(node):
			fill.color = Color(1.0, 0.28, 0.42, 0.72)
			rim.default_color = Color.WHITE
		if on_detonate.is_valid():
			on_detonate.call()
	)
	tw.tween_property(node, "scale", Vector2(1.35, 1.35), 0.22)
	tw.parallel().tween_property(node, "modulate:a", 0.0, 0.25)
	tw.tween_callback(node.queue_free)
	return node
