class_name PooledProjectile
extends Area2D

const LAYER_WORLD: int = 1 << 0
const LAYER_ENEMIES: int = 1 << 2
const LAYER_ENEMY_PROJECTILES: int = 1 << 3

static var KIND_POLYS: Dictionary = {
	"bolt": PackedVector2Array([Vector2(-10, -2.5), Vector2(6, -3), Vector2(14, 0), Vector2(6, 3), Vector2(-10, 2.5)]),
	"wave": PackedVector2Array([Vector2(-10, -24), Vector2(6, -18), Vector2(16, 0), Vector2(6, 18), Vector2(-10, 24), Vector2(-2, 0)]),
	"shard": PackedVector2Array([Vector2(-7, -2), Vector2(2, -3.5), Vector2(11, 0), Vector2(2, 3.5), Vector2(-7, 2)]),
	"wisp": PackedVector2Array([Vector2(-8, 0), Vector2(0, -6), Vector2(10, 0), Vector2(0, 6)]),
	"vortex": PackedVector2Array([Vector2(-7, -4), Vector2(8, -2), Vector2(12, 0), Vector2(8, 2), Vector2(-7, 4)]),
}
static var KIND_TRAIL_POINTS: Dictionary = {
	"bolt": PackedVector2Array([Vector2.ZERO, Vector2(-34.0, 0.0)]),
	"wisp": PackedVector2Array([Vector2.ZERO, Vector2(-24.0, 0.0)]),
	"other": PackedVector2Array([Vector2.ZERO, Vector2(-18.0, 0.0)]),
}

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var outer_visual: Polygon2D = $OuterVisual
@onready var core_visual: Polygon2D = $CoreVisual
@onready var trail_line: Line2D = $TrailLine
@onready var element_visual: ElementVfx = $ElementVisual

var active: bool = false
var kind: String = "bolt"
var direction: Vector2 = Vector2.RIGHT
var speed: float = 540.0
var damage: float = 16.0
var knockback_force: float = 190.0
var size_scale: float = 1.0
var pierce_left: int = 0
var ricochet_left: int = 0
var infinite_pierce_on_kill: bool = false
var dmg_per_pierce_bonus: float = 0.0
var speed_per_pierce_bonus: float = 0.0
var homing_turn_speed: float = 0.0
var lifetime: float = 2.0
var is_charged: bool = false
var clears_bullets: bool = false
var is_crit: bool = false
var prism_passed: bool = false
var proc_depth: int = 0
var can_refract: bool = true
var max_kill_pierces: int = 4
var bounce_damage_decay: float = 0.80
var leaves_frost_trail: bool = false
var detonate_on_contact: bool = false
var aoe_blast_radius: float = 0.0
var aoe_blast_type: String = "" # "" | "fire" | "ice" | "lightning"
var boss_dmg_mult: float = 1.0
var element_type: String = ""
var vfx_look: String = "" # look only (ElementVfx key), never gameplay: Kyle's shots fly as his own wave / lance
var color: Color = Color("#ffd95a")
var owner_player: Node2D = null
var pool_ref: Node = null

var _time_alive: float = 0.0
var _frost_trail_timer: float = 0.0
var _frost_trail_from: Vector2 = Vector2.ZERO
var _blast_detonated: bool = false
var _hit_ids: Dictionary = {}
var _target_enemy: Node2D = null
var _pierce_count: int = 0
var _kill_pierces_used: int = 0
var _circle_shape: CircleShape2D = null
var _prev_pos: Vector2 = Vector2.ZERO
var _pending_spawn_sweep: bool = false
var _spawn_origin: Vector2 = Vector2.ZERO
var _sweep_candidates: Array[EnemyBase] = []
var _sweep_hits: Array[Dictionary] = []
var _last_vfx_look: String = ""
var _slot_id: int = 0
var _last_kind: String = ""
var _last_radius: float = 9.0
var _last_elemental: int = -1
var _last_mask: int = -1
var _want_monitoring: bool = false
var _want_monitorable: bool = false
var _last_sweep_pos: Vector2 = Vector2.ZERO
var _kyle_look: bool = false


