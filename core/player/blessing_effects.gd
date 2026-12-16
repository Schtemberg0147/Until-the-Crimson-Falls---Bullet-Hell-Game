class_name BlessingEffects
extends RefCounted

const MAX_VOLLEY_COUNT: int = 6
const MAX_BURST_SHARDS: int = 12
const MAX_BONUS_PIERCE: int = 4
const MAX_RICOCHET: int = 3
const MAX_WISP_COUNT: int = 5
const MAX_SIZE_MULT: float = 2.0
const MAX_DAMAGE_MULT: float = 3.5
const MAX_ATTACK_SPEED_MULT: float = 2.75
const MAX_MOVE_SPEED_MULT: float = 1.85
const MAX_PICKUP_RADIUS_MULT: float = 2.5
const MAX_CRIT_CHANCE: float = 0.60
const MAX_CRIT_MULT: float = 2.75
const MAX_REAPER_KILL_PIERCES: int = 4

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

# Internal cooldowns (anti-cascade / anti-AFK)
var _splinter_icd: float = 0.0
var _supernova_icd: float = 0.0
var _chain_rupture_icd: float = 0.0
var _heartseeker_icd: float = 0.0
var _kill_wisp_icd: float = 0.0
var _mark_prune_timer: float = 2.0

var _prisms: Array[VeilPrism] = []
var _marked_enemies: Dictionary = {} # instance_id -> expire_usec
var _shockwave_candidates: Array[EnemyBase] = []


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
		mult += 0.35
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
	var might_r: float = float(rank_b("mastery_might"))
	if might_r > 0.0:
		mult *= 1.0 + (0.15 * might_r) / (1.0 + 0.06 * might_r)

	# Risk/reward trade-off penalties on high-power offensive blessings (capped additive sum)
	var dmg_penalty: float = 0.0
	if has_b("splinter_burst"):
		dmg_penalty += 0.12
	if has_b("fan_the_eclipse"):
		dmg_penalty += 0.18
	if has_b("eclipse_vortex"):
		dmg_penalty += 0.20
	if has_b("homing_salvo"):
		dmg_penalty += 0.15
	if has_b("seraphim_barrage"):
		dmg_penalty += 0.20
	if has_b("hurricane_fan") and _active_projectile_element() == "wind":
		dmg_penalty += 0.15
	mult *= (1.0 - minf(0.40, dmg_penalty))
	return clampf(mult, 0.35, MAX_DAMAGE_MULT)


func get_attack_speed_multiplier(guard_ratio: float) -> float:
	var mult: float = 1.0
	if has_b("quick_hands"):
		mult += 0.30
	if has_b("relentless_rhythm"):
		mult += 0.35 + minf(0.30, sustained_ramp_stacks)
	if has_b("fan_the_eclipse"):
		mult += 0.30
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
	var vel_r: float = float(rank_b("mastery_velocity"))
	if vel_r > 0.0:
		mult *= 1.0 + (0.14 * vel_r) / (1.0 + 0.08 * vel_r)

	# Attack-speed trade-off penalties (capped additive sum)
	var as_penalty: float = 0.0
	if has_b("split_fan"):
		as_penalty += 0.15
	if has_b("fusillade"):
		as_penalty += 0.15
	if has_b("colossus_rounds"):
		as_penalty += 0.20
	if has_b("veil_prism"):
		as_penalty += 0.15
	if has_b("celestial_choir"):
		as_penalty += 0.15
	if has_b("guillotine"):
		as_penalty += 0.10
	if has_b("starfall_calling"):
		as_penalty += 0.12
	mult *= (1.0 - minf(0.35, as_penalty))
	return clampf(mult, 0.45, MAX_ATTACK_SPEED_MULT)


