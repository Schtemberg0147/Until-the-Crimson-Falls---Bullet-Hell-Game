extends Node2D

const TERRAIN_MAP_PATH: String = "res://terrain/arena_map.tscn"
const SANCTUM_WORLD_PATH: String = "res://world/sanctum_arena.tscn"
const CUSTOM_HUD_PATH: String = "res://screens/hud.tscn"
const CUSTOM_LEVEL_UP_MODAL_PATH: String = "res://screens/level_up_modal.tscn"

static var _socket_scene_cache: Dictionary = {}


static func _get_cached_scene(path: String) -> PackedScene:
	if _socket_scene_cache.has(path):
		return _socket_scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps != null:
		_socket_scene_cache[path] = ps
	return ps

@onready var terrain_slot: Node2D = $TerrainSlot
@onready var arena_placeholder: Node2D = $TerrainSlot/ArenaPlaceholder
@onready var player: CharacterBody2D = $Player
@onready var wave_spawner: Node = $WaveSpawner
@onready var debug_hud: CanvasLayer = $DebugHUD
@onready var status_label: Label = $DebugHUD/StatusLabel
@onready var boss_bar_container: VBoxContainer = $DebugHUD/BossBarContainer
@onready var boss_name_label: Label = $DebugHUD/BossBarContainer/BossNameLabel
@onready var boss_hp_bar: ProgressBar = $DebugHUD/BossBarContainer/BossHpBar
@onready var element_label: RichTextLabel = $DebugHUD/ElementBarPanel/ElementLabel
@onready var dash_label: Label = $DebugHUD/SkillBarContainer/DashPanel/DashLabel
@onready var parry_label: Label = $DebugHUD/SkillBarContainer/ParryPanel/ParryLabel
@onready var q_label: Label = $DebugHUD/SkillBarContainer/QPanel/QLabel
@onready var ult_label: Label = $DebugHUD/SkillBarContainer/UltPanel/UltLabel
@onready var level_up_modal: CanvasLayer = $DebugLevelUpModal

@onready var run_result_overlay: CanvasLayer = $RunResultOverlay
@onready var result_title: Label = $RunResultOverlay/Backdrop/Panel/VBox/ResultTitle
@onready var endless_badge: Label = $RunResultOverlay/Backdrop/Panel/VBox/EndlessBadge
@onready var result_stats_label: Label = $RunResultOverlay/Backdrop/Panel/VBox/StatsLabel
@onready var retry_button: Button = $RunResultOverlay/Backdrop/Panel/VBox/RetryButton

var _hp: float = 0.0
var _max_hp: float = 0.0
var _guard: float = 0.0
var _max_guard: float = 0.0
var _guard_broken: bool = false
var _xp: int = 0
var _xp_next: int = 50
var _level: int = 1
var _player_dead: bool = false
var _active_boss: EnemyBase = null
var _ult_ready_pulse: float = 0.0
var _ult_energy_cached: float = 0.0
var _ult_active_cached: float = 0.0
var _custom_hud: Node = null
var _custom_level_up_modal: Node = null
var _pending_custom_level_ups: int = 0
var _morph_banner_timer: float = 0.0
var _morph_target_slot: int = 0
var _debug_hud_timer: float = 0.0


func _ready() -> void:
	AudioManager.play_music(AudioManager.IN_GAME_MUSIC, 2.0) # run music fades in once the arena is up
	GameState.reset_run_stats()
	PickupManager.clear_all()
	boss_bar_container.visible = false
	run_result_overlay.visible = false
	endless_badge.visible = false

	_load_terrain_socket()
	_load_ui_sockets()

	player.hp_changed.connect(_on_hp_changed)
	player.guard_changed.connect(_on_guard_changed)
	player.xp_changed.connect(_on_xp_changed)
	player.leveled_up.connect(_on_player_leveled_up)
	player.skills_updated.connect(_on_skills_updated)
	player.element_changed.connect(_on_element_changed)
	if player.has_signal("kit_slot_changed"):
		player.kit_slot_changed.connect(_on_kit_slot_changed)
	if player.has_signal("kit_morph_started"):
		player.kit_morph_started.connect(_on_kit_morph_started)
	player.died.connect(_on_player_died)

	wave_spawner.boss_spawned.connect(_on_boss_spawned)
	wave_spawner.victory_achieved.connect(_on_victory_achieved)
	retry_button.pressed.connect(_on_retry_pressed)

	_refresh_kit_bar()
	_refresh_hud()


