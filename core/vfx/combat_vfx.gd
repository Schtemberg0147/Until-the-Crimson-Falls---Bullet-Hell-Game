class_name CombatVfx
extends RefCounted

const HIT_SPARKS_SCENE: PackedScene = preload("res://core/vfx/hit_sparks.tscn")
const DEATH_BURST_SCENE: PackedScene = preload("res://core/vfx/death_burst.tscn")
const HIT_FLASH_SHADER: Shader = preload("res://core/vfx/hit_flash.gdshader")
const ELEMENT_TINT_SHADER: Shader = preload("res://sprites/visuals/element_tint.gdshader")

const SPARK_POOL_SIZE: int = 24
const DEATH_POOL_SIZE: int = 16
const NUMBER_POOL_SIZE: int = 20
const RING_POOL_SIZE: int = 20

const MAX_SPARKS_PER_FRAME: int = 3
const MAX_DEATHS_PER_FRAME: int = 2
const MAX_NUMBERS_PER_FRAME: int = 4
const MAX_RINGS_PER_FRAME: int = 3

static var _pool_root: Node2D = null
static var _ring_pool: _RingPool = null
static var _sparks_pool: Array[HitSparks] = []
static var _death_pool: Array[DeathBurst] = []
static var _number_pool: Array[DamageNumber] = []
static var _spark_cursor: int = 0
static var _death_cursor: int = 0
static var _number_cursor: int = 0
static var _spark_frame: int = -1
static var _spark_frame_count: int = 0
static var _death_frame: int = -1
static var _death_frame_count: int = 0
static var _num_frame: int = -1
static var _num_frame_count: int = 0
static var _ring_frame: int = -1
static var _ring_frame_count: int = 0


class _RingPool:
	extends Node2D

	var _slots: Array[Dictionary] = []
	var _cursor: int = 0
	var _unit_pts: PackedVector2Array = PackedVector2Array()
	var _mat: CanvasItemMaterial = null

	func _ready() -> void:
		_mat = CanvasItemMaterial.new()
		_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		for i in range(24):
			_unit_pts.append(Vector2.from_angle(TAU * float(i) / 24.0))
		for _i in range(RING_POOL_SIZE):
			var ring := Line2D.new()
			ring.material = _mat
			ring.z_index = 8
			ring.closed = true
			ring.points = _unit_pts
			ring.visible = false
			add_child(ring)
			_slots.append({
				"ring": ring,
				"active": false,
				"t": 0.0,
				"dur": 0.22,
				"start_s": 0.18,
				"end_s": 1.0,
			})
		set_process(false)

	func trigger(world_pos: Vector2, radius: float, col: Color, width: float, duration: float, start_scale: float, end_scale: float) -> void:
		var chosen_idx: int = -1
		for i in range(RING_POOL_SIZE):
			var idx: int = (_cursor + i) % RING_POOL_SIZE
			if not bool(_slots[idx]["active"]):
				chosen_idx = idx
				break
		if chosen_idx == -1:
			chosen_idx = _cursor
		_cursor = (chosen_idx + 1) % RING_POOL_SIZE

		var entry: Dictionary = _slots[chosen_idx]
		var ring := entry["ring"] as Line2D
		var safe_r: float = maxf(radius, 1.0)
		ring.global_position = world_pos
		ring.width = width / safe_r
		ring.default_color = col
		ring.modulate = Color.WHITE
		var s0: float = safe_r * start_scale
		ring.scale = Vector2(s0, s0)
		ring.visible = true

		entry["active"] = true
		entry["t"] = 0.0
		entry["dur"] = maxf(duration, 0.02)
		entry["start_s"] = s0
		entry["end_s"] = safe_r * end_scale
		set_process(true)

	func _process(delta: float) -> void:
		var any_active: bool = false
		for entry in _slots:
			if not bool(entry["active"]):
				continue
			var t: float = float(entry["t"]) + delta
			var dur: float = float(entry["dur"])
			var ring := entry["ring"] as Line2D
			if t >= dur:
				entry["active"] = false
				ring.visible = false
				continue
			entry["t"] = t
			var p: float = t / dur
			var ease_p: float = 1.0 - pow(1.0 - p, 2.0)
			var s: float = lerpf(float(entry["start_s"]), float(entry["end_s"]), ease_p)
			ring.scale = Vector2(s, s)
			ring.modulate.a = 1.0 - p
			any_active = true
		if not any_active:
			set_process(false)


