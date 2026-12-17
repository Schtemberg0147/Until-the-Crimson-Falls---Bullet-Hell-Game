extends CanvasLayer

@export var use_custom_hud: bool = true

const DISPLAY: Font = preload("res://screens/assets/fonts/display_serif.ttf")
const SANS: Font = preload("res://screens/assets/fonts/ui_sans.ttf")
const SANS_BOLD: Font = preload("res://screens/assets/fonts/ui_sans_bold.ttf")
const GOTHIC = preload("res://screens/gothic_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const RUN_OVERLAYS = preload("res://screens/run_overlays.gd")
const TOUCH_CONTROLS = preload("res://screens/touch_controls.gd")
const COMBAT = preload("res://screens/combat_visuals.gd")
const FREY_PORTRAIT: Texture2D = preload("res://screens/assets/menu/characters/frey_portrait.png")
const KYLE_PORTRAIT: Texture2D = preload("res://screens/assets/menu/characters/kyle_portrait.png")
const WEAPON_DIR := "res://screens/assets/menu/characters/weapons/"

const PANEL: Color = Color("#0E121A")
const IRON: Color = Color("#161B26")
const BRASS: Color = Color("#A98D5C")
const BRONZE_DARK: Color = Color("#4B3C27")
const GOLD: Color = Color("#D8BE84")
const GOLD_BRIGHT: Color = Color("#F3DFA8")
const READY_GOLD: Color = Color("#E8C872")
const INK: Color = Color("#EFEAE0")
const MUTED: Color = Color("#A8A194")
const CRIMSON: Color = Color("#C4333C")
const HP_BRIGHT: Color = Color("#FF6A5E")
const GUARD_GOLD: Color = Color("#C89D4C")
const GUARD_BRIGHT: Color = Color("#FFE28A")
const XP_VIOLET: Color = Color("#8669B8")
const GEM_CYAN: Color = Color("#6EF6FF")
const GEM_TEAL: Color = Color("#1FB8CC")
const GEM_DARK: Color = Color("#0C4D5C")

const ELEMENTS := ["fire", "ice", "wind", "lightning"]
const SKILL_KEYS := ["SHIFT", "SPACE", "F", "E"]
const WAVE_STARTS := [0, 90, 150, 300, 450, 570, 720]
const PARRY_COOLDOWN := 0.9
const LOW_HP_RATIO := 0.25

@onready var _perimeter: Control = $perimeter
@onready var _survival: Control = $perimeter/survival
@onready var _run_info: Control = $perimeter/run_info
@onready var _meta: Control = $perimeter/run_info/meta
@onready var _counters: Control = $perimeter/run_info/counters
@onready var _weapons: Control = $perimeter/weapons
@onready var _skills: Control = $perimeter/skills
@onready var _clock: Timer = $run_clock

var _player: Node
var _spawner: Node
var _bosses: Array[Node] = []
var _boss_name := ""
var _boss_ratio := 0.0
var _portrait: Texture2D
var _primary_tex: Texture2D
var _secondary_tex: Texture2D
var _bound := false
var _ended := false
var _hp := 0.0
var _max_hp := 1.0
var _ghost_ratio := 0.0
var _hp_flash := 0.0
var _hp_tween: Tween
var _guard := 0.0
var _max_guard := 1.0
var _guard_broken := false
var _xp := 0
var _xp_target := 1
var _level := 1
var _sword_active := true
var _active_element := ""
var _previous_element := ""
var _kit_character := "frey"
var _kit_slots: Array[Dictionary] = []
var _kit_icons: Array[Texture2D] = []
var _skill_names: Array[String] = ["Dash", "Parry", "Skill", "Ult"]
var _kit_flash := 0.0
var _kit_tween: Tween
var _vengeful_swings := 0
var _overdrive := false
var _overdrive_max := 1.0
var _skill_values: Array[String] = ["", "", "", "0%"]
var _skill_sweeps: Array[float] = [0.0, 0.0, 0.0, 1.0]
var _skill_ready: Array[bool] = [true, true, true, false]
var _skill_flashes: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _skill_breath: float = 0.0
var _flash_tweens: Dictionary = {}
var _elapsed := 0
var _endless := false
var _kills := 0
var _kills_flash := 0.0
var _kills_tween: Tween
var _counters_dirty: bool = false
var _skills_dirty: bool = false
var _counters_refresh_timer: float = 0.0
var _mobile_layout: bool = false
var _overlays: Node = null
var _touch_controls: Node = null
var _display_bold: FontVariation
var _sans_bold_tnum: FontVariation


func _ready() -> void:
	set_process(false)
	_display_bold = FontVariation.new()
	_display_bold.base_font = DISPLAY
	_display_bold.variation_opentype = {&"wght": 650}
	_display_bold.opentype_features = {&"tnum": 1}
	_sans_bold_tnum = FontVariation.new()
	_sans_bold_tnum.base_font = SANS_BOLD
	_sans_bold_tnum.opentype_features = {&"tnum": 1}
	add_to_group("touch_controls_listener")
	_survival.draw.connect(_draw_survival)
	_meta.draw.connect(_draw_meta)
	_counters.draw.connect(_draw_counters)
	_weapons.draw.connect(_draw_weapons)
	_skills.draw.connect(_draw_skills)
	for region: Control in [_survival, _meta, _counters, _weapons, _skills]:
		region.resized.connect(region.queue_redraw)
	_clock.timeout.connect(_on_clock_timeout)
	get_viewport().size_changed.connect(_apply_mobile_safe_area)
	_bind_sources()
	refresh_touch_controls_visibility()


func setup(player: Node, wave_spawner: Node) -> void:
	_player = player
	_spawner = wave_spawner
	if is_node_ready():
		_bind_sources()


func _bind_sources() -> void:
	if _bound or not is_instance_valid(_player):
		return
	_bound = true
	_endless = GameState.is_endless
	_kit_character = GameState.get_canonical_character_id()
	_kit_slots = _player.get_kit_slots() if _player.has_method("get_kit_slots") else CharacterKitData.get_slots_for_character(_kit_character)
	_kit_icons.clear()
	for slot: Dictionary in _kit_slots:
		var icon_path := String(slot.get("icon_path", ""))
		_kit_icons.append(load(icon_path) as Texture2D if ResourceLoader.exists(icon_path) else null)
	var character_data: Dictionary = CharacterDatabase.get_character(_kit_character)
	_skill_names[2] = String(character_data.get("f_skill_short", "Skill"))
	_skill_names[3] = String(character_data.get("e_skill_short", "Ult"))
	_load_weapon_icons()

	_player.connect("hp_changed", _on_hp_changed)
	_player.connect("guard_changed", _on_guard_changed)
	_player.connect("xp_changed", _on_xp_changed)
	_player.connect("element_changed", _on_element_changed)
	_player.connect("skills_updated", _on_skills_updated)
	_player.connect("parry_succeeded", _on_parry_succeeded)
	_player.connect("died", _stop_clock)
	if is_instance_valid(_spawner):
		_spawner.connect("boss_spawned", _on_boss_spawned)
		_spawner.connect("victory_achieved", _on_victory)

	for method: StringName in [&"_get_active_sword_node", &"_get_active_bow_node"]:
		if _player.has_method(method):
			var visual := _player.call(method) as CanvasItem
			if is_instance_valid(visual):
				visual.visibility_changed.connect(_sync_stance)
	var enemies := get_tree().get_first_node_in_group("enemies_container")
	if is_instance_valid(enemies):
		enemies.child_entered_tree.connect(_watch_enemy)
		for enemy in enemies.get_children():
			_watch_enemy(enemy)

	_sync_stance()
	_load_portrait()
	_on_hp_changed(_player.get("current_hp"), _player.get("max_hp"))
	_on_guard_changed(_player.get("current_guard"), _player.get("max_guard"), _player.get("is_guard_broken"))
	_on_xp_changed(_player.get("current_xp"), _player.get("xp_to_next_level"), _player.get("level"))
	_on_element_changed(_player.get("active_element"), _player.get("previous_element"))
	_skill_ready[3] = float(_player.get("ult_energy")) >= 100.0
	_on_skills_updated(_player.get("dash_cd_left"), _player.get("dash_cd_max"),
		_player.get("parry_cd_left"), _player.get("q_cd_left"), _player.get("q_cd_max"),
		_player.get("ult_energy"), _player.get("ult_active_left"))
	_kills = GameState.kills
	_on_clock_timeout()
	if is_instance_valid(_spawner):
		_clock.start()
		var overlays := RUN_OVERLAYS.new()
		add_child(overlays)
		overlays.setup(get_parent(), _player, _spawner)
		_overlays = overlays
		var touch := TOUCH_CONTROLS.new()
		add_child(touch)
		touch.setup(_player, Callable(overlays, "request_pause"))
		_touch_controls = touch
	refresh_touch_controls_visibility()


func refresh_touch_controls_visibility() -> void:
	var use_mobile := PREFS.should_show_touch_controls()
	_mobile_layout = use_mobile
	if use_mobile:
		# Clean non-overlapping 3-column mobile top bar (respecting safe-area insets on notched Android/iOS)
		_survival.anchor_left = 0.010
		_survival.anchor_top = 0.014
		_survival.anchor_right = 0.305
		_survival.anchor_bottom = 0.195
		_run_info.anchor_left = 0.310
		_run_info.anchor_top = 0.012
		_run_info.anchor_right = 0.912
		_run_info.anchor_bottom = 0.215
		_meta.anchor_left = 0.0
		_meta.anchor_right = 0.62
		_counters.anchor_left = 0.63
		_counters.anchor_right = 1.0
		_skills.visible = false
		_weapons.visible = false
	else:
		# Restore desktop layout anchors
		_survival.anchor_left = 0.03
		_survival.anchor_top = 0.035
		_survival.anchor_right = 0.36
		_survival.anchor_bottom = 0.22
		_run_info.anchor_left = 0.25
		_run_info.anchor_top = 0.014
		_run_info.anchor_right = 0.976
		_run_info.anchor_bottom = 0.22
		_meta.anchor_left = 0.0
		_meta.anchor_right = 0.688
		_counters.anchor_left = 0.72
		_counters.anchor_right = 1.0
		_skills.visible = true
		_weapons.visible = true
	_apply_mobile_safe_area()
	if is_instance_valid(_player) and _player.has_method("set_touch_aim_mode"):
		_player.set_touch_aim_mode(use_mobile)
	_survival.queue_redraw()
	_meta.queue_redraw()
	_counters.queue_redraw()
	_skills.queue_redraw()
	_weapons.queue_redraw()


func _apply_mobile_safe_area() -> void:
	if not is_instance_valid(_perimeter):
		return
	if not _mobile_layout or DisplayServer.get_name() == "headless" or get_viewport() == null:
		_perimeter.offset_left = 0.0
		_perimeter.offset_top = 0.0
		_perimeter.offset_right = 0.0
		_perimeter.offset_bottom = 0.0
		return
	var vp_size := get_viewport().get_visible_rect().size
	var win_size := Vector2(DisplayServer.window_get_size())
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if win_size.x <= 1.0 or win_size.y <= 1.0 or safe.size.x <= 0 or safe.size.y <= 0:
		_perimeter.offset_left = 0.0
		_perimeter.offset_top = 0.0
		_perimeter.offset_right = 0.0
		_perimeter.offset_bottom = 0.0
		return
	var sx := vp_size.x / win_size.x
	var sy := vp_size.y / win_size.y
	_perimeter.offset_left = clampf(float(safe.position.x) * sx, 0.0, vp_size.x * 0.10)
	_perimeter.offset_top = clampf(float(safe.position.y) * sy, 0.0, vp_size.y * 0.10)
	_perimeter.offset_right = -clampf(float(win_size.x - safe.end.x) * sx, 0.0, vp_size.x * 0.10)
	_perimeter.offset_bottom = -clampf(float(win_size.y - safe.end.y) * sy, 0.0, vp_size.y * 0.10)


func _load_weapon_icons() -> void:
	_primary_tex = _resolve_weapon_tex(GameState.selected_primary, "sword_dawnblade.png")
	_secondary_tex = _resolve_weapon_tex(GameState.selected_secondary, "bow_galerecurve.png")


func _resolve_weapon_tex(weapon_id: String, fallback_file: String) -> Texture2D:
	var path := WEAPON_DIR + weapon_id + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if weapon_id.begins_with("sword_"):
		return load(WEAPON_DIR + "sword_dawnblade.png") as Texture2D
	if weapon_id.begins_with("bow_"):
		return load(WEAPON_DIR + "bow_galerecurve.png") as Texture2D
	return load(WEAPON_DIR + fallback_file) as Texture2D


func _watch_enemy(enemy: Node) -> void:
	if enemy.has_signal("enemy_died"):
		enemy.connect("enemy_died", _on_enemy_died)


func _on_enemy_died(_enemy: Node) -> void:
	_kills = GameState.kills
	_counters_dirty = true
	if not _ended:
		if _kills_tween and _kills_tween.is_valid():
			_kills_tween.kill()
		_kills_flash = 1.0
		_kills_tween = create_tween()
		_kills_tween.tween_method(func(v: float) -> void:
			_kills_flash = v
			_counters.queue_redraw()
		, 1.0, 0.0, 0.22)
	set_process(true)


func _process(delta: float) -> void:
	if not _mobile_layout and not _ended:
		_skill_breath += delta * 2.0
		_skills.queue_redraw()
	_counters_refresh_timer += delta
	if _counters_refresh_timer < 0.10:
		return
	_counters_refresh_timer = 0.0
	if _counters_dirty:
		_counters_dirty = false
		_counters.queue_redraw()
	if _skills_dirty:
		_skills_dirty = false
		_skills.queue_redraw()
	set_process(_skill_ready.any(func(available: bool) -> bool: return available) and not _mobile_layout and not _ended)


func _on_clock_timeout() -> void:
	if not is_instance_valid(_spawner):
		return
	_elapsed = int(_spawner.get("elapsed_time"))
	_meta.queue_redraw()


func _stop_clock() -> void:
	_on_clock_timeout()
	_clock.stop()
	_ended = true
	_cancel_hp_feedback()
	_ghost_ratio = _ratio(_hp, _max_hp)
	_survival.queue_redraw()


func _on_victory(_first_unlock: bool) -> void:
	_stop_clock()


func _sync_stance() -> void:
	_sword_active = String(_player.get("_active_weapon_mode")) != "ranged"
	_weapons.queue_redraw()
	_skills.queue_redraw()


func _load_portrait() -> void:
	match GameState.selected_character:
		"frey", "adult_mc":
			_portrait = FREY_PORTRAIT
		"kyle", "mentor":
			_portrait = KYLE_PORTRAIT
	var sprite := _player.get("_custom_body_sprite") as AnimatedSprite2D
	if not is_instance_valid(sprite) or sprite.sprite_frames == null:
		return
	var frames: SpriteFrames = sprite.sprite_frames
	if not frames.has_animation(sprite.animation) or frames.get_frame_count(sprite.animation) == 0:
		return
	var source: Texture2D = frames.get_frame_texture(sprite.animation, 0)
	if source == null:
		return
	var image: Image = source.get_image()
	if image == null or image.is_empty():
		return
	if image.is_compressed() and image.decompress() != OK:
		return
	var body: Rect2i = image.get_used_rect()
	if not body.has_area():
		return
	var side := maxi(1, mini(body.size.x, roundi(body.size.y * 0.62)))
	var crop := Rect2i(Vector2i(body.position.x + (body.size.x - side) / 2, body.position.y), Vector2i(side, side))
	_portrait = ImageTexture.create_from_image(image.get_region(crop))


func _on_hp_changed(current: float, maximum: float) -> void:
	if current == _hp and maximum == _max_hp:
		return
	var previous_ratio := _ratio(_hp, _max_hp)
	var took_damage := current < _hp
	_hp = current
	_max_hp = maximum
	var ratio := _ratio(current, maximum)
	_cancel_hp_feedback()
	if took_damage and not _ended:
		_ghost_ratio = maxf(ratio, maxf(previous_ratio, _ghost_ratio))
		_hp_flash = 1.0
		_hp_tween = create_tween().set_parallel(true)
		_hp_tween.tween_method(_set_hp_flash, 1.0, 0.0, 0.14)
		_hp_tween.tween_method(_set_ghost, _ghost_ratio, ratio, 0.34).set_delay(0.20)
		if ratio > 0.0 and ratio < LOW_HP_RATIO:
			_hp_tween.tween_method(_set_hp_flash, 0.0, 0.7, 0.16).set_delay(0.15)
			_hp_tween.tween_method(_set_hp_flash, 0.7, 0.0, 0.23).set_delay(0.31)
	else:
		_ghost_ratio = ratio
	_survival.queue_redraw()


func _cancel_hp_feedback() -> void:
	if _hp_tween and _hp_tween.is_valid():
		_hp_tween.kill()
	_hp_flash = 0.0


func _set_hp_flash(value: float) -> void:
	_hp_flash = value
	_survival.queue_redraw()


func _set_ghost(value: float) -> void:
	_ghost_ratio = value
	_survival.queue_redraw()


func _on_guard_changed(current: float, maximum: float, broken: bool) -> void:
	_guard = current
	_max_guard = maximum
	_guard_broken = broken
	_survival.queue_redraw()
	_skills.queue_redraw()


func _on_xp_changed(current: int, target: int, level: int) -> void:
	_xp = current
	_xp_target = target
	_level = level
	_survival.queue_redraw()


func _on_element_changed(active: String, previous: String) -> void:
	var active_id := active
	var previous_id := previous
	if _kit_character != "frey" and is_instance_valid(_player):
		active_id = String(_player.get("active_kit_id"))
		var previous_slot := int(_player.get("previous_kit_slot")) - 1
		if previous_slot >= 0 and previous_slot < _kit_slots.size():
			previous_id = String(_kit_slots[previous_slot].get("id", previous))
	if _kit_character == "kyle" and active_id != _active_element:
		_kit_flash = 1.0
		if _kit_tween and _kit_tween.is_valid():
			_kit_tween.kill()
		_kit_tween = create_tween()
		_kit_tween.tween_method(func(value: float) -> void:
			_kit_flash = value
			_weapons.queue_redraw()
		, 1.0, 0.0, 0.22)
	_active_element = active_id
	_previous_element = previous_id
	_weapons.queue_redraw()


func _on_parry_succeeded() -> void:
	_flash_skill(1)
	_sync_vengeful.call_deferred()


func _input(event: InputEvent) -> void:
	if _vengeful_swings > 0 and not _ended and (event.is_action_released("attack") or event.is_action_released("attack_ranged")):
		await get_tree().physics_frame
		_sync_vengeful.call_deferred()


func _sync_vengeful() -> void:
	if is_instance_valid(_player):
		_vengeful_swings = int(_player.get("vengeful_swings_left"))
		_survival.queue_redraw()


func _on_skills_updated(dash: float, dash_max: float, parry: float, tactical: float,
		tactical_max: float, energy: float, active_left: float) -> void:
	_set_skill(0, _cooldown_text(dash), _ratio(dash, dash_max), dash <= 0.0)
	_set_skill(1, _cooldown_text(parry), _ratio(parry, PARRY_COOLDOWN), parry <= 0.0)
	_set_skill(2, _cooldown_text(tactical), _ratio(tactical, tactical_max), tactical <= 0.0)
	var active := active_left > 0.0
	if active != _overdrive:
		_overdrive = active
		_overdrive_max = maxf(active_left, 1.0)
		_survival.queue_redraw()
	if active:
		_set_skill(3, _cooldown_text(active_left), _ratio(active_left, _overdrive_max), false)
	else:
		_set_skill(3, "%d%%" % clampi(int(energy), 0, 100),
			1.0 - _ratio(energy, 100.0), energy >= 100.0)


func _set_skill(index: int, value: String, sweep: float, ready: bool) -> void:
	if _skill_values[index] == value and is_equal_approx(_skill_sweeps[index], sweep) and _skill_ready[index] == ready:
		return
	var ready_flipped: bool = ready != _skill_ready[index]
	if ready != _skill_ready[index]:
		_flash_skill(index)
	_skill_values[index] = value
	_skill_sweeps[index] = sweep
	_skill_ready[index] = ready
	if ready and not _mobile_layout and not _ended:
		set_process(true)
	if ready_flipped:
		_skills_dirty = false
		_skills.queue_redraw()
	else:
		_skills_dirty = true
		set_process(true)


func _flash_skill(index: int) -> void:
	if _ended:
		return
	var previous: Tween = _flash_tweens.get(index)
	if previous and previous.is_valid():
		previous.kill()
	var tween := create_tween()
	_flash_tweens[index] = tween
	_set_skill_flash(1.0, index)
	tween.tween_method(_set_skill_flash.bind(index), 1.0, 0.0, 0.18)


func _set_skill_flash(strength: float, index: int) -> void:
	_skill_flashes[index] = strength
	_skills.queue_redraw()


func _on_boss_spawned(boss: Node) -> void:
	if not boss.has_signal("boss_hp_changed") or not boss.has_signal("boss_defeated"):
		return
	if _bosses.has(boss):
		return
	_bosses.append(boss)
	boss.connect("boss_hp_changed", _on_boss_hp_changed.bind(boss))
	boss.connect("boss_defeated", _on_boss_removed)
	boss.tree_exiting.connect(_on_boss_removed.bind(boss))
	_sync_boss()
	_on_clock_timeout()


func _on_boss_removed(boss: Node) -> void:
	if _bosses.has(boss):
		_bosses.erase(boss)
		if is_inside_tree():
			_sync_boss()


func _sync_boss() -> void:
	while not _bosses.is_empty() and not is_instance_valid(_bosses.back()):
		_bosses.pop_back()
	if _bosses.is_empty():
		_boss_name = ""
		_boss_ratio = 0.0
		_meta.queue_redraw()
		return
	var boss: Node = _bosses.back()
	_on_boss_hp_changed(boss.get("current_hp"), boss.get("max_hp"), boss.get("boss_name"), boss)


func _on_boss_hp_changed(current: float, maximum: float, boss_name: String, boss: Node) -> void:
	if not _bosses.is_empty() and _bosses.back() == boss:
		_boss_name = boss_name if current > 0.0 else ""
		_boss_ratio = _ratio(current, maximum)
		_meta.queue_redraw()


# =============================================================================
# 1. TOP-LEFT: ORNATE GOTHIC PLAYER STATUS CARD (HP / GUARD / XP / PORTRAIT)
# =============================================================================
func _draw_survival() -> void:
	var c := _survival
	_fit(c, Vector2(380, 124), Vector2(0.0, 0.0))

	# Warning / Buff tags cleanly above the housing
	var warnings: Array[String] = []
	var buffs: Array[String] = []
	if _hp > 0.0 and _ratio(_hp, _max_hp) < LOW_HP_RATIO:
		warnings.append("LOW HP")
	if _guard_broken:
		warnings.append("GUARD BREAK")
	if _overdrive:
		buffs.append("OVERDRIVE")
	if _vengeful_swings > 0:
		buffs.append("VENGEFUL ×%d" % _vengeful_swings)
	if not warnings.is_empty():
		_text_shadow(c, " / ".join(warnings), Vector2(84, 1), 11, 286, Color("#FF9A91"))
	if not buffs.is_empty():
		_text_shadow(c, " / ".join(buffs), Vector2(84, 13 if not warnings.is_empty() else 4), 11, 286, GOLD_BRIGHT)

	# Main ornate double-beveled obsidian-gold housing (to the right of the hex portrait)
	var body_rect := Rect2(56, 25, 312, 82)
	var outer_poly := _bevel(body_rect, 11)
	var inner_poly := _bevel(body_rect.grow(-3.5), 8)
	c.draw_colored_polygon(outer_poly, Color("#241F19"))
	_outline(c, outer_poly, GOLD, 1.7)
	c.draw_colored_polygon(inner_poly, Color(PANEL.r, PANEL.g, PANEL.b, 0.94))
	_outline(c, inner_poly, BRASS.darkened(0.28), 1.1)

	# Top-left stepped decorative gold lip & right corner brackets with cyan studs
	c.draw_polyline(PackedVector2Array([
		Vector2(66, 25), Vector2(138, 25), Vector2(146, 30), Vector2(356, 30)
	]), GOLD_BRIGHT, 1.3, true)
	c.draw_polyline(PackedVector2Array([
		Vector2(66, 107), Vector2(138, 107), Vector2(146, 102), Vector2(356, 102)
	]), BRASS.darkened(0.15), 1.1, true)
	_draw_corner_stud(c, Vector2(363, 30), 2.8)
	_draw_corner_stud(c, Vector2(363, 102), 2.8)

	# Right-center glowing cyan crystal gem mounted on the housing edge
	_draw_crystal_gem(c, Vector2(369, 66), 7.5, 6.2)

	# HP Bar (Chevron-Segmented Luminous Crimson Bar)
	var bx := 88.0
	var bw := 264.0
	var hp_ratio := _ratio(_hp, _max_hp)
	_text_shadow(c, "HP", Vector2(bx, 29), 12, 56, GOLD.lerp(INK, 0.45), HORIZONTAL_ALIGNMENT_LEFT, SANS_BOLD)
	_text_shadow(c, "%.0f / %.0f" % [_hp, _max_hp], Vector2(bx + 86, 28), 13, bw - 86, INK, HORIZONTAL_ALIGNMENT_RIGHT, _sans_bold_tnum)
	_chevron_bar(c, Rect2(bx, 45, bw, 15), hp_ratio,
		CRIMSON.lerp(Color("#FF9A91"), _hp_flash * 0.8),
		HP_BRIGHT.lerp(Color.WHITE, _hp_flash * 0.5), _ghost_ratio, 6, true)

	# Guard Bar (Chevron-Segmented Luminous Gold Bar)
	var guard_ratio := _ratio(_guard, _max_guard)
	_text_shadow(c, "GUARD", Vector2(bx, 62), 12, 74, Color("#FF9A91") if _guard_broken else GOLD.lerp(INK, 0.35), HORIZONTAL_ALIGNMENT_LEFT, SANS_BOLD)
	_text_shadow(c, "%.0f / %.0f" % [_guard, _max_guard], Vector2(bx + 86, 61), 13, bw - 86, INK, HORIZONTAL_ALIGNMENT_RIGHT, _sans_bold_tnum)
	_chevron_bar(c, Rect2(bx, 78, bw, 12), guard_ratio,
		CRIMSON if _guard_broken else GUARD_GOLD,
		HP_BRIGHT if _guard_broken else GUARD_BRIGHT, 0.0, 6, false)

	# Integrated XP Progress Strip tucked cleanly along bottom inner lip
	var xp_rect := Rect2(bx, 95, bw, 5)
	c.draw_rect(xp_rect, Color("#090C12"))
	var xp_f := _ratio(_xp, _xp_target)
	if xp_f > 0.0:
		c.draw_rect(Rect2(xp_rect.position, Vector2(bw * xp_f, xp_rect.size.y)), XP_VIOLET)
		c.draw_rect(Rect2(xp_rect.position, Vector2(bw * xp_f, 1.5)), XP_VIOLET.lightened(0.32))
	c.draw_rect(xp_rect, BRASS.darkened(0.42), false, 1.0)

	# Left Hexagonal Portrait Crest (overlapping the housing left side)
	var p_center := Vector2(46.0, 64.0)
	var hex_outer := _portrait_hex(p_center, 35.0, 39.0)
	var hex_mid := _portrait_hex(p_center, 31.0, 35.0)
	var hex_inner := _portrait_hex(p_center, 27.5, 31.5)
	c.draw_colored_polygon(hex_outer, Color("#241F19"))
	_outline(c, hex_outer, GOLD, 1.8)
	c.draw_colored_polygon(hex_mid, BRONZE_DARK)
	_outline(c, hex_mid, BRASS, 1.2)
	c.draw_colored_polygon(hex_inner, IRON)
	if _portrait:
		var bounds := Rect2(p_center - Vector2(27.5, 31.5), Vector2(55.0, 63.0))
		var uv := PackedVector2Array()
		for pt in hex_inner:
			uv.append((pt - bounds.position) / bounds.size)
		c.draw_polygon(hex_inner, PackedColorArray([Color.WHITE]), uv, _portrait)
	# Subtle dark inner vignette framing the portrait bust inside the hex
	_outline(c, hex_inner, Color(0.03, 0.05, 0.08, 0.65), 3.6)
	c.draw_colored_polygon(PackedVector2Array([
		p_center + Vector2(-24.0, 12.0),
		p_center + Vector2(24.0, 12.0),
		p_center + Vector2(26.0, 16.0),
		p_center + Vector2(0.0, 31.0),
		p_center + Vector2(-26.0, 16.0),
	]), Color(0.03, 0.04, 0.07, 0.52))
	_outline(c, hex_inner, Color(GEM_TEAL.r, GEM_TEAL.g, GEM_TEAL.b, 0.78), 1.4)

	# Glowing Cyan Crystal Gems flanking the hex portrait (top kite + left + right)
	_draw_crystal_gem(c, Vector2(p_center.x, p_center.y - 38.0), 6.0, 9.5)
	_draw_crystal_gem(c, Vector2(p_center.x - 34.0, p_center.y), 6.2, 5.2)
	_draw_crystal_gem(c, Vector2(p_center.x + 34.0, p_center.y), 5.4, 4.6)

	# Bottom Level Plaque ("LV X") anchored at the lower tip of the hex portrait
	var lv_rect := Rect2(p_center.x - 27.0, 92.0, 54.0, 20.0)
	var lv_poly := _bevel(lv_rect, 5.5)
	c.draw_colored_polygon(lv_poly, Color(PANEL.r, PANEL.g, PANEL.b, 0.96))
	_outline(c, lv_poly, GOLD, 1.5)
	_text_shadow(c, "LV %d" % _level, Vector2(lv_rect.position.x, 94.0), 12, lv_rect.size.x, GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, SANS_BOLD)
	_draw_crystal_gem(c, Vector2(p_center.x, 114.5), 3.6, 4.2)


func _portrait_hex(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0.0, -ry),
		center + Vector2(rx, -ry * 0.46),
		center + Vector2(rx, ry * 0.46),
		center + Vector2(0.0, ry),
		center + Vector2(-rx, ry * 0.46),
		center + Vector2(-rx, -ry * 0.46),
	])


