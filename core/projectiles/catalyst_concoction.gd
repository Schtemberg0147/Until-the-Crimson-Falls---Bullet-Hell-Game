class_name CatalystConcoction
extends Node2D

const FORMULA_COLORS: Dictionary = {
	"acid": Color("#6be85a"),
	"flare": Color("#ffd24c"),
	"shrapnel": Color("#e0a85c"),
	"ward": Color("#4ce8b4"),
}

var start_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var formula: String = "acid"
var flight_duration: float = 0.24
var base_damage: float = 20.0
var aoe_mult: float = 1.0
var owner_player: Node2D = null

var _elapsed: float = 0.0
var _detonated: bool = false
var _flask_node: Node2D
var _flask_sprite: Sprite2D
var _reticle_ring: Line2D
var _trail_line: Line2D
var _trail_points: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	z_index = 8
	var col: Color = FORMULA_COLORS.get(formula, FORMULA_COLORS["acid"])
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_reticle_ring = Line2D.new()
	_reticle_ring.material = mat
	_reticle_ring.global_position = target_pos
	_reticle_ring.closed = true
	_reticle_ring.width = 2.4
	_reticle_ring.default_color = Color(col.r, col.g, col.b, 0.72)
	var r_pts := PackedVector2Array()
	for i in range(20):
		r_pts.append(Vector2.from_angle(TAU * float(i) / 20.0) * 65.0)
	_reticle_ring.points = r_pts
	add_child(_reticle_ring)

	_trail_line = Line2D.new()
	_trail_line.material = mat
	_trail_line.width = 4.0
	_trail_line.default_color = Color(col.r, col.g, col.b, 0.65)
	add_child(_trail_line)

	_flask_node = Node2D.new()
	_flask_node.global_position = start_pos
	add_child(_flask_node)

	var flask_key: String = FormulaVfx.key_of(formula) + "_charged"
	_flask_sprite = Sprite2D.new()
	_flask_sprite.texture = FormulaVfx.get_sheet_texture(flask_key)
	_flask_sprite.hframes = FormulaVfx.FLASK_FRAMES
	_flask_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flask_sprite.material = mat
	_flask_sprite.scale = Vector2.ONE * 1.5 # the oversized catalyst vessel
	_flask_node.add_child(_flask_sprite)

	_trail_points.append(start_pos)
	if get_parent() != null:
		ElementVfx.spawn_hit(get_parent(), start_pos, FormulaVfx.key_of(formula), (target_pos - start_pos).angle(), 28.0)


func _physics_process(delta: float) -> void:
	if _detonated:
		return

	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(flight_duration, 0.01), 0.0, 1.0)
	var pos: Vector2 = start_pos.lerp(target_pos, t) + Vector2(0.0, -sin(t * PI) * 64.0)
	var vel: Vector2 = (target_pos - start_pos) + Vector2(0.0, -cos(t * PI) * PI * 64.0)
	_flask_node.global_position = pos
	if not vel.is_zero_approx():
		_flask_node.rotation = vel.angle()
	if is_instance_valid(_flask_sprite):
		_flask_sprite.frame = int(_elapsed * 18.0) % FormulaVfx.FLASK_FRAMES

	_trail_points.append(pos)
	if _trail_points.size() > 10:
		_trail_points.remove_at(0)
	_trail_line.points = _trail_points
	_reticle_ring.scale = Vector2.ONE * lerpf(1.15, 0.78, t)

	if t >= 1.0:
		_detonate()


