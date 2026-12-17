extends Node2D

const BLOCKING_CRYSTAL_SCENE: PackedScene = preload("res://terrain/props/blocking_crystal.tscn")
const HEALING_CRYSTAL_SCENE: PackedScene = preload("res://terrain/props/healing_crystal.tscn")

const ARENA_HALF_SIZE: float = 1200.0
const WALL_MARGIN: float = 220.0
const CENTER_CLEAR_RADIUS: float = 280.0
const BLOCKING_MIN_SPACING: float = 240.0
const HEALING_MIN_SPACING: float = 420.0

# Keep throne dais & crimson velvet runner completely clear of spawned crystals
const THRONE_RUNNER_CLEAR_RECT: Rect2 = Rect2(-240.0, -1200.0, 480.0, 720.0)

@export var map_seed: int = 0
@export_range(16, 22) var blocking_crystal_min: int = 16
@export_range(16, 22) var blocking_crystal_max: int = 22
@export_range(5, 6) var healing_crystal_min: int = 5
@export_range(5, 6) var healing_crystal_max: int = 6

@onready var props_y_sort: Node2D = $PropsYSort

var _rng := RandomNumberGenerator.new()


static func _is_low_power_platform() -> bool:
	return OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


func _ready() -> void:
	if _is_low_power_platform():
		var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
		if world_env != null and world_env.environment != null:
			var env_copy := world_env.environment.duplicate() as Environment
			env_copy.glow_enabled = false
			world_env.environment = env_copy
		_bake_static_arena_floor()
	generate_arena()


func _bake_static_arena_floor() -> void:
	var floor_rect := get_node_or_null("ArenaFloor") as ColorRect
	if floor_rect == null or floor_rect.material == null:
		return
	# Bake the static procedural obsidian flagstone shader once into a 1024x1024 GPU texture so
	# WebGL 2 / mobile GLES3 never re-runs ~20 noise hashes per pixel across every light pass.
	var bake_size: int = 1024
	var vp := SubViewport.new()
	vp.name = "ArenaFloorBakeViewport"
	vp.size = Vector2i(bake_size, bake_size)
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE

	var src := ColorRect.new()
	src.position = Vector2.ZERO
	src.size = Vector2(bake_size, bake_size)
	src.material = floor_rect.material
	vp.add_child(src)
	add_child(vp)

	var baked_sprite := Sprite2D.new()
	baked_sprite.name = "ArenaFloorBaked"
	baked_sprite.z_index = floor_rect.z_index
	baked_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	baked_sprite.texture = vp.get_texture()
	baked_sprite.position = Vector2.ZERO
	var scale_factor: float = (ARENA_HALF_SIZE * 2.0) / float(bake_size)
	baked_sprite.scale = Vector2(scale_factor, scale_factor)
	add_child(baked_sprite)

	floor_rect.visible = false


func generate_arena() -> void:
	if not is_instance_valid(props_y_sort):
		return

	for child in props_y_sort.get_children():
		props_y_sort.remove_child(child)
		child.queue_free()

	if map_seed != 0:
		_rng.seed = map_seed
	else:
		_rng.randomize()

	var all_positions: Array[Vector2] = []
	var healing_positions: Array[Vector2] = _spawn_healing_crystals(all_positions)
	for hp in healing_positions:
		all_positions.append(hp)

	_spawn_blocking_crystals(all_positions)


func _spawn_healing_crystals(existing_positions: Array[Vector2]) -> Array[Vector2]:
	var target_count: int = _rng.randi_range(
		mini(healing_crystal_min, healing_crystal_max),
		maxi(healing_crystal_min, healing_crystal_max)
	)
	var placed: Array[Vector2] = []

	# Distribute evenly across the 4 quadrants first, then opposite quadrants for extras
	var quadrant_signs: Array[Vector2] = [
		Vector2(-1.0, -1.0), # NW
		Vector2(1.0, -1.0),  # NE
		Vector2(-1.0, 1.0),  # SW
		Vector2(1.0, 1.0),   # SE
	]
	_shuffle_vec2_array(quadrant_signs)

	var max_bound: float = ARENA_HALF_SIZE - WALL_MARGIN

	for i in range(target_count):
		var q_sign: Vector2 = quadrant_signs[i % quadrant_signs.size()]
		var candidate: Vector2 = Vector2.ZERO
		var found: bool = false

		for _attempt in range(180):
			var px: float = q_sign.x * _rng.randf_range(180.0, max_bound)
			var py: float = q_sign.y * _rng.randf_range(180.0, max_bound)
			var pt := Vector2(px, py)
			if not _is_point_in_playable_bounds(pt):
				continue
			if not _has_min_distance(pt, placed, HEALING_MIN_SPACING):
				continue
			if not _has_min_distance(pt, existing_positions, BLOCKING_MIN_SPACING):
				continue
			candidate = pt
			found = true
			break

		# Fallback global search if quadrant was tightly constrained
		if not found:
			candidate = _find_fallback_position(placed, existing_positions, HEALING_MIN_SPACING, BLOCKING_MIN_SPACING)
			found = candidate != Vector2.INF

		if found:
			placed.append(candidate)
			var crystal := HEALING_CRYSTAL_SCENE.instantiate()
			crystal.position = candidate
			props_y_sort.add_child(crystal)

	return placed


