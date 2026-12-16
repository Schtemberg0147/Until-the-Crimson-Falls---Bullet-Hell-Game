extends Control

const UI = preload("res://screens/menu_ui.gd")
const GOTHIC = preload("res://screens/gothic_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const AUDIO = preload("res://screens/screen_audio.gd")
const SETTINGS = preload("res://screens/settings_panel.gd")
const CHRONICLES_SCENE = preload("res://screens/chronicles_overlay.tscn")

const CHAR_DB = preload("res://core/data/weapons/character_database.gd")
const WEAPON_DB = preload("res://core/data/weapons/weapon_database.gd")

const ART := "res://screens/assets/menu/"
const ARENA := "res://core/game_arena.tscn"
const LOADING_SCENE := "res://screens/loading_screen.tscn"
const LOADING = preload("res://screens/loading_screen.gd")
const CLICK_SFX: AudioStream = preload("res://assets/audio/Items/shovel_dig.wav")
const START_SFX: AudioStream = preload("res://assets/audio/sound pack/WAV Files/SFX/Doors Gates and Chests/Chest Open 1.wav")

const SLOT_HEADINGS := {
	"frey": ["SWORD", "BOW"],
	"kyle": ["AURA FORM", "PROJECTION"],
	"shirou": ["SPEAR", "TACTICAL KIT"],
}

const STAGE_GROUNDING := {
	"frey": {"bottom_ratio": 0.995, "height_ratio": 0.87},
	"kyle": {"bottom_ratio": 1.005, "height_ratio": 0.86},
	"shirou": {"bottom_ratio": 0.955, "height_ratio": 0.85},
}

@onready var safe_area_margin: MarginContainer = $SafeAreaMargin
@onready var main_layout: HBoxContainer = $SafeAreaMargin/MainLayout
@onready var left_rail: VBoxContainer = $SafeAreaMargin/MainLayout/LeftRail
@onready var title_view: VBoxContainer = $SafeAreaMargin/MainLayout/LeftRail/ViewHolder/TitleView
@onready var menu_stack: VBoxContainer = $SafeAreaMargin/MainLayout/LeftRail/ViewHolder/TitleView/MenuStack
@onready var loadout_view: VBoxContainer = $SafeAreaMargin/MainLayout/LeftRail/ViewHolder/LoadoutView
@onready var footer_label: Label = $SafeAreaMargin/MainLayout/LeftRail/Footer
@onready var right_spacer: Control = $SafeAreaMargin/MainLayout/RightShowcaseSpacer
@onready var game_logo: TextureRect = $SafeAreaMargin/MainLayout/LeftRail/ViewHolder/TitleView/GameLogo
@onready var stage: Node2D = $CharacterStage
@onready var stage_sprite: Sprite2D = $CharacterStage/StageSprite
@onready var endless_background: TextureRect = $Courtyard/EndlessBackground
@onready var normal_background: TextureRect = $Courtyard/NormalBackground
@onready var animator: AnimationPlayer = $CharacterStage/AnimationPlayer

var _stage_textures: Dictionary = {}
var _card_textures: Dictionary = {}
var _characters: Array[Dictionary] = []
var _selected_char_id: String = "frey"
var _weapon_picks: Dictionary = {}

var _play_btn: GothicUI.GothicButton
var _endless_btn: GothicUI.GothicButton
var _chronicles_btn: GothicUI.GothicButton
var _settings_btn: GothicUI.GothicButton
var _exit_btn: GothicUI.GothicButton

var _loadout_title: GothicUI.GothicLoadoutTitle
var _char_header: GothicUI.GothicSectionHeader
var _primary_header: GothicUI.GothicSectionHeader
var _secondary_header: GothicUI.GothicSectionHeader
var _char_tiles: Array[GothicUI.GothicLoadoutTile] = []
var _primary_tiles: Array[GothicUI.GothicLoadoutTile] = []
var _secondary_tiles: Array[GothicUI.GothicLoadoutTile] = []
var _char_summary: RichTextLabel
var _primary_summary: RichTextLabel
var _secondary_summary: RichTextLabel
var _back_btn: GothicUI.GothicButton
var _start_btn: GothicUI.GothicButton

var loadout := false
var endless := false
var launching := false
var _active_modal: Control
var _restore_focus: Control
var _hovering_endless := false
var _endless_preview := false

var _slide_tween: Tween
var _tint_tween: Tween
var _flash_tween: Tween
var _stage_scale := 1.0
var _stage_rest_pos := Vector2.ZERO


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	PREFS.apply()
	add_child(AUDIO.new())
	AudioManager.play_music(AudioManager.MAIN_MENU_MUSIC)
	_apply_background_ambience()

	_characters = CHAR_DB.get_all_characters()
	for char_data in _characters:
		var cid: String = String(char_data["id"])
		_stage_textures[cid] = load(ART + "characters/" + cid + "_stage.png")
		_card_textures[cid] = load(ART + "characters/" + cid + "_card.png")

	_init_picks_from_state()
	_build_title_buttons()
	_build_loadout_view()

	get_viewport().size_changed.connect(_on_viewport_resized)
	resized.connect(_layout_stage)
	_apply_safe_area()
	_show_title_view(false)

	if UI.open_loadout_on_menu:
		UI.open_loadout_on_menu = false
		_open_loadout(GameState.is_endless and GameState.endless_unlocked)
	elif UI.return_to_endless:
		UI.return_to_endless = false
		if GameState.endless_unlocked and is_instance_valid(_endless_btn):
			_endless_btn.grab_focus()
			_refresh_endless_preview()


func _init_picks_from_state() -> void:
	_selected_char_id = CHAR_DB.resolve_id(GameState.get_canonical_character_id())
	for char_data in _characters:
		var cid: String = String(char_data["id"])
		var def_pri: String = String(char_data.get("default_primary", ""))
		var def_sec: String = String(char_data.get("default_secondary", ""))
		var pri := def_pri
		var sec := def_sec
		if cid == _selected_char_id:
			var cur_pri: Dictionary = WEAPON_DB.WEAPONS.get(GameState.selected_primary, {})
			if String(cur_pri.get("character_id", "")) == cid and String(cur_pri.get("slot", "")) == "primary":
				pri = GameState.selected_primary
			var cur_sec: Dictionary = WEAPON_DB.WEAPONS.get(GameState.selected_secondary, {})
			if String(cur_sec.get("character_id", "")) == cid and String(cur_sec.get("slot", "")) == "secondary":
				sec = GameState.selected_secondary
		_weapon_picks[cid] = {"primary": pri, "secondary": sec}


func _build_title_buttons() -> void:
	for child in menu_stack.get_children():
		menu_stack.remove_child(child)
		child.queue_free()

	_play_btn = GothicUI.GothicButton.new("PLAY", _open_loadout.bind(false), "menu_gold", true)
	_endless_btn = GothicUI.GothicButton.new("ENDLESS MODE", _open_loadout.bind(true), "menu_crimson", true)
	_chronicles_btn = GothicUI.GothicButton.new("ACHIEVEMENTS", _open_chronicles, "standard", true)
	_settings_btn = GothicUI.GothicButton.new("SETTINGS", _open_settings, "standard", true)
	_exit_btn = GothicUI.GothicButton.new("EXIT", _open_confirm_exit, "standard", true)

	var buttons: Array[GothicUI.GothicButton] = [_play_btn, _endless_btn, _chronicles_btn, _settings_btn, _exit_btn]
	var click := get_node_or_null("ClickSfx") as AudioStreamPlayer
	if click == null:
		click = AudioStreamPlayer.new()
		click.name = "ClickSfx"
		click.stream = CLICK_SFX
		click.bus = &"SFX"
		click.volume_db = -6.0
		add_child(click)
	for btn in buttons:
		btn.pressed.connect(click.play) # title-screen buttons only; modal and back buttons stay as they were
		btn.custom_minimum_size = Vector2(332, 52)
		btn.add_theme_font_size_override("font_size", 19)
		menu_stack.add_child(btn)
		if btn == _endless_btn and not GameState.endless_unlocked:
			_endless_btn.disabled = true
			var lock_note := GothicUI.make_label("Clear 15:00 to unlock Endless Mode", 14, false, Color("#DFD8CA"), HORIZONTAL_ALIGNMENT_CENTER)
			lock_note.custom_minimum_size.y = 20
			menu_stack.add_child(lock_note)

	if GameState.endless_unlocked:
		_endless_btn.mouse_entered.connect(func() -> void:
			_hovering_endless = true
			_refresh_endless_preview()
		)
		_endless_btn.mouse_exited.connect(func() -> void:
			_hovering_endless = false
			_refresh_endless_preview()
		)
		_endless_btn.focus_entered.connect(_refresh_endless_preview)
		_endless_btn.focus_exited.connect(_refresh_endless_preview)

	var nav_ring: Array[Control] = [_play_btn]
	if GameState.endless_unlocked:
		nav_ring.append(_endless_btn)
	nav_ring.append(_chronicles_btn)
	nav_ring.append(_settings_btn)
	nav_ring.append(_exit_btn)

	for i in nav_ring.size():
		nav_ring[i].focus_neighbor_top = nav_ring[posmod(i - 1, nav_ring.size())].get_path()
		nav_ring[i].focus_neighbor_bottom = nav_ring[posmod(i + 1, nav_ring.size())].get_path()


func _build_loadout_view() -> void:
	for child in loadout_view.get_children():
		loadout_view.remove_child(child)
		child.queue_free()
	_char_tiles.clear()
	_primary_tiles.clear()
	_secondary_tiles.clear()

	_loadout_title = GothicUI.GothicLoadoutTitle.new(false)
	loadout_view.add_child(_loadout_title)

	# Character section
	_char_header = GothicUI.GothicSectionHeader.new("CHARACTER")
	loadout_view.add_child(_char_header)

	var char_row := HBoxContainer.new()
	char_row.alignment = BoxContainer.ALIGNMENT_CENTER
	char_row.add_theme_constant_override("separation", 12)
	loadout_view.add_child(char_row)

	for i in _characters.size():
		var char_data: Dictionary = _characters[i]
		var cid: String = String(char_data["id"])
		var tile := GothicUI.GothicLoadoutTile.new("portrait", String(char_data["name"]).to_upper(), _pick_character.bind(cid))
		tile.custom_minimum_size = Vector2(108, 124)
		tile.set_portrait(_card_textures.get(cid, null), String(char_data["name"]).to_upper())
		char_row.add_child(tile)
		_char_tiles.append(tile)

	_char_summary = GothicUI.make_rich_summary(15, 24.0)
	loadout_view.add_child(_char_summary)

	# Primary weapon section
	_primary_header = GothicUI.GothicSectionHeader.new("SWORD")
	loadout_view.add_child(_primary_header)

	var pri_row := HBoxContainer.new()
	pri_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pri_row.add_theme_constant_override("separation", 12)
	loadout_view.add_child(pri_row)

	for i in 3:
		var tile := GothicUI.GothicLoadoutTile.new("weapon", "", _pick_weapon_index.bind("primary", i))
		tile.custom_minimum_size = Vector2(102, 62)
		pri_row.add_child(tile)
		_primary_tiles.append(tile)

	_primary_summary = GothicUI.make_rich_summary(15, 44.0)
	loadout_view.add_child(_primary_summary)

	# Secondary weapon section
	_secondary_header = GothicUI.GothicSectionHeader.new("BOW")
	loadout_view.add_child(_secondary_header)

	var sec_row := HBoxContainer.new()
	sec_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sec_row.add_theme_constant_override("separation", 12)
	loadout_view.add_child(sec_row)

	for i in 3:
		var tile := GothicUI.GothicLoadoutTile.new("weapon", "", _pick_weapon_index.bind("secondary", i))
		tile.custom_minimum_size = Vector2(102, 62)
		sec_row.add_child(tile)
		_secondary_tiles.append(tile)

	_secondary_summary = GothicUI.make_rich_summary(15, 44.0)
	loadout_view.add_child(_secondary_summary)

	var action_pad := Control.new()
	action_pad.custom_minimum_size.y = 4
	action_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loadout_view.add_child(action_pad)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 14)
	loadout_view.add_child(actions)

	_back_btn = GothicUI.GothicButton.new("BACK", _back, "standard", true)
	_back_btn.custom_minimum_size = Vector2(164, 48)
	_back_btn.add_theme_font_size_override("font_size", 18)
	actions.add_child(_back_btn)

	_start_btn = GothicUI.GothicButton.new("START", _start, "primary_gold", true)
	_start_btn.custom_minimum_size = Vector2(164, 48)
	_start_btn.add_theme_font_size_override("font_size", 18)
	actions.add_child(_start_btn)

	_wire_loadout_focus()