func get_draw_speed_multiplier() -> float:
	var mult: float = 1.0
	if has_b("quick_hands"):
		mult += 0.30
	if has_b("surge_tempo"):
		mult += 0.30
	var vel_r: float = float(rank_b("mastery_velocity"))
	if vel_r > 0.0:
		mult *= 1.0 + (0.14 * vel_r) / (1.0 + 0.08 * vel_r)
	return clampf(mult, 0.50, 2.50)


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
	var reach_r: float = float(rank_b("mastery_reach"))
	if reach_r > 0.0:
		mult *= 1.0 + (0.06 * reach_r) / (1.0 + 0.08 * reach_r)

	var ms_penalty: float = 0.0
	if has_b("blade_storm"):
		ms_penalty += 0.12
	if is_attacking_or_charging or sustained_attack_timer > 0.0:
		if has_b("eclipse_vortex"):
			ms_penalty += 0.20
		if has_b("chain_supernova"):
			ms_penalty += 0.15
	mult *= (1.0 - minf(0.25, ms_penalty))
	return clampf(mult, 0.65, MAX_MOVE_SPEED_MULT)


func ignores_attack_move_slow() -> bool:
	return has_b("phantom_skirmisher")


func get_pickup_radius_multiplier() -> float:
	var mult: float = 1.0
	if has_b("swift_stride"):
		mult += 0.35
	if has_b("soul_harvester"):
		mult += 0.40
	var reach_r: float = float(rank_b("mastery_reach"))
	if reach_r > 0.0:
		mult *= 1.0 + (0.18 * reach_r) / (1.0 + 0.08 * reach_r)
	return clampf(mult, 0.80, MAX_PICKUP_RADIUS_MULT)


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
	var force_r: float = float(rank_b("mastery_force"))
	if force_r > 0.0:
		mult *= 1.0 + (0.20 * force_r) / (1.0 + 0.08 * force_r)
	return clampf(mult, 0.50, 3.0)


func get_size_multiplier() -> float:
	var mult: float = 1.0
	if has_b("power_impact"):
		mult += 0.25
	if has_b("colossus_rounds"):
		mult += 0.40
	var force_r: float = float(rank_b("mastery_force"))
	if force_r > 0.0:
		mult *= 1.0 + (0.10 * force_r) / (1.0 + 0.08 * force_r)
	return clampf(mult, 0.65, MAX_SIZE_MULT)


func get_max_hp_multiplier() -> float:
	var hp_penalty: float = 0.0
	if has_b("reaper_refraction"):
		hp_penalty += 0.20
	if has_b("eclipse_judgment"):
		hp_penalty += 0.15
	if has_b("supernova_cascade"):
		hp_penalty += 0.15
	return 1.0 - minf(0.35, hp_penalty)


func get_max_guard_multiplier() -> float:
	var guard_penalty: float = 0.0
	if has_b("chain_rupture"):
		guard_penalty += 0.15
	if has_b("seraphim_barrage"):
		guard_penalty += 0.15
	if has_b("ashen_monarch"):
		guard_penalty += 0.15
	return 1.0 - minf(0.35, guard_penalty)


func get_guard_regen_multiplier() -> float:
	var mult: float = 1.0
	if has_b("fan_the_eclipse"):
		mult *= 0.85
	if has_b("blade_storm"):
		mult *= 0.85
	return maxf(0.50, mult)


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
	var mult: float = 0.65 if has_b("sleight_of_steel") else 1.0
	if has_b("echo_barrage"):
		mult *= 1.18
	return mult


func get_max_hp_bonus() -> float:
	var bonus: float = 0.0
	if has_b("iron_veil"):
		bonus += 35.0
	bonus += 25.0 * float(rank_b("mastery_vitality"))
	return bonus


func get_max_guard_bonus() -> float:
	var bonus: float = 0.0
	if has_b("iron_veil"):
		bonus += 35.0
	if has_b("iron_stance"):
		bonus += 40.0
	if has_b("veil_prism"):
		bonus -= 15.0
	if has_b("prism_storm"):
		bonus -= 15.0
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
		count += maxi(2, ceili(float(count) * 0.5))
	return mini(count, MAX_VOLLEY_COUNT)


