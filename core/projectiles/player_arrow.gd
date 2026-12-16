class_name PlayerArrow
extends Area2D

const LAYER_WORLD: int = 1 << 0
const LAYER_ENEMIES: int = 1 << 2
const LAYER_ENEMY_PROJECTILES: int = 1 << 3

const ELEMENT_COLORS: Dictionary = {
	"fire": Color("#ff6b2b"),
	"ice": Color("#5ce1ff"),
	"wind": Color("#6effb8"),
	"lightning": Color("#ffe853"),
}

@export var element_type: String = "fire"
@export var speed: float = 520.0
@export var damage: float = 12.0
@export var direction: Vector2 = Vector2.RIGHT:
	set(value):
		direction = value.normalized() if value.length_squared() > 0.0 else Vector2.RIGHT
		rotation = direction.angle()
@export var knockback_force: float = 120.0
@export var is_charged: bool = false
@export var is_spectral_wave: bool = false
@export var is_vengeful_crit: bool = false
@export var pierce_left: int = 0
@export var lifetime: float = 2.0

var owner_player: Node2D = null

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var arrow_visual: Polygon2D = $ArrowVisual
@onready var arrow_core: Polygon2D = $ArrowCore
@onready var spectral_wave_visual: Polygon2D = $SpectralWaveVisual
@onready var element_visual: ElementVfx = get_node_or_null("ElementVisual") as ElementVfx

var _time_alive: float = 0.0
var _hit_bodies: Array[Node2D] = []
var _consumed: bool = false


func _ready() -> void:
	rotation = direction.angle()
	_configure_visuals()
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _configure_visuals() -> void:
	var visual_scale: float = 1.0
	if is_charged:
		visual_scale *= 1.38
	if is_vengeful_crit:
		visual_scale *= 1.4
	if is_instance_valid(owner_player) and "aoe_size_multiplier" in owner_player:
		visual_scale *= float(owner_player.aoe_size_multiplier)

	var elem_color: Color = ELEMENT_COLORS.get(element_type, Color("#ff6b2b"))
	var core_color: Color = Color(1.0, 1.0, 1.0, 1.0) if is_charged else elem_color.lerp(Color.WHITE, 0.65)
	if is_vengeful_crit:
		elem_color = elem_color.lerp(Color("#ffd95a"), 0.5)

	if is_spectral_wave:
		if is_instance_valid(element_visual):
			element_visual.visible = false
		arrow_visual.visible = false
		arrow_core.visible = false
		spectral_wave_visual.visible = true
		spectral_wave_visual.color = Color(elem_color.r, elem_color.g, elem_color.b, 0.92)
		var wave_shape := CapsuleShape2D.new()
		wave_shape.radius = 12.0
		wave_shape.height = 52.0
		collision_shape.shape = wave_shape
	else:
		spectral_wave_visual.visible = false
		var look: String = _vfx_look()
		var has_elem_vfx: bool = is_instance_valid(element_visual) and ElementVfx.ORB.has(look)
		if is_instance_valid(element_visual):
			element_visual.visible = has_elem_vfx
			if has_elem_vfx:
				element_visual.setup(look + "_charged" if is_charged and ElementVfx.ORB.has(look + "_charged") else look)
		arrow_visual.visible = not has_elem_vfx
		arrow_core.visible = not has_elem_vfx
		arrow_visual.color = elem_color
		arrow_core.color = core_color

	scale = Vector2.ONE * visual_scale


func _vfx_look() -> String:
	return "fire_arrow" if element_type == "fire" else element_type


func _physics_process(delta: float) -> void:
	if _consumed:
		return

	var prev_pos: Vector2 = global_position
	global_position += direction * speed * delta
	_sweep_enemies_segment(prev_pos, global_position)
	if _consumed:
		return
	_time_alive += delta
	if _time_alive >= lifetime:
		_consume()


