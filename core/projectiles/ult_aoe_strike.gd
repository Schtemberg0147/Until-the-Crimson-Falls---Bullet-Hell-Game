class_name UltAoeStrike
extends Node2D

const COLOR_FIRE: Color = Color("#ff6b2b")
const COLOR_LIGHTNING: Color = Color("#ffe853")
const COLOR_ICE: Color = Color("#5ce1ff")
const COLOR_WIND: Color = Color("#6effb8")
const COLOR_IRON: Color = Color("#ffd95a")
const COLOR_AZURE_AURA: Color = Color("#38b6ff")
const COLOR_ALCHEMY_ACID: Color = Color("#ff6b2b")
const COLOR_ALCHEMY_FLARE: Color = Color("#5ce1ff")
const COLOR_ALCHEMY_SHRAPNEL: Color = Color("#6effb8")
const COLOR_ALCHEMY_WARD: Color = Color("#ffe853")

@export var element_type: String = "fire" # "fire", "lightning", "ice", "wind", "iron", "azure_aura", "alchemy_acid", "alchemy_flare", "alchemy_shrapnel"
@export var damage: float = 16.0
@export var radius: float = 95.0
@export var telegraph_duration: float = 0.25

var owner_player: Node2D = null

@onready var hit_area: Area2D = $HitArea
@onready var hit_collision: CollisionShape2D = $HitArea/CollisionShape2D
@onready var warning_ring: Line2D = $WarningRing
@onready var warning_fill: Polygon2D = $WarningFill
@onready var burst_ring: Polygon2D = $BurstRing
@onready var burst_outline: Line2D = $BurstOutline

var _timer: float = 0.25
var _detonated: bool = false
var _element_color: Color = COLOR_FIRE


func _ready() -> void:
	_timer = telegraph_duration
	_element_color = _get_element_color()

	var circle := CircleShape2D.new()
	circle.radius = radius
	hit_collision.shape = circle

	var visual_scale: float = radius / 95.0
	scale = Vector2.ONE * visual_scale

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	warning_ring.material = mat
	warning_fill.material = mat
	burst_ring.material = mat
	burst_outline.material = mat

	warning_ring.default_color = _element_color
	warning_fill.color = Color(_element_color.r, _element_color.g, _element_color.b, 0.22)
	burst_ring.color = Color(_element_color.r, _element_color.g, _element_color.b, 0.65)
	burst_outline.default_color = Color(1.0, 1.0, 1.0, 0.95).lerp(_element_color, 0.35)

	burst_ring.visible = false
	burst_outline.visible = false


func _get_element_color() -> Color:
	match element_type:
		"fire":
			return COLOR_FIRE
		"lightning":
			return COLOR_LIGHTNING
		"ice":
			return COLOR_ICE
		"wind":
			return COLOR_WIND
		"iron":
			return COLOR_IRON
		"azure_aura":
			return COLOR_AZURE_AURA
		"alchemy_acid":
			return COLOR_ALCHEMY_ACID
		"alchemy_flare":
			return COLOR_ALCHEMY_FLARE
		"alchemy_shrapnel":
			return COLOR_ALCHEMY_SHRAPNEL
		"alchemy_ward":
			return COLOR_ALCHEMY_WARD
		_:
			return COLOR_FIRE


func _resolve_element_vfx_key() -> String:
	match element_type:
		"fire":
			return "fire_arrow_charged"
		"ice", "wind", "lightning":
			return element_type
		"alchemy_acid":
			return "fire"
		"alchemy_flare":
			return "ice"
		"alchemy_shrapnel":
			return "wind"
		"alchemy_ward":
			return "lightning"
		_:
			return ""


func _physics_process(delta: float) -> void:
	if _detonated:
		return

	_timer -= delta
	var t: float = clampf(1.0 - (_timer / maxf(telegraph_duration, 0.01)), 0.0, 1.0)
	warning_ring.scale = Vector2.ONE * (0.72 + 0.28 * t)
	warning_fill.modulate.a = 0.25 + 0.55 * t

	if _timer <= 0.0:
		_detonate()