func get_volley_damage_mult() -> float:
	var mult: float = 1.0
	if has_b("twin_volley"):
		mult *= 0.88
	if has_b("fusillade"):
		mult *= 0.75
	if has_b("reaper_refraction"):
		mult *= 0.80
	return maxf(0.35, mult)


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
	var bar_r: float = float(rank_b("mastery_barrage"))
	if bar_r > 0.0:
		mult *= 1.0 + (0.08 * bar_r) / (1.0 + 0.08 * bar_r)
	if has_b("colossus_rounds"):
		mult *= 0.82
	if has_b("ricochet"):
		mult *= 0.90
	return clampf(mult, 0.55, 2.25)


func get_bonus_pierce() -> int:
	var p: int = 0
	if has_b("piercing_velocity"):
		p += 2
	if has_b("gale_edge") or has_b("compressed_flame") or has_b("phantom_undertow"):
		p += 2
	return mini(p, MAX_BONUS_PIERCE)


func get_ricochet_count() -> int:
	var r: int = 0
	if has_b("ricochet"):
		r += 2
	if has_b("ricochet_needles"):
		r += 1
	return mini(r, MAX_RICOCHET)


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
		"pierce_left": 0 if is_non_piercing_frey_elem else mini(MAX_BONUS_PIERCE + 4, get_bonus_pierce() + (4 if is_charged else 0)),
		"ricochet_left": 0 if is_non_piercing_frey_elem else get_ricochet_count(),
		"infinite_pierce_on_kill": false if is_non_piercing_frey_elem else (has_b("reaper_refraction") or (is_charged and has_b("rift_piercer"))),
		"max_kill_pierces": MAX_REAPER_KILL_PIERCES,
		"bounce_damage_decay": 0.80,
		"detonate_on_contact": is_non_piercing_frey_elem,
		"dmg_per_pierce_bonus": 0.08 if has_b("reaper_refraction") else 0.0,
		"speed_per_pierce_bonus": 0.10 if has_b("reaper_refraction") else 0.0,
		"homing_turn_speed": 0.0,
		"lifetime": 2.1,
		"is_charged": is_charged,
		"clears_bullets": is_charged or has_b("azure_rail"),
		"is_crit": is_crit,
		"prism_passed": false,
		"proc_depth": 0,
		"can_refract": true,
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

	if _splinter_icd > 0.0:
		_splinter_icd = maxf(0.0, _splinter_icd - delta)
	if _supernova_icd > 0.0:
		_supernova_icd = maxf(0.0, _supernova_icd - delta)
	if _chain_rupture_icd > 0.0:
		_chain_rupture_icd = maxf(0.0, _chain_rupture_icd - delta)
	if _heartseeker_icd > 0.0:
		_heartseeker_icd = maxf(0.0, _heartseeker_icd - delta)
	if _kill_wisp_icd > 0.0:
		_kill_wisp_icd = maxf(0.0, _kill_wisp_icd - delta)

	_mark_prune_timer -= delta
	if _mark_prune_timer <= 0.0:
		_mark_prune_timer = 2.0
		if not _marked_enemies.is_empty():
			var now_usec: int = Time.get_ticks_usec()
			for k in _marked_enemies.keys():
				if int(_marked_enemies[k]) <= now_usec:
					_marked_enemies.erase(k)

	# Aegis Pulse 9s barrier recharge
	if has_b("aegis_pulse_ward") and not aegis_barrier_ready:
		aegis_barrier_cd -= delta
		if aegis_barrier_cd <= 0.0:
			aegis_barrier_ready = true

	# Blade Storm: +30% spin speed + clear enemy bullets around HaloBlades
	if has_b("blade_storm") and is_instance_valid(owner_player):
		var halo := owner_player.get_node_or_null("HaloBlades") as Node2D
		if is_instance_valid(halo) and halo.visible:
			halo.rotation += deg_to_rad(54.0) * delta # +30% orbit speed on top of 180 deg/s
			var radius_sq: float = pow(95.0 * 1.25 + 16.0, 2.0)
			Projectile.clear_in_radius(owner_player.get_tree(), owner_player.global_position, radius_sq)

	# Eclipse Vortex: 4-arm continuous bullet spiral ONLY while actively attacking
	if has_b("eclipse_vortex") and (is_actively_attacking or sustained_attack_timer > 0.0) and is_instance_valid(owner_player):
		vortex_fire_timer -= delta
		if vortex_fire_timer <= 0.0:
			vortex_fire_timer = 0.36
			vortex_angle += deg_to_rad(28.0)
			var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
			if pool != null:
				var dmg: float = float(owner_player.get("attack_damage")) * 0.50
				var params: Dictionary = build_pooled_shot_params(
					"vortex", dmg, 440.0, 130.0, false, false, _active_projectile_element(), Color("#7df2ff")
				)
				params["lifetime"] = 1.1
				params["proc_depth"] = 1
				params["can_refract"] = false
				params["pierce_left"] = mini(1, int(params["pierce_left"]))
				params["ricochet_left"] = 0
				pool.spawn_radial_burst(owner_player.global_position, 4, params, vortex_angle)

	# Starfall Calling: every 3.2s while attacking, drop 2 radiant spears (4 with Seraphim Barrage)
	if has_b("starfall_calling") and (is_actively_attacking or sustained_attack_timer > 0.0) and is_instance_valid(owner_player):
		starfall_timer -= delta
		if starfall_timer <= 0.0:
			starfall_timer = 3.2
			_trigger_starfall_spears()