func _load_terrain_socket() -> void:
	var map_scene := _get_cached_scene(TERRAIN_MAP_PATH)
	if map_scene == null:
		return
	var map_instance := map_scene.instantiate()
	if map_instance == null:
		return

	terrain_slot.add_child(map_instance)
	arena_placeholder.visible = false
	arena_placeholder.process_mode = Node.PROCESS_MODE_DISABLED
	for col in arena_placeholder.find_children("*", "CollisionShape2D", true, false):
		if col is CollisionShape2D:
			col.set_deferred("disabled", true)

	_mount_sanctum_world_overlay(map_instance)


func _mount_sanctum_world_overlay(base_map: Node) -> void:
	var sanctum_scene := _get_cached_scene(SANCTUM_WORLD_PATH)
	if sanctum_scene == null:
		return
	var sanctum_inst := sanctum_scene.instantiate()
	if sanctum_inst == null:
		return

	# Remove base map's CanvasModulate so EclipseLighting/FogOfWarModulate is the sole CanvasModulate (no double-darkening)
	var old_mod := base_map.get_node_or_null("SanctumModulate")
	if old_mod != null:
		base_map.remove_child(old_mod)
		old_mod.queue_free()

	var eclipse_lighting := sanctum_inst.get_node_or_null("EclipseLighting")
	if eclipse_lighting != null:
		sanctum_inst.remove_child(eclipse_lighting)
		_clear_node_owner_recursive(eclipse_lighting)
		base_map.add_child(eclipse_lighting)

	var src_props := sanctum_inst.get_node_or_null("PropsYSort")
	var dst_props := base_map.get_node_or_null("PropsYSort")
	if dst_props == null:
		dst_props = base_map
	if src_props != null:
		for prop in src_props.get_children().duplicate():
			src_props.remove_child(prop)
			_clear_node_owner_recursive(prop)
			dst_props.add_child(prop)

	sanctum_inst.queue_free()


func _clear_node_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_node_owner_recursive(child)


func _load_ui_sockets() -> void:
	var hud_scene := _get_cached_scene(CUSTOM_HUD_PATH)
	if hud_scene != null:
		var hud_inst := hud_scene.instantiate()
		if hud_inst != null:
			if hud_inst.get("use_custom_hud") == true:
				add_child(hud_inst)
				_custom_hud = hud_inst
				if hud_inst.has_method("setup"):
					hud_inst.setup(player, wave_spawner)
				debug_hud.visible = false
			else:
				hud_inst.queue_free()

	var modal_scene := _get_cached_scene(CUSTOM_LEVEL_UP_MODAL_PATH)
	if modal_scene != null:
		var modal_inst := modal_scene.instantiate()
		if modal_inst != null:
			if modal_inst.get("use_custom_modal") == true:
				add_child(modal_inst)
				_custom_level_up_modal = modal_inst
				level_up_modal.visible = false
			else:
				modal_inst.queue_free()


func _process(delta: float) -> void:
	if _morph_banner_timer > 0.0:
		_morph_banner_timer = maxf(0.0, _morph_banner_timer - delta)
		if _morph_banner_timer <= 0.0:
			_refresh_kit_bar()
	if debug_hud.visible:
		_debug_hud_timer -= delta
		if _debug_hud_timer <= 0.0:
			_debug_hud_timer = 0.10
			_refresh_hud()
		if _ult_energy_cached >= 100.0 and _ult_active_cached <= 0.0:
			_ult_ready_pulse += delta * 7.0
			var glow: float = 0.5 + 0.5 * sin(_ult_ready_pulse)
			ult_label.modulate = Color("#ffd95a").lerp(Color(1.0, 1.0, 1.0, 1.0), glow)


