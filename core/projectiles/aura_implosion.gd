class_name AuraImplosion
extends Node2D

const COLOR_OUTER: Color = Color("#38b6ff")
const COLOR_CORE: Color = Color("#78e8ff")

var radius: float = 190.0
var pull_duration: float = 0.28
var damage: float = 48.0
var knockback_force: float = 180.0
var owner_player: Node2D = null
## Tuning for smaller casts (Kyle's Overdrive right-click vortex); the F skill keeps the defaults.
var cast_sfx: String = "sfx_aura_cast"
var stun_duration: float = 0.9
var armor_shred: bool = true
var ult_cap: float = 15.0

var _elapsed: float = 0.0
var _detonated: bool = false
var _outer_ring: Line2D
var _spokes_pivot: Node2D
var _core_poly: Polygon2D
var _aura_light: PointLight2D


func _ready() -> void:
	z_index = 6
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var pts := PackedVector2Array()
	for i in range(28):
		pts.append(Vector2.from_angle(TAU * float(i) / 28.0) * radius)

	_outer_ring = Line2D.new()
	_outer_ring.material = mat
	_outer_ring.points = pts
	_outer_ring.closed = true
	_outer_ring.width = 4.0
	_outer_ring.default_color = COLOR_OUTER
	add_child(_outer_ring)

	_spokes_pivot = Node2D.new()
	add_child(_spokes_pivot)
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		var spoke := Line2D.new()
		spoke.material = mat
		spoke.points = PackedVector2Array([
			Vector2.from_angle(a) * (radius * 0.22),
			Vector2.from_angle(a + 0.24) * (radius * 0.92),
		])
		spoke.width = 2.6
		spoke.default_color = Color(COLOR_CORE.r, COLOR_CORE.g, COLOR_CORE.b, 0.85)
		_spokes_pivot.add_child(spoke)

	_core_poly = Polygon2D.new()
	_core_poly.material = mat
	_core_poly.color = Color(COLOR_CORE.r, COLOR_CORE.g, COLOR_CORE.b, 0.72)
	var core_pts := PackedVector2Array()
	for i in range(12):
		var r: float = 20.0 if i % 2 == 0 else 9.0
		core_pts.append(Vector2.from_angle(TAU * float(i) / 12.0) * r)
	_core_poly.polygon = core_pts
	_core_poly.scale = Vector2(0.5, 0.5)
	add_child(_core_poly)

	_aura_light = PointLight2D.new()
	_aura_light.texture = SanctumDeployable.create_radial_light_texture(256)
	_aura_light.color = Color(0.35, 0.78, 1.0, 1.0)
	_aura_light.energy = 1.4
	_aura_light.texture_scale = (radius / 70.0) * 1.6
	add_child(_aura_light)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play") and cast_sfx != "":
		audio.play(cast_sfx, 1.12)


func _physics_process(delta: float) -> void:
	if _detonated:
		return

	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(pull_duration, 0.01), 0.0, 1.0)
	var ring_scale: float = lerpf(1.0, 0.25, t)
	_outer_ring.scale = Vector2.ONE * ring_scale
	_spokes_pivot.scale = Vector2.ONE * lerpf(1.0, 0.35, t)
	_spokes_pivot.rotation += 9.5 * delta
	_core_poly.scale = Vector2.ONE * lerpf(0.5, 1.35, t)
	_core_poly.rotation -= 6.0 * delta

	_pull_enemies(delta)
	_consume_bullets_in_radius()

	if _elapsed >= pull_duration:
		_detonate()


func _pull_enemies(delta: float) -> void:
	var r_sq: float = radius * radius
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		var to_center: Vector2 = global_position - e.global_position
		var dist_sq: float = to_center.length_squared()
		if dist_sq > r_sq:
			continue
		var dist: float = sqrt(dist_sq)
		if dist <= 36.0:
			continue
		var is_boss_node: bool = bool(e.get("is_boss"))
		var pull_speed: float = 105.0 if is_boss_node else 420.0
		var step: float = minf(dist - 36.0, pull_speed * delta)
		e.global_position += to_center.normalized() * step


func _consume_bullets_in_radius() -> void:
	var r_sq: float = radius * radius
	for container in get_tree().get_nodes_in_group("projectiles_container"):
		for child in container.get_children():
			if child is Projectile and not child.is_reflected and not child.is_consumed():
				if child.global_position.distance_squared_to(global_position) <= r_sq:
					child.consume()


func _detonate() -> void:
	_detonated = true
	_consume_bullets_in_radius()

	var parent_node: Node = get_parent()
	if parent_node != null:
		KitVfx.spawn_circular_blast(parent_node, global_position, radius, COLOR_OUTER)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_spell_impact", 0.82, 1.5)
	var feel: Node = get_node_or_null("/root/CombatFeel")
	if feel != null and feel.has_method("shake_radial"):
		feel.shake_radial(6.5, 0.14)

	var r_sq: float = radius * radius
	var shred_until: int = Time.get_ticks_usec() + 4_500_000
	var ult_gained: float = 0.0

	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if e.global_position.distance_squared_to(global_position) > r_sq:
			continue

		var final_dmg: float = damage
		var is_crit: bool = false
		if is_instance_valid(owner_player) and owner_player.has_method("compute_blessing_hit_payload"):
			var payload: Dictionary = owner_player.compute_blessing_hit_payload(e, damage, false)
			final_dmg = float(payload.get("damage", damage))
			is_crit = bool(payload.get("is_crit", false))

		e.set_meta("last_hit_by", "player")
		if armor_shred:
			e.set_meta("armor_shred_until", shred_until)
			e.set_meta("armor_shred_mult", 1.25)

		var outward: Vector2 = (e.global_position - global_position).normalized()
		if outward.length_squared() < 0.001:
			outward = Vector2.RIGHT

		if e is EnemyBase:
			e.take_damage(final_dmg, outward, knockback_force, is_crit)
			if not e.is_boss and stun_duration > 0.0:
				e.apply_stun(stun_duration)
		elif e.has_method("take_damage"):
			e.take_damage(final_dmg)
			if not bool(e.get("is_boss")) and e.has_method("apply_stun") and stun_duration > 0.0:
				e.apply_stun(stun_duration)

		if is_instance_valid(owner_player):
			if owner_player.has_method("_on_kyle_aura_hit"):
				owner_player._on_kyle_aura_hit()
			if ult_gained < ult_cap and owner_player.has_method("add_ult_energy"):
				var grant: float = minf(3.0, ult_cap - ult_gained)
				owner_player.add_ult_energy(grant)
				ult_gained += grant

	for prop_n in get_tree().get_nodes_in_group("destructible_props"):
		var prop := prop_n as Node2D
		if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
			continue
		if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
			continue
		if prop.global_position.distance_squared_to(global_position) <= r_sq and prop.has_method("take_damage"):
			prop.take_damage(damage)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.22)
	tw.tween_property(_aura_light, "energy", 0.0, 0.22)
	tw.chain().tween_callback(queue_free)