func _ready() -> void:
	_circle_shape = CircleShape2D.new()
	_circle_shape.radius = 9.0
	collision_shape.shape = _circle_shape
	collision_shape.disabled = false
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	if is_instance_valid(element_visual):
		element_visual.set_externally_driven()
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	set_physics_process(false)
	deactivate()


func activate(params: Dictionary) -> void:
	active = true
	visible = true
	_time_alive = 0.0
	_frost_trail_timer = 0.04
	_blast_detonated = false
	_hit_ids.clear()
	_target_enemy = null
	_pierce_count = 0
	_kill_pierces_used = 0

	kind = String(params.get("kind", "bolt"))
	global_position = params.get("position", Vector2.ZERO)
	var d: Vector2 = params.get("direction", Vector2.RIGHT)
	direction = d.normalized() if d.length_squared() > 0.0001 else Vector2.RIGHT
	rotation = direction.angle()
	_spawn_origin = params.get("origin", global_position)
	_prev_pos = _spawn_origin
	_last_sweep_pos = _spawn_origin
	_frost_trail_from = _spawn_origin
	_pending_spawn_sweep = _spawn_origin.distance_squared_to(global_position) > 1.0

	speed = float(params.get("speed", 540.0))
	damage = float(params.get("damage", 16.0))
	knockback_force = float(params.get("knockback_force", 190.0))
	size_scale = float(params.get("size_scale", 1.0))
	pierce_left = int(params.get("pierce_left", 0))
	ricochet_left = int(params.get("ricochet_left", 0))
	infinite_pierce_on_kill = bool(params.get("infinite_pierce_on_kill", false))
	dmg_per_pierce_bonus = float(params.get("dmg_per_pierce_bonus", 0.0))
	speed_per_pierce_bonus = float(params.get("speed_per_pierce_bonus", 0.0))
	homing_turn_speed = float(params.get("homing_turn_speed", 0.0))
	lifetime = float(params.get("lifetime", 2.0))
	is_charged = bool(params.get("is_charged", false))
	clears_bullets = bool(params.get("clears_bullets", is_charged))
	is_crit = bool(params.get("is_crit", false))
	prism_passed = bool(params.get("prism_passed", false))
	proc_depth = int(params.get("proc_depth", 0))
	can_refract = bool(params.get("can_refract", proc_depth == 0))
	max_kill_pierces = int(params.get("max_kill_pierces", 4))
	bounce_damage_decay = float(params.get("bounce_damage_decay", 0.80))
	leaves_frost_trail = bool(params.get("leaves_frost_trail", false))
	detonate_on_contact = bool(params.get("detonate_on_contact", false))
	aoe_blast_radius = float(params.get("aoe_blast_radius", 0.0))
	aoe_blast_type = String(params.get("aoe_blast_type", ""))
	if detonate_on_contact:
		pierce_left = 0
		ricochet_left = 0
		infinite_pierce_on_kill = false
	boss_dmg_mult = float(params.get("boss_dmg_mult", 1.0))
	element_type = String(params.get("element_type", ""))
	vfx_look = String(params.get("vfx_look", ""))
	_kyle_look = vfx_look.begins_with("kyle")
	color = params.get("color", Color("#ffd95a"))
	owner_player = params.get("owner_player", null)
	_target_enemy = params.get("target_enemy", null)

	_apply_visual_geometry()
	var desired_mask: int = LAYER_WORLD | (LAYER_ENEMY_PROJECTILES if clears_bullets else 0)
	if desired_mask != _last_mask:
		_last_mask = desired_mask
		collision_mask = desired_mask
	var want_mon: bool = proc_depth == 0 or clears_bullets
	if want_mon != _want_monitoring:
		_want_monitoring = want_mon
		set_deferred("monitoring", want_mon)
	var want_monable: bool = can_refract and not prism_passed
	if want_monable != _want_monitorable:
		_want_monitorable = want_monable
		set_deferred("monitorable", want_monable)


func deactivate() -> void:
	active = false
	visible = false
	if _want_monitoring:
		_want_monitoring = false
		set_deferred("monitoring", false)
	if _want_monitorable:
		_want_monitorable = false
		set_deferred("monitorable", false)
	_hit_ids.clear()
	_target_enemy = null