func _chevron_bar(c: Control, rect: Rect2, fraction: float, fill: Color, highlight: Color,
		ghost: float, segments: int, is_hp: bool) -> void:
	var cut := minf(6.5, rect.size.y * 0.46)
	var track := _bevel(rect, cut)
	c.draw_colored_polygon(track, Color("#0A0D13"))
	if ghost > fraction:
		var gw := rect.size.x * ghost
		c.draw_colored_polygon(_bevel(Rect2(rect.position, Vector2(gw, rect.size.y)), minf(cut, gw * 0.45)), Color("#7A3E3A"))
	if fraction > 0.0:
		var fw := maxf(4.0, rect.size.x * fraction)
		var fill_rect := Rect2(rect.position, Vector2(fw, rect.size.y))
		var fill_poly := _bevel(fill_rect, minf(cut, fw * 0.45))
		c.draw_colored_polygon(fill_poly, fill)
		# Upper luminous metallic sheen inside the bar
		var sheen_rect := Rect2(rect.position + Vector2(2.0, 1.5), Vector2(maxf(2.0, fw - 4.0), rect.size.y * 0.42))
		var sheen_cut := minf(2.5, minf(sheen_rect.size.x, sheen_rect.size.y) * 0.42)
		c.draw_colored_polygon(_bevel(sheen_rect, sheen_cut), Color(highlight.r, highlight.g, highlight.b, 0.55))
		# Crisp internal hot-edge highlight along the active leading edge (no overhang)
		if is_hp and fraction < 0.99 and fw > 8.0:
			var edge_x := rect.position.x + fw - 4.0
			c.draw_line(Vector2(edge_x, rect.position.y + 2.5), Vector2(edge_x + 2.0, rect.get_center().y),
				Color(highlight.lightened(0.35), 0.80), 2.0, true)
			c.draw_line(Vector2(edge_x + 2.0, rect.get_center().y), Vector2(edge_x, rect.end.y - 2.5),
				Color(highlight.lightened(0.35), 0.80), 2.0, true)
	# Subtle chevron segment notches (> shaped) across the bar
	var seg_w := rect.size.x / float(segments)
	var mid_y := rect.get_center().y
	for i in range(1, segments):
		var sx := rect.position.x + seg_w * float(i)
		var filled := (sx - rect.position.x) <= rect.size.x * fraction
		var chev_col := Color(highlight.r, highlight.g, highlight.b, 0.42) if filled else Color(fill.r, fill.g, fill.b, 0.28)
		c.draw_polyline(PackedVector2Array([
			Vector2(sx - 3.5, rect.position.y + 1.5),
			Vector2(sx + 2.0, mid_y),
			Vector2(sx - 3.5, rect.end.y - 1.5),
		]), chev_col, 1.2, true)
	_outline(c, track, BRASS, 1.3)


