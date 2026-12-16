class_name BlessingEffects
extends RefCounted

var owner_player: Node2D = null
var manager: BlessingManager = null

# Dynamic buff & cadence trackers
var sustained_attack_timer: float = 0.0
var sustained_ramp_stacks: float = 0.0
var whirlwind_speed_timer: float = 0.0
var pinwheel_speed_timer: float = 0.0
var tailwind_timer: float = 0.0
var ascendance_buff_timer: float = 0.0
var blood_momentum_stacks: int = 0
var blood_momentum_timer: float = 0.0
var aegis_barrier_ready: bool = false
var aegis_barrier_cd: float = 0.0
var vortex_fire_timer: float = 0.0
var vortex_angle: float = 0.0
var starfall_timer: float = 0.0
var attack_trigger_count: int = 0
var melee_trigger_count: int = 0
var hit_counter: int = 0
var kill_counter: int = 0

var _prisms: Array[VeilPrism] = []
var _marked_enemies: Dictionary = {} # instance_id -> expire_usec


func setup(player_node: Node2D, blessing_mgr: BlessingManager) -> void:
	owner_player = player_node
	manager = blessing_mgr


func has_b(id: String) -> bool:
	return manager != null and manager.has_blessing(id)


func rank_b(id: String) -> int:
	return manager.get_rank(id) if manager != null else 0


func get_xp_gain_multiplier() -> float:
	var mult: float = 1.0
	if has_b("soul_harvester"):
		mult += 0.30
	if has_b("endless_ascendance"):
		mult += 0.35
	return mult


func get_damage_multiplier(guard_ratio: float) -> float:
	var mult: float = 1.0
	if has_b("power_impact"):
		mult += 0.35
	if has_b("colossus_rounds"):
		mult += 0.45
	if has_b("piercing_velocity"):
		mult += 0.20
	if has_b("unbroken_sanctum") and guard_ratio > 0.60:
		mult += 0.35
	if has_b("unbreakable_bastion") and guard_ratio > 0.50:
		mult += 0.45
	if ascendance_buff_timer > 0.0:
		mult += 0.30
	if has_b("spectral_claws") or has_b("compressed_flame") or has_b("concentrated_vial"):
		mult += 0.25
	if has_b("daybreak_catalyst"):
		mult += 0.20
	mult *= (1.0 + 0.20 * float(rank_b("mastery_might")))
	return mult


func get_attack_speed_multiplier(guard_ratio: float) -> float:
	var mult: float = 1.0
	if has_b("quick_hands"):
		mult += 0.30
	if has_b("relentless_rhythm"):
		mult += 0.35 + minf(0.30, sustained_ramp_stacks)
	if has_b("fan_the_eclipse"):
		mult += 0.50
	if has_b("unbroken_sanctum") and guard_ratio > 0.60:
		mult += 0.25
	if has_b("surge_tempo"):
		mult += 0.20
	if has_b("nocturne_frenzy"):
		mult += 0.30
	if whirlwind_speed_timer > 0.0:
		mult += 0.15
	if tailwind_timer > 0.0:
		mult += 0.20
	if blood_momentum_stacks > 0:
		mult += 0.03 * float(blood_momentum_stacks)
	mult *= (1.0 + 0.18 * float(rank_b("mastery_velocity")))
	return mult


func get_draw_speed_multiplier() -> float:
	var mult: float = 1.0
	if has_b("quick_hands"):
		mult += 0.30
	if has_b("surge_tempo"):
		mult += 0.30
	mult *= (1.0 + 0.18 * float(rank_b("mastery_velocity")))
	return mult


func get_move_speed_multiplier(is_attacking_or_charging: bool) -> float:
	var mult: float = 1.0
	if has_b("swift_stride"):
		mult += 0.20
	if has_b("phantom_skirmisher") and is_attacking_or_charging:
		mult += 0.25
	if pinwheel_speed_timer > 0.0:
		mult += 0.30
	if tailwind_timer > 0.0:
		mult += 0.20
	if blood_momentum_stacks > 0:
		mult += 0.015 * float(blood_momentum_stacks)
	mult *= (1.0 + 0.08 * float(rank_b("mastery_reach")))
	return mult


func ignores_attack_move_slow() -> bool:
	return has_b("phantom_skirmisher")


