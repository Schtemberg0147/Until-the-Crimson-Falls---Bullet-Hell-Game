extends CanvasLayer

@export var use_custom_hud: bool = true

const DISPLAY: Font = preload("res://screens/assets/fonts/display_serif.ttf")
const SANS: Font = preload("res://screens/assets/fonts/ui_sans.ttf")
const RUN_OVERLAYS = preload("res://screens/run_overlays.gd")
const FREY_PORTRAIT: Texture2D = preload("res://screens/assets/menu/characters/frey_portrait.png")
const KYLE_PORTRAIT: Texture2D = preload("res://screens/assets/menu/characters/kyle_portrait.png")
const PANEL: Color = Color("#13151c")
const IRON: Color = Color("#1c1f29")
const BRASS: Color = Color("#a98d5c")
const GOLD: Color = Color("#c8ab72")
const READY_GOLD: Color = Color("#e8c872")
const INK: Color = Color("#eee9df")
const MUTED: Color = Color("#aaa7a2")
const CRIMSON: Color = Color("#b82936")
const GUARD_GOLD: Color = Color("#c89d4c")
const XP_VIOLET: Color = Color("#7a5ca8")
const ELEMENTS := ["fire", "ice", "wind", "lightning"]
const KIT_NAMES := {
	"frey": ["Fire", "Ice", "Wind", "Lightning"],
	"kyle": ["Rend", "Bulwark", "Breaker", "Overdrive"],
	"shirou": ["Acid", "Flare", "Shrapnel", "Ward Seal"],
}
const KIT_COLORS := {
	"frey": [Color("#d46b45"), Color("#82cbd1"), Color("#73ad91"), Color("#d9b65d")],
	"kyle": [Color("#83a9bf"), Color("#6e9cc0"), Color("#a8bcc6"), Color("#8bbbd2")],
	"shirou": [Color("#73b699"), Color("#d4b968"), Color("#a98d5c"), Color("#e0dac0")],
}
const SKILL_KEYS := ["SHIFT", "SPACE", "F", "E"]
const SKILL_NAMES := ["Dash", "Parry / Block", "Tactical", "Ultimate"]
# Boundaries of WaveSpawner's spawn mix, in seconds.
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


func _ready() -> void:
	_survival.draw.connect(_draw_survival)
	_meta.draw.connect(_draw_meta)
	_counters.draw.connect(_draw_counters)
	_weapons.draw.connect(_draw_weapons)
	_skills.draw.connect(_draw_skills)
	for region: Control in [_survival, _meta, _counters, _weapons, _skills]:
		region.resized.connect(region.queue_redraw)
	_clock.timeout.connect(_on_clock_timeout)
	_bind_sources()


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


func _watch_enemy(enemy: Node) -> void:
	if enemy.has_signal("enemy_died"):
		enemy.connect("enemy_died", _on_enemy_died)


func _on_enemy_died(_enemy: Node) -> void:
	_kills = GameState.kills
	_counters.queue_redraw()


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
	if _kit_character == "kyle" and active != _active_element:
		_kit_flash = 1.0
		if _kit_tween and _kit_tween.is_valid():
			_kit_tween.kill()
		_kit_tween = create_tween()
		_kit_tween.tween_method(func(value: float) -> void:
			_kit_flash = value
			_weapons.queue_redraw()
		, 1.0, 0.0, 0.22)
	_active_element = active
	_previous_element = previous
	_weapons.queue_redraw()


func _on_parry_succeeded() -> void:
	_flash_skill(1)
	_sync_vengeful.call_deferred()


func _input(event: InputEvent) -> void:
	if _vengeful_swings > 0 and not _ended and (event.is_action_released("attack") or event.is_action_released("attack_ranged")):
		# The player consumes Vengeful Edge charges in its physics attack handler.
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
		_set_skill(3, "%d%%" % clampi(int(energy), 0, 100), 1.0 - _ratio(energy, 100.0), energy >= 100.0)


func _set_skill(index: int, value: String, sweep: float, ready: bool) -> void:
	if _skill_values[index] == value and is_equal_approx(_skill_sweeps[index], sweep) and _skill_ready[index] == ready:
		return
	if ready and not _skill_ready[index]:
		_flash_skill(index)
	_skill_values[index] = value
	_skill_sweeps[index] = sweep
	_skill_ready[index] = ready
	_skills.queue_redraw()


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