func sync_orbitals() -> void:
	if not is_instance_valid(owner_player):
		return

	# Halo Blades: 3 on T1, +2 = 5 max with Blade Storm (+25% radius)
	var halo_count: int = 0
	if has_b("halo_blades_t1"):
		halo_count = 3
	if has_b("blade_storm"):
		halo_count += 2
	halo_count = mini(5, halo_count)
	var halo_node: Node = owner_player.get_node_or_null("HaloBlades")
	if halo_node != null and halo_node.has_method("set_blade_count"):
		var existing_rank: int = int(owner_player.get_upgrade_rank("halo_blades"))
		if halo_count > 0:
			halo_node.set_blade_count(halo_count, owner_player)
			(halo_node as Node2D).scale = Vector2(1.25, 1.25) if has_b("blade_storm") else Vector2.ONE
		elif existing_rank <= 0:
			halo_node.set_blade_count(0, owner_player)

	# Veil Prisms: 1 on veil_prism, 2 counter-rotating on reaper_refraction
	var desired_prisms: int = 0
	if has_b("veil_prism"):
		desired_prisms = 1
	if has_b("reaper_refraction"):
		desired_prisms = 2
	var splits: int = 2 if has_b("prism_storm") else 1
	var dmg_m: float = 1.20
	var size_m: float = 1.25
	var clone_dmg_m: float = 0.75 if has_b("prism_storm") else 1.0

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
			_prisms[i].configure(float(i) * PI, 1.85 * dir_sign, splits, dmg_m, size_m, clone_dmg_m)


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
			if has_b("hurricane_fan") and melee_trigger_count % 3 == 0:
				wave_count = mini(MAX_VOLLEY_COUNT, maxi(wave_count, 4))
			var wave_dmg: float = base_dmg * (0.70 if has_b("barbed_scatter") else 1.0)
			var wave_params: Dictionary = build_pooled_shot_params(
				wave_kind, wave_dmg, 580.0, 260.0 * kb_mult, is_heavy, is_crit, elem, elem_col
			)
			wave_params["pierce_left"] = mini(MAX_BONUS_PIERCE + 2, int(wave_params["pierce_left"]) + 2)
			var echo_d: float = 0.14 if (has_b("echo_barrage") and attack_trigger_count % 3 == 0) else 0.0
			pool.spawn_volley(owner_player.global_position, aim_dir, wave_count, 10.0, wave_params, has_b("split_fan"), echo_d)

		# Sovereign Sweep: every 2nd melee strike unleashes 360° knockback & bullet-clearing shockwave
		if has_b("sovereign_sweep") and melee_trigger_count % 2 == 0:
			_emit_clearing_shockwave(175.0, base_dmg * 1.1, 360.0 * kb_mult, elem_col)

	# Fan the Eclipse: every 4th attack fires an instant zero-delay bonus volley
	if has_b("fan_the_eclipse") and attack_trigger_count % 4 == 0:
		var bonus_params: Dictionary = build_pooled_shot_params(
			"bolt", base_dmg * 0.70, 640.0, 200.0 * kb_mult, false, is_crit, elem, Color("#ffd95a")
		)
		bonus_params["proc_depth"] = 1
		bonus_params["can_refract"] = false
		pool.spawn_volley(owner_player.global_position, aim_dir, mini(MAX_VOLLEY_COUNT, get_total_volley_count(2)), 11.0, bonus_params, false, 0.0)

	# Cinder Volley / Curving Sickles character-exclusive bonus shots
	if has_b("cinder_volley") and elem == "fire":
		var cp: Dictionary = build_pooled_shot_params("bolt", base_dmg * 0.70, 560.0, 220.0 * kb_mult, false, is_crit, "fire", Color("#ff6b2b"))
		cp["proc_depth"] = 1
		cp["can_refract"] = false
		pool.spawn_volley(owner_player.global_position, aim_dir, 2, 14.0, cp)
	if has_b("curving_sickles") and elem == "wind":
		var wp: Dictionary = build_pooled_shot_params("wave", base_dmg * 0.65, 620.0, 220.0 * kb_mult, false, is_crit, "wind", Color("#6effb8"))
		wp["pierce_left"] = mini(MAX_BONUS_PIERCE, int(wp["pierce_left"]) + 2)
		wp["proc_depth"] = 1
		wp["can_refract"] = false
		pool.spawn_volley(owner_player.global_position, aim_dir, 2, 18.0, wp)

	# Seeker Wisps / Homing Salvo / Seraphim Barrage / Mastery: Barrage (capped at MAX_WISP_COUNT = 5)
	var wisp_period: int = 2 if has_b("seraphim_barrage") else 3
	var raw_wisp_count: int = 0
	if has_b("seeker_wisps"):
		raw_wisp_count += 2
	if has_b("homing_salvo"):
		raw_wisp_count += 2
	raw_wisp_count += rank_b("mastery_barrage")
	var wisp_count: int = mini(MAX_WISP_COUNT, raw_wisp_count)
	var overflow_wisps: int = maxi(0, raw_wisp_count - MAX_WISP_COUNT)
	if wisp_count > 0 and attack_trigger_count % wisp_period == 0:
		var wisp_dmg: float = base_dmg * (1.20 if has_b("homing_salvo") else 0.80) * (1.0 + 0.08 * float(overflow_wisps))
		_spawn_seeker_wisps(aim_dir, wisp_count, wisp_dmg, elem_col)

	# Celestial Choir: orbitals fire 6-way radial volleys every 3 attacks
	if has_b("celestial_choir") and attack_trigger_count % 3 == 0:
		var choir_p: Dictionary = build_pooled_shot_params("bolt", base_dmg * 0.55, 560.0, 170.0 * kb_mult, false, false, elem, Color("#ffe299"))
		choir_p["proc_depth"] = 1
		choir_p["can_refract"] = false
		pool.spawn_radial_burst(owner_player.global_position, 6, choir_p, randf() * 0.4)


