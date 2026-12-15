class_name XpGem
extends Area2D

const POP_HOP_DURATION: float = 0.07
const POP_HOP_SPEED: float = 155.0
const PULL_INITIAL_SPEED: float = 220.0
const PULL_MAX_SPEED: float = 820.0
const PULL_ACCELERATION: float = 2600.0

# 3 visual tiers (Unshaded so shards gleam faintly in Fog of War)
const TIER_SMALL_OUTER: Color = Color(0.22, 0.86, 0.88, 1.0)    # Teal (1-5 / <10 XP)
const TIER_SMALL_CORE: Color = Color(0.78, 1.0, 1.0, 1.0)
const TIER_MED_OUTER: Color = Color(0.96, 0.72, 0.22, 1.0)      # Amber-Gold (10-25 / <50 XP)
const TIER_MED_CORE: Color = Color(1.0, 0.96, 0.76, 1.0)
const TIER_LARGE_OUTER: Color = Color(0.98, 0.22, 0.36, 1.0)    # Crimson-Gold (50+ XP)
const TIER_LARGE_CORE: Color = Color(1.0, 0.86, 0.36, 1.0)

@export var xp_value: int = 10
@export var magnet_speed: float = PULL_MAX_SPEED
@export var magnet_acceleration: float = PULL_ACCELERATION

var global_vacuum: bool = false

@onready var outer_diamond: Polygon2D = $OuterDiamond
@onready var inner_glow: Polygon2D = $InnerGlow
@onready var shard_visual: Node2D = get_node_or_null("XpShardVisual")
@onready var shard_sprite: Sprite2D = get_node_or_null("XpShardVisual/Sprite")

var _magnet_target: Node2D = null
var _current_speed: float = 0.0
var _pop_hop_timer: float = 0.0
var _pop_hop_dir: Vector2 = Vector2.UP
var _collected: bool = false
var _pulse_phase: float = 0.0
var _tier_scale: float = 1.0


func _ready() -> void:
	add_to_group("xp_shards")
	_pulse_phase = randf() * TAU
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	if is_instance_valid(shard_sprite):
		if is_instance_valid(outer_diamond) and outer_diamond.material != null:
			shard_sprite.material = outer_diamond.material
		else:
			var mat := CanvasItemMaterial.new()
			mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			shard_sprite.material = mat
		if is_instance_valid(outer_diamond):
			outer_diamond.visible = false
		if is_instance_valid(inner_glow):
			inner_glow.visible = false
	_apply_tier_visuals()
	PickupManager.register_shard(self)


func _exit_tree() -> void:
	PickupManager.unregister_shard(self)


func set_xp_value(val: int) -> void:
	xp_value = maxi(1, val)
	_apply_tier_visuals()


func get_tier() -> String:
	if xp_value >= 50:
		return "large"
	if xp_value >= 10:
		return "medium"
	return "small"


func is_collected() -> bool:
	return _collected


func is_magnetized() -> bool:
	return _magnet_target != null or global_vacuum


func mark_merged_and_free() -> void:
	_collected = true
	queue_free()


func _apply_tier_visuals() -> void:
	var outer_col: Color = TIER_SMALL_OUTER
	var core_col: Color = TIER_SMALL_CORE
	var tier_frame: int = 0
	_tier_scale = 0.92

	if xp_value >= 50:
		outer_col = TIER_LARGE_OUTER
		core_col = TIER_LARGE_CORE
		tier_frame = 2
		_tier_scale = 1.35
	elif xp_value >= 10:
		outer_col = TIER_MED_OUTER
		core_col = TIER_MED_CORE
		tier_frame = 1
		_tier_scale = 1.12

	if is_instance_valid(shard_sprite):
		shard_sprite.frame = tier_frame
	if is_instance_valid(outer_diamond):
		outer_diamond.color = outer_col
	if is_instance_valid(inner_glow):
		inner_glow.color = core_col
	scale = Vector2.ONE * _tier_scale


func _physics_process(delta: float) -> void:
	if _collected:
		return

	_pulse_phase += delta * 5.0
	if _magnet_target == null:
		if global_vacuum:
			var p := get_tree().get_first_node_in_group("player") as Node2D
			if is_instance_valid(p):
				start_magnet(p, true)
		else:
			var bob: float = 1.0 + 0.07 * sin(_pulse_phase)
			scale = Vector2.ONE * (_tier_scale * bob)
			return

	if not is_instance_valid(_magnet_target):
		return

	# Phase 1: Quick 0.07s outward pop-hop away from the player
	if _pop_hop_timer > 0.0:
		_pop_hop_timer = maxf(0.0, _pop_hop_timer - delta)
		global_position += _pop_hop_dir * POP_HOP_SPEED * delta
		scale = Vector2.ONE * (_tier_scale * 1.18)
		return

	# Phase 2: Rapid whip acceleration straight into the player (220 -> 820+ px/s)
	var to_player: Vector2 = _magnet_target.global_position - global_position
	var dist: float = to_player.length()
	if dist <= 20.0:
		_collect(_magnet_target)
		return

	_current_speed = move_toward(_current_speed, magnet_speed, magnet_acceleration * delta)
	global_position += (to_player / dist) * _current_speed * delta
	scale = scale.lerp(Vector2.ONE * _tier_scale, minf(1.0, delta * 14.0))


func start_magnet(target_player: Node2D, is_vacuum: bool = false) -> void:
	if _collected or target_player == null:
		return
	if is_vacuum:
		global_vacuum = true
	if _magnet_target != null:
		return
	_magnet_target = target_player
	_current_speed = PULL_INITIAL_SPEED
	_pop_hop_timer = POP_HOP_DURATION
	var away: Vector2 = global_position - target_player.global_position
	_pop_hop_dir = away.normalized() if away.length_squared() > 0.01 else Vector2.from_angle(randf() * TAU)


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if body.has_method("gain_xp"):
		_collect(body)


func _on_area_entered(area: Area2D) -> void:
	if _collected:
		return
	if area.name == "Hurtbox" and area.get_parent() and area.get_parent().has_method("gain_xp"):
		_collect(area.get_parent())


func _collect(player_node: Node) -> void:
	if _collected:
		return
	_collected = true
	PickupManager.unregister_shard(self)
	_spawn_collect_flash(player_node)
	if player_node.has_method("gain_xp"):
		player_node.gain_xp(xp_value)
	queue_free()


func _spawn_collect_flash(player_node: Node) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var flash := Polygon2D.new()
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	flash.material = mat
	flash.z_index = 10
	flash.color = (outer_diamond.color if is_instance_valid(outer_diamond) else TIER_MED_OUTER).lerp(Color.WHITE, 0.45)
	flash.polygon = PackedVector2Array([Vector2(0, -10), Vector2(7, 0), Vector2(0, 10), Vector2(-7, 0)])
	flash.global_position = (player_node as Node2D).global_position if player_node is Node2D else global_position
	host.add_child(flash)

	var tw := flash.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector2(1.9, 1.9), 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash, "modulate:a", 0.0, 0.14)
	tw.chain().tween_callback(flash.queue_free)