func _apply_visual_geometry() -> void:
	var base_r: float = 20.0 if kind == "wave" else (7.0 if kind == "shard" else 9.5)
	if not is_equal_approx(base_r, _last_radius):
		_last_radius = base_r
		_circle_shape.radius = base_r
	scale = Vector2.ONE * clampf(size_scale, 0.5, 2.4)

	var look: String = _vfx_look()
	var elemental: bool = ElementVfx.ORB.has(look)
	var elem_flag: int = 1 if elemental else 0
	if elem_flag != _last_elemental:
		_last_elemental = elem_flag
		element_visual.visible = elemental
		outer_visual.visible = not elemental
		core_visual.visible = not elemental
		if is_instance_valid(trail_line):
			trail_line.visible = not elemental

	if elemental:
		var target_look: String = look + "_charged" if is_charged and ElementVfx.ORB.has(look + "_charged") else look
		if target_look != _last_vfx_look:
			_last_vfx_look = target_look
			element_visual.setup(target_look)
		else:
			element_visual.reset_anim()
		return

	if kind != _last_kind:
		_last_kind = kind
		var poly: PackedVector2Array = KIND_POLYS.get(kind, KIND_POLYS["bolt"])
		outer_visual.polygon = poly
		core_visual.polygon = poly
		core_visual.scale = Vector2(0.65, 0.55)
		core_visual.color = Color(1.0, 1.0, 1.0, 0.96)
		if is_instance_valid(trail_line):
			trail_line.points = KIND_TRAIL_POINTS.get(kind, KIND_TRAIL_POINTS["other"])

	var out_col: Color = color.lerp(Color("#ffd95a"), 0.4) if is_crit else color
	outer_visual.color = out_col
	if is_instance_valid(trail_line):
		trail_line.width = 5.0 if kind == "wave" else (3.0 if is_charged or is_crit else 2.2)
		trail_line.default_color = Color(out_col.r, out_col.g, out_col.b, 0.62)


## Fire shots fly as a burning arrow (Frey's bow), not the ult's fireball; a set vfx_look wins.
func _vfx_look() -> String:
	if not vfx_look.is_empty():
		return vfx_look
	return "fire_arrow" if element_type == "fire" else element_type


func apply_prism_refraction(extra_dmg_mult: float = 1.20, extra_size_mult: float = 1.25, extra_splits: int = 1, clone_dmg_mult: float = 1.0) -> void:
	if not active or prism_passed or not can_refract:
		return
	prism_passed = true
	can_refract = false
	if _want_monitorable:
		_want_monitorable = false
		set_deferred("monitorable", false)
	damage *= extra_dmg_mult
	size_scale = minf(2.4, size_scale * extra_size_mult)
	color = color.lerp(Color("#ffd95a"), 0.35)
	_apply_visual_geometry()

	if pool_ref != null and pool_ref.has_method("spawn_shot"):
		var total_clones: int = maxi(1, extra_splits)
		for i in range(total_clones):
			var sign_dir: float = 1.0 if (i % 2 == 0) else -1.0
			var spread: float = deg_to_rad(13.0 * sign_dir * float(1 + i / 2))
			var clone_params: Dictionary = {
				"kind": kind,
				"position": global_position,
				"direction": direction.rotated(spread),
				"speed": speed * 1.04,
				"damage": damage * clone_dmg_mult,
				"knockback_force": knockback_force,
				"size_scale": size_scale,
				"pierce_left": 0 if detonate_on_contact else pierce_left + 1,
				"ricochet_left": 0 if detonate_on_contact else ricochet_left,
				"infinite_pierce_on_kill": false if detonate_on_contact else infinite_pierce_on_kill,
				"detonate_on_contact": detonate_on_contact,
				"dmg_per_pierce_bonus": dmg_per_pierce_bonus,
				"speed_per_pierce_bonus": speed_per_pierce_bonus,
				"homing_turn_speed": homing_turn_speed,
				"lifetime": maxf(0.45, lifetime - _time_alive),
				"is_charged": is_charged,
				"clears_bullets": clears_bullets,
				"is_crit": is_crit,
				"prism_passed": true, # Prevent infinite Prism loop!
				"proc_depth": 1,
				"can_refract": false,
				"leaves_frost_trail": leaves_frost_trail,
				"aoe_blast_radius": aoe_blast_radius,
				"aoe_blast_type": aoe_blast_type,
				"boss_dmg_mult": boss_dmg_mult,
				"element_type": element_type,
				"vfx_look": vfx_look,
				"color": color,
				"owner_player": owner_player,
			}
			pool_ref.spawn_shot(clone_params)