func fire_pooled_ranged_volley(aim_dir: Vector2, base_count: int, spread_deg: float, base_dmg: float, base_speed: float, base_kb: float, is_charged: bool, is_crit: bool, is_wave: bool, elem_type: String, col: Color, extra_params: Dictionary = {}) -> void:
	var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
	if pool == null:
		return
	var total_count: int = get_total_volley_count(base_count)
	var use_spread: float = maxf(spread_deg, 10.0 if has_b("twin_volley") else spread_deg)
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
	var echo_d: float = 0.14 if (has_b("echo_barrage") and attack_trigger_count % 3 == 0) else 0.0
	pool.spawn_volley(owner_player.global_position, aim_dir, total_count, use_spread, params, has_b("split_fan"), echo_d)


func on_dash(dash_dir: Vector2) -> void:
	if has_b("pinwheel_dash"):
		pinwheel_speed_timer = 2.5
		var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
		if pool != null:
			var dmg: float = float(owner_player.get("attack_damage")) * 0.85
			var bolt_n: int = 12 if has_b("vortex_choir") else 10
			var params: Dictionary = build_pooled_shot_params("bolt", dmg, 620.0, 210.0, false, false, _active_projectile_element(), Color("#56e8c8"))
			params["pierce_left"] = mini(MAX_BONUS_PIERCE + 2, int(params["pierce_left"]) + 2)
			params["proc_depth"] = 1
			params["can_refract"] = false
			pool.spawn_radial_burst(owner_player.global_position, mini(MAX_BURST_SHARDS, bolt_n), params, dash_dir.angle())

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
		var cp: Dictionary = build_pooled_shot_params("bolt", dmg * 0.55, 580.0, 200.0, false, true, _active_projectile_element(), Color("#ffe299"))
		cp["proc_depth"] = 1
		cp["can_refract"] = false
		pool.spawn_radial_burst(owner_player.global_position, 6, cp, parry_dir.angle())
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