func _wire_loadout_focus() -> void:
	var rows: Array = [_char_tiles, _primary_tiles, _secondary_tiles, [_back_btn, _start_btn]]
	for r_idx in rows.size():
		var row: Array = rows[r_idx]
		var prev_row: Array = rows[posmod(r_idx - 1, rows.size())]
		var next_row: Array = rows[posmod(r_idx + 1, rows.size())]
		for c_idx in row.size():
			var node: Control = row[c_idx]
			node.focus_neighbor_left = row[posmod(c_idx - 1, row.size())].get_path()
			node.focus_neighbor_right = row[posmod(c_idx + 1, row.size())].get_path()
			var up_idx := mini(c_idx, prev_row.size() - 1)
			var down_idx := mini(c_idx, next_row.size() - 1)
			node.focus_neighbor_top = prev_row[up_idx].get_path()
			node.focus_neighbor_bottom = next_row[down_idx].get_path()


func _show_title_view(animate: bool) -> void:
	loadout = false
	_hovering_endless = false
	title_view.show()
	loadout_view.hide()
	stage.hide()
	_update_footer()
	_tint(false)
	_layout_stage()
	if is_instance_valid(_play_btn):
		_play_btn.grab_focus()
	if animate:
		_animate_view_enter(title_view)


func _open_loadout(is_endless: bool) -> void:
	if launching or (is_endless and not GameState.endless_unlocked):
		return
	endless = is_endless
	GameState.is_endless = endless
	loadout = true
	title_view.hide()
	loadout_view.show()
	stage.visible = _active_modal == null
	_loadout_title.set_mode(endless)
	_start_btn.variant = "primary_crimson" if endless else "primary_gold"
	_start_btn.queue_redraw()
	_update_footer()
	_sync_loadout()
	_update_stage(false)
	_tint(endless)
	_animate_view_enter(loadout_view)
	_start_btn.grab_focus()