func step_physics(delta: float, frame: int) -> void:
	if not active:
		return

	if homing_turn_speed > 0.0:
		if ((frame + _slot_id) & 3) == 0 and (not is_instance_valid(_target_enemy) or _target_enemy.is_queued_for_deletion() or _target_enemy._is_dead):
			_target_enemy = _find_nearest_enemy(560.0)
		if is_instance_valid(_target_enemy):
			var desired: Vector2 = (_target_enemy.global_position - global_position).normalized()
			if desired.length_squared() > 0.001:
				direction = direction.lerp(desired, clampf(homing_turn_speed * delta, 0.0, 1.0)).normalized()
				rotation = direction.angle()

	if element_visual.visible and ((frame + _slot_id) & 1) == 0:
		element_visual.tick_anim(delta * 2.0)

	var surge: float = 1.0
	if _kyle_look: # Kyle's projections snap out of his palm, grow to size, then settle to cruise speed
		surge = 1.0 + 0.55 * exp(-_time_alive * 10.0)
		if _time_alive < 0.15:
			scale = Vector2.ONE * clampf(size_scale, 0.5, 2.4) * minf(1.0, 0.6 + _time_alive / 0.3)
	global_position += direction * speed * surge * delta
	if proc_depth == 0 or _pending_spawn_sweep:
		_pending_spawn_sweep = false
		_prev_pos = _last_sweep_pos
		_sweep_enemies_segment(_last_sweep_pos, global_position)
		_last_sweep_pos = global_position
	elif ((frame + _slot_id) & 1) == 0:
		_prev_pos = _last_sweep_pos
		_sweep_enemies_segment(_last_sweep_pos, global_position)
		_last_sweep_pos = global_position
	if not active:
		return
	if leaves_frost_trail:
		_frost_trail_timer -= delta
		if _frost_trail_timer <= 0.0:
			_frost_trail_timer = 0.11
			KitVfx.spawn_frost_trail_patch(get_parent(), _frost_trail_from, global_position, 32.0 * clampf(size_scale, 0.85, 2.0), 0.42, 2.5)
			_frost_trail_from = global_position
	_time_alive += delta
	if _time_alive >= lifetime:
		deactivate()
		return
	if not _want_monitoring and (absf(global_position.x) > 1180.0 or absf(global_position.y) > 1180.0):
		deactivate()