# =============================================================================
# 2. TOP-CENTER: ORNATE WINGED GOTHIC TIMER BADGE + WAVE / BOSS BAR
# =============================================================================
func _draw_meta() -> void:
	var c := _meta
	_fit(c, Vector2(460, 136), Vector2(0.5, 0.0))
	var cx := 230.0

	# Hanging vertical gothic banner ribbons cleanly flanking the lower wave plaque
	for dir: float in [-1.0, 1.0]:
		var bx: float = cx + dir * 88.0
		var banner := PackedVector2Array([
			Vector2(bx - 8.5, 38.0),
			Vector2(bx + 8.5, 38.0),
			Vector2(bx + 8.5, 84.0),
			Vector2(bx, 76.5),
			Vector2(bx - 8.5, 84.0),
		])
		c.draw_colored_polygon(banner, Color(PANEL.r, PANEL.g, PANEL.b, 0.92))
		_outline(c, banner, BRASS, 1.3)
		c.draw_line(Vector2(bx, 48.0), Vector2(bx, 68.0), Color(BRASS.r, BRASS.g, BRASS.b, 0.55), 1.1, true)
		GothicUI.draw_diamond(c, Vector2(bx, 58.0), 2.3, GOLD, PANEL)

	# Multi-layered sculpted antique-gold wings with tapered feather tips
	for dir: float in [-1.0, 1.0]:
		# Lower tertiary feather (bronze shadow, tucked inward)
		var f3 := PackedVector2Array([
			Vector2(cx + dir * 72.0, 34.0),
			Vector2(cx + dir * 134.0, 32.0),
			Vector2(cx + dir * 142.0, 34.0),
			Vector2(cx + dir * 124.0, 44.0),
			Vector2(cx + dir * 70.0, 42.0),
		])
		c.draw_colored_polygon(f3, BRONZE_DARK)
		_outline(c, f3, BRASS, 1.1)
		# Middle secondary feather (sweeping mid-wing tip)
		var f2 := PackedVector2Array([
			Vector2(cx + dir * 70.0, 22.0),
			Vector2(cx + dir * 150.0, 16.0),
			Vector2(cx + dir * 164.0, 18.0),
			Vector2(cx + dir * 144.0, 31.0),
			Vector2(cx + dir * 132.0, 33.0),
			Vector2(cx + dir * 70.0, 35.0),
		])
		c.draw_colored_polygon(f2, BRASS.darkened(0.20))
		_outline(c, f2, GOLD, 1.2)
		# Upper primary sweeping wing feather (curved arch to pointed tip)
		var f1 := PackedVector2Array([
			Vector2(cx + dir * 68.0, 13.0),
			Vector2(cx + dir * 124.0, 8.0),
			Vector2(cx + dir * 178.0, 1.0),
			Vector2(cx + dir * 162.0, 15.0),
			Vector2(cx + dir * 142.0, 21.0),
			Vector2(cx + dir * 72.0, 25.0),
		])
		c.draw_colored_polygon(f1, BRASS)
		_outline(c, f1, GOLD_BRIGHT, 1.4)
		# Inner sculpted feather ridge highlights
		c.draw_polyline(PackedVector2Array([
			Vector2(cx + dir * 76.0, 17.0),
			Vector2(cx + dir * 128.0, 12.0),
			Vector2(cx + dir * 166.0, 6.0),
		]), Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, 0.78), 1.1, true)
		c.draw_line(Vector2(cx + dir * 78.0, 28.0), Vector2(cx + dir * 148.0, 22.0),
			Color(GOLD.r, GOLD.g, GOLD.b, 0.50), 1.0, true)

	# Lower Wave Sub-Plaque tucked cleanly under the main timer hex
	var wave_poly := PackedVector2Array([
		Vector2(cx - 84.0, 46.0),
		Vector2(cx + 84.0, 46.0),
		Vector2(cx + 74.0, 72.0),
		Vector2(cx + 12.0, 72.0),
		Vector2(cx, 78.0),
		Vector2(cx - 12.0, 72.0),
		Vector2(cx - 74.0, 72.0),
	])
	c.draw_colored_polygon(wave_poly, Color(PANEL.r, PANEL.g, PANEL.b, 0.95))
	_outline(c, wave_poly, BRASS, 1.4)

	# Central double-beveled hexagonal timer plaque
	var outer_hex := GothicUI.draw_hex_button_poly(Rect2(cx - 86.0, 8.0, 172.0, 42.0), 16.0)
	var inner_hex := GothicUI.draw_hex_button_poly(Rect2(cx - 82.0, 11.5, 164.0, 35.0), 13.5)
	c.draw_colored_polygon(outer_hex, Color("#241F19"))
	_outline(c, outer_hex, GOLD_BRIGHT, 1.8)
	c.draw_colored_polygon(inner_hex, Color(PANEL.r, PANEL.g, PANEL.b, 0.96))
	# Subtle recessed top bevel shadow inside the hex
	c.draw_rect(Rect2(cx - 67.0, 12.2, 134.0, 4.5), Color(0.02, 0.03, 0.05, 0.55))
	_outline(c, inner_hex, BRASS.darkened(0.25), 1.1)

	# Forged wing-mount rivets at the left/right hex tips + top cyan gem + bottom pip
	GothicUI.draw_diamond(c, Vector2(cx - 84.5, 29.0), 3.0, GOLD_BRIGHT, BRONZE_DARK)
	GothicUI.draw_diamond(c, Vector2(cx + 84.5, 29.0), 3.0, GOLD_BRIGHT, BRONZE_DARK)
	_draw_crystal_gem(c, Vector2(cx, 8.0), 5.6, 6.2)
	GothicUI.draw_diamond(c, Vector2(cx, 77.5), 3.2, GOLD_BRIGHT, PANEL)

	# Optically centered stopwatch icon (live hand sweep) + crisp time digits
	_draw_stopwatch_icon(c, Vector2(cx - 42.0, 29.5), 9.5, _elapsed % 60)
	var minutes := floori(float(_elapsed) / 60.0)
	_text_shadow(c, "%02d:%02d" % [minutes, _elapsed % 60], Vector2(cx - 28.0, 13.0), 27, 94.0, Color("#F5EFE2"), HORIZONTAL_ALIGNMENT_CENTER, _display_bold)

	var wave := 1
	for start: int in WAVE_STARTS:
		if _elapsed < start:
			break
		wave = WAVE_STARTS.find(start) + 1
	if _endless and _elapsed >= 900:
		wave = WAVE_STARTS.size() + 1 + floori(float(_elapsed - 900) / 60.0)

	var mode_tag := "ENDLESS · WAVE %02d" % wave if _endless else "WAVE %02d · GOAL 15:00" % wave
	_text_shadow(c, mode_tag, Vector2(cx - 80.0, 53.0), 13, 160.0, Color("#FFF3D1"), HORIZONTAL_ALIGNMENT_CENTER, _sans_bold_tnum)

	if _boss_name.is_empty():
		return
	_text_shadow(c, _boss_name, Vector2(0, 80), 19, 460, INK, HORIZONTAL_ALIGNMENT_CENTER, _display_bold)
	var seg_w := 124.0
	var start_x := cx - (seg_w * 3.0 + 8.0) * 0.5
	for i in range(3):
		var segment := Rect2(start_x + i * (seg_w + 4.0), 108, seg_w, 7)
		c.draw_rect(segment, IRON)
		var fill := clampf(_boss_ratio * 3.0 - i, 0.0, 1.0) * seg_w
		if fill > 0.0:
			c.draw_rect(Rect2(segment.position, Vector2(fill, segment.size.y)), CRIMSON)
		c.draw_rect(segment, BRASS.darkened(0.28), false, 1.1)