func _spawn_blocking_crystals(existing_positions: Array[Vector2]) -> void:
	var target_count: int = _rng.randi_range(
		mini(blocking_crystal_min, blocking_crystal_max),
		maxi(blocking_crystal_min, blocking_crystal_max)
	)
	var max_bound: float = ARENA_HALF_SIZE - WALL_MARGIN
	var placed: Array[Vector2] = existing_positions.duplicate()

	# Balanced mix guaranteeing all 3 variants appear in every run
	var variant_bag: Array[int] = []
	for i in range(target_count):
		if i < 6:
			variant_bag.append(0) # SMALL_SHARD
		elif i < 13:
			variant_bag.append(1) # MEDIUM_TWIN
		else:
			variant_bag.append(2) # LARGE_CLUSTER
	_shuffle_int_array(variant_bag)

	var spawned_count: int = 0
	for idx in range(target_count):
		var chosen_pos: Vector2 = Vector2.ZERO
		var found: bool = false

		for _attempt in range(260):
			var pt := Vector2(
				_rng.randf_range(-max_bound, max_bound),
				_rng.randf_range(-max_bound, max_bound)
			)
			if not _is_point_in_playable_bounds(pt):
				continue
			if not _has_min_distance(pt, placed, BLOCKING_MIN_SPACING):
				continue
			chosen_pos = pt
			found = true
			break

		if not found:
			chosen_pos = _find_fallback_position(placed, [], BLOCKING_MIN_SPACING, 0.0)
			found = chosen_pos != Vector2.INF

		if found:
			placed.append(chosen_pos)
			var crystal := BLOCKING_CRYSTAL_SCENE.instantiate()
			crystal.position = chosen_pos
			var variant_idx: int = variant_bag[idx]
			var seed_val: int = _rng.randi()
			if crystal.has_method("configure"):
				crystal.configure(variant_idx, seed_val)
			props_y_sort.add_child(crystal)
			spawned_count += 1


func _find_fallback_position(primary_others: Array[Vector2], secondary_others: Array[Vector2], primary_min: float, secondary_min: float) -> Vector2:
	var max_bound: float = ARENA_HALF_SIZE - WALL_MARGIN
	var candidates: Array[Vector2] = []
	var step: float = 80.0
	var y: float = -max_bound
	while y <= max_bound:
		var x: float = -max_bound
		while x <= max_bound:
			var pt := Vector2(
				clampf(x + _rng.randf_range(-24.0, 24.0), -max_bound, max_bound),
				clampf(y + _rng.randf_range(-24.0, 24.0), -max_bound, max_bound)
			)
			if _is_point_in_playable_bounds(pt):
				candidates.append(pt)
			x += step
		y += step
	_shuffle_vec2_array(candidates)
	for pt in candidates:
		if not _has_min_distance(pt, primary_others, primary_min):
			continue
		if secondary_min > 0.0 and not _has_min_distance(pt, secondary_others, secondary_min):
			continue
		return pt
	return Vector2.INF


func _is_point_in_playable_bounds(pt: Vector2) -> bool:
	var max_bound: float = ARENA_HALF_SIZE - WALL_MARGIN
	if absf(pt.x) > max_bound or absf(pt.y) > max_bound:
		return false
	if pt.length() < CENTER_CLEAR_RADIUS:
		return false
	if THRONE_RUNNER_CLEAR_RECT.has_point(pt):
		return false
	return true


func _has_min_distance(pt: Vector2, others: Array[Vector2], min_dist: float) -> bool:
	var min_dist_sq: float = min_dist * min_dist
	for other in others:
		if pt.distance_squared_to(other) < min_dist_sq:
			return false
	return true


func _shuffle_vec2_array(arr: Array[Vector2]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2 = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _shuffle_int_array(arr: Array[int]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: int = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
