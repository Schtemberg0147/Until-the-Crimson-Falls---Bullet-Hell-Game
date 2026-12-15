class_name CombatVfx
extends RefCounted

const HIT_SPARKS_SCENE: PackedScene = preload("res://core/vfx/hit_sparks.tscn")
const DEATH_BURST_SCENE: PackedScene = preload("res://core/vfx/death_burst.tscn")

const SPARK_POOL_SIZE: int = 24
const DEATH_POOL_SIZE: int = 16
const NUMBER_POOL_SIZE: int = 32

static var _pool_root: Node2D = null
static var _sparks_pool: Array[HitSparks] = []
static var _death_pool: Array[DeathBurst] = []
static var _number_pool: Array[DamageNumber] = []
static var _spark_cursor: int = 0
static var _death_cursor: int = 0
static var _number_cursor: int = 0


static func _ensure_pools(tree: SceneTree) -> Node2D:
	if is_instance_valid(_pool_root) and _pool_root.is_inside_tree():
		return _pool_root

	_sparks_pool.clear()
	_death_pool.clear()
	_number_pool.clear()
	_spark_cursor = 0
	_death_cursor = 0
	_number_cursor = 0

	var host: Node = tree.get_first_node_in_group("projectiles_container")
	if host == null:
		host = tree.current_scene
	if host == null:
		host = tree.root
	if host == null:
		return null

	_pool_root = Node2D.new()
	_pool_root.name = "CombatVfxPool"
	host.add_child(_pool_root)

	for _i in range(SPARK_POOL_SIZE):
		var sp := HIT_SPARKS_SCENE.instantiate() as HitSparks
		if sp != null:
			_pool_root.add_child(sp)
			_sparks_pool.append(sp)

	for _i in range(DEATH_POOL_SIZE):
		var db := DEATH_BURST_SCENE.instantiate() as DeathBurst
		if db != null:
			_pool_root.add_child(db)
			_death_pool.append(db)

	for _i in range(NUMBER_POOL_SIZE):
		var num := DamageNumber.new()
		_pool_root.add_child(num)
		_number_pool.append(num)

	return _pool_root


static func spawn_hit_sparks(tree: SceneTree, world_pos: Vector2, hit_dir: Vector2, tint: Color = Color(1.0, 0.92, 0.72, 1.0), is_crit: bool = false) -> void:
	if tree == null or _ensure_pools(tree) == null or _sparks_pool.is_empty():
		return
	var chosen: HitSparks = null
	for i in range(_sparks_pool.size()):
		var idx: int = (_spark_cursor + i) % _sparks_pool.size()
		if is_instance_valid(_sparks_pool[idx]) and _sparks_pool[idx].is_available():
			chosen = _sparks_pool[idx]
			_spark_cursor = (idx + 1) % _sparks_pool.size()
			break
	if chosen == null:
		chosen = _sparks_pool[_spark_cursor]
		_spark_cursor = (_spark_cursor + 1) % _sparks_pool.size()
	if is_instance_valid(chosen):
		chosen.trigger(world_pos, hit_dir, tint, is_crit)


static func spawn_death_burst(tree: SceneTree, world_pos: Vector2, hit_dir: Vector2, tint: Color = Color(0.85, 0.22, 0.42, 1.0), is_boss: bool = false) -> void:
	if tree == null or _ensure_pools(tree) == null or _death_pool.is_empty():
		return
	var chosen: DeathBurst = null
	for i in range(_death_pool.size()):
		var idx: int = (_death_cursor + i) % _death_pool.size()
		if is_instance_valid(_death_pool[idx]) and _death_pool[idx].is_available():
			chosen = _death_pool[idx]
			_death_cursor = (idx + 1) % _death_pool.size()
			break
	if chosen == null:
		chosen = _death_pool[_death_cursor]
		_death_cursor = (_death_cursor + 1) % _death_pool.size()
	if is_instance_valid(chosen):
		chosen.trigger(world_pos, hit_dir, tint, is_boss)


static func spawn_damage_number(tree: SceneTree, world_pos: Vector2, amount: float, is_crit: bool = false, is_dot: bool = false) -> void:
	if tree == null or _ensure_pools(tree) == null or _number_pool.is_empty():
		return
	var chosen: DamageNumber = null
	for i in range(_number_pool.size()):
		var idx: int = (_number_cursor + i) % _number_pool.size()
		if is_instance_valid(_number_pool[idx]) and _number_pool[idx].is_available():
			chosen = _number_pool[idx]
			_number_cursor = (idx + 1) % _number_pool.size()
			break
	if chosen == null:
		chosen = _number_pool[_number_cursor]
		_number_cursor = (_number_cursor + 1) % _number_pool.size()
	if is_instance_valid(chosen):
		chosen.popup(world_pos, amount, is_crit, is_dot)