# =============================================================================
# 3. TOP-RIGHT: ORNATE FOES SLAIN COUNTER WITH SKULL ICON & CYAN GEMS
# =============================================================================
func _draw_counters() -> void:
	var c := _counters
	_fit(c, Vector2(244, 54), Vector2(1.0, 0.0))
	var rect := Rect2(10, 6, 226, 38)
	var outer := _bevel(rect, 7)
	var inner := _bevel(rect.grow(-3.0), 5)
	c.draw_colored_polygon(outer, Color("#241F19"))
	_outline(c, outer, GOLD.lerp(READY_GOLD, _kills_flash * 0.7), 1.7 + 0.4 * _kills_flash)
	c.draw_colored_polygon(inner, Color(PANEL.r, PANEL.g, PANEL.b, 0.94))
	_outline(c, inner, BRASS.darkened(0.25), 1.1)

	# 4 corner cyan gem studs
	_draw_corner_stud(c, Vector2(15, 11), 2.8)
	_draw_corner_stud(c, Vector2(15, 39), 2.8)
	_draw_corner_stud(c, Vector2(231, 11), 2.8)
	_draw_corner_stud(c, Vector2(231, 39), 2.8)

	# Gold skull & crossed-bones icon on left
	_draw_skull_icon(c, Vector2(36, 25), 1.0)
	_text_shadow(c, "FOES SLAIN", Vector2(56, 17), 13, 108, GOLD.lerp(INK, 0.35), HORIZONTAL_ALIGNMENT_LEFT, SANS_BOLD)
	var count_color := GOLD_BRIGHT.lerp(Color.WHITE, _kills_flash * 0.75)
	_text_shadow(c, GothicUI.format_number(_kills), Vector2(162, 12), 20, 62, count_color, HORIZONTAL_ALIGNMENT_RIGHT, _display_bold)