func get_pickup_radius_multiplier() -> float:
	var mult: float = 1.0
	if has_b("swift_stride"):
		mult += 0.35
	if has_b("soul_harvester"):
		mult += 0.40
	mult *= (1.0 + 0.25 * float(rank_b("mastery_reach")))
	return mult


func get_knockback_multiplier() -> float:
	var mult: float = 1.0
	if has_b("power_impact"):
		mult += 0.50
	if has_b("shattering_force"):
		mult += 0.65
	if has_b("seismic_palm"):
		mult += 0.40
	if has_b("pressurized_shell"):
		mult += 0.35
	mult *= (1.0 + 0.30 * float(rank_b("mastery_force")))
	return mult


func get_size_multiplier() -> float:
	var mult: float = 1.0
	if has_b("power_impact"):
		mult += 0.25
	if has_b("colossus_rounds"):
		mult += 0.55
	mult *= (1.0 + 0.15 * float(rank_b("mastery_force")))
	return mult


func get_melee_scale_multiplier() -> float:
	var mult: float = get_size_multiplier()
	if has_b("extended_reach"):
		mult *= 1.35
	return mult


func get_melee_damage_multiplier() -> float:
	var mult: float = 1.0
	if has_b("extended_reach"):
		mult += 0.25
	return mult


func get_cleave_arc_multiplier() -> float:
	var mult: float = 1.0
	if has_b("extended_reach"):
		mult += 0.25
	if has_b("whirlwind_cleave"):
		mult += 0.45
	return minf(mult, 1.95)


func get_dash_cd_multiplier() -> float:
	return 0.70 if has_b("sleight_of_steel") else 1.0


func get_recovery_multiplier() -> float:
	return 0.65 if has_b("sleight_of_steel") else 1.0


func get_max_hp_bonus() -> float:
	var bonus: float = 0.0
	if has_b("iron_veil"):
		bonus += 35.0
	bonus += 30.0 * float(rank_b("mastery_vitality"))
	return bonus


func get_max_guard_bonus() -> float:
	var bonus: float = 0.0
	if has_b("iron_veil"):
		bonus += 35.0
	if has_b("iron_stance"):
		bonus += 40.0
	return bonus


func get_vision_multiplier(guard_ratio: float) -> float:
	var mult: float = 1.0
	if has_b("unbroken_sanctum") and guard_ratio > 0.60:
		mult += 0.25
	if has_b("seraphim_volley"):
		mult += 0.20
	if has_b("blinding_flash"):
		mult += 0.30
	if has_b("aura_overflow"):
		mult += 0.40
	return mult


func get_total_volley_count(base_count: int) -> int:
	var count: int = maxi(1, base_count)
	if has_b("twin_volley"):
		count += 1
	if has_b("fusillade"):
		count *= 2
	return count


func get_volley_damage_mult() -> float:
	return 0.95 if has_b("fusillade") else 1.0


func get_projectile_speed_mult() -> float:
	var mult: float = 1.0
	if has_b("piercing_velocity"):
		mult += 0.30
	if has_b("fusillade"):
		mult += 0.15
	if has_b("gale_edge") or has_b("pressurized_shell"):
		mult += 0.25
	if has_b("compressed_flame"):
		mult += 0.30
	if has_b("tempest_reach"):
		mult += 0.35
	mult *= (1.0 + 0.10 * float(rank_b("mastery_barrage")))
	return mult


func get_bonus_pierce() -> int:
	var p: int = 0
	if has_b("piercing_velocity"):
		p += 2
	if has_b("gale_edge") or has_b("compressed_flame") or has_b("phantom_undertow"):
		p += 2
	return p


func get_ricochet_count() -> int:
	var r: int = 0
	if has_b("ricochet"):
		r += 3
	if has_b("ricochet_needles"):
		r += 2
	return r


func _active_projectile_element() -> String:
	if not is_instance_valid(owner_player):
		return ""
	var cid: String = String(owner_player.get("character_id"))
	if cid == "frey" or cid == "shirou":
		return String(owner_player.get("active_element"))
	return ""


