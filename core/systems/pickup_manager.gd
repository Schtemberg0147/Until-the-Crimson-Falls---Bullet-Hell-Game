class_name PickupManager
extends RefCounted

const MAX_GROUND_SHARDS: int = 80
const MERGE_BATCH_SIZE: int = 24
const MERGE_MIN_DIST_FROM_PLAYER: float = 240.0
const XP_POOL_SIZE: int = 96

const XP_GEM_SCENE_PATH: String = "res://core/projectiles/xp_gem.tscn"
const MAGNET_ORB_SCENE_PATH: String = "res://core/pickups/magnet_orb.tscn"
const SUSTAIN_SHARD_SCENE_PATH: String = "res://core/pickups/sustain_shard.tscn"

static var _active_shards: Array[XpGem] = []
static var _consolidating: bool = false
static var _xp_pool_host: Node = null
static var _xp_pool: Array[XpGem] = []
static var _xp_pool_cursor: int = 0
static var _xp_gem_scene: PackedScene = null


static func clear_all() -> void:
	_active_shards.clear()
	_xp_pool_cursor = 0
	if is_instance_valid(_xp_pool_host) and _xp_pool_host.is_inside_tree():
		for gem: XpGem in _xp_pool:
			if is_instance_valid(gem):
				gem.deactivate_pooled()
		return
	_xp_pool.clear()
	_xp_pool_host = null


static func ensure_xp_pool(tree: SceneTree) -> void:
	if is_instance_valid(_xp_pool_host) and _xp_pool_host.is_inside_tree():
		return
	if tree == null:
		return
	var host: Node = _get_pickups_parent(tree)
	if host == null:
		return
	_xp_pool_host = host
	_xp_pool.clear()
	_xp_pool_cursor = 0
	if _xp_gem_scene == null and ResourceLoader.exists(XP_GEM_SCENE_PATH):
		_xp_gem_scene = load(XP_GEM_SCENE_PATH) as PackedScene
	if _xp_gem_scene == null:
		return
	for _i in range(XP_POOL_SIZE):
		var gem := _xp_gem_scene.instantiate() as XpGem
		if gem == null:
			continue
		gem._is_pooled = true
		gem._collected = true
		host.add_child(gem)
		_xp_pool.append(gem)


static func spawn_xp_gem(tree: SceneTree, world_pos: Vector2, value: int) -> XpGem:
	if value <= 0 or tree == null:
		return null
	ensure_xp_pool(tree)
	if _xp_pool.is_empty():
		return null
	var chosen: XpGem = null
	for i in range(_xp_pool.size()):
		var idx: int = (_xp_pool_cursor + i) % _xp_pool.size()
		var cand := _xp_pool[idx]
		if is_instance_valid(cand) and cand._collected:
			chosen = cand
			_xp_pool_cursor = (idx + 1) % _xp_pool.size()
			break
	if chosen == null:
		consolidate_if_needed(tree)
		for i in range(_xp_pool.size()):
			var idx: int = (_xp_pool_cursor + i) % _xp_pool.size()
			var cand := _xp_pool[idx]
			if is_instance_valid(cand) and cand._collected:
				chosen = cand
				_xp_pool_cursor = (idx + 1) % _xp_pool.size()
				break
	if chosen != null:
		chosen.activate_pooled(world_pos, value)
		return chosen
	if not _active_shards.is_empty():
		var anchor := _active_shards[0]
		if is_instance_valid(anchor):
			anchor.set_xp_value(anchor.xp_value + value)
			return anchor
	return null


static func register_shard(shard: XpGem) -> void:
	if shard == null or not is_instance_valid(shard):
		return
	if not (shard in _active_shards):
		_active_shards.append(shard)
	if not _consolidating and _active_shards.size() > MAX_GROUND_SHARDS:
		consolidate_if_needed(shard.get_tree())


static func unregister_shard(shard: XpGem) -> void:
	var idx: int = _active_shards.find(shard)
	if idx != -1:
		_active_shards.remove_at(idx)