func _sweep_enemies_segment(from_pos: Vector2, to_pos: Vector2) -> void:
	var proj_r: float = (18.0 if is_spectral_wave else 11.0) * scale.x
	for n in get_tree().get_nodes_in_group("enemies"):
		if _consumed:
			break
		var e := n as EnemyBase
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if e in _hit_bodies:
			continue
		var wr: Rect2 = e.get_hurt_world_rect().grow(proj_r)
		if PooledProjectile._segment_intersects_rect_t(from_pos, to_pos, wr) >= 0.0:
			_on_body_entered(e)

	for n in get_tree().get_nodes_in_group("destructible_props"):
		if _consumed:
			break
		var prop := n as Node2D
		if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
			continue
		if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
			continue
		if prop in _hit_bodies:
			continue
		var base_wr: Rect2 = prop.get_hurt_world_rect() if prop.has_method("get_hurt_world_rect") else Rect2(prop.global_position - Vector2(24.0, 24.0), Vector2(48.0, 48.0))
		if PooledProjectile._segment_intersects_rect_t(from_pos, to_pos, base_wr.grow(proj_r)) >= 0.0:
			_on_body_entered(prop)


func _on_area_entered(area: Area2D) -> void:
	if _consumed or not is_charged:
		return
	if (area.collision_layer & LAYER_ENEMY_PROJECTILES) == 0:
		return
	if area is Projectile and not area.is_reflected and not area.is_consumed():
		_spawn_slice_spark(area.global_position)
		area.consume()


func _on_body_entered(body: Node2D) -> void:
	if _consumed:
		return

	if body.has_method("get_prop_root"):
		body = body.get_prop_root()
		if not is_instance_valid(body):
			return

	var is_destructible: bool = body.is_in_group("destructible_props")
	if is_destructible:
		if body.has_method("is_destructible_intact") and not body.is_destructible_intact():
			return
	elif body is CollisionObject2D and (body.collision_layer & LAYER_WORLD) != 0:
		_consume()
		return

	if body in _hit_bodies:
		return

	if is_destructible or (body is CollisionObject2D and (body.collision_layer & LAYER_ENEMIES) != 0):
		_hit_bodies.append(body)
		body.set_meta("last_hit_by", "player")
		if body is EnemyBase:
			body.take_damage(damage, direction, knockback_force, is_vengeful_crit)
		elif body.has_method("take_damage"):
			body.take_damage(damage)

		if is_instance_valid(owner_player):
			if owner_player.has_method("apply_on_hit_buffs"):
				owner_player.apply_on_hit_buffs(body, is_charged, element_type)
			if owner_player.has_method("add_ult_energy"):
				owner_player.add_ult_energy(2.0)

		var hit_look: String = ("fire_arrow_charged" if is_charged else "fire_arrow") if element_type == "fire" else element_type
		ElementVfx.spawn_hit(get_parent(), body.global_position, hit_look, direction.angle())

		# Frey Fire / Ice / Lightning arrows explode/discharge on first enemy contact — only Wind pierces
		if element_type in ["fire", "ice", "lightning"]:
			_consume()
			return

		pierce_left -= 1
		if pierce_left < 0:
			_consume()


func _spawn_slice_spark(world_pos: Vector2) -> void:
	var fx_parent: Node = get_parent()
	if fx_parent == null:
		return
	var spark := Polygon2D.new()
	spark.global_position = world_pos
	spark.z_index = 8
	spark.color = Color(1.0, 1.0, 1.0, 0.95)
	spark.polygon = PackedVector2Array(
		[Vector2(0, -10), Vector2(3, -3), Vector2(10, 0), Vector2(3, 3), Vector2(0, 10), Vector2(-3, 3), Vector2(-10, 0), Vector2(-3, -3)]
	)
	spark.rotation = randf() * TAU
	fx_parent.add_child(spark)
	var tw := spark.create_tween().set_parallel(true)
	tw.tween_property(spark, "scale", Vector2(1.5, 1.5), 0.12)
	tw.tween_property(spark, "modulate:a", 0.0, 0.14)
	tw.chain().tween_callback(spark.queue_free)


func _consume() -> void:
	if _consumed:
		return
	_consumed = true
	queue_free()
