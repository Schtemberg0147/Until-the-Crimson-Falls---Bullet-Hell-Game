extends CanvasLayer

@export var use_custom_hud: bool = true

const DISPLAY: Font = preload("res://screens/assets/fonts/display_serif.ttf")
const SANS: Font = preload("res://screens/assets/fonts/ui_sans.ttf")
const GOTHIC = preload("res://screens/gothic_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const RUN_OVERLAYS = preload("res://screens/run_overlays.gd")
const TOUCH_CONTROLS = preload("res://screens/touch_controls.gd")
const FREY_PORTRAIT: Texture2D = preload("res://screens/assets/menu/characters/frey_portrait.png")
const KYLE_PORTRAIT: Texture2D = preload("res://screens/assets/menu/characters/kyle_portrait.png")
const WEAPON_DIR := "res://screens/assets/menu/characters/weapons/"

const PANEL: Color = Color("#0E121A")
const IRON: Color = Color("#161B26")
const BRASS: Color = Color("#A98D5C")
const GOLD: Color = Color("#D8BE84")
const READY_GOLD: Color = Color("#E8C872")
const INK: Color = Color("#EFEAE0")
const MUTED: Color = Color("#A8A194")
const CRIMSON: Color = Color("#C4333C")
const GUARD_GOLD: Color = Color("#C89D4C")
const XP_VIOLET: Color = Color("#8669B8")

const ELEMENTS := ["fire", "ice", "wind", "lightning"]
const SKILL_KEYS := ["SHIFT", "SPACE", "F", "E"]
const WAVE_STARTS := [0, 90, 150, 300, 450, 570, 720]
const PARRY_COOLDOWN := 0.9
const LOW_HP_RATIO := 0.25

@onready var _survival: Control = $perimeter/survival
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
var _skill_values: Array[String] = ["READY", "READY", "READY", "0%"]
var _skill_sweeps: Array[float] = [0.0, 0.0, 0.0, 1.0]
var _skill_ready: Array[bool] = [true, true, true, false]
var _skill_flashes: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _flash_tweens: Dictionary = {}
var _elapsed := 0
var _endless := false
var _kills := 0
var _counters_dirty: bool = false
var _skills_dirty: bool = false
var _counters_refresh_timer: float = 0.0
var _mobile_layout: bool = false
var _overlays: Node = null
var _touch_controls: Node = null


func _ready() -> void:
	set_process(false)
	add_to_group("touch_controls_listener")
	_survival.draw.connect(_draw_survival)
	_meta.draw.connect(_draw_meta)
	_counters.draw.connect(_draw_counters)
	_weapons.draw.connect(_draw_weapons)
	_skills.draw.connect(_draw_skills)
	for region: Control in [_survival, _meta, _counters, _weapons, _skills]:
		region.resized.connect(region.queue_redraw)
	_clock.timeout.connect(_on_clock_timeout)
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
		# Move HP/Guard/XP bar to top-left above the virtual joystick
		_survival.anchor_left = 0.018
		_survival.anchor_top = 0.018
		_survival.anchor_right = 0.30
		_survival.anchor_bottom = 0.195
		# Leave top-right room for the mobile Pause button
		_counters.anchor_left = 0.62
		_counters.anchor_right = 0.90
		_skills.visible = false
		_weapons.visible = false
	else:
		# Restore desktop layout anchors
		_survival.anchor_left = 0.024
		_survival.anchor_top = 0.79
		_survival.anchor_right = 0.36
		_survival.anchor_bottom = 0.976
		_counters.anchor_left = 0.72
		_counters.anchor_right = 1.0
		_skills.visible = true
		_weapons.visible = true
	if is_instance_valid(_player) and _player.has_method("set_touch_aim_mode"):
		_player.set_touch_aim_mode(use_mobile)
	_survival.queue_redraw()
	_counters.queue_redraw()
	_skills.queue_redraw()
	_weapons.queue_redraw()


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
	set_process(true)


func _process(delta: float) -> void:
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
	set_process(false)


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
		_set_skill(3, "READY" if energy >= 100.0 else "%d%%" % clampi(int(energy), 0, 100),
			1.0 - _ratio(energy, 100.0), energy >= 100.0)


func _set_skill(index: int, value: String, sweep: float, ready: bool) -> void:
	if _skill_values[index] == value and is_equal_approx(_skill_sweeps[index], sweep) and _skill_ready[index] == ready:
		return
	var ready_flipped: bool = ready != _skill_ready[index]
	if ready and not _skill_ready[index]:
		_flash_skill(index)
	_skill_values[index] = value
	_skill_sweeps[index] = sweep
	_skill_ready[index] = ready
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
# 1. BOTTOM-LEFT: GOTHIC HP / GUARD / XP HOUSING (Mockup 6)
# =============================================================================
func _draw_survival() -> void:
	var c := _survival
	_fit(c, Vector2(368, 118), Vector2(0.0, 0.0) if _mobile_layout else Vector2(0.0, 1.0))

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
		_text(c, " / ".join(warnings), Vector2(68, 1), 11, 290, Color("#F39389"))
	if not buffs.is_empty():
		_text(c, " / ".join(buffs), Vector2(68, 13 if not warnings.is_empty() else 4), 11, 290, GOLD)

	# Outer chamfered obsidian-gold housing frame
	var housing := _bevel(Rect2(6, 24, 356, 84), 12)
	c.draw_colored_polygon(housing, Color(PANEL.r, PANEL.g, PANEL.b, 0.92))
	_outline(c, housing, BRASS, 1.4)

	# Left Level Crest / Portrait Bevel
	var crest_rect := Rect2(12, 30, 56, 60)
	var crest_poly := _bevel(crest_rect, 11)
	c.draw_colored_polygon(crest_poly, IRON)
	if _portrait:
		var uv := PackedVector2Array()
		for pt in crest_poly:
			uv.append((pt - crest_rect.position) / crest_rect.size)
		c.draw_polygon(crest_poly, PackedColorArray([Color.WHITE]), uv, _portrait)
	_outline(c, crest_poly, GOLD, 1.5)
	_plate(c, Rect2(12, 76, 56, 22), 6, PANEL, BRASS)
	_text(c, "LV %d" % _level, Vector2(12, 80), 11, 56, GOLD, HORIZONTAL_ALIGNMENT_CENTER)

	# HP Bar (Pointed Gothic Bevel)
	var bx := 78.0
	var bw := 274.0
	_text(c, "HP", Vector2(bx, 31), 11, 56, INK)
	_text(c, "%.0f / %.0f" % [_hp, _max_hp], Vector2(bx + 100, 31), 11, bw - 100, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_pointed_bar(c, Rect2(bx, 45, bw, 13), _ratio(_hp, _max_hp), CRIMSON.lerp(Color("#FF9A91"), _hp_flash * 0.8), _ghost_ratio)

	# Guard Bar
	_text(c, "GUARD", Vector2(bx, 64), 11, 70, Color("#F39389") if _guard_broken else MUTED)
	_text(c, "%.0f / %.0f" % [_guard, _max_guard], Vector2(bx + 100, 64), 11, bw - 100, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_pointed_bar(c, Rect2(bx, 79, bw, 9), _ratio(_guard, _max_guard), CRIMSON if _guard_broken else GUARD_GOLD, 0.0)

	# Integrated XP Progress Strip along bottom lip
	var xp_rect := Rect2(bx, 91, bw, 7)
	c.draw_rect(xp_rect, Color("#0A0D13"))
	var xp_f := _ratio(_xp, _xp_target)
	if xp_f > 0.0:
		c.draw_rect(Rect2(xp_rect.position, Vector2(bw * xp_f, xp_rect.size.y)), XP_VIOLET)
	c.draw_rect(xp_rect, BRASS.darkened(0.45), false, 1.0)


func _pointed_bar(c: Control, rect: Rect2, fraction: float, fill: Color, ghost: float) -> void:
	var cut := minf(5.0, rect.size.y * 0.42)
	var track := _bevel(rect, cut)
	c.draw_colored_polygon(track, IRON)
	if ghost > fraction:
		var gw := rect.size.x * ghost
		c.draw_colored_polygon(_bevel(Rect2(rect.position, Vector2(gw, rect.size.y)), minf(cut, gw * 0.45)), Color("#7A3E3A"))
	if fraction > 0.0:
		var fw := rect.size.x * fraction
		c.draw_colored_polygon(_bevel(Rect2(rect.position, Vector2(fw, rect.size.y)), minf(cut, fw * 0.45)), fill)
	_outline(c, track, BRASS.darkened(0.32), 1.1)


# =============================================================================
# 2. TOP-CENTER: WINGED GOTHIC TIMER BADGE + WAVE / BOSS BAR (Mockup 6)
# =============================================================================
func _draw_meta() -> void:
	var c := _meta
	_fit(c, Vector2(440, 132), Vector2(0.5, 0.0))
	var cx := 220.0

	# Swept antique-gold wing flourishes flanking the timer plaque
	for dir in [-1.0, 1.0]:
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(cx + dir * 68.0, 14.0),
			Vector2(cx + dir * 136.0, 3.0),
			Vector2(cx + dir * 116.0, 18.0),
			Vector2(cx + dir * 124.0, 25.0),
			Vector2(cx + dir * 70.0, 30.0),
		]), Color(PANEL.r, PANEL.g, PANEL.b, 0.90))
		c.draw_polyline(PackedVector2Array([
			Vector2(cx + dir * 68.0, 14.0),
			Vector2(cx + dir * 136.0, 3.0),
			Vector2(cx + dir * 116.0, 18.0),
			Vector2(cx + dir * 124.0, 25.0),
			Vector2(cx + dir * 70.0, 30.0),
		]), BRASS, 1.3, true)

	# Central chamfered timer plaque
	var plaque := GothicUI.draw_hex_button_poly(Rect2(cx - 72.0, 4.0, 144.0, 40.0), 14.0)
	c.draw_colored_polygon(plaque, Color(PANEL.r, PANEL.g, PANEL.b, 0.95))
	_outline(c, plaque, GOLD, 1.6)
	GothicUI.draw_diamond(c, Vector2(cx, 44.0), 4.0, GOLD, PANEL)

	var minutes := floori(float(_elapsed) / 60.0)
	_text(c, "%02d:%02d" % [minutes, _elapsed % 60], Vector2(cx - 72.0, 9.0), 27, 144.0, INK, HORIZONTAL_ALIGNMENT_CENTER, DISPLAY)

	var wave := 1
	for start: int in WAVE_STARTS:
		if _elapsed < start:
			break
		wave = WAVE_STARTS.find(start) + 1
	if _endless and _elapsed >= 900:
		wave = WAVE_STARTS.size() + 1 + floori(float(_elapsed - 900) / 60.0)

	var mode_tag := "ENDLESS  ·  WAVE %02d" % wave if _endless else "WAVE %02d  ·  GOAL 15:00" % wave
	_text(c, mode_tag, Vector2(0, 51), 11, 440, GOLD, HORIZONTAL_ALIGNMENT_CENTER)

	if _boss_name.is_empty():
		return
	_text(c, _boss_name, Vector2(0, 72), 20, 440, INK, HORIZONTAL_ALIGNMENT_CENTER, DISPLAY)
	var seg_w := 124.0
	var start_x := cx - (seg_w * 3.0 + 8.0) * 0.5
	for i in range(3):
		var segment := Rect2(start_x + i * (seg_w + 4.0), 102, seg_w, 7)
		c.draw_rect(segment, IRON)
		var fill := clampf(_boss_ratio * 3.0 - i, 0.0, 1.0) * seg_w
		if fill > 0.0:
			c.draw_rect(Rect2(segment.position, Vector2(fill, segment.size.y)), CRIMSON)
		c.draw_rect(segment, BRASS.darkened(0.28), false, 1.1)