func _draw_crystal_gem(c: Control, center: Vector2, rx: float, ry: float) -> void:
	# Soft cyan halo behind crystal
	c.draw_circle(center, maxf(rx, ry) * 1.15, Color(GEM_CYAN.r, GEM_CYAN.g, GEM_CYAN.b, 0.22))
	var diamond := PackedVector2Array([
		center + Vector2(0.0, -ry),
		center + Vector2(rx, 0.0),
		center + Vector2(0.0, ry),
		center + Vector2(-rx, 0.0),
	])
	c.draw_colored_polygon(diamond, GEM_TEAL)
	# Bright upper-left facet
	c.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -ry),
		center + Vector2(rx * 0.4, -ry * 0.1),
		center,
		center + Vector2(-rx, 0.0),
	]), GEM_CYAN)
	# Shaded lower-right facet
	c.draw_colored_polygon(PackedVector2Array([
		center + Vector2(rx, 0.0),
		center + Vector2(0.0, ry),
		center,
	]), GEM_DARK)
	_outline(c, diamond, GOLD, 1.1)


func _draw_corner_stud(c: Control, center: Vector2, r: float) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, -r),
		center + Vector2(r, 0.0),
		center + Vector2(0.0, r),
		center + Vector2(-r, 0.0),
	])
	c.draw_colored_polygon(pts, GEM_CYAN)
	_outline(c, pts, GOLD, 0.9)


