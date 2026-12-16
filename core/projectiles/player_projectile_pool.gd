class_name PlayerProjectilePool
extends Node2D

const POOLED_SCENE: PackedScene = preload("res://core/projectiles/pooled_projectile.tscn")
const POOL_SIZE: int = 110
const HASH_CELL_SIZE: float = 96.0
const INV_HASH_CELL: float = 1.0 / 96.0

static var _instance: PlayerProjectilePool = null

var _pool: Array[PooledProjectile] = []
var _active_list: Array[PooledProjectile] = []
var _cursor: int = 0
var _hash_frame: int = -1
var _enemy_hash: Dictionary = {} # int cell_key -> Array
var _enemy_list: Array[EnemyBase] = []
var _bucket_pool: Array[Array] = []
var _bucket_pool_used: int = 0


static func get_or_create(tree: SceneTree) -> PlayerProjectilePool:
	if is_instance_valid(_instance) and _instance.is_inside_tree():
		return _instance
	if tree == null:
		return null

	var host: Node = tree.get_first_node_in_group("projectiles_container")
	if host == null:
		host = tree.current_scene
	if host == null:
		host = tree.root
	if host == null:
		return null

	_instance = PlayerProjectilePool.new()
	_instance.name = "PlayerProjectilePool"
	host.add_child(_instance)
	return _instance


func _ready() -> void:
	for i in range(POOL_SIZE):
		var proj := POOLED_SCENE.instantiate() as PooledProjectile
		if proj != null:
			proj._slot_id = i
			proj.pool_ref = self
			add_child(proj)
			_pool.append(proj)


func _physics_process(delta: float) -> void:
	if _active_list.is_empty():
		return
	ensure_enemy_hash()
	var frame: int = Engine.get_physics_frames()
	var count: int = _active_list.size()
	for i in range(count):
		var p: PooledProjectile = _active_list[i]
		if is_instance_valid(p) and p.active:
			p.step_physics(delta, frame)
	var write_idx: int = 0
	var total: int = _active_list.size()
	for i in range(total):
		var p: PooledProjectile = _active_list[i]
		if is_instance_valid(p) and p.active:
			_active_list[write_idx] = p
			write_idx += 1
	if write_idx < total:
		_active_list.resize(write_idx)


func ensure_enemy_hash() -> void:
	var frame: int = Engine.get_physics_frames()
	if _hash_frame == frame:
		return
	_hash_frame = frame
	_bucket_pool_used = 0
	_enemy_hash.clear()
	_enemy_list.clear()

	var tree := get_tree()
	if tree == null:
		return
	for n in tree.get_nodes_in_group("enemies"):
		var e := n as EnemyBase
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e._is_dead:
			continue
		_enemy_list.append(e)
		var pos: Vector2 = e.global_position
		var cx: int = int(floor(pos.x * INV_HASH_CELL))
		var cy: int = int(floor(pos.y * INV_HASH_CELL))
		var key: int = (cx << 16) ^ (cy & 0xFFFF)
		var bucket: Array
		if _enemy_hash.has(key):
			bucket = _enemy_hash[key] as Array
		else:
			if _bucket_pool_used < _bucket_pool.size():
				bucket = _bucket_pool[_bucket_pool_used]
				bucket.clear()
			else:
				bucket = []
				_bucket_pool.append(bucket)
			_bucket_pool_used += 1
			_enemy_hash[key] = bucket
		bucket.append(e)


func query_enemies_aabb(rect: Rect2, out: Array[EnemyBase]) -> void:
	ensure_enemy_hash()
	out.clear()
	var x0: int = int(floor(rect.position.x * INV_HASH_CELL))
	var y0: int = int(floor(rect.position.y * INV_HASH_CELL))
	var x1: int = int(floor(rect.end.x * INV_HASH_CELL))
	var y1: int = int(floor(rect.end.y * INV_HASH_CELL))
	for cx in range(x0, x1 + 1):
		for cy in range(y0, y1 + 1):
			var key: int = (cx << 16) ^ (cy & 0xFFFF)
			if not _enemy_hash.has(key):
				continue
			var bucket: Array = _enemy_hash[key]
			for item in bucket:
				out.append(item as EnemyBase)


func query_enemies_radius(center: Vector2, radius: float, out: Array[EnemyBase]) -> void:
	var ext := Vector2(radius, radius)
	query_enemies_aabb(Rect2(center - ext, ext * 2.0), out)


func query_nearest_enemy(origin: Vector2, max_range: float, exclude_ids: Dictionary) -> EnemyBase:
	ensure_enemy_hash()
	if _enemy_list.is_empty():
		return null
	var best: EnemyBase = null
	var best_sq: float = max_range * max_range
	if _enemy_list.size() <= 140:
		for e in _enemy_list:
			if e == null or not is_instance_valid(e) or e._is_dead:
				continue
			if exclude_ids.has(e.get_instance_id()):
				continue
			var d_sq: float = origin.distance_squared_to(e.global_position)
			if d_sq < best_sq:
				best_sq = d_sq
				best = e
		return best
	var max_cells: int = ceili(max_range * INV_HASH_CELL)
	var ocx: int = int(floor(origin.x * INV_HASH_CELL))
	var ocy: int = int(floor(origin.y * INV_HASH_CELL))

	for ring in range(max_cells + 1):
		if ring > 0:
			var min_ring_dist: float = float(ring - 1) * HASH_CELL_SIZE
			if min_ring_dist * min_ring_dist >= best_sq:
				break
		for dx in range(-ring, ring + 1):
			for dy in range(-ring, ring + 1):
				if ring > 0 and absi(dx) != ring and absi(dy) != ring:
					continue
				var key: int = ((ocx + dx) << 16) ^ ((ocy + dy) & 0xFFFF)
				if not _enemy_hash.has(key):
					continue
				var bucket: Array = _enemy_hash[key]
				for item in bucket:
					var e := item as EnemyBase
					if e == null or not is_instance_valid(e) or e._is_dead:
						continue
					if exclude_ids.has(e.get_instance_id()):
						continue
					var d_sq: float = origin.distance_squared_to(e.global_position)
					if d_sq < best_sq:
						best_sq = d_sq
						best = e
	return best