func build_pooled_shot_params(
	kind: String,
	base_damage: float,
	base_speed: float,
	base_kb: float,
	is_charged: bool,
	is_crit: bool,
	element_type: String,
	color: Color
) -> Dictionary:
	var size_m: float = get_size_multiplier() * (1.35 if is_charged else 1.0)
	var is_non_piercing_frey_elem: bool = is_instance_valid(owner_player) and String(owner_player.get("character_id")) == "frey" and element_type in ["fire", "ice", "lightning"]
	return {
		"kind": kind,
		"damage": base_damage * get_volley_damage_mult(),
		"speed": base_speed * get_projectile_speed_mult(),
		"knockback_force": base_kb,
		"size_scale": size_m,
		"pierce_left": 0 if is_non_piercing_frey_elem else (get_bonus_pierce() + (6 if is_charged else 0)),
		"ricochet_left": 0 if is_non_piercing_frey_elem else get_ricochet_count(),
		"infinite_pierce_on_kill": false if is_non_piercing_frey_elem else (has_b("reaper_refraction") or (is_charged and has_b("rift_piercer"))),
		"detonate_on_contact": is_non_piercing_frey_elem,
		"dmg_per_pierce_bonus": 0.10 if has_b("reaper_refraction") else 0.0,
		"speed_per_pierce_bonus": 0.20 if has_b("reaper_refraction") else 0.0,
		"homing_turn_speed": 0.0,
		"lifetime": 2.1,
		"is_charged": is_charged,
		"clears_bullets": is_charged or has_b("azure_rail"),
		"is_crit": is_crit,
		"prism_passed": false,
		"element_type": element_type,
		"color": color,
		"owner_player": owner_player,
	}


func tick(delta: float, is_actively_attacking: bool) -> void:
	if sustained_attack_timer > 0.0:
		sustained_attack_timer = maxf(0.0, sustained_attack_timer - delta)
		if sustained_attack_timer <= 0.0:
			sustained_ramp_stacks = 0.0
	if whirlwind_speed_timer > 0.0:
		whirlwind_speed_timer = maxf(0.0, whirlwind_speed_timer - delta)
	if pinwheel_speed_timer > 0.0:
		pinwheel_speed_timer = maxf(0.0, pinwheel_speed_timer - delta)
	if tailwind_timer > 0.0:
		tailwind_timer = maxf(0.0, tailwind_timer - delta)
	if ascendance_buff_timer > 0.0:
		ascendance_buff_timer = maxf(0.0, ascendance_buff_timer - delta)
	if blood_momentum_timer > 0.0:
		blood_momentum_timer = maxf(0.0, blood_momentum_timer - delta)
		if blood_momentum_timer <= 0.0:
			blood_momentum_stacks = 0

	# Aegis Pulse 9s barrier recharge
	if has_b("aegis_pulse_ward") and not aegis_barrier_ready:
		aegis_barrier_cd -= delta
		if aegis_barrier_cd <= 0.0:
			aegis_barrier_ready = true

	# Blade Storm: extra spin speed + clear enemy bullets around HaloBlades
	if has_b("blade_storm") and is_instance_valid(owner_player):
		var halo := owner_player.get_node_or_null("HaloBlades") as Node2D
		if is_instance_valid(halo) and halo.visible:
			halo.rotation += deg_to_rad(90.0) * delta # +50% orbit speed on top of 180 deg/s
			var radius_sq: float = pow(95.0 * 1.30 + 18.0, 2.0)
			for p in owner_player.get_tree().get_nodes_in_group("projectiles_container"):
				for child in p.get_children():
					if child is Projectile and not child.is_reflected and not child.is_consumed():
						if child.global_position.distance_squared_to(owner_player.global_position) <= radius_sq:
							child.consume()

	# Eclipse Vortex: 4-arm continuous bullet spiral while attacking
	if has_b("eclipse_vortex") and (is_actively_attacking or sustained_attack_timer > 0.0) and is_instance_valid(owner_player):
		vortex_fire_timer -= delta
		if vortex_fire_timer <= 0.0:
			vortex_fire_timer = 0.22
			vortex_angle += deg_to_rad(24.0)
			var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
			if pool != null:
				var dmg: float = float(owner_player.get("attack_damage")) * 0.72
				var params: Dictionary = build_pooled_shot_params(
					"vortex", dmg, 460.0, 150.0, false, false, _active_projectile_element(), Color("#7df2ff")
				)
				params["lifetime"] = 1.25
				pool.spawn_radial_burst(owner_player.global_position, 4, params, vortex_angle)

	# Starfall Calling: every 2.5s while attacking, drop 3 radiant spears (6 with Seraphim Barrage)
	if has_b("starfall_calling") and (is_actively_attacking or sustained_attack_timer > 0.0) and is_instance_valid(owner_player):
		starfall_timer -= delta
		if starfall_timer <= 0.0:
			starfall_timer = 2.5
			_trigger_starfall_spears()