func _pick_character(cid: String) -> void:
	if launching:
		return
	_selected_char_id = CHAR_DB.resolve_id(cid)
	_sync_loadout()
	_update_stage(true)


func _pick_weapon_index(slot_key: String, idx: int) -> void:
	if launching:
		return
	var char_data: Dictionary = CHAR_DB.get_character(_selected_char_id)
	var list_key := "primary_ids" if slot_key == "primary" else "secondary_ids"
	var ids: Array = char_data.get(list_key, [])
	if idx < 0 or idx >= ids.size():
		return
	var picks: Dictionary = _weapon_picks.get(_selected_char_id, {})
	picks[slot_key] = String(ids[idx])
	_weapon_picks[_selected_char_id] = picks
	_sync_loadout()
	_update_stage(true)


func _sync_loadout() -> void:
	var char_data: Dictionary = CHAR_DB.get_character(_selected_char_id)
	var picks: Dictionary = _weapon_picks.get(_selected_char_id, {})
	var pri_id: String = String(picks.get("primary", char_data.get("default_primary", "")))
	var sec_id: String = String(picks.get("secondary", char_data.get("default_secondary", "")))

	GameState.selected_character = _selected_char_id
	GameState.selected_primary = pri_id
	GameState.selected_secondary = sec_id

	for i in _characters.size():
		var cid: String = String(_characters[i]["id"])
		_char_tiles[i].set_selected_state(cid == _selected_char_id, endless)

	var spd_pct := roundi(float(char_data.get("speed_percent", 1.0)) * 100.0)
	_char_summary.text = "[center][color=#EFEAE0]%s[/color]  [color=#8A7A58]·[/color]  [b][color=#F2D9A2]HP %d  ·  SPD %d%%  ·  GRD %d[/color][/b][/center]" % [
		String(char_data.get("title", "")),
		int(char_data.get("max_hp", 100)),
		spd_pct,
		int(char_data.get("max_guard", 100)),
	]

	var headings: Array = SLOT_HEADINGS.get(_selected_char_id, ["PRIMARY", "SECONDARY"])
	_primary_header.set_title(String(headings[0]), Color("#7E4246") if endless else GothicUI.GOLD_DIM)
	_secondary_header.set_title(String(headings[1]), Color("#7E4246") if endless else GothicUI.GOLD_DIM)

	var pri_ids: Array = char_data.get("primary_ids", [])
	for i in _primary_tiles.size():
		if i < pri_ids.size():
			var wid: String = String(pri_ids[i])
			var w: Dictionary = WEAPON_DB.get_weapon(wid, _selected_char_id, "primary")
			_primary_tiles[i].set_weapon(wid, w.get("color", GothicUI.GOLD_MID), String(w.get("name", wid)))
			_primary_tiles[i].set_selected_state(wid == pri_id, endless)
			_primary_tiles[i].tooltip_text = String(w.get("name", wid))
	var active_pri: Dictionary = WEAPON_DB.get_weapon(pri_id, _selected_char_id, "primary")
	_primary_summary.text = "[center][b][color=#F4DDA8]%s[/color][/b]  [color=#8A7A58]·[/color]  [color=#F2ECE0]%s[/color][/center]" % [String(active_pri.get("name", "")).to_upper(), String(active_pri.get("description", ""))]

	var sec_ids: Array = char_data.get("secondary_ids", [])
	for i in _secondary_tiles.size():
		if i < sec_ids.size():
			var wid: String = String(sec_ids[i])
			var w: Dictionary = WEAPON_DB.get_weapon(wid, _selected_char_id, "secondary")
			_secondary_tiles[i].set_weapon(wid, w.get("color", GothicUI.GOLD_MID), String(w.get("name", wid)))
			_secondary_tiles[i].set_selected_state(wid == sec_id, endless)
			_secondary_tiles[i].tooltip_text = String(w.get("name", wid))
	var active_sec: Dictionary = WEAPON_DB.get_weapon(sec_id, _selected_char_id, "secondary")
	_secondary_summary.text = "[center][b][color=#F4DDA8]%s[/color][/b]  [color=#8A7A58]·[/color]  [color=#F2ECE0]%s[/color][/center]" % [String(active_sec.get("name", "")).to_upper(), String(active_sec.get("description", ""))]