static func prewarm(tree: SceneTree) -> void:
	if tree == null:
		return
	if _ensure_pools(tree) == null:
		return
	# Resolve an in-viewport world position so WebGL 2 frustum culling does not skip shader compilation.
	var warm_pos: Vector2 = Vector2.ZERO
	var cam: Camera2D = tree.root.get_camera_2d() if tree.root != null else null
	if is_instance_valid(cam):
		warm_pos = cam.get_screen_center_position()
	else:
		var player_node := tree.get_first_node_in_group("player") as Node2D
		if is_instance_valid(player_node):
			warm_pos = player_node.global_position
	# Emit a barely-alpha warmup burst in-viewport under the opaque loading cover so WebGL 2 compiles particle shaders.
	if not _sparks_pool.is_empty() and is_instance_valid(_sparks_pool[0]):
		var sp := _sparks_pool[0]
		sp.global_position = warm_pos
		sp.modulate = Color(1.0, 1.0, 1.0, 0.01)
		sp.amount_ratio = 0.1
		sp.restart()
		sp.emitting = true
	if not _death_pool.is_empty() and is_instance_valid(_death_pool[0]):
		var db := _death_pool[0]
		db.global_position = warm_pos
		db.modulate = Color(1.0, 1.0, 1.0, 0.01)
		db.amount_ratio = 0.1
		db.restart()
		db.emitting = true
	# Force-compile combat canvas shaders (hit_flash & element_tint) inside the viewport behind the cover.
	var warm_tex: Texture2D = _pool_root.get_meta("spark_tex", null) as Texture2D
	if warm_tex != null:
		var warmup_holder := Node2D.new()
		warmup_holder.name = "ShaderWarmupSprites"
		warmup_holder.global_position = warm_pos
		warmup_holder.z_index = -50
		_pool_root.add_child(warmup_holder)

		var flash_mat := ShaderMaterial.new()
		flash_mat.shader = HIT_FLASH_SHADER
		flash_mat.set_shader_parameter("flash_amount", 0.5)
		var flash_sp := Sprite2D.new()
		flash_sp.texture = warm_tex
		flash_sp.material = flash_mat
		flash_sp.modulate = Color(1.0, 1.0, 1.0, 0.01)
		warmup_holder.add_child(flash_sp)

		var tint_mat := ShaderMaterial.new()
		tint_mat.shader = ELEMENT_TINT_SHADER
		var tint_sp := Sprite2D.new()
		tint_sp.texture = warm_tex
		tint_sp.material = tint_mat
		tint_sp.modulate = Color(1.0, 1.0, 1.0, 0.01)
		warmup_holder.add_child(tint_sp)

		var cleanup_tw := warmup_holder.create_tween()
		cleanup_tw.tween_interval(0.15)
		cleanup_tw.tween_callback(warmup_holder.queue_free)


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

	_ring_pool = _RingPool.new()
	_ring_pool.name = "RingPool"
	_pool_root.add_child(_ring_pool)

	var spark_img := Image.create(6, 3, false, Image.FORMAT_RGBA8)
	spark_img.fill(Color.WHITE)
	var spark_tex := ImageTexture.create_from_image(spark_img)
	_pool_root.set_meta("spark_tex", spark_tex)

	var death_img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in range(8):
		for x in range(8):
			var d: float = Vector2(x - 3.5, y - 3.5).length()
			var a: float = clampf(1.0 - (d / 4.0), 0.0, 1.0)
			death_img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var death_tex := ImageTexture.create_from_image(death_img)
	_pool_root.set_meta("death_tex", death_tex)

	for _i in range(SPARK_POOL_SIZE):
		var sp := HIT_SPARKS_SCENE.instantiate() as HitSparks
		if sp != null:
			sp.texture = spark_tex
			_pool_root.add_child(sp)
			_sparks_pool.append(sp)

	for _i in range(DEATH_POOL_SIZE):
		var db := DEATH_BURST_SCENE.instantiate() as DeathBurst
		if db != null:
			db.texture = death_tex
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
	var frame: int = Engine.get_physics_frames()
	if frame != _spark_frame:
		_spark_frame = frame
		_spark_frame_count = 0
	if _spark_frame_count >= MAX_SPARKS_PER_FRAME:
		return
	_spark_frame_count += 1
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
	var frame: int = Engine.get_physics_frames()
	if frame != _death_frame:
		_death_frame = frame
		_death_frame_count = 0
	if not is_boss and _death_frame_count >= MAX_DEATHS_PER_FRAME:
		return
	_death_frame_count += 1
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
	var frame: int = Engine.get_physics_frames()
	if frame != _num_frame:
		_num_frame = frame
		_num_frame_count = 0
	var limit: int = 5 if is_crit else MAX_NUMBERS_PER_FRAME
	if _num_frame_count >= limit:
		return
	_num_frame_count += 1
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


static func spawn_ring(
	tree: SceneTree,
	world_pos: Vector2,
	radius: float,
	col: Color,
	width: float = 3.5,
	duration: float = 0.22,
	start_scale: float = 0.18,
	end_scale: float = 1.0
) -> void:
	if tree == null or _ensure_pools(tree) == null or not is_instance_valid(_ring_pool):
		return
	var frame: int = Engine.get_physics_frames()
	if frame != _ring_frame:
		_ring_frame = frame
		_ring_frame_count = 0
	if _ring_frame_count >= MAX_RINGS_PER_FRAME:
		return
	_ring_frame_count += 1
	_ring_pool.trigger(world_pos, radius, col, width, duration, start_scale, end_scale)
