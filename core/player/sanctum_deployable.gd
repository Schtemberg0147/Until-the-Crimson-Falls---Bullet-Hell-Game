class_name SanctumDeployable
extends Area2D

const LAYER_ENEMIES: int = 1 << 2
const LAYER_ENEMY_PROJECTILES: int = 1 << 3

var deploy_type: String = "acid" # "acid" | "flare" | "shrapnel" | "ward" | "flask"
var radius: float = 85.0
var duration: float = 6.0
var tick_damage: float = 12.0
var is_charged: bool = false
var light_scale: float = 1.0
var skip_initial_detonation: bool = false
var custom_duration_override: float = -1.0
var owner_player: Node2D = null

var _elapsed: float = 0.0
var _tick_timer: float = 0.08
var _turret_timer: float = 0.35
var _warm_light: PointLight2D
var _tornado_burst: bool = false


static func create_radial_light_texture(size: int = 256) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.45),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _ready() -> void:
	add_to_group("sanctum_deployables")
	if deploy_type == "ward":
		add_to_group("shirou_wards")
	z_index = -2
	collision_layer = 16 # Layer 5 player_attacks
	collision_mask = LAYER_ENEMIES | LAYER_ENEMY_PROJECTILES
	monitorable = false

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	col.shape = shape
	add_child(col)

	# Shirou's kit art (FormulaVfx): acid pool, flare burst and lantern, shrapnel canister, ward seal.
	# The flare burst and the shrapnel blast reach past / short of the zone itself, as their damage does.
	FormulaVfx.attach(self, deploy_type, radius * (1.15 if deploy_type == "flare" else (0.85 if deploy_type == "shrapnel" else 1.0)), is_charged)

	# The landing hits the camera; a full charge lands far harder.
	var feel: Node = get_node_or_null("/root/CombatFeel")
	if feel != null:
		feel.shake_radial(6.5 if is_charged else 2.4, 0.2 if is_charged else 0.1)
		if is_charged:
			feel.hitstop_light()

	# Shirou Passive: Attach a warm PointLight2D to illuminate Fog of War
	_warm_light = PointLight2D.new()
	_warm_light.texture = create_radial_light_texture(256)
	_warm_light.color = _get_light_color()
	_warm_light.energy = 1.45 if deploy_type == "flare" else 1.15
	_warm_light.texture_scale = (radius / 70.0) * (1.85 if deploy_type == "flare" else 1.45) * light_scale
	add_child(_warm_light)

	area_entered.connect(_on_area_entered)

	# Formula-specific instant detonation effects
	if deploy_type == "flare":
		duration = custom_duration_override if custom_duration_override > 0.0 else 5.0
		if not skip_initial_detonation:
			call_deferred("_detonate_phosphor_flare")
	elif deploy_type == "shrapnel":
		duration = 1.3 if is_charged else 0.45 # long enough for the charged mine to build pressure and blow
		if not skip_initial_detonation:
			call_deferred("_detonate_shrapnel_canister")


func _get_light_color() -> Color:
	match deploy_type:
		"acid", "flask":
			return Color(0.68, 1.0, 0.62, 1.0)
		"flare":
			return Color(1.0, 0.92, 0.60, 1.0)
		"shrapnel":
			return Color(1.0, 0.78, 0.45, 1.0)
		_: # ward
			return Color(0.72, 1.0, 0.86, 1.0)


func _detonate_phosphor_flare() -> void:
	var r_sq: float = (radius * 1.15) * (radius * 1.15)
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e.global_position.distance_squared_to(global_position) <= r_sq:
			e.set_meta("last_hit_by", "player")
			var push: Vector2 = (e.global_position - global_position).normalized()
			if e is EnemyBase:
				e.take_damage(tick_damage * 1.85, push, 340.0, is_charged)
				if not e.is_boss:
					e.apply_stun(0.85 if is_charged else 0.55) # the phosphor flash blinds
			elif e.has_method("take_damage"):
				e.take_damage(tick_damage * 1.85)
	for prop_n in get_tree().get_nodes_in_group("destructible_props"):
		var prop := prop_n as Node2D
		if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
			continue
		if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
			continue
		if prop.global_position.distance_squared_to(global_position) <= r_sq and prop.has_method("take_damage"):
			prop.take_damage(tick_damage * 1.85)