func _draw_stopwatch_icon(c: Control, center: Vector2, r: float, seconds: int = 0) -> void:
	# Top crown stem & side button
	c.draw_line(center + Vector2(0.0, -r - 3.0), center + Vector2(0.0, -r), GOLD_BRIGHT, 1.9, true)
	c.draw_line(center + Vector2(-3.2, -r - 3.0), center + Vector2(3.2, -r - 3.0), GOLD_BRIGHT, 1.7, true)
	c.draw_line(center + Vector2(r * 0.65, -r * 0.65), center + Vector2(r * 0.96, -r * 0.96), GOLD, 1.7, true)
	# Outer rim & dark dial
	c.draw_circle(center, r, Color(PANEL.r, PANEL.g, PANEL.b, 0.95))
	c.draw_arc(center, r, 0.0, TAU, 28, GOLD_BRIGHT, 1.8, true)
	# Live sweeping hand & subtle elapsed wedge (1 revolution per minute)
	var sweep_angle := TAU * (float(seconds % 60) / 60.0)
	var hand_angle := -PI * 0.5 + sweep_angle
	var wedge_span := maxf(PI * 0.35, sweep_angle)
	var steps := maxi(6, int(ceil(wedge_span / 0.35)))
	var wedge := PackedVector2Array([center])
	for step in range(steps + 1):
		var a := -PI * 0.5 + wedge_span * (float(step) / float(steps))
		wedge.append(center + Vector2(cos(a), sin(a)) * (r - 2.6))
	c.draw_colored_polygon(wedge, Color(READY_GOLD.r, READY_GOLD.g, READY_GOLD.b, 0.45))
	c.draw_line(center, center + Vector2(cos(hand_angle), sin(hand_angle)) * (r - 2.2), GOLD_BRIGHT, 1.6, true)
	c.draw_circle(center, 1.8, GOLD_BRIGHT)


func _draw_skull_icon(c: Control, center: Vector2, s: float) -> void:
	# Crossed bones/blades behind skull
	c.draw_line(center + Vector2(-10.0, -8.5) * s, center + Vector2(10.0, 8.5) * s, BRASS, 2.1 * s, true)
	c.draw_line(center + Vector2(10.0, -8.5) * s, center + Vector2(-10.0, 8.5) * s, BRASS, 2.1 * s, true)
	for tip: Vector2 in [Vector2(-10.0, -8.5), Vector2(10.0, 8.5), Vector2(10.0, -8.5), Vector2(-10.0, 8.5)]:
		c.draw_circle(center + tip * s, 1.8 * s, GOLD)
	# Cranium & jaw
	c.draw_circle(center + Vector2(0.0, -2.0) * s, 6.8 * s, GOLD_BRIGHT)
	c.draw_rect(Rect2(center + Vector2(-4.0, 2.5) * s, Vector2(8.0, 4.5) * s), GOLD)
	# Eye sockets & nose
	c.draw_circle(center + Vector2(-2.6, -1.8) * s, 1.8 * s, PANEL)
	c.draw_circle(center + Vector2(2.6, -1.8) * s, 1.8 * s, PANEL)
	c.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, 0.2) * s,
		center + Vector2(-1.1, 2.2) * s,
		center + Vector2(1.1, 2.2) * s,
	]), PANEL)
	# Teeth lines
	c.draw_line(center + Vector2(-1.5, 4.2) * s, center + Vector2(-1.5, 7.0) * s, PANEL, 1.0 * s)
	c.draw_line(center + Vector2(1.5, 4.2) * s, center + Vector2(1.5, 7.0) * s, PANEL, 1.0 * s)


