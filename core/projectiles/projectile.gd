class_name Projectile
extends Area2D

const LAYER_WORLD: int = 1 << 0
const LAYER_PLAYER: int = 1 << 1
const LAYER_ENEMIES: int = 1 << 2
const LAYER_ENEMY_PROJECTILES: int = 1 << 3
const LAYER_PLAYER_ATTACKS: int = 1 << 4

const COLOR_ENEMY: Color = Color(0.95, 0.12, 0.24, 1.0)
const COLOR_REFLECTED: Color = Color("#ffd95a")
const ENEMY_POOL_SIZE: int = 120
const ENEMY_PROJ_SCENE_PATH: String = "res://core/projectiles/projectile.tscn"
const MAX_DIST_FROM_PLAYER_SQ: float = 680.0 * 680.0

static var _pool_host: Node = null
static var _pool: Array[Projectile] = []
static var _pool_cursor: int = 0
static var _cull_slot_counter: int = 0
static var _cached_player: Node2D = null
static var _unpooled_active: int = 0
static var _proj_scene: PackedScene = null

@export var speed: float = 240.0
@export var damage: float = 12.0
@export var direction: Vector2 = Vector2.RIGHT:
	set(value):
		direction = value.normalized() if value.length_squared() > 0.0 else Vector2.RIGHT
		rotation = direction.angle()
@export var is_reflected: bool = false
@export var lifetime: float = 5.0

@onready var outer_visual: Polygon2D = $OuterVisual
@onready var core_visual: Polygon2D = $CoreVisual

var _time_alive: float = 0.0
var _consumed: bool = false
var _is_pooled: bool = false
var _cull_slot: int = 0


static func _ensure_pool(tree: SceneTree) -> void:
	if is_instance_valid(_pool_host) and _pool_host.is_inside_tree():
		return
	if tree == null:
		return
	var host: Node = tree.get_first_node_in_group("projectiles_container")
	if host == null:
		host = tree.current_scene
	if host == null:
		return
	_pool_host = host
	_pool.clear()
	_pool_cursor = 0
	if _proj_scene == null:
		_proj_scene = load(ENEMY_PROJ_SCENE_PATH) as PackedScene
	if _proj_scene == null:
		return
	for _i in range(ENEMY_POOL_SIZE):
		var p := _proj_scene.instantiate() as Projectile
		if p == null:
			continue
		p._is_pooled = true
		p._consumed = true
		p._cull_slot = _cull_slot_counter & 7
		_cull_slot_counter += 1
		host.add_child(p)
		_pool.append(p)


static func spawn_pooled(tree: SceneTree, pos: Vector2, dir: Vector2, spd: float, dmg: float = 12.0, life: float = 4.0) -> Projectile:
	_ensure_pool(tree)
	if _pool.is_empty():
		return null
	var chosen: Projectile = null
	for i in range(_pool.size()):
		var idx: int = (_pool_cursor + i) % _pool.size()
		var cand := _pool[idx]
		if is_instance_valid(cand) and cand._consumed:
			chosen = cand
			_pool_cursor = (idx + 1) % _pool.size()
			break
	if chosen == null:
		chosen = _pool[_pool_cursor]
		_pool_cursor = (_pool_cursor + 1) % _pool.size()
	if is_instance_valid(chosen):
		chosen.activate_pooled(pos, dir, spd, dmg, life)
	return chosen


static func clear_in_radius(tree: SceneTree, center: Vector2, radius_sq: float) -> void:
	for p in _pool:
		if is_instance_valid(p) and not p.is_reflected and not p._consumed:
			if p.global_position.distance_squared_to(center) <= radius_sq:
				p.consume()
	if _unpooled_active > 0 and tree != null:
		for p_cont in tree.get_nodes_in_group("projectiles_container"):
			for child in p_cont.get_children():
				if child is Projectile and not child._is_pooled and not child.is_reflected and not child.is_consumed():
					if child.global_position.distance_squared_to(center) <= radius_sq:
						child.consume()