func sync_orbitals() -> void:
	if not is_instance_valid(owner_player):
		return

	# Halo Blades: 3 on T1, +3 = 6 with Blade Storm (+30% radius)
	var halo_count: int = 0
	if has_b("halo_blades_t1"):
		halo_count = 3
	if has_b("blade_storm"):
		halo_count += 3
	var halo_node: Node = owner_player.get_node_or_null("HaloBlades")
	if halo_node != null and halo_node.has_method("set_blade_count"):
		var existing_rank: int = int(owner_player.get_upgrade_rank("halo_blades"))
		if halo_count > 0:
			halo_node.set_blade_count(halo_count, owner_player)
			(halo_node as Node2D).scale = Vector2(1.30, 1.30) if has_b("blade_storm") else Vector2.ONE
		elif existing_rank <= 0:
			halo_node.set_blade_count(0, owner_player)

	# Veil Prisms: 1 on veil_prism, 2 counter-rotating on reaper_refraction
	var desired_prisms: int = 0
	if has_b("veil_prism"):
		desired_prisms = 1
	if has_b("reaper_refraction"):
		desired_prisms = 2
	var splits: int = 2 if has_b("prism_storm") else 1
	var dmg_m: float = 1.70 if has_b("prism_storm") else 1.45

	while _prisms.size() > desired_prisms:
		var old: VeilPrism = _prisms.pop_back()
		if is_instance_valid(old):
			old.queue_free()
	while _prisms.size() < desired_prisms:
		var prism := VeilPrism.new()
		owner_player.add_child(prism)
		_prisms.append(prism)
	for i in range(_prisms.size()):
		if is_instance_valid(_prisms[i]):
			var dir_sign: float = 1.0 if i == 0 else -1.0
			_prisms[i].configure(float(i) * PI, 1.85 * dir_sign, splits, dmg_m)


func on_attack_performed(aim_dir: Vector2, is_melee: bool, base_dmg: float, is_heavy: bool, is_crit: bool, elem_col: Color) -> void:
	sustained_attack_timer = 1.15
	if has_b("relentless_rhythm"):
		sustained_ramp_stacks = minf(0.30, sustained_ramp_stacks + 0.06)

	attack_trigger_count += 1
	var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
	if pool == null:
		return

	var elem: String = _active_projectile_element()
	var kb_mult: float = float(owner_player.get("knockback_force_multiplier"))

	# LMB emitted waves: Crescent Gale / Azure Cleave / Barbed Scatter scale with Multi-Shot, Size, Pierce, Ricochet & Prism!
	if is_melee:
		melee_trigger_count += 1
		var emits_wave: bool = has_b("crescent_gale") or has_b("azure_cleave") or has_b("barbed_scatter") or has_b("hurricane_fan")
		if emits_wave:
			var wave_kind: String = "shard" if has_b("barbed_scatter") else "wave"
			var wave_count: int = get_total_volley_count(3 if has_b("barbed_scatter") else 1)
			if has_b("hurricane_fan") and melee_trigger_count % 2 == 0:
				wave_count = maxi(wave_count, 5)
			var wave_dmg: float = base_dmg * (0.70 if has_b("barbed_scatter") else 1.0)
			var wave_params: Dictionary = build_pooled_shot_params(
				wave_kind, wave_dmg, 580.0, 260.0 * kb_mult, is_heavy, is_crit, elem, elem_col
			)
			wave_params["pierce_left"] = int(wave_params["pierce_left"]) + 3
			var echo_d: float = 0.14 if (has_b("echo_barrage") and attack_trigger_count % 2 == 0) else 0.0
			pool.spawn_volley(owner_player.global_position, aim_dir, wave_count, 10.0, wave_params, has_b("split_fan"), echo_d)

		# Sovereign Sweep: every 2nd melee strike unleashes 360° knockback & bullet-clearing shockwave
		if has_b("sovereign_sweep") and melee_trigger_count % 2 == 0:
			_emit_clearing_shockwave(175.0, base_dmg * 1.1, 360.0 * kb_mult, elem_col)

	# Fan the Eclipse: every 3rd attack fires an instant zero-delay bonus volley
	if has_b("fan_the_eclipse") and attack_trigger_count % 3 == 0:
		var bonus_params: Dictionary = build_pooled_shot_params(
			"bolt", base_dmg * 0.85, 640.0, 200.0 * kb_mult, false, is_crit, elem, Color("#ffd95a")
		)
		pool.spawn_volley(owner_player.global_position, aim_dir, get_total_volley_count(2), 11.0, bonus_params, false, 0.0)

	# Cinder Volley / Curving Sickles character-exclusive bonus shots
	if has_b("cinder_volley") and elem == "fire":
		var cp: Dictionary = build_pooled_shot_params("bolt", base_dmg * 0.75, 560.0, 220.0 * kb_mult, false, is_crit, "fire", Color("#ff6b2b"))
		pool.spawn_volley(owner_player.global_position, aim_dir, 2, 14.0, cp)
	if has_b("curving_sickles") and elem == "wind":
		var wp: Dictionary = build_pooled_shot_params("wave", base_dmg * 0.70, 620.0, 220.0 * kb_mult, false, is_crit, "wind", Color("#6effb8"))
		wp["pierce_left"] = int(wp["pierce_left"]) + 3
		pool.spawn_volley(owner_player.global_position, aim_dir, 2, 18.0, wp)

	# Seeker Wisps / Homing Salvo / Seraphim Barrage / Mastery: Barrage
	var wisp_period: int = 2 if has_b("seraphim_barrage") else 3
	var wisp_count: int = 0
	if has_b("seeker_wisps"):
		wisp_count += 2
	if has_b("homing_salvo"):
		wisp_count += 3 + (1 if has_b("twin_volley") else 0)
	wisp_count += rank_b("mastery_barrage")
	if wisp_count > 0 and attack_trigger_count % wisp_period == 0:
		_spawn_seeker_wisps(aim_dir, wisp_count, base_dmg * (1.40 if has_b("homing_salvo") else 0.85), elem_col)

	# Celestial Choir: orbitals fire 8-way radial volleys every 2 attacks
	if has_b("celestial_choir") and attack_trigger_count % 2 == 0:
		var choir_p: Dictionary = build_pooled_shot_params("bolt", base_dmg * 0.70, 560.0, 170.0 * kb_mult, false, false, elem, Color("#ffe299"))
		pool.spawn_radial_burst(owner_player.global_position, 8, choir_p, randf() * 0.4)


