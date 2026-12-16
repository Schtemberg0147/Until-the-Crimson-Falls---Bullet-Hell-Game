class_name StarfallZone
extends Area2D

const ELEMENT_COLORS: Dictionary = {
	"fire": Color("#ff6b2b"),
	"ice": Color("#5ce1ff"),
	"wind": Color("#6effb8"),
	"lightning": Color("#ffe853"),
}

@export var radius: float = 135.0
@export var tick_damage: float = 14.0
@export var total_ticks: int = 6
@export var total_duration: float = 1.5
@export var element_type: String = "fire"

var owner_player: Node2D = null

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var ring_line: Line2D = $RingLine
@onready var zone_fill: Polygon2D = $ZoneFill

var _ticks_done: int = 0
var _tick_interval: float = 0.25
var _tick_timer: float = 0.08
var _ult_gained: float = 0.0
var _finishing: bool = false
var _elem_color: Color = Color("#ff6b2b")
var _zone_light: PointLight2D


func _ready() -> void:
	_tick_interval = total_duration / maxf(float(total_ticks), 1.0)
	_tick_timer = 0.08
	_elem_color = ELEMENT_COLORS.get(element_type, Color("#ffd95a"))

	var unique_circle := CircleShape2D.new()
	unique_circle.radius = radius
	collision_shape.shape = unique_circle

	var visual_scale: float = radius / 110.0
	ring_line.scale = Vector2.ONE * visual_scale
	zone_fill.scale = Vector2.ONE * visual_scale

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	ring_line.material = mat
	zone_fill.material = mat
	ring_line.default_color = Color(_elem_color.r, _elem_color.g, _elem_color.b, 0.92)
	zone_fill.color = Color(_elem_color.r, _elem_color.g, _elem_color.b, 0.18)

	_zone_light = PointLight2D.new()
	_zone_light.texture = SanctumDeployable.create_radial_light_texture(256)
	_zone_light.color = _elem_color.lerp(Color.WHITE, 0.25)
	_zone_light.energy = 1.25
	_zone_light.texture_scale = (radius / 70.0) * 1.45
	add_child(_zone_light)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_cast_" + element_type, 1.05)


func _physics_process(delta: float) -> void:
	if _finishing:
		return

	if element_type == "wind":
		_apply_wind_vortex(delta)

	_tick_timer -= delta
	if _tick_timer <= 0.0 and _ticks_done < total_ticks:
		_do_volley_tick()
		_ticks_done += 1
		_tick_timer = _tick_interval

	if _ticks_done >= total_ticks:
		_trigger_finale()


func _apply_wind_vortex(delta: float) -> void:
	var r_sq: float = radius * radius
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if bool(e.get("is_boss")):
			continue
		var to_center: Vector2 = global_position - e.global_position
		var dist_sq: float = to_center.length_squared()
		if dist_sq <= r_sq:
			var dist: float = sqrt(dist_sq)
			if dist > 28.0:
				var step: float = minf(dist - 28.0, 140.0 * delta)
				e.global_position += to_center.normalized() * step

	for container in get_tree().get_nodes_in_group("projectiles_container"):
		for child in container.get_children():
			if child is Projectile and not child.is_reflected and not child.is_consumed():
				if child.global_position.distance_squared_to(global_position) <= r_sq:
					child.consume()