func _unhandled_input(event: InputEvent) -> void:
	if run_result_overlay.visible:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F2:
				_open_level_up_modal()
			KEY_F3:
				_print_active_upgrades()
			KEY_F4:
				wave_spawner.skip_seconds(60.0)
			KEY_F7:
				wave_spawner.jump_to_time(535.0) # 8:55 (5s before The Hollow Lieutenant)
			KEY_F8:
				player.fill_ult_energy() # Instant 100% Ultimate Energy
			KEY_F9:
				wave_spawner.jump_to_time(715.0) # 11:55 (5s before The Red-Eyed Architect)


func _print_active_upgrades() -> void:
	print("=== Active Upgrade Ranks (%s) ===" % GameState.selected_character)
	if player.upgrade_ranks.is_empty():
		print("  (none)")
		return
	for upgrade_id in player.upgrade_ranks.keys():
		var data: Dictionary = UpgradeDatabase.get_upgrade(upgrade_id)
		var title: String = String(data.get("name", upgrade_id))
		var max_r: int = int(data.get("max_rank", 1))
		print("  - %s (%s): Lv %d / %d" % [title, upgrade_id, int(player.upgrade_ranks[upgrade_id]), max_r])


func _on_hp_changed(current: float, max_val: float) -> void:
	_hp = current
	_max_hp = max_val


func _on_guard_changed(current: float, max_val: float, is_broken: bool) -> void:
	_guard = current
	_max_guard = max_val
	_guard_broken = is_broken


func _on_xp_changed(current_xp: int, xp_to_next: int, level: int) -> void:
	_xp = current_xp
	_xp_next = xp_to_next
	_level = level


func _on_player_leveled_up(_new_level: int) -> void:
	if not run_result_overlay.visible:
		_open_level_up_modal()


func _open_level_up_modal() -> void:
	if is_instance_valid(_custom_level_up_modal) and _custom_level_up_modal.has_method("show_choices"):
		if _custom_level_up_modal.visible:
			_pending_custom_level_ups += 1
			return
		var raw_choices: Array = player.get_level_up_choices(4) if player.has_method("get_level_up_choices") else UpgradeDatabase.get_random_choices(player.upgrade_ranks, 4)
		if raw_choices.is_empty():
			_pending_custom_level_ups = 0
			return
		var enriched: Array = []
		for item in raw_choices:
			var copy: Dictionary = item.duplicate(true)
			copy["current_rank"] = player.get_upgrade_rank(String(item["id"]))
			if int(copy.get("max_rank", 1)) < 0:
				copy["max_rank"] = 999
			enriched.append(copy)
		_custom_level_up_modal.show_choices(enriched, _on_custom_upgrade_selected)
	else:
		level_up_modal.open_for_player(player)


func _on_custom_upgrade_selected(upgrade_id: String) -> void:
	if not upgrade_id.is_empty():
		player.apply_upgrade(upgrade_id)
		AudioManager.play("sfx_blessing_pick", 1.0) # a gate swinging open as the blessing is taken
	if _pending_custom_level_ups > 0 and not run_result_overlay.visible:
		_pending_custom_level_ups -= 1
		_open_level_up_modal()