func fire_pooled_ranged_volley(aim_dir: Vector2, base_count: int, spread_deg: float, base_dmg: float, base_speed: float, base_kb: float, is_charged: bool, is_crit: bool, is_wave: bool, elem_type: String, col: Color, extra_params: Dictionary = {}) -> void:
	var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
	if pool == null:
		return
	var total_count: int = get_total_volley_count(base_count)
	var use_spread: float = maxf(spread_deg, 8.0 if has_b("twin_volley") else spread_deg)
	var params: Dictionary = build_pooled_shot_params(
		"wave" if is_wave else "bolt", base_dmg, base_speed, base_kb, is_charged, is_crit, elem_type, col
	)
	for k in extra_params.keys():
		if k == "bonus_pierce_override":
			params["pierce_left"] = int(params["pierce_left"]) + int(extra_params[k])
		else:
			params[k] = extra_params[k]
	if bool(params.get("detonate_on_contact", false)):
		params["pierce_left"] = 0
		params["ricochet_left"] = 0
		params["infinite_pierce_on_kill"] = false
	var echo_d: float = 0.14 if (has_b("echo_barrage") and attack_trigger_count % 2 == 0) else 0.0
	pool.spawn_volley(owner_player.global_position, aim_dir, total_count, use_spread, params, has_b("split_fan"), echo_d)


func on_dash(dash_dir: Vector2) -> void:
	if has_b("pinwheel_dash"):
		pinwheel_speed_timer = 2.5
		var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
		if pool != null:
			var dmg: float = float(owner_player.get("attack_damage")) * 0.85
			var bolt_n: int = 12 if has_b("vortex_choir") else 10
			var params: Dictionary = build_pooled_shot_params("bolt", dmg, 620.0, 210.0, false, false, _active_projectile_element(), Color("#56e8c8"))
			params["pierce_left"] = int(params["pierce_left"]) + 2
			pool.spawn_radial_burst(owner_player.global_position, bolt_n, params, dash_dir.angle())

	if has_b("storm_stride"):
		_zap_nearby_enemies(4, float(owner_player.get("attack_damage")) * 1.15)