func _detonate_shrapnel_canister() -> void:
	var pool := PlayerProjectilePool.get_or_create(get_tree())
	if pool == null:
		return
	var fx: Variant = owner_player.get("_blessing_fx") if is_instance_valid(owner_player) else null
	var count: int = 8
	var pierce: int = 2
	var ricochet: int = 0
	var kb: float = 210.0
	var shard_dmg_mult: float = 1.0
	if fx != null:
		pierce += mini(4, int(fx.get_bonus_pierce()))
		ricochet = mini(2, int(fx.get_ricochet_count()))
		kb *= float(fx.get_knockback_multiplier())
		if fx.has_b("needle_storm"):
			count = 12
			shard_dmg_mult = 0.75
	var params: Dictionary = {
		"kind": "shard",
		"damage": tick_damage * 1.15 * shard_dmg_mult,
		"speed": 620.0 * (float(fx.get_projectile_speed_mult()) if fx != null else 1.0),
		"knockback_force": kb,
		"size_scale": float(fx.get_size_multiplier()) if fx != null else 1.0,
		"pierce_left": pierce,
		"ricochet_left": ricochet,
		"infinite_pierce_on_kill": false,
		"proc_depth": 1,
		"can_refract": false,
		"lifetime": 1.35,
		"is_charged": is_charged,
		"is_crit": is_charged,
		"color": Color("#e0a85c"),
		"element_type": "shrapnel", # flies as a brass needle (ElementVfx.ORB)
		"owner_player": owner_player,
	}
	pool.spawn_radial_burst(global_position, count, params, randf() * TAU)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= duration:
		queue_free()
		return

	var fade_time: float = minf(0.8, duration * 0.35) # short bursts keep their art bright until the end
	if duration - _elapsed < fade_time:
		var fade: float = clampf((duration - _elapsed) / fade_time, 0.0, 1.0)
		modulate.a = fade
		_warm_light.energy = (1.45 if deploy_type == "flare" else 1.15) * fade

	if deploy_type in ["acid", "flask"]:
		_tick_timer -= delta
		if _tick_timer <= 0.0:
			_tick_timer = 0.45
			_apply_acid_pool_tick()
	elif deploy_type == "shrapnel" and is_charged:
		# The charged canister is a pressure mine: it drags foes in while it spins and vents, then blows in a second volley of needles.
		_pull_into_tornado(delta)
		if not _tornado_burst and _elapsed >= duration - 0.3:
			_tornado_burst = true
			_detonate_shrapnel_canister()
			var feel: Node = get_node_or_null("/root/CombatFeel")
			if feel != null:
				feel.shake_radial(5.0, 0.16)
	elif deploy_type == "ward":
		_turret_timer -= delta
		if _turret_timer <= 0.0:
			_turret_timer = 0.72
			_fire_ward_turret()


func _apply_acid_pool_tick() -> void:
	var expire_usec: int = Time.get_ticks_usec() + 1_100_000
	for body in get_overlapping_bodies():
		if not is_instance_valid(body):
			continue
		body.set_meta("last_hit_by", "player")
		# Corrosive Acid melts mob armor: +25% damage taken inside pool
		body.set_meta("armor_shred_until", expire_usec)
		body.set_meta("armor_shred_mult", 1.25)
		if body is EnemyBase:
			body.take_damage(tick_damage, Vector2.ZERO, 0.0, false, true)
		elif body.has_method("take_damage"):
			body.take_damage(tick_damage)
		if is_instance_valid(owner_player) and owner_player.has_method("add_ult_energy"):
			owner_player.add_ult_energy(1.0)


func _pull_into_tornado(delta: float) -> void:
	var reach: float = radius * 1.4
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as EnemyBase
		if e == null or not is_instance_valid(e) or e.is_boss or e.get("_is_dead") == true:
			continue
		var to_eye: Vector2 = global_position - e.global_position
		var d: float = to_eye.length()
		if d > reach or d < 8.0:
			continue
		var dir: Vector2 = to_eye / d
		# Drawn in and swirled round, harder near the eye.
		var pull: Vector2 = (dir + dir.orthogonal() * 0.8) * 1100.0 * delta * (1.0 - 0.5 * d / reach)
		e._knockback_velocity = (e._knockback_velocity + pull).limit_length(260.0)


func _fire_ward_turret() -> void:
	var pool := PlayerProjectilePool.get_or_create(get_tree())
	if pool == null:
		return
	var target: Node2D = _find_nearest_enemy(380.0)
	if not is_instance_valid(target):
		return
	var dir: Vector2 = (target.global_position - global_position).normalized()
	var fx: Variant = owner_player.get("_blessing_fx") if is_instance_valid(owner_player) else null
	var count: int = 2 if (fx != null and fx.has_b("twin_bolt_runes")) else 1
	var params: Dictionary = {
		"kind": "bolt",
		"damage": tick_damage * 1.45,
		"speed": 640.0,
		"knockback_force": 175.0,
		"size_scale": 1.0,
		"pierce_left": 2 + (int(fx.get_bonus_pierce()) if fx != null else 0),
		"ricochet_left": int(fx.get_ricochet_count()) if fx != null else 0,
		"homing_turn_speed": 6.5 if (fx != null and fx.has_b("twin_bolt_runes")) else 0.0,
		"proc_depth": 1,
		"can_refract": false,
		"lifetime": 1.4,
		"color": Color("#4ce8b4"),
		"element_type": "ward", # flies as a ward bolt (ElementVfx.ORB)
		"owner_player": owner_player,
	}
	pool.spawn_volley(global_position, dir, count, 12.0, params)


func _find_nearest_enemy(max_range: float) -> Node2D:
	var best: Node2D = null
	var best_sq: float = max_range * max_range
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		var d_sq: float = global_position.distance_squared_to(e.global_position)
		if d_sq < best_sq:
			best_sq = d_sq
			best = e
	return best


func _on_area_entered(area: Area2D) -> void:
	if deploy_type == "ward" and (is_charged or (is_instance_valid(owner_player) and owner_player.get("_blessing_fx") != null and owner_player.get("_blessing_fx").has_b("aegis_sanctuary"))):
		if area is Projectile and not area.is_reflected and not area.is_consumed():
			area.consume()