func _update_stage(highlight: bool) -> void:
	var tex: Texture2D = _stage_textures.get(_selected_char_id, null)
	if tex:
		stage_sprite.texture = tex
	_layout_stage()
	if highlight:
		if _flash_tween and _flash_tween.is_valid():
			_flash_tween.kill()
		var reduced := _is_reduced_motion()
		stage.modulate = Color(1.16, 1.12, 1.06) if reduced else Color(1.26, 1.20, 1.10)
		_flash_tween = create_tween()
		_flash_tween.tween_property(stage, "modulate", Color.WHITE, 0.08 if reduced else 0.14)


func _layout_stage() -> void:
	if launching:
		return
	var compact := size.y < 640.0
	if is_instance_valid(left_rail):
		left_rail.custom_minimum_size.x = clampf(size.x * 0.40, 410.0, 490.0)
	if is_instance_valid(game_logo):
		var logo_h := clampf(size.y * 0.27, 130.0, 235.0)
		game_logo.custom_minimum_size = Vector2(clampf(logo_h * 1.65, 240.0, 390.0), logo_h)
	if is_instance_valid(loadout_view):
		loadout_view.add_theme_constant_override("separation", 2 if compact else 5)
		if is_instance_valid(_loadout_title):
			_loadout_title.custom_minimum_size.y = 54 if compact else 64
		for hdr in [_char_header, _primary_header, _secondary_header]:
			if is_instance_valid(hdr):
				hdr.custom_minimum_size.y = 18 if compact else 24
		for tile in _char_tiles:
			tile.custom_minimum_size = Vector2(102, 98) if compact else Vector2(108, 124)
		for tile in _primary_tiles + _secondary_tiles:
			tile.custom_minimum_size = Vector2(94, 48) if compact else Vector2(102, 62)
		if is_instance_valid(_char_summary):
			_char_summary.custom_minimum_size.y = 20 if compact else 24
		for rtl in [_primary_summary, _secondary_summary]:
			if is_instance_valid(rtl):
				rtl.custom_minimum_size.y = 36 if compact else 44
		for btn in [_back_btn, _start_btn]:
			if is_instance_valid(btn):
				btn.custom_minimum_size = Vector2(156, 38) if compact else Vector2(164, 48)

	if not loadout or _active_modal != null:
		stage.visible = false
		return

	stage.visible = true
	var tex: Texture2D = stage_sprite.texture
	if tex == null:
		return
	var tex_sz := tex.get_size()
	if tex_sz.x <= 0.0 or tex_sz.y <= 0.0:
		return

	var spacer_rect := right_spacer.get_global_rect()
	if spacer_rect.size.x <= 10.0:
		spacer_rect = Rect2(size.x * 0.42, 0.0, size.x * 0.58, size.y)

	var cfg: Dictionary = STAGE_GROUNDING.get(_selected_char_id, {"bottom_ratio": 0.98, "height_ratio": 0.85})
	var target_h := size.y * float(cfg["height_ratio"])
	var max_w := spacer_rect.size.x * 0.90
	_stage_scale = minf(target_h / tex_sz.y, max_w / tex_sz.x)
	stage.scale = Vector2.ONE * _stage_scale

	var center_x := spacer_rect.position.x + spacer_rect.size.x * 0.50
	var bottom_y := size.y * float(cfg["bottom_ratio"])
	_stage_rest_pos = Vector2(center_x, bottom_y - tex_sz.y * 0.5 * _stage_scale)
	stage.position = _stage_rest_pos