func on_perfect_parry(parry_dir: Vector2) -> void:
	var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
	var dmg: float = float(owner_player.get("attack_damage"))
	if has_b("veil_reprisal") and pool != null:
		if owner_player.has_method("_refund_guard"):
			owner_player._refund_guard(30.0)
		var rp: Dictionary = build_pooled_shot_params("bolt", dmg * 2.5, 680.0, 320.0, true, true, _active_projectile_element(), Color("#ffd95a"))
		pool.spawn_volley(owner_player.global_position, parry_dir, 5, 12.0, rp)
	if has_b("celestial_choir") and pool != null:
		var cp: Dictionary = build_pooled_shot_params("bolt", dmg * 0.85, 580.0, 200.0, false, true, _active_projectile_element(), Color("#ffe299"))
		pool.spawn_radial_burst(owner_player.global_position, 8, cp, parry_dir.angle())
	if has_b("storm_stride"):
		_zap_nearby_enemies(4, dmg * 1.15)


func try_consume_aegis_barrier() -> bool:
	if not has_b("aegis_pulse_ward") or not aegis_barrier_ready:
		return false
	aegis_barrier_ready = false
	aegis_barrier_cd = 9.0
	var dmg: float = float(owner_player.get("attack_damage")) * 1.5
	_emit_clearing_shockwave(185.0, dmg, 400.0, Color("#cfa85a"))
	return true


func compute_hit_payload(target: Node2D, raw_damage: float, already_crit: bool) -> Dictionary:
	hit_counter += 1
	var dmg: float = raw_damage
	var is_crit: bool = already_crit

	# Unstable Mark (+20% taken damage) & Armor Shred (Kyle Rend +20% / Shirou Corrosive Acid +25%)
	var now_usec: int = Time.get_ticks_usec()
	if is_instance_valid(target):
		var tid: int = target.get_instance_id()
		if int(_marked_enemies.get(tid, 0)) > now_usec:
			dmg *= 1.20
		if int(target.get_meta("armor_shred_until", 0)) > now_usec:
			dmg *= float(target.get_meta("armor_shred_mult", 1.20))
		if has_b("unstable_mark"):
			_marked_enemies[tid] = now_usec + 4_000_000

	# Eclipse Judgment: every 4th hit is a Guaranteed Super-Crit at 250%
	var super_crit: bool = has_b("eclipse_judgment") and (hit_counter % 4 == 0)
	if super_crit:
		is_crit = true
		dmg *= 2.50
	else:
		var crit_chance: float = 0.20 if has_b("keen_eye") else 0.0
		if not is_crit and crit_chance > 0.0 and randf() < crit_chance:
			is_crit = true
		if is_crit:
			var crit_mult: float = 1.5
			if has_b("keen_eye"):
				crit_mult += 0.40
			if has_b("heartseeker"):
				crit_mult += 0.60
			if has_b("absolute_zero") and String(owner_player.get("active_element")) == "ice":
				crit_mult += 0.55
			dmg *= crit_mult

	# Guillotine execute (<25% mob / <12% boss)
	if has_b("guillotine") and target is EnemyBase:
		var e := target as EnemyBase
		var hp_ratio: float = (e.current_hp - dmg) / maxf(e.max_hp, 1.0)
		var thresh: float = 0.12 if e.is_boss else 0.25
		if hp_ratio <= thresh and e.current_hp > 0.0:
			dmg = e.current_hp + 50.0
			is_crit = true
			if has_b("executioners_gale"):
				blood_momentum_stacks = mini(15, blood_momentum_stacks + 3)
				blood_momentum_timer = 5.0
				owner_player.dash_cd_left = maxf(0.0, float(owner_player.dash_cd_left) * 0.85)

	return {"damage": dmg, "is_crit": is_crit, "super_crit": super_crit}


func on_hit_landed(target: Node2D, hit_dir: Vector2, damage: float, is_crit: bool, super_crit: bool = false) -> void:
	if has_b("tailwind_rush") and String(owner_player.get("active_element")) == "wind":
		tailwind_timer = 2.5

	# Heartseeker: crits fire 2 piercing spark needles through target
	if is_crit and has_b("heartseeker") and is_instance_valid(target):
		var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
		if pool != null:
			var np: Dictionary = build_pooled_shot_params("shard", damage * 0.45, 740.0, 120.0, false, false, "", Color("#ffd95a"))
			np["pierce_left"] = 2
			pool.spawn_volley(target.global_position, hit_dir, 2, 16.0, np)

	# Eclipse Judgment radial shockwave on 4th hit Super-Crit
	if super_crit and is_instance_valid(target):
		_emit_clearing_shockwave(125.0, damage * 0.45, 240.0, Color("#ffd95a"), target.global_position)