func _do_volley_tick() -> void:
	_spawn_falling_streaks()

	var r_sq: float = radius * radius
	var lightning_origin: Node2D = null

	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if e.global_position.distance_squared_to(global_position) > r_sq:
			continue

		e.set_meta("last_hit_by", "player")
		var raw_dmg: float = tick_damage * (1.20 if element_type == "fire" else 1.0)
		var final_dmg: float = raw_dmg
		var is_crit: bool = false
		if is_instance_valid(owner_player) and owner_player.has_method("compute_blessing_hit_payload"):
			var payload: Dictionary = owner_player.compute_blessing_hit_payload(e, raw_dmg, false)
			final_dmg = float(payload.get("damage", raw_dmg))
			is_crit = bool(payload.get("is_crit", false))

		var push_dir: Vector2 = (e.global_position - global_position).normalized()
		var kb_force: float = 45.0
		if element_type == "wind":
			push_dir = (global_position - e.global_position).normalized()
			kb_force = 35.0
		if push_dir.length_squared() < 0.001:
			push_dir = Vector2.RIGHT

		if e is EnemyBase:
			e.take_damage(final_dmg, push_dir, kb_force, is_crit)
		elif e.has_method("take_damage"):
			e.take_damage(final_dmg)

		match element_type:
			"fire":
				if e.has_method("apply_burn"):
					e.apply_burn(18.0, 3.0)
			"ice":
				if e.has_method("apply_frost"):
					e.apply_frost(0.50, 2.5)
				if e.has_method("apply_freeze"):
					e.apply_freeze(1.8, 0.35)
			"lightning":
				if not bool(e.get("is_boss")) and e.has_method("apply_stun"):
					e.apply_stun(0.35)
				if lightning_origin == null:
					lightning_origin = e

		if is_instance_valid(owner_player):
			if owner_player.has_method("apply_on_hit_buffs"):
				owner_player.apply_on_hit_buffs(e, false, element_type)
			if _ult_gained < 15.0 and owner_player.has_method("add_ult_energy"):
				var grant: float = minf(2.0, 15.0 - _ult_gained)
				owner_player.add_ult_energy(grant)
				_ult_gained += grant

	if element_type == "lightning" and _ticks_done % 2 == 1 and is_instance_valid(lightning_origin):
		_chain_lightning_from(lightning_origin)

	var prop_dmg: float = tick_damage * (1.20 if element_type == "fire" else 1.0)
	for prop_n in get_tree().get_nodes_in_group("destructible_props"):
		var prop := prop_n as Node2D
		if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
			continue
		if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
			continue
		if prop.global_position.distance_squared_to(global_position) <= r_sq and prop.has_method("take_damage"):
			prop.take_damage(prop_dmg)


func _chain_lightning_from(origin_enemy: Node2D) -> void:
	var candidates: Array[Node2D] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e != null and e != origin_enemy and is_instance_valid(e) and not e.is_queued_for_deletion() and e.get("_is_dead") != true:
			if e.global_position.distance_to(origin_enemy.global_position) <= 260.0:
				candidates.append(e)
	candidates.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(origin_enemy.global_position) < b.global_position.distance_squared_to(origin_enemy.global_position)
	)
	var points: Array[Vector2] = [origin_enemy.global_position]
	var chain_dmg: float = tick_damage * 0.90
	var count: int = 0
	for target in candidates:
		if count >= 3:
			break
		points.append(target.global_position)
		target.set_meta("last_hit_by", "player")
		if target is EnemyBase:
			target.take_damage(chain_dmg, Vector2.ZERO, 30.0)
		elif target.has_method("take_damage"):
			target.take_damage(chain_dmg)
		count += 1
	var fx_parent: Node = get_parent()
	if fx_parent != null and points.size() >= 2:
		LightningBolt.spawn_arc(fx_parent, points, _elem_color)