func _sweep_enemies_segment(from_pos: Vector2, to_pos: Vector2) -> void:
	if not active:
		return
	var proj_r: float = (_circle_shape.radius if _circle_shape != null else 9.5) * clampf(size_scale, 0.65, 2.4) + 5.0
	var first_target: Node2D = null
	var first_t: float = 2.0
	var multi_hit: bool = false

	var min_pt := Vector2(minf(from_pos.x, to_pos.x), minf(from_pos.y, to_pos.y))
	var max_pt := Vector2(maxf(from_pos.x, to_pos.x), maxf(from_pos.y, to_pos.y))

	if pool_ref != null:
		var query_rect := Rect2(min_pt, max_pt - min_pt).grow(proj_r + 36.0)
		pool_ref.query_enemies_aabb(query_rect, _sweep_candidates)
		for e in _sweep_candidates:
			if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e._is_dead:
				continue
			if _hit_ids.has(e.get_instance_id()):
				continue
			var half_x: float = e._hurt_size.x * 0.5 + proj_r
			var half_y: float = e._hurt_size.y * 0.5 + proj_r
			var cx: float = e.global_position.x + e._hurt_center_offset.x
			var cy: float = e.global_position.y + e._hurt_center_offset.y
			if cx + half_x < min_pt.x or cx - half_x > max_pt.x or cy + half_y < min_pt.y or cy - half_y > max_pt.y:
				continue
			var wr := Rect2(cx - half_x, cy - half_y, half_x * 2.0, half_y * 2.0)
			var closest_t: float = _segment_intersects_rect_t(from_pos, to_pos, wr)
			if closest_t >= 0.0:
				if first_target == null:
					first_target = e
					first_t = closest_t
				else:
					if not multi_hit:
						multi_hit = true
						_sweep_hits.clear()
						_sweep_hits.append({"target": first_target, "t": first_t})
					_sweep_hits.append({"target": e, "t": closest_t})
	else:
		for n in get_tree().get_nodes_in_group("enemies"):
			var e := n as EnemyBase
			if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e._is_dead:
				continue
			if _hit_ids.has(e.get_instance_id()):
				continue
			var half_x: float = e._hurt_size.x * 0.5 + proj_r
			var half_y: float = e._hurt_size.y * 0.5 + proj_r
			var cx: float = e.global_position.x + e._hurt_center_offset.x
			var cy: float = e.global_position.y + e._hurt_center_offset.y
			if cx + half_x < min_pt.x or cx - half_x > max_pt.x or cy + half_y < min_pt.y or cy - half_y > max_pt.y:
				continue
			var wr := Rect2(cx - half_x, cy - half_y, half_x * 2.0, half_y * 2.0)
			var closest_t: float = _segment_intersects_rect_t(from_pos, to_pos, wr)
			if closest_t >= 0.0:
				if first_target == null:
					first_target = e
					first_t = closest_t
				else:
					if not multi_hit:
						multi_hit = true
						_sweep_hits.clear()
						_sweep_hits.append({"target": first_target, "t": first_t})
					_sweep_hits.append({"target": e, "t": closest_t})

	var tree := get_tree()
	if tree != null:
		for n in tree.get_nodes_in_group("destructible_props"):
			var prop := n as Node2D
			if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
				continue
			if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
				continue
			if _hit_ids.has(prop.get_instance_id()):
				continue
			var base_wr: Rect2 = prop.get_hurt_world_rect() if prop.has_method("get_hurt_world_rect") else Rect2(prop.global_position - Vector2(24.0, 24.0), Vector2(48.0, 48.0))
			var wr: Rect2 = base_wr.grow(proj_r)
			if wr.end.x < min_pt.x or wr.position.x > max_pt.x or wr.end.y < min_pt.y or wr.position.y > max_pt.y:
				continue
			var closest_t: float = _segment_intersects_rect_t(from_pos, to_pos, wr)
			if closest_t >= 0.0:
				if first_target == null:
					first_target = prop
					first_t = closest_t
				else:
					if not multi_hit:
						multi_hit = true
						_sweep_hits.clear()
						_sweep_hits.append({"target": first_target, "t": first_t})
					_sweep_hits.append({"target": prop, "t": closest_t})

	if first_target == null:
		return
	if not multi_hit:
		_on_body_entered(first_target)
		return
	_sweep_hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["t"]) < float(b["t"])
	)
	for entry in _sweep_hits:
		if not active:
			break
		var target_node := entry["target"] as Node2D
		if is_instance_valid(target_node):
			_on_body_entered(target_node)


static func _segment_intersects_rect_t(a: Vector2, b: Vector2, rect: Rect2) -> float:
	if rect.has_point(a):
		return 0.0
	var d: Vector2 = b - a
	var t_min: float = 0.0
	var t_max: float = 1.0
	var r_min: Vector2 = rect.position
	var r_max: Vector2 = rect.position + rect.size

	if absf(d.x) < 0.0001:
		if a.x < r_min.x or a.x > r_max.x:
			return -1.0
	else:
		var inv_x: float = 1.0 / d.x
		var tx1: float = (r_min.x - a.x) * inv_x
		var tx2: float = (r_max.x - a.x) * inv_x
		t_min = maxf(t_min, minf(tx1, tx2))
		t_max = minf(t_max, maxf(tx1, tx2))
		if t_min > t_max:
			return -1.0

	if absf(d.y) < 0.0001:
		if a.y < r_min.y or a.y > r_max.y:
			return -1.0
	else:
		var inv_y: float = 1.0 / d.y
		var ty1: float = (r_min.y - a.y) * inv_y
		var ty2: float = (r_max.y - a.y) * inv_y
		t_min = maxf(t_min, minf(ty1, ty2))
		t_max = minf(t_max, maxf(ty1, ty2))
		if t_min > t_max:
			return -1.0

	if t_max >= 0.0 and t_min <= 1.0:
		return maxf(0.0, t_min)
	return -1.0