static func get_active_shard_count() -> int:
	_prune_invalid()
	return _active_shards.size()


static func get_total_ground_xp() -> int:
	_prune_invalid()
	var total: int = 0
	for s in _active_shards:
		total += s.xp_value
	return total


static func _prune_invalid() -> void:
	var i: int = _active_shards.size() - 1
	while i >= 0:
		var s: XpGem = _active_shards[i]
		if not is_instance_valid(s) or s.is_queued_for_deletion() or s.is_collected():
			_active_shards.remove_at(i)
		i -= 1


static func consolidate_if_needed(tree: SceneTree) -> int:
	if _consolidating or tree == null:
		return 0
	_consolidating = true
	_prune_invalid()

	var unmagnetized: Array[XpGem] = []
	for s in _active_shards:
		if not s.is_magnetized():
			unmagnetized.append(s)

	if unmagnetized.size() <= MAX_GROUND_SHARDS:
		_consolidating = false
		return 0

	var player := tree.get_first_node_in_group("player") as Node2D
	var player_pos: Vector2 = player.global_position if is_instance_valid(player) else Vector2.ZERO

	# Prefer oldest distant/off-screen shards first; fall back to oldest overall if all are nearby
	var distant: Array[XpGem] = []
	for s in unmagnetized:
		if s.global_position.distance_to(player_pos) >= MERGE_MIN_DIST_FROM_PLAYER:
			distant.append(s)

	var candidates: Array[XpGem] = distant if distant.size() >= 6 else unmagnetized
	var merge_count: int = mini(maxi(MERGE_BATCH_SIZE, unmagnetized.size() - MAX_GROUND_SHARDS + 12), candidates.size())
	if merge_count < 2:
		_consolidating = false
		return 0

	var anchor: XpGem = candidates[0]
	var combined_xp: int = anchor.xp_value
	var merged_count: int = 0

	for i in range(1, merge_count):
		var victim: XpGem = candidates[i]
		if not is_instance_valid(victim) or victim == anchor:
			continue
		combined_xp += victim.xp_value
		unregister_shard(victim)
		victim.mark_merged_and_free()
		merged_count += 1

	anchor.set_xp_value(combined_xp)
	_consolidating = false
	return merged_count


static func trigger_global_vacuum(target_player: Node2D) -> int:
	if not is_instance_valid(target_player):
		return 0
	_prune_invalid()
	var count: int = 0
	for s in _active_shards:
		if is_instance_valid(s) and not s.is_collected():
			s.global_vacuum = true
			s.start_magnet(target_player, true)
			count += 1
	return count


static func spawn_magnet_orb(tree: SceneTree, world_pos: Vector2) -> Node2D:
	if tree == null or not ResourceLoader.exists(MAGNET_ORB_SCENE_PATH):
		return null
	var ps := load(MAGNET_ORB_SCENE_PATH) as PackedScene
	if ps == null:
		return null
	var orb := ps.instantiate() as Node2D
	if orb == null:
		return null
	orb.global_position = world_pos
	var parent_node: Node = _get_pickups_parent(tree)
	if parent_node != null:
		parent_node.call_deferred("add_child", orb)
	return orb


static func spawn_sustain_shard(tree: SceneTree, world_pos: Vector2, shard_type: String = "auto") -> Node2D:
	if tree == null or not ResourceLoader.exists(SUSTAIN_SHARD_SCENE_PATH):
		return null
	var ps := load(SUSTAIN_SHARD_SCENE_PATH) as PackedScene
	if ps == null:
		return null
	var shard := ps.instantiate() as Node2D
	if shard == null:
		return null
	shard.global_position = world_pos
	if "shard_type" in shard:
		shard.shard_type = shard_type
	var parent_node: Node = _get_pickups_parent(tree)
	if parent_node != null:
		parent_node.call_deferred("add_child", shard)
	return shard


static func _get_pickups_parent(tree: SceneTree) -> Node:
	var container: Node = tree.get_first_node_in_group("pickups_container")
	if container != null:
		return container
	return tree.current_scene
