# Headless late-game combat & AFK balance stress benchmark.
# Baseline: godot --headless --fixed-fps 60 --path . --script res://tests/bench_performance.gd
# Verify:   godot --headless --fixed-fps 60 --path . --script res://tests/bench_performance.gd -- --verify-caps
extends SceneTree


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	seed(424242)
	var args := OS.get_cmdline_user_args()
	var verify_caps: bool = "--verify-caps" in args

	await process_frame
	if change_scene_to_file("res://core/game_arena.tscn") != OK:
		printerr("Failed to load res://core/game_arena.tscn")
		quit(2)
		return
	await scene_changed
	for _i in range(15):
		await process_frame

	var arena := current_scene
	var player := arena.get_node_or_null("Player") as Node2D
	var spawner := arena.get_node_or_null("WaveSpawner")
	if player == null or spawner == null:
		printerr("Missing Player or WaveSpawner")
		quit(2)
		return

	# Prevent player death / level-up modal pause during benchmark
	player.max_hp = 999999.0
	player.current_hp = 999999.0
	if arena.has_method("_on_player_leveled_up") and player.leveled_up.is_connected(arena._on_player_leveled_up):
		player.leveled_up.disconnect(arena._on_player_leveled_up)

	var op_blessings: Array[String] = [
		"quick_hands", "relentless_rhythm", "fan_the_eclipse",
		"twin_volley", "split_fan", "echo_barrage", "fusillade",
		"power_impact", "colossus_rounds", "splinter_burst",
		"piercing_velocity", "ricochet", "veil_prism", "reaper_refraction",
		"prism_storm", "shrapnel_ricochet", "homing_prism",
		"unstable_mark", "chain_rupture", "supernova_cascade", "chain_supernova",
		"seeker_wisps", "homing_salvo", "starfall_calling", "seraphim_barrage",
		"keen_eye", "heartseeker", "guillotine", "eclipse_judgment",
		"eclipse_vortex", "halo_blades_t1", "blade_storm", "celestial_choir",
	]
	for bid in op_blessings:
		player.apply_upgrade(bid)

	var pre_hp_cap: float = float(player.max_hp)
	var pre_guard_cap: float = float(player.max_guard)
	# Keep high HP after blessing modifiers so player cannot die in 12:00 stress
	player.max_hp = 999999.0
	player.current_hp = 999999.0

	# Jump to 12:00 (210 cap, full roster) and populate enemies
	spawner.jump_to_time(725.0)
	for _i in range(120):
		await physics_frame

	var enemies_container := arena.get_node_or_null("EnemiesContainer")
	var gs := root.get_node_or_null("GameState")
	var initial_enemies: int = enemies_container.get_child_count() if enemies_container != null else 0
	var initial_kills: int = int(gs.get("kills")) if gs != null else 0

	var ms := PackedFloat64Array()
	var max_nodes: int = 0
	var max_active_proj: int = 0
	var pool: Node = null
	var last := Time.get_ticks_usec()

	for i in range(300):
		if i % 6 == 0:
			var aim := Vector2.from_angle(float(i) * 0.15)
			var fx = player.get("_blessing_fx")
			if fx != null:
				fx.fire_pooled_ranged_volley(aim, 1, 8.0, player.attack_damage, 540.0, 190.0, false, false, false, "wind", Color("#6effb8"))
				fx.on_attack_performed(aim, false, player.attack_damage, false, false, Color("#6effb8"))
		await process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		max_nodes = maxi(max_nodes, get_node_count())
		if pool == null:
			pool = arena.find_child("PlayerProjectilePool", true, false)
		if pool != null and pool.has_method("get_active_count"):
			max_active_proj = maxi(max_active_proj, int(pool.call("get_active_count")))

	var active_kills: int = (int(gs.get("kills")) if gs != null else 0) - initial_kills
	ms.sort()
	var total := 0.0
	for v in ms:
		total += v
	var p50 := ms[ceili(ms.size() * 0.50) - 1]
	var p95 := ms[ceili(ms.size() * 0.95) - 1]
	var p99 := ms[ceili(ms.size() * 0.99) - 1]
	var over := ms.size() - ms.bsearch(16.67, false)

	# 5s AFK test (0 attacks)
	var kills_before_afk: int = int(gs.get("kills")) if gs != null else 0
	for _j in range(300):
		await process_frame
	var afk_kills: int = (int(gs.get("kills")) if gs != null else 0) - kills_before_afk

	var fx_ref = player.get("_blessing_fx")
	var volley_cnt: int = fx_ref.get_total_volley_count(1) if fx_ref != null else 1
	var base_as: float = float(player.get("_base_attack_speed"))
	var base_ms: float = float(player.get("_base_move_speed"))

	print("STRESS_BASELINE enemies_init=%d active_kills_5s=%d afk_kills_5s=%d max_nodes=%d max_pool_proj=%d" % [
		initial_enemies, active_kills, afk_kills, max_nodes, max_active_proj
	])
	print("STRESS_FRAME avg=%.3fms p50=%.3fms p95=%.3fms p99=%.3fms max=%.3fms over_budget=%d/%d" % [
		total / ms.size(), p50, p95, p99, ms[-1], over, ms.size()
	])
	print("STATS atk_dmg=%.1f atk_spd=%.2f base_atk_spd=%.2f move_spd=%.1f base_move_spd=%.1f size=%.2f volley_from_1=%d max_hp=%.1f max_guard=%.1f" % [
		player.attack_damage, player.attack_speed, base_as, player.move_speed, base_ms,
		player.aoe_size_multiplier, volley_cnt, pre_hp_cap, pre_guard_cap
	])

	if verify_caps:
		var failed := false
		if volley_cnt > 6:
			printerr("CAP FAIL: volley_from_1=%d > 6" % volley_cnt)
			failed = true
		if player.attack_speed > base_as * 2.75 + 0.05:
			printerr("CAP FAIL: attack_speed=%.2f > %.2f" % [player.attack_speed, base_as * 2.75])
			failed = true
		if player.aoe_size_multiplier > 2.01:
			printerr("CAP FAIL: aoe_size_multiplier=%.2f > 2.0" % player.aoe_size_multiplier)
			failed = true
		if player.move_speed > base_ms * 1.85 + 1.0:
			printerr("CAP FAIL: move_speed=%.1f > %.1f" % [player.move_speed, base_ms * 1.85])
			failed = true
		if p95 > 16.67:
			printerr("PERF FAIL: p95=%.3fms > 16.67ms" % p95)
			failed = true
		quit(1 if failed else 0)
		return

	quit(0)