# =============================================================================
# 4. BOTTOM-LEFT (LOWER ROW): ELEMENTAL / KIT SLOTS + [Q] QUICK-SWITCH (Desktop HUD)
# =============================================================================
func _draw_weapons() -> void:
	var c := _weapons
	_fit(c, Vector2(370, 98), Vector2(0.0, 1.0))

	# 4 Elemental / Kit Square Slots [1]..[4] + [Q] Prev indicator
	for i in range(mini(4, _kit_slots.size())):
		var slot: Dictionary = _kit_slots[i]
		var slot_id := String(slot.get("id", ELEMENTS[i]))
		var slot_name := String(slot.get("label", slot_id)).capitalize()
		var slot_color: Color = slot.get("accent_color", GOLD)
		var active: bool = slot_id == _active_element
		var x := i * 74.0
		var chip := Rect2(x + 9.0, 19.0, 56.0, 56.0)
		_draw_hotkey(c, "[%d]" % (i + 1), x + 37.0, 0.0, active)
		_draw_element_square(c, chip, active, slot_color)
		var icon: Texture2D = COMBAT.icon(slot_id)
		if icon == null:
			icon = _kit_icons[i] if i < _kit_icons.size() else null
		if icon:
			var icon_rect := chip.grow(-6.5)
			if active:
				COMBAT.draw_icon(c, icon, chip.grow(-5.0), Color(slot_color.r, slot_color.g, slot_color.b, 0.28))
			var icon_tint := slot_color.lightened(0.22) if active else slot_color.lightened(0.05)
			icon_tint.a = 1.0 if active else 0.90
			COMBAT.draw_icon(c, icon, icon_rect, icon_tint)
		else:
			_icon(c, slot_id if _kit_character == "kyle" else ELEMENTS[i], chip.get_center(),
				slot_color.lightened(0.15) if active else slot_color, 1.45)
		if active and _kit_character == "kyle" and _kit_flash > 0.0:
			c.draw_arc(chip.get_center(), 23.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - _kit_flash), 20, slot_color, 2.2, true)
		var name_font := SANS_BOLD if active else SANS
		var name_size := _fit_font_size(slot_name, 70.0, 12, 9, name_font)
		var name_color := slot_color.lerp(INK, 0.45) if active else Color("#D6CFC2")
		_text_shadow(c, slot_name, Vector2(x, 78.0), name_size, 74.0, name_color, HORIZONTAL_ALIGNMENT_CENTER, name_font)

	if not _previous_element.is_empty():
		var previous_label := _previous_element.capitalize()
		for slot: Dictionary in _kit_slots:
			if String(slot.get("id", "")) == _previous_element:
				previous_label = String(slot.get("label", previous_label)).capitalize()
				break
		_draw_hotkey(c, "[Q]", 330.0, 26.0, true)
		var prev_size := _fit_font_size(previous_label, 62.0, 11, 9)
		_text_shadow(c, previous_label, Vector2(298.0, 47.0), prev_size, 64.0, Color("#D6CFC2"), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_element_square(c: Control, rect: Rect2, active: bool, accent: Color) -> void:
	var outer := COMBAT.bevel(rect, minf(rect.size.x, rect.size.y) * 0.15)
	var inner_rect := rect.grow(-3.0)
	var inner := COMBAT.bevel(inner_rect, minf(inner_rect.size.x, inner_rect.size.y) * 0.11)
	if active:
		var glow_poly := COMBAT.bevel(rect.grow(1.5), minf(rect.size.x, rect.size.y) * 0.16)
		_outline(c, glow_poly, Color(accent.r, accent.g, accent.b, 0.42), 3.0)
	c.draw_colored_polygon(outer, Color("#29251f"))
	_outline(c, outer, GOLD if active else BRASS, 1.9 if active else 1.3)
	var fill_color := PANEL.lerp(accent.darkened(0.55), 0.72 if active else 0.46)
	c.draw_colored_polygon(inner, fill_color)
	var center := rect.get_center()
	c.draw_circle(center, rect.size.x * 0.37, Color(accent.r, accent.g, accent.b, 0.24 if active else 0.14))
	c.draw_circle(center, rect.size.x * 0.22, Color(accent.lightened(0.25), 0.26 if active else 0.14))
	var inner_rim := accent.lightened(0.18) if active else Color(accent.r, accent.g, accent.b, 0.80)
	_outline(c, inner, inner_rim, 2.0 if active else 1.5)
	if active:
		c.draw_rect(Rect2(rect.position + Vector2(9.0, 3.5), Vector2(rect.size.x - 18.0, 1.5)),
			Color(accent.lightened(0.35), 0.85))


# =============================================================================
# 5. BOTTOM-LEFT (UPPER TIERS): WEAPON SLOTS (TOP) + 4 SKILL BUTTONS (MIDDLE)
# =============================================================================
func _draw_skills() -> void:
	var c := _skills
	_fit(c, Vector2(340, 228), Vector2(0.0, 1.0))
	var skill_fit := minf(c.size.x / 340.0, c.size.y / 228.0)
	var weapons_fit := minf(_weapons.size.x / 370.0, _weapons.size.y / 98.0)
	var alignment_scale := weapons_fit / skill_fit
	var slot_width := 74.0 * alignment_scale
	var label_width := 72.0 * alignment_scale

	# Top Tier: 2 Weapon Circle Slots (Primary LMB & Secondary RMB) above slots 0 & 1
	for i in range(2):
		var active := _sword_active == (i == 0)
		var x := i * slot_width
		var center := Vector2(x + 37.0 * alignment_scale, 30.0)
		var radius := 27.0
		if active:
			c.draw_arc(center, 29.5, 0.0, TAU, 44, Color(READY_GOLD, 0.24), 3.0, true)
		COMBAT.draw_round(c, center, radius, active)
		if active:
			c.draw_arc(center, 25.5, 0.0, TAU, 44, Color(READY_GOLD, 0.36), 1.4, true)
		var tex := _primary_tex if i == 0 else _secondary_tex
		if tex != null:
			var icon_rect := Rect2(center - Vector2(17.0, 17.0), Vector2(34.0, 34.0))
			c.draw_texture_rect(tex, icon_rect, false, Color.WHITE if active else Color(0.68, 0.66, 0.63, 0.85))
		var weapon_label := "Sword" if i == 0 else "Bow"
		var pill_w := minf(label_width, 66.0)
		var pill_rect := Rect2(center.x - pill_w * 0.5, 60.0, pill_w, 17.0)
		_plate(c, pill_rect, 4.0, Color(PANEL.r, PANEL.g, PANEL.b, 0.90),
			GOLD if active else BRASS.darkened(0.25))
		_text_shadow(c, weapon_label, Vector2(pill_rect.position.x, 61.5), 11,
			pill_w, INK if active else Color("#D6CFC2"), HORIZONTAL_ALIGNMENT_CENTER, SANS_BOLD if active else SANS)
		_draw_hotkey(c, "[LMB]" if i == 0 else "[RMB]", center.x, 79.0, active)

	# Middle Tier: 4 Circular Skill Buttons (Dash, Parry, Skill, Ult)
	var skill_y_off := 102.0
	for i in range(4):
		var x := i * slot_width
		var center := Vector2(x + 37.0 * alignment_scale, skill_y_off + 49.0)
		var label_x := center.x - label_width * 0.5
		var locked := i == 1 and (_guard_broken or _guard <= 0.0)
		var ready := _skill_ready[i] and not locked
		var flash: float = _skill_flashes[i]
		var pulse := 0.5 + 0.5 * sin(_skill_breath + float(i) * 0.55)
		var press_scale := 1.0 - 0.06 * flash

		# "READY" badge above the circular skill button when available
		if ready:
			var ready_color := READY_GOLD.lerp(Color.WHITE, 0.25 + 0.15 * pulse)
			_text_shadow(c, "READY", Vector2(label_x, skill_y_off + 0.0), 12, label_width, ready_color, HORIZONTAL_ALIGNMENT_CENTER, SANS_BOLD)

		var radius := 30.0 * press_scale
		if ready:
			var glow_color := CRIMSON if i == 3 else READY_GOLD
			c.draw_arc(center, 32.5 * press_scale, 0.0, TAU, 44,
				Color(glow_color, (0.14 + 0.14 * pulse + 0.20 * flash)), 3.4, true)
		COMBAT.draw_round(c, center, radius, ready, flash > 0.0, i == 3)
		if ready:
			c.draw_arc(center, 28.5 * press_scale, 0.0, TAU, 44,
				Color(READY_GOLD, 0.22 + 0.30 * pulse + 0.42 * flash), 1.6, true)
		var sweep := 1.0 if locked else _skill_sweeps[i]
		if sweep > 0.0:
			c.draw_arc(center, 23.5, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - sweep), 36,
				CRIMSON if locked else BRASS, 2.6, true)
		if flash > 0.0 and not locked:
			c.draw_arc(center, 25.5 * press_scale, -PI * 0.8, -PI * 0.2, 16,
				Color(READY_GOLD, flash), 2.6, true)
		var skill_icon: Texture2D = COMBAT.skill_icon(_kit_character, i)
		var icon_size := 34.0 * press_scale
		COMBAT.draw_icon(c, skill_icon, Rect2(center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size),
			Color.WHITE if ready else Color(0.42, 0.41, 0.44, 0.72))

		var value := _skill_values[i]
		if locked:
			value = ""
		if (i == 3 or (not ready and not locked)) and not value.is_empty():
			c.draw_circle(center, 15.5, Color(0.04, 0.05, 0.08, 0.68))
			_text_shadow(c, value, Vector2(label_x, center.y - 8.5), 14, label_width,
				READY_GOLD if ready else INK, HORIZONTAL_ALIGNMENT_CENTER, _sans_bold_tnum)

		# Readable dark nameplate pill for skill name + high-contrast hotkey below
		var pill_w := minf(label_width, 70.0)
		var pill_rect := Rect2(center.x - pill_w * 0.5, skill_y_off + 83.0, pill_w, 18.0)
		_plate(c, pill_rect, 4.0, Color(PANEL.r, PANEL.g, PANEL.b, 0.90),
			GOLD if ready else BRASS.darkened(0.25))
		var skill_font := SANS_BOLD if ready else SANS
		var skill_font_size := _fit_font_size(_skill_names[i], pill_w - 10.0, 11, 9, skill_font)
		_text_shadow(c, _skill_names[i], Vector2(pill_rect.position.x, skill_y_off + 85.0), skill_font_size,
			pill_w, INK if ready else Color("#D6CFC2"), HORIZONTAL_ALIGNMENT_CENTER, skill_font)
		_draw_hotkey(c, "[%s]" % SKILL_KEYS[i], center.x, skill_y_off + 104.0, ready)


