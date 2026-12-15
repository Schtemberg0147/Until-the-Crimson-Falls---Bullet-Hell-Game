class_name PlayerProjectilePool
extends Node2D

const POOLED_SCENE: PackedScene = preload("res://core/projectiles/pooled_projectile.tscn")
const POOL_SIZE: int = 210

static var _instance: PlayerProjectilePool = null

var _pool: Array[PooledProjectile] = []
var _cursor: int = 0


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
	for _i in range(POOL_SIZE):
		var proj := POOLED_SCENE.instantiate() as PooledProjectile
		if proj != null:
			proj.pool_ref = self
			add_child(proj)
			_pool.append(proj)


func get_pool_size() -> int:
	return _pool.size()


func get_active_count() -> int:
	var n: int = 0
	for p in _pool:
		if is_instance_valid(p) and p.active:
			n += 1
	return n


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
		chosen = _pool[_cursor]
		_cursor = (_cursor + 1) % _pool.size()
	if is_instance_valid(chosen):
		chosen.activate(params)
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

	for i in range(total):
		var offset_deg: float = 0.0
		if total > 1:
			var span: float = step * float(total - 1)
			offset_deg = lerpf(-span * 0.5, span * 0.5, float(i) / float(total - 1))
		var shot_dir: Vector2 = dir.rotated(deg_to_rad(offset_deg))
		var p: Dictionary = base_params.duplicate()
		p["origin"] = origin
		p["position"] = origin + shot_dir * 24.0
		p["direction"] = shot_dir
		var proj := spawn_shot(p)
		if proj != null:
			spawned.append(proj)

	if include_split_flanks:
		for flank_deg in [-25.0, 25.0]:
			var f_dir: Vector2 = dir.rotated(deg_to_rad(flank_deg))
			var fp: Dictionary = base_params.duplicate()
			fp["origin"] = origin
			fp["position"] = origin + f_dir * 24.0
			fp["direction"] = f_dir
			var fproj := spawn_shot(fp)
			if fproj != null:
				spawned.append(fproj)

	if echo_delay > 0.0 and is_inside_tree():
		var echo_params: Dictionary = base_params.duplicate()
		echo_params["damage"] = float(base_params.get("damage", 16.0)) * 0.85
		_spawn_echo_delayed(origin, dir, total, step, echo_params, include_split_flanks, echo_delay)

	return spawned


func spawn_radial_burst(origin: Vector2, count: int, base_params: Dictionary, angle_offset: float = 0.0) -> Array[PooledProjectile]:
	var spawned: Array[PooledProjectile] = []
	var n: int = maxi(1, count)
	for i in range(n):
		var a: float = angle_offset + TAU * float(i) / float(n)
		var dir: Vector2 = Vector2.from_angle(a)
		var p: Dictionary = base_params.duplicate()
		p["position"] = origin + dir * 20.0
		p["direction"] = dir
		var proj := spawn_shot(p)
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