func _on_skills_updated(dash_cd: float, _dash_max: float, parry_cd: float, q_cd: float, _q_max: float, ult_energy: float, ult_active_left: float) -> void:
	_ult_energy_cached = ult_energy
	_ult_active_cached = ult_active_left
	if not debug_hud.visible:
		return
	var overdrive: bool = ult_active_left > 0.0
	var gold: Color = Color("#ffd95a")

	if dash_cd <= 0.0:
		dash_label.text = "[SHIFT] Dash\nREADY"
		dash_label.modulate = gold if overdrive else Color(0.75, 0.96, 1.0, 1.0)
	else:
		dash_label.text = "[SHIFT] Dash\n%.1fs" % dash_cd
		dash_label.modulate = gold if overdrive else Color(0.62, 0.62, 0.68, 0.9)

	if parry_cd <= 0.0:
		parry_label.text = "[SPACE] Parry\nREADY"
		parry_label.modulate = gold
	else:
		parry_label.text = "[SPACE] Parry\nCD %.1fs" % parry_cd
		parry_label.modulate = gold if overdrive else Color(0.6, 0.56, 0.6, 0.85)

	var char_info: Dictionary = CharacterDatabase.get_character(player.character_id) if is_instance_valid(player) else CharacterDatabase.get_character("frey")
	var f_name: String = String(char_info.get("f_skill_short", "Skill"))
	var e_name: String = String(char_info.get("e_skill_short", "Ultimate"))

	if q_cd <= 0.0:
		q_label.text = "[F] %s\nREADY" % f_name
		q_label.modulate = gold if overdrive else Color(0.86, 0.72, 1.0, 1.0)
	else:
		q_label.text = "[F] %s\n%.1fs" % [f_name, q_cd]
		q_label.modulate = gold if overdrive else Color(0.62, 0.62, 0.68, 0.9)

	if overdrive:
		ult_label.text = "[E] %s [2.5x CDR]\nACTIVE %.1fs" % [e_name, ult_active_left]
		ult_label.modulate = gold
	elif ult_energy >= 100.0:
		ult_label.text = "[E] %s\nREADY!" % e_name
		ult_label.modulate = gold
	else:
		ult_label.text = "[E] %s\n%d%%" % [e_name, int(ult_energy)]
		ult_label.modulate = Color(0.78, 0.78, 0.86, 0.95)


func _on_element_changed(_active_el: String, _prev_el: String) -> void:
	_refresh_kit_bar()


func _on_kit_slot_changed(_slot_index: int, _kit_data: Dictionary) -> void:
	_morph_banner_timer = 0.0
	_refresh_kit_bar()


func _on_kit_morph_started(slot_index: int, duration: float) -> void:
	_morph_target_slot = slot_index
	_morph_banner_timer = duration
	_refresh_kit_bar()


func _refresh_kit_bar() -> void:
	if not is_instance_valid(player) or not is_instance_valid(element_label):
		return
	var slots: Array[Dictionary] = player.get_kit_slots() if player.has_method("get_kit_slots") else []
	if slots.is_empty():
		return
	var active_idx: int = int(player.get("active_kit_slot"))
	var prev_idx: int = int(player.get("previous_kit_slot"))
	var parts: Array[String] = []
	var prev_label: String = ""
	var prev_hex: String = "#cccccc"
	for entry in slots:
		var idx: int = int(entry.get("index", 1))
		var lbl: String = String(entry.get("label", "SLOT")).to_upper()
		var col: Color = entry.get("accent_color", Color.WHITE)
		var hex: String = "#" + col.to_html(false)
		if idx == prev_idx:
			prev_label = lbl
			prev_hex = hex
		if idx == active_idx:
			parts.append("[b][color=%s][%d] %s[/color][/b]" % [hex, idx, lbl])
		else:
			parts.append("[color=#7e8494][%d] %s[/color]" % [idx, lbl])

	var morph_suffix: String = ""
	if _morph_banner_timer > 0.0:
		morph_suffix = "   |   [b][color=#4db8ff]MORPHING -> [%d]...[/color][/b]" % _morph_target_slot
	element_label.text = "[center]%s   |   [color=#b8becf][Q] Prev:[/color] [color=%s]%s[/color]%s[/center]" % [
		"  ".join(parts),
		prev_hex,
		prev_label,
		morph_suffix,
	]