func _update_footer() -> void:
	if loadout:
		footer_label.text = "[ESC] BACK   ·   [ENTER] START   ·   [← →] SWITCH"
		return
	var ver := String(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	var prefix := ("v%s   ·   " % ver) if not ver.is_empty() else ""
	footer_label.text = "%s[ENTER] SELECT   ·   [↑↓] NAVIGATE" % prefix


func _refresh_endless_preview() -> void:
	if not loadout and _active_modal == null and is_instance_valid(_endless_btn) and not _endless_btn.is_queued_for_deletion():
		_tint(_hovering_endless or _endless_btn.has_focus())


func _tint(abyss: bool) -> void:
	if _endless_preview == abyss:
		return
	_endless_preview = abyss
	if _tint_tween and _tint_tween.is_valid():
		_tint_tween.kill()
	var dur := 0.16 if _is_reduced_motion() else 0.45
	_tint_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tint_tween.tween_property(endless_background, "modulate:a", 1.0 if abyss else 0.0, dur)


func _animate_view_enter(view: Control) -> void:
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	var dur := 0.08 if _is_reduced_motion() else 0.16
	view.modulate.a = 0.2
	view.offset_transform_enabled = true
	view.offset_transform_position = Vector2(0.0 if _is_reduced_motion() else -18.0, 0.0)
	_slide_tween = create_tween().set_parallel(true)
	_slide_tween.tween_property(view, "offset_transform_position", Vector2.ZERO, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(view, "modulate:a", 1.0, dur)


func _back() -> void:
	if launching or _active_modal != null:
		return
	_show_title_view(true)


func _start() -> void:
	if launching or _active_modal != null:
		return
	launching = true
	AudioManager.play_stream(START_SFX, -3.0)
	GothicUI.set_subtree_interactive(main_layout, false)
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_layout_stage_for_launch()
	animator.play("leap_to_castle")
	var reduced := _is_reduced_motion()
	var dur := 0.24 if reduced else 0.60
	AudioManager.stop_music(dur + 0.2) # menu music fades to silence over the leap, before the arena loads
	var leap := create_tween().set_parallel(true)
	leap.tween_property(main_layout, "modulate:a", 0.0, 0.15 if reduced else 0.22)
	if not reduced:
		leap.tween_property(stage, "scale", Vector2(1.08, 0.82) * _stage_scale, 0.10)
		leap.tween_method(_leap_pose, 0.0, 1.0, dur).set_delay(0.10)
	leap.tween_property($Blackout, "modulate:a", 1.0, 0.18 if reduced else 0.26).set_delay(0.08 if reduced else 0.44)
	await leap.finished
	GameState.reset_run_stats()
	LOADING.target_path = ARENA # the loading screen streams the arena in on a background thread
	UI.switch_scene(get_tree(), LOADING_SCENE)


func _layout_stage_for_launch() -> void:
	stage.visible = true
	if _stage_rest_pos == Vector2.ZERO:
		_stage_rest_pos = stage.position


func _leap_pose(t: float) -> void:
	var target := size * Vector2(0.71, 0.215)
	var point := _stage_rest_pos.lerp(target, t)
	point.y -= size.y * 0.16 * sin(PI * t)
	stage.position = point
	stage.scale = Vector2(1.08, 0.82).lerp(Vector2.ONE * 0.08, t) * _stage_scale


func _push_modal(modal: Control) -> void:
	if is_instance_valid(_active_modal):
		return
	_restore_focus = get_viewport().gui_get_focus_owner()
	_active_modal = modal
	GothicUI.set_subtree_interactive(main_layout, false)
	main_layout.hide()
	stage.hide()
	add_child(modal)


func _pop_modal() -> void:
	_active_modal = null
	main_layout.show()
	GothicUI.set_subtree_interactive(main_layout, true)
	if loadout:
		_layout_stage()
	else:
		stage.hide()
	var fallback: Control = _start_btn if loadout else _play_btn
	if is_instance_valid(_restore_focus) and _restore_focus.is_visible_in_tree() and _restore_focus.get_focus_mode_with_override() != Control.FOCUS_NONE and not (_restore_focus is BaseButton and (_restore_focus as BaseButton).disabled):
		_restore_focus.grab_focus()
	elif is_instance_valid(fallback):
		fallback.grab_focus()
	_restore_focus = null
	_refresh_endless_preview()


func _open_settings() -> void:
	var settings := SETTINGS.new()
	settings.dismissed.connect(_pop_modal)
	_push_modal(settings)


func _open_chronicles() -> void:
	var chronicles := CHRONICLES_SCENE.instantiate() as Control
	chronicles.closed.connect(_pop_modal)
	_push_modal(chronicles)


func _open_confirm_exit() -> void:
	var modal := Control.new()
	modal.name = "ExitConfirmModal"
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP

	var scrim := ColorRect.new()
	scrim.color = GothicUI.BG_SCRIM
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	modal.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)

	var panel := GothicUI.GothicPanel.new(36, 26, Color("#A9363D"))
	panel.custom_minimum_size = Vector2(420, 224)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	box.add_child(GothicUI.make_label("EXIT THE SANCTUM?", 26, true, GothicUI.GOLD_BRIGHT))
	box.add_child(GothicUI.GothicDivider.new("diamond", 10.0))
	box.add_child(GothicUI.make_label("Return to desktop?", 15, false, GothicUI.INK_SECONDARY))

	var pad := Control.new()
	pad.custom_minimum_size.y = 4
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pad)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)

	var close_exit := func() -> void:
		modal.hide()
		modal.queue_free()
		_pop_modal()

	var cancel := GothicUI.GothicButton.new("CANCEL", close_exit, "standard", true)
	cancel.custom_minimum_size = Vector2(152, 46)
	row.add_child(cancel)

	var quit_btn := GothicUI.GothicButton.new("EXIT", get_tree().quit, "primary_crimson", true)
	quit_btn.custom_minimum_size = Vector2(152, 46)
	row.add_child(quit_btn)

	_push_modal(modal)
	cancel.focus_neighbor_left = quit_btn.get_path()
	cancel.focus_neighbor_right = quit_btn.get_path()
	quit_btn.focus_neighbor_left = cancel.get_path()
	quit_btn.focus_neighbor_right = cancel.get_path()
	cancel.grab_focus()
	GothicUI.play_entrance(panel, scrim)