func _detonate() -> void:
	_detonated = true
	var fx_parent: Node = get_parent()
	var col: Color = FORMULA_COLORS.get(formula, FORMULA_COLORS["acid"])

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_formula_" + formula, 0.86, 1.5)
	var feel: Node = get_node_or_null("/root/CombatFeel")
	if feel != null and feel.has_method("shake_radial"):
		feel.shake_radial(5.0, 0.12)

	var has_phosphor: bool = _has_upgrade("phosphor_reagent")
	var has_pike: bool = _has_upgrade("inscribed_pike")
	var has_conc: bool = _has_blessing("concentrated_vial")
	var has_inscribed: bool = _has_blessing("inscribed_scroll")
	var has_leylines: bool = _has_blessing("luminous_leylines")
	var has_needle_storm: bool = _has_blessing("needle_storm")

	var elem_key: String = FormulaVfx.key_of(formula)
	var ult_gained: float = 0.0
	match formula:
		"acid":
			var r: float = 145.0 * aoe_mult * (1.25 if has_phosphor else 1.0) * (1.25 if has_conc else 1.0)
			if fx_parent != null:
				ElementVfx.spawn_hit(fx_parent, target_pos, elem_key, 0.0, r)
			ult_gained += _splash_enemies(target_pos, r, base_damage * 1.6, 160.0, 0.0, true, 1.35, 5_000_000)
			if fx_parent != null:
				var pool := SanctumDeployable.new()
				pool.global_position = target_pos
				pool.deploy_type = "acid"
				pool.radius = r
				pool.duration = 7.5 + (2.0 if has_phosphor else 0.0)
				pool.light_scale = 1.45 if has_phosphor else 1.2
				pool.is_charged = true
				pool.tick_damage = base_damage * 0.95 * (1.25 if has_pike else 1.0)
				pool.owner_player = owner_player
				fx_parent.add_child(pool)
		"flare":
			var r: float = 185.0 * aoe_mult * (1.25 if has_phosphor else 1.0)
			if fx_parent != null:
				ElementVfx.spawn_hit(fx_parent, target_pos, elem_key, 0.0, r)
			_erase_bullets_in_radius(target_pos, r)
			ult_gained += _splash_enemies(target_pos, r, base_damage * 2.4, 320.0, 1.5, false, 1.0, 0, 1.1)
			if fx_parent != null:
				var lantern := SanctumDeployable.new()
				lantern.global_position = target_pos
				lantern.deploy_type = "flare"
				lantern.skip_initial_detonation = true
				lantern.custom_duration_override = 6.5 + (2.0 if has_phosphor else 0.0)
				lantern.radius = 160.0 * aoe_mult * (1.25 if has_phosphor else 1.0)
				lantern.light_scale = 2.0
				lantern.is_charged = true
				lantern.tick_damage = base_damage
				lantern.owner_player = owner_player
				fx_parent.add_child(lantern)
		"shrapnel":
			var r: float = 120.0 * aoe_mult
			if fx_parent != null:
				ElementVfx.spawn_hit(fx_parent, target_pos, elem_key, 0.0, r)
			ult_gained += _splash_enemies(target_pos, r, base_damage * 1.8, 340.0, 0.0, false, 1.0, 0)
			if fx_parent != null:
				var tornado := SanctumDeployable.new()
				tornado.global_position = target_pos
				tornado.deploy_type = "shrapnel"
				tornado.skip_initial_detonation = true
				tornado.is_charged = true
				tornado.radius = r
				tornado.tick_damage = base_damage
				tornado.owner_player = owner_player
				fx_parent.add_child(tornado)
			var proj_pool := PlayerProjectilePool.get_or_create(get_tree())
			if proj_pool != null:
				var fx: Variant = owner_player.get("_blessing_fx") if is_instance_valid(owner_player) else null
				var count: int = 12 if has_needle_storm else 8
				var shard_dmg_mult: float = 0.75 if has_needle_storm else 1.0
				var spd_mult: float = float(fx.get_projectile_speed_mult()) if fx != null else 1.0
				var kb_mult: float = float(fx.get_knockback_multiplier()) if fx != null else 1.0
				var size_mult: float = float(fx.get_size_multiplier()) if fx != null else 1.0
				var bonus_pierce: int = mini(4, int(fx.get_bonus_pierce())) if fx != null else 0
				var bonus_ricochet: int = mini(2, int(fx.get_ricochet_count())) if fx != null else 0
				var params: Dictionary = {
					"kind": "shard",
					"damage": base_damage * 1.10 * shard_dmg_mult,
					"speed": 660.0 * spd_mult,
					"knockback_force": 230.0 * kb_mult,
					"size_scale": size_mult,
					"pierce_left": 2 + bonus_pierce,
					"ricochet_left": bonus_ricochet,
					"infinite_pierce_on_kill": false,
					"proc_depth": 1,
					"can_refract": false,
					"lifetime": 1.45,
					"is_charged": true,
					"is_crit": true,
					"element_type": "shrapnel", # flies as a brass needle (ElementVfx.ORB)
					"color": col,
					"owner_player": owner_player,
				}
				proj_pool.spawn_radial_burst(target_pos, count, params, randf() * TAU)
		_: # "ward"
			var r: float = 155.0 * aoe_mult * (1.30 if has_inscribed else 1.0)
			if fx_parent != null:
				ElementVfx.spawn_hit(fx_parent, target_pos, elem_key, 0.0, r)
			_erase_bullets_in_radius(target_pos, r)
			ult_gained += _splash_enemies(target_pos, r, base_damage * 1.4, 320.0, 0.0, false, 1.0, 0)
			if is_instance_valid(owner_player) and owner_player.has_method("_refund_guard"):
				owner_player._refund_guard(20.0)
			var max_wards: int = 3 + (1 if has_inscribed else 0) + (1 if has_leylines else 0)
			var existing_wards: Array[Node] = get_tree().get_nodes_in_group("shirou_wards")
			while existing_wards.size() >= max_wards:
				var oldest: Node = existing_wards.pop_front()
				if is_instance_valid(oldest):
					oldest.queue_free()
			if fx_parent != null:
				var ward := SanctumDeployable.new()
				ward.global_position = target_pos
				ward.deploy_type = "ward"
				ward.is_charged = true
				ward.radius = 135.0 * aoe_mult * (1.30 if has_inscribed else 1.0)
				ward.duration = 9.0 + (3.0 if has_inscribed else 0.0)
				ward.light_scale = 1.45
				ward.tick_damage = base_damage * 0.95 * (1.25 if has_pike else 1.0)
				ward.owner_player = owner_player
				fx_parent.add_child(ward)

	if ult_gained > 0.0 and is_instance_valid(owner_player) and owner_player.has_method("add_ult_energy"):
		owner_player.add_ult_energy(minf(15.0, ult_gained))

	queue_free()