func _on_area_entered(area: Area2D) -> void:
	if not active or not clears_bullets:
		return
	if (area.collision_layer & LAYER_ENEMY_PROJECTILES) == 0:
		return
	if area is Projectile and not area.is_reflected and not area.is_consumed():
		area.consume()


func _on_body_entered(body: Node2D) -> void:
	if not active:
		return
	if body.has_method("get_prop_root"):
		body = body.get_prop_root()
		if not is_instance_valid(body):
			return
	var is_destructible: bool = body.is_in_group("destructible_props")
	if is_destructible:
		if body.has_method("is_destructible_intact") and not body.is_destructible_intact():
			return
	else:
		if body is CollisionObject2D and (body.collision_layer & LAYER_WORLD) != 0:
			deactivate()
			return
		if not (body is CollisionObject2D) or (body.collision_layer & LAYER_ENEMIES) == 0:
			return

	var bid: int = body.get_instance_id()
	if _hit_ids.has(bid):
		return
	_hit_ids[bid] = true
	body.set_meta("last_hit_by", "player")
	body.set_meta("last_hit_proc_depth", proc_depth)

	var final_damage: float = damage
	if boss_dmg_mult > 1.0 and ((body is EnemyBase and body.is_boss) or body.get_meta("is_elite", false) == true):
		final_damage *= boss_dmg_mult
	var final_crit: bool = is_crit
	if is_instance_valid(owner_player) and owner_player.has_method("compute_blessing_hit_payload"):
		var resolved: Dictionary = owner_player.compute_blessing_hit_payload(body, final_damage, final_crit, proc_depth)
		final_damage = float(resolved.get("damage", final_damage))
		final_crit = bool(resolved.get("is_crit", final_crit))

	var was_alive: bool = body.get("_is_dead") != true
	if body is EnemyBase:
		body.take_damage(final_damage, direction, knockback_force, final_crit)
	elif body.has_method("take_damage"):
		body.take_damage(final_damage)

	# Frey Fire / Ice circular AoE blast on first hit!
	var blasts: bool = not _blast_detonated and aoe_blast_radius > 0.0 and not aoe_blast_type.is_empty()
	if not blasts:
		ElementVfx.spawn_hit(get_parent(), body.global_position, _vfx_look(), direction.angle())
	if blasts:
		_blast_detonated = true
		_detonate_circular_element_blast(body, final_damage)

	var killed_target: bool = was_alive and (not is_instance_valid(body) or body.get("_is_dead") == true)

	if is_instance_valid(owner_player):
		if owner_player.has_method("on_projectile_landed"):
			owner_player.on_projectile_landed(body, direction, final_damage, final_crit, element_type, is_charged, proc_depth)
		elif owner_player.has_method("apply_on_hit_buffs") and proc_depth == 0:
			owner_player.apply_on_hit_buffs(body, is_charged, element_type)
			if owner_player.has_method("add_ult_energy"):
				owner_player.add_ult_energy(2.0)

	# Non-piercing arrows (Frey Fire / Ice / Lightning) explode/discharge on first contact and vanish immediately
	if detonate_on_contact:
		deactivate()
		return

	# Reaper Refraction: capped kill-pierce + bounded speed/dmg escalation
	if infinite_pierce_on_kill and killed_target and _kill_pierces_used < max_kill_pierces:
		_kill_pierces_used += 1
		_pierce_count += 1
		if _pierce_count <= 4:
			if speed_per_pierce_bonus > 0.0:
				speed *= (1.0 + speed_per_pierce_bonus)
			if dmg_per_pierce_bonus > 0.0:
				damage *= (1.0 + dmg_per_pierce_bonus)
		return

	if pierce_left > 0:
		pierce_left -= 1
		_pierce_count += 1
		if _pierce_count <= 4:
			if speed_per_pierce_bonus > 0.0:
				speed *= (1.0 + speed_per_pierce_bonus)
			if dmg_per_pierce_bonus > 0.0:
				damage *= (1.0 + dmg_per_pierce_bonus)
		return

	if ricochet_left > 0:
		var next_target: Node2D = _find_nearest_enemy(360.0)
		if is_instance_valid(next_target):
			ricochet_left -= 1
			direction = (next_target.global_position - global_position).normalized()
			rotation = direction.angle()
			damage *= bounce_damage_decay
			return

	deactivate()