func on_enemy_killed(enemy: Node2D) -> void:
	if not is_instance_valid(enemy):
		return
	kill_counter += 1
	var death_pos: Vector2 = enemy.global_position

	if has_b("blood_momentum"):
		blood_momentum_stacks = mini(15, blood_momentum_stacks + 1)
		blood_momentum_timer = 5.0

	if has_b("veil_siphon") and kill_counter % 20 == 0:
		owner_player.current_hp = minf(float(owner_player.max_hp), float(owner_player.current_hp) + 10.0)
		owner_player.current_guard = minf(float(owner_player.max_guard), float(owner_player.current_guard) + 25.0)
		owner_player.hp_changed.emit(owner_player.current_hp, owner_player.max_hp)
		owner_player.guard_changed.emit(owner_player.current_guard, owner_player.max_guard, owner_player.is_guard_broken)
		for s in owner_player.get_tree().get_nodes_in_group("xp_shards"):
			if s is XpGem and s.global_position.distance_to(owner_player.global_position) <= 320.0:
				s.start_magnet(owner_player)

	var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
	var base_dmg: float = float(owner_player.get("attack_damage"))

	# Splinter Burst: killed enemies explode into 6 radial piercing shards (+3 Ricochet with Shrapnel Ricochet synergy)
	if (has_b("splinter_burst") or has_b("shatter_burst")) and pool != null:
		var shard_col: Color = Color("#5ce1ff") if has_b("shatter_burst") else Color("#ffd07a")
		var sp: Dictionary = build_pooled_shot_params("shard", base_dmg * 0.60, 560.0, 170.0, false, false, _active_projectile_element(), shard_col)
		sp["pierce_left"] = maxi(1, int(sp["pierce_left"]))
		if has_b("shrapnel_ricochet"):
			sp["ricochet_left"] = int(sp["ricochet_left"]) + 3
			sp["speed"] = float(sp["speed"]) * 1.35
		pool.spawn_radial_burst(death_pos, 6, sp, randf() * TAU)

	# Chain Rupture: marked foes explode on death in 110px (+45% with Supernova Cascade) spreading Mark
	var was_marked: bool = int(_marked_enemies.get(enemy.get_instance_id(), 0)) > Time.get_ticks_usec()
	if has_b("chain_rupture") and was_marked:
		var rad: float = 110.0 * (1.45 if has_b("supernova_cascade") else 1.0)
		_emit_clearing_shockwave(rad, base_dmg * 0.90, 260.0, Color("#ff5b73"), death_pos, false, true)
		if has_b("chain_supernova") and pool != null:
			var csp: Dictionary = build_pooled_shot_params("shard", base_dmg * 0.65, 580.0, 180.0, false, false, _active_projectile_element(), Color("#ff5b73"))
			pool.spawn_radial_burst(death_pos, 8, csp, randf() * TAU)

	# Supernova Cascade: every 5th kill triggers bullet-erasing detonation
	if has_b("supernova_cascade") and kill_counter % 5 == 0:
		_emit_clearing_shockwave(210.0, base_dmg * 1.25, 340.0, Color("#ffd95a"), death_pos, true, true)

	# Seraphim Barrage: 25% chance on kill to spawn an extra homing wisp
	if has_b("seraphim_barrage") and randf() < 0.25:
		_spawn_seeker_wisps(Vector2.from_angle(randf() * TAU), 1, base_dmg * 1.1, Color("#8e9eff"), death_pos)


func on_level_up() -> void:
	if has_b("endless_ascendance"):
		ascendance_buff_timer = 8.0
		_emit_clearing_shockwave(240.0, float(owner_player.get("attack_damage")) * 1.4, 420.0, Color("#ffd95a"))


func on_bullet_sliced() -> void:
	if has_b("whirlwind_cleave"):
		whirlwind_speed_timer = 2.0