func compute_hit_payload(target: Node2D, raw_damage: float, already_crit: bool, proc_depth: int = 0) -> Dictionary:
	if proc_depth == 0:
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
		if proc_depth == 0 and has_b("unstable_mark"):
			_marked_enemies[tid] = now_usec + 4_000_000

	# Eclipse Judgment: every 5th DIRECT hit is a Guaranteed Super-Crit at 200%
	var super_crit: bool = (proc_depth == 0) and has_b("eclipse_judgment") and (hit_counter % 5 == 0)
	if super_crit:
		is_crit = true
		dmg *= 2.00
	else:
		var crit_chance: float = minf(MAX_CRIT_CHANCE, 0.20 if has_b("keen_eye") else 0.0)
		if not is_crit and crit_chance > 0.0 and randf() < crit_chance:
			is_crit = true
		if is_crit:
			var crit_mult: float = 1.5
			if has_b("keen_eye"):
				crit_mult += 0.40
			if has_b("heartseeker"):
				crit_mult += 0.40
			if has_b("absolute_zero") and String(owner_player.get("active_element")) == "ice":
				crit_mult += 0.55
			if has_b("eclipse_judgment"):
				crit_mult = maxf(1.25, crit_mult - 0.15)
			dmg *= minf(MAX_CRIT_MULT, crit_mult)
		elif has_b("heartseeker"):
			dmg *= 0.88 # -12% non-crit damage trade-off

	# Guillotine execute (<18% mob / <8% boss)
	if has_b("guillotine") and target is EnemyBase:
		var e := target as EnemyBase
		var hp_ratio: float = (e.current_hp - dmg) / maxf(e.max_hp, 1.0)
		var thresh: float = 0.08 if e.is_boss else 0.18
		if hp_ratio <= thresh and e.current_hp > 0.0:
			dmg = e.current_hp + 50.0
			is_crit = true
			if has_b("executioners_gale"):
				blood_momentum_stacks = mini(15, blood_momentum_stacks + 3)
				blood_momentum_timer = 5.0
				owner_player.dash_cd_left = maxf(0.0, float(owner_player.dash_cd_left) * 0.85)

	return {"damage": dmg, "is_crit": is_crit, "super_crit": super_crit}


func on_hit_landed(target: Node2D, hit_dir: Vector2, damage: float, is_crit: bool, super_crit: bool = false, proc_depth: int = 0) -> void:
	if proc_depth == 0 and has_b("tailwind_rush") and String(owner_player.get("active_element")) == "wind":
		tailwind_timer = 2.5

	# Heartseeker: DIRECT crits fire 2 piercing spark needles (0.40s ICD, depth-1 so they cannot re-trigger)
	if proc_depth == 0 and is_crit and _heartseeker_icd <= 0.0 and has_b("heartseeker") and is_instance_valid(target):
		_heartseeker_icd = 0.40
		var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
		if pool != null:
			var np: Dictionary = build_pooled_shot_params("shard", damage * 0.35, 720.0, 110.0, false, false, "", Color("#ffd95a"))
			np["pierce_left"] = 1
			np["ricochet_left"] = 0
			np["infinite_pierce_on_kill"] = false
			np["proc_depth"] = 1
			np["can_refract"] = false
			pool.spawn_volley(target.global_position, hit_dir, 2, 16.0, np)

	# Eclipse Judgment radial shockwave on 5th direct hit Super-Crit
	if proc_depth == 0 and super_crit and is_instance_valid(target):
		_emit_clearing_shockwave(100.0, damage * 0.35, 220.0, Color("#ffd95a"), target.global_position)