func _on_viewport_resized() -> void:
	_apply_safe_area()
	call_deferred("_layout_stage")


func _apply_safe_area() -> void:
	if not is_instance_valid(safe_area_margin):
		return
	var compact := size.y < 640.0
	var left_pad := 28 if compact else 44
	var top_pad := 10 if compact else 22
	var right_pad := 24 if compact else 36
	var bottom_pad := 10 if compact else 20
	if OS.has_feature("mobile"):
		var win := Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var ui_size := get_viewport_rect().size
		if win.has_area() and ui_size.x > 0.0 and ui_size.y > 0.0:
			var inner := safe.intersection(win)
			if inner.has_area():
				var units := ui_size / win.size
				var first := (inner.position - win.position) * units
				var last := (win.end - inner.end) * units
				left_pad = maxi(left_pad, ceili(first.x))
				top_pad = maxi(top_pad, ceili(first.y))
				right_pad = maxi(right_pad, ceili(last.x))
				bottom_pad = maxi(bottom_pad, ceili(last.y))
	safe_area_margin.add_theme_constant_override("margin_left", left_pad)
	safe_area_margin.add_theme_constant_override("margin_top", top_pad)
	safe_area_margin.add_theme_constant_override("margin_right", right_pad)
	safe_area_margin.add_theme_constant_override("margin_bottom", bottom_pad)