func _ready() -> void:
	rotation = direction.angle()
	z_as_relative = false
	z_index = 20
	if is_instance_valid(outer_visual):
		outer_visual.z_as_relative = false
		outer_visual.z_index = 20
	if is_instance_valid(core_visual):
		core_visual.z_as_relative = false
		core_visual.z_index = 20
	if not _is_pooled:
		_unpooled_active += 1
		_cull_slot = _cull_slot_counter & 7
		_cull_slot_counter += 1
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	if _is_pooled and _consumed:
		visible = false
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		set_physics_process(false)
		return
	if is_reflected:
		_apply_reflected_state()
	else:
		collision_layer = LAYER_ENEMY_PROJECTILES
		collision_mask = LAYER_WORLD | LAYER_PLAYER
		outer_visual.color = COLOR_ENEMY


func _exit_tree() -> void:
	if not _is_pooled:
		_unpooled_active = maxi(0, _unpooled_active - 1)


func activate_pooled(pos: Vector2, dir: Vector2, spd: float, dmg: float, life: float) -> void:
	global_position = pos
	direction = dir
	speed = spd
	damage = dmg
	lifetime = life
	is_reflected = false
	_time_alive = 0.0
	_consumed = false
	set_deferred("collision_layer", LAYER_ENEMY_PROJECTILES)
	set_deferred("collision_mask", LAYER_WORLD | LAYER_PLAYER)
	if is_instance_valid(outer_visual):
		outer_visual.color = COLOR_ENEMY
	if is_instance_valid(core_visual):
		core_visual.color = Color(1.0, 1.0, 1.0, 1.0)
	visible = true
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _consumed:
		return

	global_position += direction * speed * delta
	_time_alive += delta
	if _time_alive >= lifetime:
		consume()
		return
	if not is_reflected and ((Engine.get_physics_frames() + _cull_slot) & 7) == 0:
		if not is_instance_valid(_cached_player) and get_tree() != null:
			_cached_player = get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(_cached_player) and global_position.distance_squared_to(_cached_player.global_position) > MAX_DIST_FROM_PLAYER_SQ:
			consume()


func reflect(new_direction: Vector2, damage_multiplier: float = 2.5, speed_multiplier: float = 1.6) -> void:
	if is_reflected or _consumed:
		return

	is_reflected = true
	direction = new_direction if new_direction.length_squared() > 0.0 else -direction
	speed *= speed_multiplier
	damage *= damage_multiplier
	_time_alive = 0.0
	_apply_reflected_state()


func _apply_reflected_state() -> void:
	set_deferred("collision_layer", LAYER_PLAYER_ATTACKS)
	set_deferred("collision_mask", LAYER_WORLD | LAYER_ENEMIES)
	if is_instance_valid(outer_visual):
		outer_visual.color = COLOR_REFLECTED
	if is_instance_valid(core_visual):
		core_visual.color = Color(1.0, 1.0, 1.0, 1.0)


func is_consumed() -> bool:
	return _consumed


func consume() -> void:
	if _consumed:
		return
	_consumed = true
	if _is_pooled:
		visible = false
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		set_physics_process(false)
	else:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _consumed:
		return

	if body is CollisionObject2D and (body.collision_layer & LAYER_WORLD) != 0:
		consume()
		return

	if not is_reflected:
		if body.has_method("receive_projectile"):
			body.receive_projectile(self)
	else:
		if body is CollisionObject2D and (body.collision_layer & LAYER_ENEMIES) != 0:
			if body is EnemyBase:
				body.take_damage(damage, direction, 180.0)
			elif body.has_method("take_damage"):
				body.take_damage(damage)
			consume()


func _on_area_entered(area: Area2D) -> void:
	if _consumed:
		return

	if (area.collision_layer & LAYER_WORLD) != 0:
		consume()
		return

	if not is_reflected:
		if area.has_method("receive_projectile"):
			area.receive_projectile(self)
		elif area.get_parent() and area.get_parent().has_method("receive_projectile"):
			area.get_parent().receive_projectile(self)
	else:
		if (area.collision_layer & LAYER_ENEMIES) != 0:
			if area.has_method("take_damage"):
				area.take_damage(damage)
			elif area.get_parent() and area.get_parent().has_method("take_damage"):
				area.get_parent().take_damage(damage)
			consume()