func _spawn_seeker_wisps(aim_dir: Vector2, count: int, dmg: float, col: Color, origin_override: Vector2 = Vector2.INF) -> void:
	var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
	if pool == null:
		return
	var origin: Vector2 = origin_override if origin_override != Vector2.INF else owner_player.global_position
	var p: Dictionary = build_pooled_shot_params("wisp", dmg, 500.0, 140.0, false, false, _active_projectile_element(), col.lerp(Color("#8e9eff"), 0.5))
	p["homing_turn_speed"] = 10.5
	p["pierce_left"] = int(p["pierce_left"]) + (1 if has_b("homing_salvo") else 0) + (2 if has_b("homing_prism") else 0)
	pool.spawn_volley(origin, aim_dir, count, 22.0, p)


func _trigger_starfall_spears() -> void:
	var count: int = 6 if has_b("seraphim_barrage") else 3
	var dmg: float = float(owner_player.get("attack_damage")) * 1.4
	var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
	var enemies: Array[Node2D] = []
	for n in owner_player.get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if e != null and is_instance_valid(e) and not e.is_queued_for_deletion() and e.global_position.distance_to(owner_player.global_position) <= 460.0:
			enemies.append(e)
	if enemies.is_empty():
		return
	for i in range(count):
		var t: Node2D = enemies[i % enemies.size()]
		_emit_clearing_shockwave(80.0, dmg, 200.0, Color("#ffd98a"), t.global_position, false, false)
		if has_b("starfall_fusillade") and pool != null:
			var fp: Dictionary = build_pooled_shot_params("bolt", dmg * 0.55, 560.0, 160.0, false, false, "", Color("#ffd98a"))
			pool.spawn_radial_burst(t.global_position, 4, fp, randf() * 0.5)


func _zap_nearby_enemies(max_targets: int, dmg: float) -> void:
	var hits: int = 0
	var host: Node = owner_player.get_tree().get_first_node_in_group("projectiles_container")
	var arc_points: Array[Vector2] = [owner_player.global_position]
	for n in owner_player.get_tree().get_nodes_in_group("enemies"):
		if hits >= max_targets:
			break
		var e := n as Node2D
		if e != null and is_instance_valid(e) and e.global_position.distance_to(owner_player.global_position) <= 320.0:
			if e is EnemyBase:
				e.take_damage(dmg, (e.global_position - owner_player.global_position).normalized(), 120.0, false)
			if host != null:
				ElementVfx.spawn_hit(host, e.global_position, "lightning", 0.0, 32.0)
				arc_points.append(e.global_position)
			hits += 1
	if host != null and arc_points.size() >= 2:
		LightningBolt.spawn_arc(host, arc_points, Color("#ffe853"))


func _emit_clearing_shockwave(
	radius: float,
	dmg: float,
	kb_force: float,
	col: Color,
	center_override: Vector2 = Vector2.INF,
	clear_bullets: bool = true,
	spread_mark: bool = false
) -> void:
	if not is_instance_valid(owner_player):
		return
	var center: Vector2 = center_override if center_override != Vector2.INF else owner_player.global_position
	var r_sq: float = radius * radius
	var now_usec: int = Time.get_ticks_usec()

	for n in owner_player.get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e.global_position.distance_squared_to(center) <= r_sq:
			if spread_mark:
				_marked_enemies[e.get_instance_id()] = now_usec + 4_000_000
			var push: Vector2 = (e.global_position - center).normalized()
			if e is EnemyBase:
				e.take_damage(dmg, push, kb_force, false)
			elif e.has_method("take_damage"):
				e.take_damage(dmg)

	if clear_bullets:
		for p_cont in owner_player.get_tree().get_nodes_in_group("projectiles_container"):
			for child in p_cont.get_children():
				if child is Projectile and not child.is_reflected and not child.is_consumed():
					if child.global_position.distance_squared_to(center) <= r_sq:
						child.consume()

	# Crisp unshaded visual ring
	var host: Node = owner_player.get_tree().get_first_node_in_group("projectiles_container")
	if host != null:
		var ring := Line2D.new()
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		ring.material = mat
		ring.z_index = 8
		ring.closed = true
		ring.width = 4.5
		ring.default_color = col
		var pts := PackedVector2Array()
		for i in range(24):
			pts.append(Vector2.from_angle(TAU * float(i) / 24.0) * radius)
		ring.points = pts
		ring.global_position = center
		ring.scale = Vector2(0.18, 0.18)
		host.add_child(ring)
		var tw := ring.create_tween().set_parallel(true)
		tw.tween_property(ring, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT)
		tw.tween_property(ring, "modulate:a", 0.0, 0.24)
		tw.chain().tween_callback(ring.queue_free)