func _apply_background_ambience() -> void:
	# Swaying banners, sparkling crystals and drifting fog on the painted courtyard (off with Reduced motion)
	if _is_reduced_motion():
		return
	var shader: Shader = load(ART + "backgrounds/menu_bg_ambient.gdshader")
	for pair in [[normal_background, Color(0.62, 0.68, 0.80)], [endless_background, Color(0.78, 0.36, 0.36)]]:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("fog_color", pair[1])
		(pair[0] as TextureRect).material = mat


func _is_reduced_motion() -> bool:
	return String(PREFS.read("comfort", "flash_intensity", "Normal")) == "Reduced"


func _input(event: InputEvent) -> void:
	if launching:
		get_viewport().set_input_as_handled()
		return
	var pad_back: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
	if is_instance_valid(_active_modal):
		if _active_modal.name == "ExitConfirmModal" and not event.is_echo() and (event.is_action_pressed("ui_cancel") or pad_back):
			get_viewport().set_input_as_handled()
			_active_modal.hide()
			_active_modal.queue_free()
			_pop_modal()
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		var focused_button := get_viewport().gui_get_focus_owner() as Button
		if focused_button and main_layout.is_ancestor_of(focused_button) and not focused_button.disabled:
			get_viewport().set_input_as_handled()
			focused_button.pressed.emit()
			return
	if event is InputEventKey and event.pressed:
		var nav := {KEY_W: SIDE_TOP, KEY_A: SIDE_LEFT, KEY_S: SIDE_BOTTOM, KEY_D: SIDE_RIGHT}
		if nav.has(event.physical_keycode) or nav.has(event.keycode):
			get_viewport().set_input_as_handled()
			var focused := get_viewport().gui_get_focus_owner()
			if focused and main_layout.is_ancestor_of(focused):
				var direction: int = nav.get(event.physical_keycode, nav.get(event.keycode, SIDE_BOTTOM))
				var next := focused.find_valid_focus_neighbor(direction)
				if next:
					next.grab_focus()
			return
	if event.is_echo() or not (event.is_action_pressed("ui_cancel") or pad_back):
		return
	get_viewport().set_input_as_handled()
	if loadout:
		_back()
	else:
		_open_confirm_exit()