func _splash_enemies(
	center: Vector2,
	r: float,
	dmg: float,
	kb: float,
	stun_dur: float,
	apply_shred: bool,
	shred_mult: float,
	shred_usec: int,
	freeze_dur: float = 0.0
) -> float:
	var r_sq: float = r * r
	var ult_sum: float = 0.0
	var expire_usec: int = Time.get_ticks_usec() + shred_usec
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if e.global_position.distance_squared_to(center) > r_sq:
			continue
		var final_dmg: float = dmg
		var is_crit: bool = false
		if is_instance_valid(owner_player) and owner_player.has_method("compute_blessing_hit_payload"):
			var payload: Dictionary = owner_player.compute_blessing_hit_payload(e, dmg, false)
			final_dmg = float(payload.get("damage", dmg))
			is_crit = bool(payload.get("is_crit", false))
		e.set_meta("last_hit_by", "player")
		if apply_shred:
			e.set_meta("armor_shred_until", expire_usec)
			e.set_meta("armor_shred_mult", shred_mult)
		var push: Vector2 = (e.global_position - center).normalized()
		if push.length_squared() < 0.001:
			push = Vector2.RIGHT
		if e is EnemyBase:
			e.take_damage(final_dmg, push, kb, is_crit)
			if freeze_dur > 0.0:
				e.apply_freeze(freeze_dur)
			elif stun_dur > 0.0 and not e.is_boss:
				e.apply_stun(stun_dur)
		elif e.has_method("take_damage"):
			e.take_damage(final_dmg)
			if freeze_dur > 0.0 and e.has_method("apply_freeze"):
				e.apply_freeze(freeze_dur)
			elif stun_dur > 0.0 and e.get("is_boss") != true and e.has_method("apply_stun"):
				e.apply_stun(stun_dur)
		ult_sum += 3.0
	for prop_n in get_tree().get_nodes_in_group("destructible_props"):
		var prop := prop_n as Node2D
		if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
			continue
		if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
			continue
		if prop.global_position.distance_squared_to(center) <= r_sq and prop.has_method("take_damage"):
			prop.take_damage(dmg)
	return minf(15.0, ult_sum)


func _erase_bullets_in_radius(center: Vector2, r: float) -> void:
	var r_sq: float = r * r
	for container in get_tree().get_nodes_in_group("projectiles_container"):
		for child in container.get_children():
			if child is Projectile and not child.is_reflected and not child.is_consumed():
				if child.global_position.distance_squared_to(center) <= r_sq:
					child.consume()


func _has_upgrade(upgrade_id: String) -> bool:
	if not is_instance_valid(owner_player) or not owner_player.has_method("get_upgrade_rank"):
		return false
	return int(owner_player.get_upgrade_rank(upgrade_id)) > 0


func _has_blessing(blessing_id: String) -> bool:
	if not is_instance_valid(owner_player):
		return false
	var fx: Variant = owner_player.get("_blessing_fx")
	return fx != null and fx.has_b(blessing_id)