func _on_boss_spawned(boss: EnemyBase) -> void:
	_active_boss = boss
	boss_bar_container.visible = true
	if boss.has_signal("boss_hp_changed") and not boss.boss_hp_changed.is_connected(_on_boss_hp_changed):
		boss.boss_hp_changed.connect(_on_boss_hp_changed)
	if boss.has_signal("boss_defeated") and not boss.boss_defeated.is_connected(_on_boss_defeated):
		boss.boss_defeated.connect(_on_boss_defeated)
	var b_name: String = String(boss.get("boss_name"))
	if b_name.is_empty():
		b_name = String(boss.get_meta("boss_name", boss.name))
	_on_boss_hp_changed(boss.current_hp, boss.max_hp, b_name)


func _on_boss_hp_changed(current: float, max_val: float, b_name: String) -> void:
	boss_name_label.text = "%s  (%.0f / %.0f)" % [b_name, current, max_val]
	boss_hp_bar.max_value = maxf(1.0, max_val)
	boss_hp_bar.value = clampf(current, 0.0, max_val)
	boss_bar_container.visible = current > 0.0


func _on_boss_defeated(boss: EnemyBase) -> void:
	if _active_boss == boss:
		_active_boss = null
		boss_bar_container.visible = false


func _on_player_died() -> void:
	_player_dead = true
	_show_run_result(false, false)


func _on_victory_achieved(first_endless_unlock: bool) -> void:
	_show_run_result(true, first_endless_unlock)


func _show_run_result(is_victory: bool, show_endless_badge: bool) -> void:
	level_up_modal.visible = false
	if is_instance_valid(_custom_level_up_modal):
		_custom_level_up_modal.visible = false
	_pending_custom_level_ups = 0
	Engine.time_scale = 1.0
	get_tree().paused = true

	var total_sec: int = int(wave_spawner.elapsed_time)
	var mins: int = total_sec / 60
	var secs: int = total_sec % 60
	var mode_str: String = "Endless" if GameState.is_endless else "Standard"

	if is_victory:
		result_title.text = "VICTORY!"
		result_title.modulate = Color("#ffd95a")
	else:
		result_title.text = "GAME OVER"
		result_title.modulate = Color(0.95, 0.22, 0.3, 1.0)

	endless_badge.visible = is_victory and show_endless_badge
	result_stats_label.text = (
		"Mode: %s  |  Character: %s\n"
		+ "Time Survived: %02d:%02d\n"
		+ "Level Reached: %d\n"
		+ "Enemies Slain: %d"
	) % [mode_str, GameState.selected_character, mins, secs, _level, GameState.kills]

	run_result_overlay.visible = true


func _on_retry_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _refresh_hud() -> void:
	var total_sec: int = int(wave_spawner.elapsed_time)
	var mins: int = total_sec / 60
	var secs: int = total_sec % 60
	var guard_tag: String = " [BROKEN]" if _guard_broken else ""
	var dead_tag: String = " [DEAD]" if _player_dead else ""
	var mode_tag: String = " [ENDLESS]" if GameState.is_endless else ""
	var vengeful_tag: String = " | Vengeful: %d" % player.vengeful_swings_left if player.vengeful_swings_left > 0 else ""

	status_label.text = (
		"Time: %02d:%02d%s%s\n"
		+ "Character: %s  |  Kills: %d\n"
		+ "HP: %.0f / %.0f\n"
		+ "Guard: %.0f / %.0f%s%s\n"
		+ "LV %d  |  XP: %d / %d  |  Magnet: %.0fpx\n"
		+ "LMB: Melee (Hold) | RMB: Ranged (Hold) | Space: Parry | 1-4/Q: Element | Shift/F/E: Skills\n"
		+ "Dev: F2 LevelUp | F3 Upgrades | F4 +60s | F7 8:55 | F8 Ult 100%% | F9 11:55"
	) % [
		mins,
		secs,
		mode_tag,
		dead_tag,
		GameState.selected_character,
		GameState.kills,
		_hp,
		_max_hp,
		_guard,
		_max_guard,
		guard_tag,
		vengeful_tag,
		_level,
		_xp,
		_xp_next,
		player.pickup_radius,
	]