func get_pool_size() -> int:
	return _pool.size()


func get_active_count() -> int:
	return _active_list.size()


func spawn_shot(params: Dictionary) -> PooledProjectile:
	if _pool.is_empty():
		return null
	var chosen: PooledProjectile = null
	for i in range(_pool.size()):
		var idx: int = (_cursor + i) % _pool.size()
		if is_instance_valid(_pool[idx]) and not _pool[idx].active:
			chosen = _pool[idx]
			_cursor = (idx + 1) % _pool.size()
			break
	if chosen == null:
		# Prefer stealing an active secondary/proc projectile before overwriting a primary shot
		for i in range(_pool.size()):
			var idx: int = (_cursor + i) % _pool.size()
			var cand := _pool[idx]
			if is_instance_valid(cand) and cand.proc_depth >= 1:
				chosen = cand
				_cursor = (idx + 1) % _pool.size()
				break
	if chosen == null:
		chosen = _pool[_cursor]
		_cursor = (_cursor + 1) % _pool.size()
	if is_instance_valid(chosen):
		var was_active: bool = chosen.active
		chosen.activate(params)
		if not was_active:
			_active_list.append(chosen)
	return chosen


func spawn_volley(
	origin: Vector2,
	base_dir: Vector2,
	count: int,
	spread_deg: float,
	base_params: Dictionary,
	include_split_flanks: bool = false,
	echo_delay: float = 0.0
) -> Array[PooledProjectile]:
	var spawned: Array[PooledProjectile] = []
	var dir: Vector2 = base_dir.normalized() if base_dir.length_squared() > 0.0001 else Vector2.RIGHT
	var total: int = maxi(1, count)
	var step: float = spread_deg if spread_deg > 0.0 else 8.0

	var flank_params: Dictionary = base_params.duplicate() if include_split_flanks else {}
	var echo_params: Dictionary = base_params.duplicate() if (echo_delay > 0.0 and is_inside_tree()) else {}

	for i in range(total):
		var offset_deg: float = 0.0
		if total > 1:
			var span: float = step * float(total - 1)
			offset_deg = lerpf(-span * 0.5, span * 0.5, float(i) / float(total - 1))
		var shot_dir: Vector2 = dir.rotated(deg_to_rad(offset_deg))
		base_params["origin"] = origin
		base_params["position"] = origin + shot_dir * 24.0
		base_params["direction"] = shot_dir
		var proj := spawn_shot(base_params)
		if proj != null:
			spawned.append(proj)

	if include_split_flanks:
		flank_params["origin"] = origin
		flank_params["damage"] = float(flank_params.get("damage", 16.0)) * 0.70
		flank_params["proc_depth"] = maxi(1, int(flank_params.get("proc_depth", 0)))
		flank_params["can_refract"] = false
		for flank_deg in [-25.0, 25.0]:
			var f_dir: Vector2 = dir.rotated(deg_to_rad(flank_deg))
			flank_params["position"] = origin + f_dir * 24.0
			flank_params["direction"] = f_dir
			var fproj := spawn_shot(flank_params)
			if fproj != null:
				spawned.append(fproj)

	if not echo_params.is_empty():
		echo_params["damage"] = float(echo_params.get("damage", 16.0)) * 0.65
		echo_params["proc_depth"] = 1
		echo_params["can_refract"] = false
		_spawn_echo_delayed(origin, dir, total, step, echo_params, include_split_flanks, echo_delay)

	return spawned


func spawn_radial_burst(origin: Vector2, count: int, base_params: Dictionary, angle_offset: float = 0.0) -> Array[PooledProjectile]:
	var spawned: Array[PooledProjectile] = []
	var n: int = maxi(1, count)
	for i in range(n):
		var a: float = angle_offset + TAU * float(i) / float(n)
		var dir: Vector2 = Vector2.from_angle(a)
		base_params["position"] = origin + dir * 20.0
		base_params["direction"] = dir
		var proj := spawn_shot(base_params)
		if proj != null:
			spawned.append(proj)
	return spawned


func _spawn_echo_delayed(
	origin: Vector2,
	dir: Vector2,
	count: int,
	spread_deg: float,
	echo_params: Dictionary,
	flanks: bool,
	delay: float
) -> void:
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree():
		return
	var owner_p: Variant = echo_params.get("owner_player", null)
	var use_origin: Vector2 = (owner_p as Node2D).global_position if is_instance_valid(owner_p) else origin
	spawn_volley(use_origin, dir, count, spread_deg, echo_params, flanks, 0.0)