func _fit(c: Control, design: Vector2, align: Vector2) -> void:
	var factor := minf(c.size.x / design.x, c.size.y / design.y)
	c.draw_set_transform((c.size - design * factor) * align, 0.0, Vector2.ONE * factor)


func _bevel(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([
		a + Vector2(cut, 0), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut),
		b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x + cut, b.y),
		Vector2(a.x, b.y - cut), a + Vector2(0, cut)
	])


func _plate(c: Control, rect: Rect2, cut: float, fill: Color, edge: Color) -> void:
	var points := _bevel(rect, cut)
	c.draw_colored_polygon(points, fill)
	_outline(c, points, edge)


func _outline(c: Control, polygon: PackedVector2Array, color: Color, width: float = 1.0) -> void:
	var closed := polygon.duplicate()
	closed.append(polygon[0])
	c.draw_polyline(closed, color, width, true)


func _text(c: Control, text: String, at: Vector2, font_size: int, width: float,
		color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, font: Font = SANS) -> void:
	c.draw_string(font, at + Vector2(0, font.get_ascent(font_size)), text, align, width, font_size, color)


func _text_shadow(c: Control, text: String, at: Vector2, font_size: int, width: float,
		color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, font: Font = SANS) -> void:
	var outline := Color(0.02, 0.03, 0.05, 0.96)
	var outline_size := 2 if font_size <= 12 else 3
	var base := at + Vector2(0, font.get_ascent(font_size))
	c.draw_string_outline(font, base, text, align, width, font_size, outline_size, outline)
	c.draw_string(font, base, text, align, width, font_size, color)


func _fit_font_size(text: String, max_width: float, preferred_size: int, min_size: int = 9, font: Font = SANS) -> int:
	var sz := preferred_size
	while sz > min_size and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_width:
		sz -= 1
	return sz


func _draw_hotkey(c: Control, text: String, center_x: float, top_y: float, active: bool, font_size: int = 13) -> void:
	var text_w := SANS_BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var width := maxf(68.0, text_w + 8.0)
	var text_color := Color("#FFF0BE") if active else Color("#E6DFD1")
	_text_shadow(c, text, Vector2(center_x - width * 0.5, top_y), font_size, width, text_color, HORIZONTAL_ALIGNMENT_CENTER, SANS_BOLD)


func _icon(c: Control, kind: String, center: Vector2, color: Color, scale: float) -> void:
	var paths: Array = []
	match kind:
		"fire":
			paths = [[Vector2(-8, 4), Vector2(-7, -2), Vector2(-2, 0), Vector2(2, -10),
				Vector2(8, -1), Vector2(8, 5), Vector2(4, 9), Vector2(-4, 9), Vector2(-8, 4)]]
		"ice":
			paths = [[Vector2(0, -10), Vector2(0, 10)], [Vector2(-9, -5), Vector2(9, 5)],
				[Vector2(-9, 5), Vector2(9, -5)]]
		"wind":
			paths = [[Vector2(-10, -4), Vector2(3, -4), Vector2(7, -7), Vector2(4, -10)],
				[Vector2(-10, 1), Vector2(8, 1), Vector2(11, -2)],
				[Vector2(-7, 6), Vector2(3, 6), Vector2(6, 9)]]
		"lightning":
			paths = [[Vector2(2, -10), Vector2(-7, 1), Vector2(1, 1), Vector2(-2, 10), Vector2(8, -2), Vector2(1, -2), Vector2(2, -10)]]
		"rend":
			paths = [[Vector2(-9, -8), Vector2(-4, 8)], [Vector2(-2, -10), Vector2(3, 8)], [Vector2(5, -8), Vector2(10, 6)]]
		"bulwark":
			paths = [[Vector2(-9, -8), Vector2(9, -8), Vector2(8, 3), Vector2(0, 10), Vector2(-8, 3), Vector2(-9, -8)], [Vector2(0, -6), Vector2(0, 5)]]
		"breaker":
			paths = [[Vector2(-10, 6), Vector2(-3, -2), Vector2(2, 2), Vector2(9, -8)], [Vector2(-8, 9), Vector2(8, 9)]]
		"overdrive":
			paths = [[Vector2(-8, 7), Vector2(-4, -8), Vector2(0, 2), Vector2(4, -8), Vector2(8, 7)], [Vector2(-6, 9), Vector2(6, 9)]]
	for path: Array in paths:
		var line := PackedVector2Array()
		for point: Vector2 in path:
			line.append(center + point * scale)
		c.draw_polyline(line, color, 1.5, true)


func _cooldown_text(seconds: float) -> String:
	if seconds <= 0.0:
		return ""
	if seconds < 1.0:
		var tenths := clampi(ceili(seconds * 10.0), 1, 9)
		return "0.%ds" % tenths
	return "%ds" % ceili(seconds)


func _ratio(value: float, maximum: float) -> float:
	return clampf(value / maxf(maximum, 0.001), 0.0, 1.0)