func on_enemy_killed(enemy: Node2D) -> void:
	if not is_instance_valid(enemy):
		return
	kill_counter += 1
	var death_pos: Vector2 = enemy.global_position
	var kill_proc_depth: int = int(enemy.get_meta("last_hit_proc_depth", 0))
	var is_active_combat: bool = sustained_attack_timer > 0.0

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

	# Splinter Burst: a 35% chance on a direct kill to burst 4 shards at 45% dmg (0.35s ICD, proc_depth=1, no re-chain).
	# Shatter Burst keeps its guaranteed splinters.
	var splinter_roll: bool = has_b("shatter_burst") or randf() < 0.35
	if kill_proc_depth == 0 and _splinter_icd <= 0.0 and splinter_roll and (has_b("splinter_burst") or has_b("shatter_burst")) and pool != null:
		_splinter_icd = 0.35
		var shard_col: Color = Color("#5ce1ff") if has_b("shatter_burst") else Color("#ffd07a")
		var shard_dmg_mult: float = 0.45 * (0.85 if has_b("shrapnel_ricochet") else 1.0)
		var sp: Dictionary = build_pooled_shot_params("shard", base_dmg * shard_dmg_mult, 540.0, 150.0, false, false, _active_projectile_element(), shard_col)
		sp["pierce_left"] = 1
		sp["ricochet_left"] = 1 if has_b("shrapnel_ricochet") else 0
		sp["infinite_pierce_on_kill"] = false
		sp["proc_depth"] = 1
		sp["can_refract"] = false
		if has_b("shrapnel_ricochet"):
			sp["speed"] = float(sp["speed"]) * 1.20
		pool.spawn_radial_burst(death_pos, 4, sp, randf() * TAU)

	# Chain Rupture: marked direct kills explode in 95px (0.30s ICD, does NOT spread mark recursively)
	var was_marked: bool = int(_marked_enemies.get(enemy.get_instance_id(), 0)) > Time.get_ticks_usec()
	if kill_proc_depth == 0 and _chain_rupture_icd <= 0.0 and has_b("chain_rupture") and was_marked:
		_chain_rupture_icd = 0.30
		var rad: float = 95.0 * (1.30 if has_b("supernova_cascade") else 1.0)
		_emit_clearing_shockwave(rad, base_dmg * 0.65, 240.0, Color("#ff5b73"), death_pos, false, false)
		if has_b("chain_supernova") and pool != null:
			var csp: Dictionary = build_pooled_shot_params("shard", base_dmg * 0.45, 560.0, 160.0, false, false, _active_projectile_element(), Color("#ff5b73"))
			csp["pierce_left"] = 1
			csp["ricochet_left"] = 0
			csp["infinite_pierce_on_kill"] = false
			csp["proc_depth"] = 1
			csp["can_refract"] = false
			pool.spawn_radial_burst(death_pos, 4, csp, randf() * TAU)

	# Supernova Cascade: a 12% chance on a direct kill (1.5s CD). Kills made by its own blast or other procs never
	# trigger it, so one kill can't set off a chain that clears the screen on its own.
	if kill_proc_depth == 0 and _supernova_icd <= 0.0 and has_b("supernova_cascade") and randf() < 0.12:
		_supernova_icd = 1.5
		_emit_clearing_shockwave(180.0, base_dmg * 1.00, 320.0, Color("#ffd95a"), death_pos, true, false)

	# Seraphim Barrage: 15% chance on active combat kill (0.60s ICD) to spawn an extra homing wisp
	if is_active_combat and _kill_wisp_icd <= 0.0 and has_b("seraphim_barrage") and randf() < 0.15:
		_kill_wisp_icd = 0.60
		_spawn_seeker_wisps(Vector2.from_angle(randf() * TAU), 1, base_dmg * 0.90, Color("#8e9eff"), death_pos, false)