func _detonate() -> void:
	_detonated = true
	warning_ring.visible = false
	warning_fill.visible = false
	var vfx_key: String = _resolve_element_vfx_key()
	if not vfx_key.is_empty():
		burst_ring.visible = false
		burst_outline.visible = false
		ElementVfx.spawn_hit(get_parent(), global_position, vfx_key, 0.0, radius)
	else:
		burst_ring.visible = true
		burst_outline.visible = true
		burst_ring.scale = Vector2(0.3, 0.3)
		burst_outline.scale = Vector2(0.3, 0.3)

	# Delete enemy projectiles inside radius for iron / azure_aura / alchemy_flare
	if element_type in ["iron", "azure_aura", "alchemy_flare"]:
		for area in hit_area.get_overlapping_areas():
			if area is Projectile and not area.is_reflected and not area.is_consumed():
				area.consume()

	if element_type == "alchemy_acid":
		_spawn_mini_acid_pool()
	elif element_type == "alchemy_shrapnel":
		_spawn_shrapnel_burst()

	for body in hit_area.get_overlapping_bodies():
		if not is_instance_valid(body):
			continue
		_apply_strike_to_enemy(body)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(burst_ring, "scale", Vector2(1.12, 1.12), 0.22)
	tw.tween_property(burst_outline, "scale", Vector2(1.22, 1.22), 0.28)
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(queue_free)


func _spawn_mini_acid_pool() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var active_acid_count: int = 0
	for node in get_tree().get_nodes_in_group("sanctum_deployables"):
		if node is SanctumDeployable and is_instance_valid(node) and not node.is_queued_for_deletion():
			if node.deploy_type == "acid":
				active_acid_count += 1
	if active_acid_count >= 6:
		return
	var pool := SanctumDeployable.new()
	pool.global_position = global_position
	pool.deploy_type = "acid"
	pool.radius = maxf(68.0, radius * 0.78)
	pool.duration = 4.0
	pool.tick_damage = damage * 0.55
	pool.owner_player = owner_player
	host.call_deferred("add_child", pool)


func _spawn_shrapnel_burst() -> void:
	var pool := PlayerProjectilePool.get_or_create(get_tree())
	if pool == null:
		return
	var params: Dictionary = {
		"kind": "shard",
		"damage": damage * 0.85,
		"speed": 620.0,
		"knockback_force": 190.0,
		"size_scale": 1.0,
		"pierce_left": 2,
		"ricochet_left": 0,
		"lifetime": 1.2,
		"element_type": "wind",
		"color": COLOR_ALCHEMY_SHRAPNEL,
		"owner_player": owner_player,
	}
	pool.spawn_radial_burst(global_position, 8, params, randf() * TAU)


func _apply_strike_to_enemy(target: Node2D) -> void:
	var outward: Vector2 = (target.global_position - global_position).normalized()
	if outward.length_squared() < 0.001:
		outward = Vector2.RIGHT
	target.set_meta("last_hit_by", "player")

	match element_type:
		"fire":
			_deal_damage(target, damage * 2.0, outward, 120.0)
			if target.has_method("apply_burn"):
				target.apply_burn(24.0, 3.0)
		"lightning":
			_deal_damage(target, damage * 1.8, outward, 90.0)
			if target.has_method("apply_stun"):
				target.apply_stun(0.6)
		"ice":
			_deal_damage(target, damage * 1.6, outward, 90.0)
			if target.has_method("apply_frost"):
				target.apply_frost(0.65, 3.0)
			if target.has_method("apply_freeze"):
				target.apply_freeze(2.2, 0.55)
		"wind":
			_deal_damage(target, damage * 1.6, outward, 420.0)
		"iron":
			_deal_damage(target, damage * 2.2, outward, 240.0)
			if target.has_method("apply_stun"):
				target.apply_stun(0.8)
		"azure_aura":
			_deal_damage(target, damage * 2.2, outward, 240.0)
			target.set_meta("armor_shred_until", Time.get_ticks_usec() + 4_000_000)
			target.set_meta("armor_shred_mult", 1.20)
			if not target.get("is_boss") and target.has_method("apply_stun"):
				target.apply_stun(0.6)
		"alchemy_acid":
			_deal_damage(target, damage * 2.0, outward, 120.0)
			target.set_meta("armor_shred_until", Time.get_ticks_usec() + 4_000_000)
			target.set_meta("armor_shred_mult", 1.30)
		"alchemy_flare":
			_deal_damage(target, damage * 2.1, outward, 200.0)
			if target.has_method("apply_freeze"):
				target.apply_freeze(0.85)
			elif not target.get("is_boss") and target.has_method("apply_stun"):
				target.apply_stun(0.7)
		"alchemy_shrapnel":
			_deal_damage(target, damage * 1.9, outward, 220.0)
		"alchemy_ward":
			_deal_damage(target, damage * 1.9, outward, 160.0)
			if not target.get("is_boss") and target.has_method("apply_stun"):
				target.apply_stun(0.45)
		_:
			_deal_damage(target, damage * 1.8, outward, 120.0)


func _deal_damage(target: Node2D, amount: float, kb_dir: Vector2, kb_force: float) -> void:
	if target is EnemyBase:
		target.take_damage(amount, kb_dir, kb_force)
	elif target.has_method("take_damage"):
		target.take_damage(amount)