func _draw_survival() -> void:
	var c := _survival
	_fit(c, Vector2(344, 116), Vector2.ZERO)
	var portrait := _bevel(Rect2(0, 0, 74, 74), 17)
	c.draw_colored_polygon(portrait, IRON)
	if _portrait:
		var uv := PackedVector2Array()
		for point in portrait:
			uv.append(point / 74.0)
		c.draw_polygon(portrait, PackedColorArray([Color.WHITE]), uv, _portrait)
	else:
		c.draw_circle(Vector2(37, 24), 12, GOLD)
		c.draw_colored_polygon(_bevel(Rect2(16, 39, 42, 28), 9), BRASS)
	_outline(c, portrait, BRASS, 2.0)
	_plate(c, Rect2(9, 64, 58, 36), 14, PANEL, BRASS)
	_text(c, "LV", Vector2(9, 65), 9, 58, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_text(c, str(_level), Vector2(9, 75), 12 if _level >= 100 else 14, 58, INK, HORIZONTAL_ALIGNMENT_CENTER)

	var x := 86.0
	_resource(c, "heart", "HP", "%.0f / %.0f" % [_hp, _max_hp], x, 0.0, 13.0,
		_ratio(_hp, _max_hp), CRIMSON.lerp(Color("#ff9a91"), _hp_flash * 0.8), _ghost_ratio)
	_resource(c, "shield", "GUARD", "%.0f / %.0f" % [_guard, _max_guard],
		x, 32.0, 8.0, _ratio(_guard, _max_guard), CRIMSON if _guard_broken else GUARD_GOLD)
	_resource(c, "xp", "XP", "%d / %d" % [_xp, _xp_target], x, 60.0, 4.0,
		_ratio(_xp, _xp_target), XP_VIOLET)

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
	if not warnings.is_empty() or not buffs.is_empty():
		c.draw_line(Vector2(x, 90), Vector2(342, 90), BRASS.darkened(0.4), 1.0)
		_text(c, " / ".join(warnings), Vector2(x, 94), 11, 256, Color("#f39389"))
		_text(c, " / ".join(buffs), Vector2(x, 104), 11, 256, GOLD)


func _resource(c: Control, icon: String, title: String, value: String, x: float, y: float,
		thickness: float, fraction: float, fill: Color, ghost: float = 0.0) -> void:
	_icon(c, icon, Vector2(x + 7.0, y + 8.0), fill.lightened(0.30), 0.58)
	_text(c, title, Vector2(x + 21.0, y), 12, 74, INK)
	_text(c, value, Vector2(x + 99.0, y), 12, 157, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	var track := Rect2(x, y + 17, 256, thickness)
	c.draw_rect(track, IRON)
	if ghost > fraction:
		c.draw_rect(Rect2(track.position, Vector2(track.size.x * ghost, thickness)), Color("#854e48"))
	if fraction > 0.0:
		c.draw_rect(Rect2(track.position, Vector2(track.size.x * fraction, thickness)), fill)
	c.draw_rect(track, BRASS.darkened(0.38), false, 1.0)


func _draw_meta() -> void:
	var c := _meta
	_fit(c, Vector2(336, 116), Vector2(0.5, 0.0))
	var minutes := floori(float(_elapsed) / 60.0)
	_text(c, "%02d:%02d" % [minutes, _elapsed % 60], Vector2.ZERO, 34, 336, INK, HORIZONTAL_ALIGNMENT_CENTER, DISPLAY)
	_text(c, "ENDLESS" if _endless else "SURVIVE 15:00", Vector2(0, 38), 12, 336, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var wave := 1
	for start: int in WAVE_STARTS:
		if _elapsed < start:
			break
		wave = WAVE_STARTS.find(start) + 1
	if _endless and _elapsed >= 900:
		wave = WAVE_STARTS.size() + 1 + floori(float(_elapsed - 900) / 60.0)
	c.draw_line(Vector2(74, 61), Vector2(120, 61), BRASS.darkened(0.35), 1.0)
	c.draw_line(Vector2(216, 61), Vector2(262, 61), BRASS.darkened(0.35), 1.0)
	_text(c, "WAVE %02d" % wave, Vector2(0, 53), 12, 336, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	if _boss_name.is_empty():
		return
	_text(c, _boss_name, Vector2(0, 70), 22, 336, INK, HORIZONTAL_ALIGNMENT_CENTER, DISPLAY)
	var segment_width := 106.0
	for i in range(3):
		var segment := Rect2(6.0 + i * 109.0, 102, segment_width, 6)
		c.draw_rect(segment, IRON)
		var fill := clampf(_boss_ratio * 3.0 - i, 0.0, 1.0) * segment_width
		if fill > 0.0:
			c.draw_rect(Rect2(segment.position, Vector2(fill, segment.size.y)), CRIMSON)
		c.draw_rect(segment, BRASS.darkened(0.32), false, 1.0)
		if i > 0:
			c.draw_line(segment.position - Vector2(1.5, 3), segment.position + Vector2(-1.5, 8), GOLD, 1.0)


func _draw_counters() -> void:
	var c := _counters
	_fit(c, Vector2(178, 116), Vector2(1.0, 0.0))
	_text(c, "KILLS     %d" % _kills, Vector2.ZERO, 14, 178, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(c, "SOUL SHARDS     —", Vector2(0, 22), 12, 178, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_weapons() -> void:
	var c := _weapons
	_fit(c, Vector2(365, 116), Vector2(0.0, 1.0))
	for i in range(2):
		var active := _sword_active == (i == 0)
		var stance := Rect2(i * 133.0, 0, 128, 24)
		_plate(c, stance, 5, IRON if active else PANEL, BRASS if active else BRASS.darkened(0.52))
		_text(c, ["SWORD  [LMB]", "BOW  [RMB]"][i], stance.position + Vector2(0, 4),
			12, stance.size.x, GOLD if active else MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var previous := _previous_element.capitalize() if not _previous_element.is_empty() else "—"
	_text(c, "[Q] PREV", Vector2(269, 0), 10, 96, MUTED)
	_text(c, previous, Vector2(269, 11), 12, 96, INK)

	var names: Array = KIT_NAMES.get(_kit_character, KIT_NAMES["frey"])
	var colors: Array = KIT_COLORS.get(_kit_character, KIT_COLORS["frey"])
	for i in range(4):
		var element: String = ELEMENTS[i]
		var slot_name: String = str(names[i])
		var slot_color: Color = colors[i]
		var active: bool = element == _active_element or slot_name.to_lower().replace(" ", "_") == _active_element
		var x := i * 93.0
		var center := Vector2(x + 42, 55)
		var rect := Rect2(center - Vector2(34, 25), Vector2(68, 50))
		_plate(c, rect, 21, IRON if active else PANEL, slot_color if active else BRASS.darkened(0.32))
		_icon(c, element, center - Vector2(0, 3), slot_color if active else MUTED, 0.76)
		if active and _kit_character == "kyle" and _kit_flash > 0.0:
			c.draw_arc(center, 24.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - _kit_flash), 24, slot_color, 2.0, true)
		_text(c, str(i + 1), center + Vector2(-20, 7), 11, 40, INK if active else MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		_text(c, slot_name, Vector2(x, 82), 12, 84, INK if active else MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		if active:
			_text(c, "ACTIVE", Vector2(x, 100), 10, 84, GOLD, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_skills() -> void:
	var c := _skills
	_fit(c, Vector2(388, 116), Vector2.ONE)
	for i in range(4):
		var x := i * 99.0
		var locked := i == 1 and (_guard_broken or _guard <= 0.0)
		var ready := _skill_ready[i] and not locked
		var flash: float = _skill_flashes[i]
		var accent := READY_GOLD if i == 1 or i == 3 else INK
		var tile := Rect2(x + 10, 9, 70, 60)
		var points := _bevel(tile, 25)
		c.draw_colored_polygon(points, IRON)
		var sweep := 1.0 if locked else _skill_sweeps[i]
		if sweep > 0.0:
			var mask := _top_slice(points, tile.position.y + tile.size.y * sweep)
			if mask.size() >= 3:
				c.draw_colored_polygon(mask, Color("#090b10"))
		if flash > 0.0 and not locked:
			c.draw_colored_polygon(points, Color(accent, flash * 0.34))
		var edge := BRASS if ready else BRASS.darkened(0.38)
		_outline(c, points, edge.lerp(accent, flash if not locked else 0.0))
		var value_color := INK if ready else MUTED
		if ready and i == 1:
			value_color = GOLD.lerp(accent, flash)
		_text(c, _skill_values[i] if not locked else "BLOCKED", Vector2(x, 29), 12, 90,
			value_color, HORIZONTAL_ALIGNMENT_CENTER)
		_text(c, "[%s]" % SKILL_KEYS[i], Vector2(x, 71), 11, 90, GOLD if ready else MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		_text(c, SKILL_NAMES[i], Vector2(x, 91), 13, 90, INK, HORIZONTAL_ALIGNMENT_CENTER)


# Widget geometry is in local design units, uniformly fitted into the scene's
# anchored regions. The transform keeps diamonds square on expanded viewports.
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
		"heart":
			paths = [[Vector2(-9, -3), Vector2(-6, -7), Vector2(0, -4), Vector2(6, -7),
				Vector2(9, -3), Vector2(0, 8), Vector2(-9, -3)]]
		"shield":
			paths = [[Vector2(-8, -5), Vector2(0, -8), Vector2(8, -5), Vector2(6, 3),
				Vector2(0, 9), Vector2(-6, 3), Vector2(-8, -5)]]
		"xp":
			paths = [[Vector2(0, -9), Vector2(6, 0), Vector2(0, 9), Vector2(-6, 0), Vector2(0, -9)],
				[Vector2(-6, 0), Vector2(6, 0)]]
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