# =============================================================================
# 3. TOP-RIGHT: CLEAN FOES COUNTER (No fake Soul Shards placeholder)
# =============================================================================
func _draw_counters() -> void:
	var c := _counters
	_fit(c, Vector2(180, 44), Vector2(1.0, 0.0))
	var plaque := _bevel(Rect2(16, 4, 160, 32), 8)
	c.draw_colored_polygon(plaque, Color(PANEL.r, PANEL.g, PANEL.b, 0.88))
	_outline(c, plaque, BRASS.darkened(0.25), 1.2)
	_text(c, "FOES SLAIN", Vector2(26, 12), 11, 84, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_text(c, GothicUI.format_number(_kills), Vector2(116, 10), 14, 50, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)


# =============================================================================
# 4. BOTTOM-RIGHT: KIT CHIPS + EQUIPPED WEAPON SLOTS (Mockup 6)
# =============================================================================
func _draw_weapons() -> void:
	var c := _weapons
	_fit(c, Vector2(468, 78), Vector2(1.0, 1.0))

	# Left half: 4 compact Kit Slots [1]..[4] + [Q] Prev indicator
	for i in range(mini(4, _kit_slots.size())):
		var slot: Dictionary = _kit_slots[i]
		var slot_id := String(slot.get("id", ELEMENTS[i]))
		var slot_name := String(slot.get("label", slot_id)).capitalize()
		var slot_color: Color = slot.get("accent_color", GOLD)
		var active: bool = slot_id == _active_element
		var x := i * 68.0
		var chip := Rect2(x, 12, 62, 54)
		_plate(c, chip, 10, IRON if active else Color(PANEL.r, PANEL.g, PANEL.b, 0.90), slot_color if active else BRASS.darkened(0.4))
		var icon: Texture2D = _kit_icons[i] if i < _kit_icons.size() else null
		if icon:
			c.draw_texture_rect(icon, Rect2(x + 19, 20, 24, 24), false, Color.WHITE if active else Color(0.63, 0.61, 0.58, 0.8))
		else:
			_icon(c, slot_id if _kit_character == "kyle" else ELEMENTS[i], Vector2(x + 31, 31), slot_color if active else MUTED, 0.65)
		if active and _kit_character == "kyle" and _kit_flash > 0.0:
			c.draw_arc(Vector2(x + 31, 31), 20.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - _kit_flash), 20, slot_color, 2.0, true)
		_text(c, "[%d]" % (i + 1), Vector2(x + 4, 15), 10, 22, GOLD if active else MUTED)
		_text(c, slot_name, Vector2(x, 49), 10, 62, INK if active else MUTED, HORIZONTAL_ALIGNMENT_CENTER)

	if not _previous_element.is_empty():
		var previous_label := _previous_element.capitalize()
		for slot: Dictionary in _kit_slots:
			if String(slot.get("id", "")) == _previous_element:
				previous_label = String(slot.get("label", previous_label)).capitalize()
				break
		_text(c, "[Q]", Vector2(276, 21), 10, 62, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		_text(c, previous_label, Vector2(276, 40), 10, 62, MUTED, HORIZONTAL_ALIGNMENT_CENTER)

	# Right corner: 2 Chamfered Weapon Icon Slots (Primary LMB & Secondary RMB)
	for i in range(2):
		var active := _sword_active == (i == 0)
		var wx := 346.0 + i * 62.0
		var box := Rect2(wx, 10, 56, 56)
		var poly := _bevel(box, 8)
		c.draw_colored_polygon(poly, IRON if active else Color(PANEL.r, PANEL.g, PANEL.b, 0.92))
		var tex := _primary_tex if i == 0 else _secondary_tex
		if tex != null:
			var icon_rect := Rect2(box.position + Vector2(8, 6), Vector2(40, 40))
			c.draw_texture_rect(tex, icon_rect, false, Color.WHITE if active else Color(0.65, 0.63, 0.60, 0.85))
		_outline(c, poly, GOLD if active else BRASS.darkened(0.45), 1.8 if active else 1.1)
		_text(c, "LMB" if i == 0 else "RMB", Vector2(wx, 51), 9, 56, GOLD if active else MUTED, HORIZONTAL_ALIGNMENT_CENTER)


# =============================================================================
# 5. BOTTOM-RIGHT (UPPER ROW): SKILL COOLDOWNS
# =============================================================================
func _draw_skills() -> void:
	var c := _skills
	_fit(c, Vector2(400, 68), Vector2(1.0, 1.0))
	for i in range(4):
		var x := i * 100.0
		var locked := i == 1 and (_guard_broken or _guard <= 0.0)
		var ready := _skill_ready[i] and not locked
		var flash: float = _skill_flashes[i]
		var accent := READY_GOLD if i == 1 or i == 3 else INK
		var tile := Rect2(x + 7, 2, 86, 48)
		var points := _bevel(tile, 11)
		c.draw_colored_polygon(points, Color(IRON.r, IRON.g, IRON.b, 0.94))
		var sweep := 1.0 if locked else _skill_sweeps[i]
		if sweep > 0.0:
			var mask := _top_slice(points, tile.position.y + tile.size.y * sweep)
			if mask.size() >= 3:
				c.draw_colored_polygon(mask, Color("#090B10"))
		if flash > 0.0 and not locked:
			c.draw_colored_polygon(points, Color(accent, flash * 0.34))
		var edge := BRASS if ready else BRASS.darkened(0.42)
		_outline(c, points, edge.lerp(accent, flash if not locked else 0.0), 1.4 if ready else 1.0)
		var value_color := INK if ready else MUTED
		if ready and i == 1:
			value_color = GOLD.lerp(accent, flash)
		_text(c, _skill_values[i] if not locked else "LOCKED", Vector2(x + 7, 12), 11, 86, value_color, HORIZONTAL_ALIGNMENT_CENTER)
		_text(c, "[%s]" % SKILL_KEYS[i], Vector2(x + 7, 30), 10, 86, GOLD if ready else MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		_text(c, _skill_names[i], Vector2(x + 7, 52), 11, 86, INK, HORIZONTAL_ALIGNMENT_CENTER)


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


func _top_slice(points: PackedVector2Array, y: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var previous := points[points.size() - 1]
	for point in points:
		if (point.y < y) != (previous.y < y):
			result.append(previous.lerp(point, (y - previous.y) / (point.y - previous.y)))
		if point.y < y:
			result.append(point)
		previous = point
	return result


func _text(c: Control, text: String, at: Vector2, font_size: int, width: float,
		color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, font: Font = SANS) -> void:
	c.draw_string(font, at + Vector2(0, font.get_ascent(font_size)), text, align, width, font_size, color)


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
		return "READY"
	if seconds < 1.0:
		var tenths := clampi(ceili(seconds * 10.0), 1, 9)
		return "0.%ds" % tenths
	return "%ds" % ceili(seconds)


func _ratio(value: float, maximum: float) -> float:
	return clampf(value / maxf(maximum, 0.001), 0.0, 1.0)