func _detonate_circular_element_blast(primary_body: Node2D, hit_damage: float) -> void:
	var center: Vector2 = global_position
	if primary_body is EnemyBase and is_instance_valid(primary_body):
		center = primary_body.get_hurt_center_global()
	elif is_instance_valid(primary_body):
		center = primary_body.global_position
	var blast_look: String = ("fire_arrow_charged" if is_charged else "fire_arrow") if aoe_blast_type == "fire" else aoe_blast_type
	ElementVfx.spawn_hit(get_parent(), center, blast_look, direction.angle(), aoe_blast_radius)

	var r_sq: float = aoe_blast_radius * aoe_blast_radius
	var splash_dmg: float = hit_damage * (0.75 if aoe_blast_type == "fire" else (0.55 if aoe_blast_type == "ice" else 0.40))
	var targets: Array = []
	if pool_ref != null and pool_ref.has_method("query_enemies_radius"):
		pool_ref.query_enemies_radius(center, aoe_blast_radius + 32.0, _sweep_candidates)
		targets = _sweep_candidates
	else:
		targets = get_tree().get_nodes_in_group("enemies")
	for n in targets:
		var e := n as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if e.global_position.distance_squared_to(center) <= r_sq:
			var push: Vector2 = (e.global_position - center).normalized()
			if e != primary_body:
				e.set_meta("last_hit_by", "player")
				e.set_meta("last_hit_proc_depth", maxi(1, proc_depth))
				var kb_val: float = 160.0 if aoe_blast_type == "fire" else (90.0 if aoe_blast_type == "ice" else 70.0)
				if e is EnemyBase:
					e.take_damage(splash_dmg, push, kb_val, false)
				elif e.has_method("take_damage"):
					e.take_damage(splash_dmg)
			if aoe_blast_type == "fire" and e.has_method("apply_burn"):
				e.apply_burn(16.0, 3.0)
			elif aoe_blast_type == "ice":
				if e.has_method("apply_frost"):
					e.apply_frost(0.60, 2.8)
				if e.has_method("apply_freeze"):
					var freeze_dur: float = 2.25 if is_charged else 1.75
					var freeze_chance: float = 0.72 if is_charged else 0.42
					e.apply_freeze(freeze_dur, freeze_chance)
			elif aoe_blast_type == "lightning":
				if e is EnemyBase and not e.is_boss and is_charged:
					e.apply_stun(0.30)

	var tree := get_tree()
	if tree != null:
		for n in tree.get_nodes_in_group("destructible_props"):
			var prop := n as Node2D
			if prop == null or prop == primary_body or not is_instance_valid(prop) or prop.is_queued_for_deletion():
				continue
			if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
				continue
			if prop.global_position.distance_squared_to(center) <= r_sq and prop.has_method("take_damage"):
				prop.take_damage(splash_dmg)


func _find_nearest_enemy(max_range: float) -> Node2D:
	if pool_ref != null and pool_ref.has_method("query_nearest_enemy"):
		return pool_ref.query_nearest_enemy(global_position, max_range, _hit_ids)
	var best: Node2D = null
	var best_sq: float = max_range * max_range
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if _hit_ids.has(e.get_instance_id()):
			continue
		var d_sq: float = global_position.distance_squared_to(e.global_position)
		if d_sq < best_sq:
			best_sq = d_sq
			best = e
	return best