func on_level_up() -> void:
	if has_b("endless_ascendance"):
		ascendance_buff_timer = 8.0
		_emit_clearing_shockwave(240.0, float(owner_player.get("attack_damage")) * 1.4, 420.0, Color("#ffd95a"))


func on_bullet_sliced() -> void:
	if has_b("whirlwind_cleave"):
		whirlwind_speed_timer = 2.0


func _spawn_seeker_wisps(aim_dir: Vector2, count: int, dmg: float, col: Color, origin_override: Vector2 = Vector2.INF, allow_refract: bool = true) -> void:
	var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
	if pool == null:
		return
	var origin: Vector2 = origin_override if origin_override != Vector2.INF else owner_player.global_position
	var p: Dictionary = build_pooled_shot_params("wisp", dmg, 500.0, 140.0, false, false, _active_projectile_element(), col.lerp(Color("#8e9eff"), 0.5))
	p["homing_turn_speed"] = 10.5
	p["pierce_left"] = mini(MAX_BONUS_PIERCE, int(p["pierce_left"]) + (1 if has_b("homing_salvo") else 0) + (2 if has_b("homing_prism") else 0))
	p["ricochet_left"] = 0
	p["infinite_pierce_on_kill"] = false
	p["proc_depth"] = 1
	p["can_refract"] = allow_refract and has_b("homing_prism")
	pool.spawn_volley(origin, aim_dir, mini(MAX_WISP_COUNT, count), 22.0, p)


func _trigger_starfall_spears() -> void:
	var count: int = 4 if has_b("seraphim_barrage") else 2
	var dmg: float = float(owner_player.get("attack_damage")) * 1.10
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
		_emit_clearing_shockwave(75.0, dmg, 200.0, Color("#ffd98a"), t.global_position, false, false)
		if has_b("starfall_fusillade") and pool != null:
			var fp: Dictionary = build_pooled_shot_params("bolt", dmg * 0.45, 560.0, 160.0, false, false, "", Color("#ffd98a"))
			fp["proc_depth"] = 1
			fp["can_refract"] = false
			fp["ricochet_left"] = 0
			fp["infinite_pierce_on_kill"] = false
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

	var pool := PlayerProjectilePool.get_or_create(owner_player.get_tree())
	var targets: Array = []
	if pool != null:
		pool.query_enemies_radius(center, radius + 32.0, _shockwave_candidates)
		targets = _shockwave_candidates
	else:
		targets = owner_player.get_tree().get_nodes_in_group("enemies")

	for n in targets:
		var e := n as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e.global_position.distance_squared_to(center) <= r_sq:
			e.set_meta("last_hit_by", "player")
			e.set_meta("last_hit_proc_depth", 1)
			if spread_mark:
				_marked_enemies[e.get_instance_id()] = now_usec + 4_000_000
			var push: Vector2 = (e.global_position - center).normalized()
			if e is EnemyBase:
				e.take_damage(dmg, push, kb_force, false)
			elif e.has_method("take_damage"):
				e.take_damage(dmg)

	for prop_n in owner_player.get_tree().get_nodes_in_group("destructible_props"):
		var prop := prop_n as Node2D
		if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
			continue
		if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
			continue
		if prop.global_position.distance_squared_to(center) <= r_sq and prop.has_method("take_damage"):
			prop.take_damage(dmg)

	if clear_bullets:
		Projectile.clear_in_radius(owner_player.get_tree(), center, r_sq)

	CombatVfx.spawn_ring(owner_player.get_tree(), center, radius, col, 4.5, 0.22, 0.18, 1.0)