func _trigger_finale() -> void:
	if _finishing:
		return
	_finishing = true
	set_physics_process(false)

	var fx_parent: Node = get_parent()
	if fx_parent != null:
		var burst_look: String = "fire_arrow_charged" if element_type == "fire" else element_type
		ElementVfx.spawn_hit(fx_parent, global_position, burst_look, 0.0, radius)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_spell_impact", 0.92, 1.0)
	var feel: Node = get_node_or_null("/root/CombatFeel")
	if feel != null and feel.has_method("shake_radial"):
		feel.shake_radial(4.5, 0.10)

	match element_type:
		"fire":
			var r_sq: float = (radius * 1.15) * (radius * 1.15)
			var burst_dmg: float = tick_damage * 2.2
			for node in get_tree().get_nodes_in_group("enemies"):
				var e := node as Node2D
				if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
					continue
				if e.global_position.distance_squared_to(global_position) <= r_sq:
					e.set_meta("last_hit_by", "player")
					var push: Vector2 = (e.global_position - global_position).normalized()
					if e is EnemyBase:
						e.take_damage(burst_dmg, push, 160.0, true)
					elif e.has_method("take_damage"):
						e.take_damage(burst_dmg)
					if e.has_method("apply_burn"):
						e.apply_burn(22.0, 3.0)
			for prop_n in get_tree().get_nodes_in_group("destructible_props"):
				var prop := prop_n as Node2D
				if prop != null and is_instance_valid(prop) and not prop.is_queued_for_deletion():
					if (not prop.has_method("is_destructible_intact") or prop.is_destructible_intact()) and prop.global_position.distance_squared_to(global_position) <= r_sq and prop.has_method("take_damage"):
						prop.take_damage(burst_dmg)
		"ice":
			if fx_parent != null:
				for i in range(3):
					var dir: Vector2 = Vector2.from_angle(TAU * float(i) / 3.0)
					KitVfx.spawn_frost_trail_patch(fx_parent, global_position + dir * 16.0, global_position + dir * (radius * 0.95), 44.0, 0.45, 3.0)
		"wind":
			var pool := PlayerProjectilePool.get_or_create(get_tree())
			if pool != null:
				var params: Dictionary = {
					"kind": "wave",
					"damage": tick_damage * 1.3,
					"speed": 620.0,
					"knockback_force": 210.0,
					"size_scale": 1.0,
					"pierce_left": 3,
					"ricochet_left": 0,
					"clears_bullets": true,
					"lifetime": 1.35,
					"element_type": "wind",
					"color": _elem_color,
					"owner_player": owner_player,
				}
				pool.spawn_radial_burst(global_position, 6, params, randf() * TAU)
		"lightning":
			var r_sq: float = (radius * 1.1) * (radius * 1.1)
			var burst_dmg: float = tick_damage * 1.6
			for node in get_tree().get_nodes_in_group("enemies"):
				var e := node as Node2D
				if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
					continue
				if e.global_position.distance_squared_to(global_position) <= r_sq:
					e.set_meta("last_hit_by", "player")
					var push: Vector2 = (e.global_position - global_position).normalized()
					if e is EnemyBase:
						e.take_damage(burst_dmg, push, 120.0, true)
					elif e.has_method("take_damage"):
						e.take_damage(burst_dmg)
					if not bool(e.get("is_boss")) and e.has_method("apply_stun"):
						e.apply_stun(0.5)
			for prop_n in get_tree().get_nodes_in_group("destructible_props"):
				var prop := prop_n as Node2D
				if prop != null and is_instance_valid(prop) and not prop.is_queued_for_deletion():
					if (not prop.has_method("is_destructible_intact") or prop.is_destructible_intact()) and prop.global_position.distance_squared_to(global_position) <= r_sq and prop.has_method("take_damage"):
						prop.take_damage(burst_dmg)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	if is_instance_valid(_zone_light):
		tw.tween_property(_zone_light, "energy", 0.0, 0.25)
	tw.chain().tween_callback(queue_free)


func _spawn_falling_streaks() -> void:
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var streak_col: Color = _elem_color.lerp(Color.WHITE, 0.35)
	var fx_parent: Node = get_parent()
	for _i in range(4):
		var angle: float = randf() * TAU
		var dist: float = sqrt(randf()) * maxf(16.0, radius - 10.0)
		var impact: Vector2 = Vector2.from_angle(angle) * dist
		var start: Vector2 = impact + Vector2(randf_range(-18.0, 18.0), -105.0)

		var streak := Line2D.new()
		streak.material = mat
		streak.width = 3.2
		streak.default_color = Color(streak_col.r, streak_col.g, streak_col.b, 0.96)
		streak.points = PackedVector2Array([start, impact])
		add_child(streak)

		var tw := streak.create_tween()
		tw.tween_property(streak, "modulate:a", 0.0, 0.18)
		tw.tween_callback(streak.queue_free)

		if fx_parent != null:
			ElementVfx.spawn_hit(fx_parent, global_position + impact, element_type, randf() * TAU, 34.0)
