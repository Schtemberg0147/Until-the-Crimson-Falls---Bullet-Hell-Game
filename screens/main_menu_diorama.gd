extends Control

const UI = preload("res://screens/menu_ui.gd")
const GOTHIC = preload("res://screens/gothic_ui.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const AUDIO = preload("res://screens/screen_audio.gd")
const SETTINGS = preload("res://screens/settings_panel.gd")
const CHRONICLES_SCENE = preload("res://screens/chronicles_overlay.tscn")

const CHAR_DB = preload("res://core/data/weapons/character_database.gd")
const WEAPON_DB = preload("res://core/data/weapons/weapon_database.gd")

const ARENA := "res://core/game_arena.tscn"
const DIORAMA_DIR := "res://assets/ui/menu/diorama/"

# Matte Obsidian Iron Palette (zero neon halos)
const COL_OBSIDIAN := Color("#13151c")
const COL_OBSIDIAN_HOVER := Color("#1e212d")
const COL_OBSIDIAN_SELECTED := Color("#231e18")
const COL_ENDLESS_FILL := Color("#261217")
const COL_ENDLESS_HOVER := Color("#36161d")
const COL_BRONZE_DIM := Color("#5c4d35")
const COL_BRONZE := Color("#a98d5c")
const COL_BRONZE_BRIGHT := Color("#e4c88c")
const COL_CRIMSON_RIM := Color("#c94b54")
const COL_CRIMSON_BRIGHT := Color("#ee6d75")
const COL_IVORY := Color("#f0eee6")
const COL_IVORY_MUTED := Color("#b6b0a2")
const COL_LOCKED := Color("#74716a")

const HERO_CLOTH_PIN_X := {
	"frey": 0.50,
	"kyle": 0.40,
	"shirou": 0.48,
}

const SLOT_HEADINGS := {
	"frey": ["PRIMARY (LMB) · SWORD", "SECONDARY (RMB) · BOW"],
	"kyle": ["PRIMARY (LMB) · AURA FORM", "SECONDARY (RMB) · PROJECTION"],
	"shirou": ["PRIMARY (LMB) · SPEAR", "SECONDARY (RMB) · TACTICAL KIT"],
}

const KYLE_FX_CONFIG := {
	"aura_nocturneclaw": {"pos": Vector2(-30, -56), "tint": Color("#38b6ff")},
	"aura_greatsword": {"pos": Vector2(-38, -46), "tint": Color("#5ce8ff")},
	"aura_phantompalm": {"pos": Vector2(-34, -56), "tint": Color("#74f0ff")},
}

@onready var pixel_viewport: SubViewport = $PixelViewport
@onready var diorama_camera: Camera2D = $PixelViewport/DioramaCamera
@onready var sky_backdrop: Sprite2D = $PixelViewport/SkyBackdrop
@onready var clouds_far: Sprite2D = $PixelViewport/CloudsFar
@onready var clouds_near: Sprite2D = $PixelViewport/CloudsNear
@onready var citadel_group: Node2D = $PixelViewport/CitadelGroup
@onready var citadel_mid: Sprite2D = $PixelViewport/CitadelGroup/CitadelMid
@onready var citadel_windows: Sprite2D = $PixelViewport/CitadelGroup/CitadelWindows
@onready var monolith_1: Sprite2D = $PixelViewport/CitadelGroup/Monolith1
@onready var monolith_2: Sprite2D = $PixelViewport/CitadelGroup/Monolith2
@onready var monolith_3: Sprite2D = $PixelViewport/CitadelGroup/Monolith3
@onready var lightning_layer: Node2D = $PixelViewport/LightningLayer
@onready var bolt_glow_1: Line2D = $PixelViewport/LightningLayer/BoltGlow1
@onready var bolt_core_1: Line2D = $PixelViewport/LightningLayer/BoltCore1
@onready var bolt_glow_2: Line2D = $PixelViewport/LightningLayer/BoltGlow2
@onready var bolt_core_2: Line2D = $PixelViewport/LightningLayer/BoltCore2
@onready var ruins_mid: Sprite2D = $PixelViewport/RuinsMid
@onready var embers_far: GPUParticles2D = $PixelViewport/EmbersFar
@onready var hero_stage: Node2D = $PixelViewport/HeroStage
@onready var secondary_back_socket: Sprite2D = $PixelViewport/HeroStage/SecondaryBackSocket
@onready var secondary_glow_sprite: Sprite2D = $PixelViewport/HeroStage/SecondaryBackSocket/SecondaryGlowSprite
@onready var wind_cloth_sprite: Sprite2D = $PixelViewport/HeroStage/WindClothSprite
@onready var body_sprite: Sprite2D = $PixelViewport/HeroStage/BodySprite
@onready var primary_hand_socket: Node2D = $PixelViewport/HeroStage/PrimaryHandSocket
@onready var primary_weapon_sprite: Sprite2D = $PixelViewport/HeroStage/PrimaryHandSocket/PrimaryWeaponSprite
@onready var primary_glow_sprite: Sprite2D = $PixelViewport/HeroStage/PrimaryHandSocket/PrimaryGlowSprite
@onready var kyle_spectral_fx: Node2D = $PixelViewport/HeroStage/PrimaryHandSocket/KyleSpectralFX
@onready var blue_flame_particles: GPUParticles2D = $PixelViewport/HeroStage/PrimaryHandSocket/KyleSpectralFX/BlueFlameParticles
@onready var aura_sparks: GPUParticles2D = $PixelViewport/HeroStage/PrimaryHandSocket/KyleSpectralFX/AuraSparks
@onready var cliff_fg: Sprite2D = $PixelViewport/CliffFG
@onready var hanging_lantern_pivot: Node2D = $PixelViewport/HangingLanternPivot
@onready var lantern_glow: Sprite2D = $PixelViewport/HangingLanternPivot/LanternGlow
@onready var embers_near: GPUParticles2D = $PixelViewport/EmbersNear

@onready var diorama_display: TextureRect = $DioramaDisplay
@onready var left_scrim: TextureRect = $UILayer/UIRoot/LeftScrim
@onready var safe_margin: MarginContainer = $UILayer/UIRoot/SafeMargin
@onready var left_column: VBoxContainer = $UILayer/UIRoot/SafeMargin/LeftColumn
@onready var title_view: VBoxContainer = $UILayer/UIRoot/SafeMargin/LeftColumn/ViewHolder/TitleView
@onready var loadout_view: VBoxContainer = $UILayer/UIRoot/SafeMargin/LeftColumn/ViewHolder/LoadoutView
@onready var footer_label: Label = $UILayer/UIRoot/SafeMargin/LeftColumn/Footer
@onready var modal_host: Control = $UILayer/UIRoot/ModalHost
@onready var blackout: ColorRect = $Blackout

var _characters: Array[Dictionary] = []
var _selected_char_id: String = "frey"
var _weapon_picks: Dictionary = {}
var _texture_cache: Dictionary = {}

var _play_btn: ObsidianMenuButton
var _endless_btn: ObsidianMenuButton
var _endless_lock_note: Label
var _chronicles_btn: ObsidianMenuButton
var _settings_btn: ObsidianMenuButton
var _exit_btn: ObsidianMenuButton

var _loadout_mode_lbl: Label
var _char_tiles: Array[ObsidianOptionTile] = []
var _primary_header: Label
var _primary_tiles: Array[ObsidianOptionTile] = []
var _secondary_header: Label
var _secondary_tiles: Array[ObsidianOptionTile] = []
var _char_summary: RichTextLabel
var _primary_summary: RichTextLabel
var _secondary_summary: RichTextLabel
var _back_btn: ObsidianMenuButton
var _start_btn: ObsidianMenuButton

var loadout: bool = false
var endless: bool = false
var launching: bool = false
var _dev_endless_override: bool = false
var _hovering_endless: bool = false
var _endless_preview: bool = false
var _endless_blend: float = 0.0
var _active_modal: Control
var _restore_focus: Control

var _elapsed: float = 0.0
var _parallax_norm: Vector2 = Vector2.ZERO
var _lightning_cooldown: float = 3.2
var _lightning_flash: float = 0.0
var _swap_flash: float = 0.0
var _dev_note_timer: float = 0.0

var _base_positions: Dictionary = {}
var _monolith_bases: Dictionary = {}
var _tint_tween: Tween
var _flash_tween: Tween
var _slide_tween: Tween
var _lightning_tween: Tween


# =============================================================================
# Matte Obsidian UI Controls (strictly anti-slop, zero neon halos)
# =============================================================================
class ObsidianMenuButton extends Button:
	var variant: String = "standard" # "standard" | "gold" | "crimson"
	var _hovered: bool = false
	var _pressed_down: bool = false

	func _init(caption: String = "", callback: Callable = Callable(), btn_variant: String = "standard", use_serif: bool = true) -> void:
		text = caption
		variant = btn_variant
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(344, 46)
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for ck in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ck, Color.TRANSPARENT)
		add_theme_font_override("font", GothicUI.display_tracked(2) if use_serif else GothicUI.UI_FONT_BOLD)
		add_theme_font_size_override("font_size", 18 if use_serif else 15)

		if callback.is_valid():
			pressed.connect(func() -> void:
				GothicUI.play_cue(self)
				callback.call()
			)
		mouse_entered.connect(func() -> void:
			_hovered = true
			if not disabled and focus_mode != Control.FOCUS_NONE:
				grab_focus()
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		button_down.connect(func() -> void:
			_pressed_down = true
			queue_redraw()
		)
		button_up.connect(func() -> void:
			_pressed_down = false
			queue_redraw()
		)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DISABLED or what == NOTIFICATION_ENABLED:
			mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if disabled else Control.CURSOR_POINTING_HAND
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 16.0 or r.size.y < 16.0:
			return
		var y_shift := 1.0 if _pressed_down and not disabled else 0.0
		var box := Rect2(Vector2(1.0, 1.0 + y_shift), r.size - Vector2(2.0, 2.0))
		var focused := has_focus()
		var is_crimson := variant == "crimson"
		var is_gold := variant == "gold"

		var fill := COL_OBSIDIAN
		var border := COL_BRONZE if is_gold else (Color("#6d363c") if is_crimson else COL_BRONZE_DIM)
		var border_w := 1.0

		if disabled:
			fill = Color("#0f1117")
			border = Color("#34312b")
		elif focused:
			fill = COL_ENDLESS_HOVER if is_crimson else COL_OBSIDIAN_HOVER
			border = COL_CRIMSON_BRIGHT if is_crimson else COL_BRONZE_BRIGHT
			border_w = 2.0
		elif _hovered:
			fill = COL_ENDLESS_FILL if is_crimson else COL_OBSIDIAN_HOVER
			border = COL_CRIMSON_RIM if is_crimson else COL_BRONZE
			border_w = 1.5
		elif is_crimson:
			fill = Color("#1b1116")
		elif is_gold:
			fill = Color("#191714")

		if _pressed_down and not disabled:
			fill = fill.darkened(0.18)

		draw_rect(box, fill, true)
		draw_rect(box, border, false, border_w)

		# Subtle inner iron hairline
		draw_rect(box.grow(-3.0), Color(border.r, border.g, border.b, 0.25), false, 1.0)

		var cy := box.position.y + box.size.y * 0.5
		if disabled:
			var lp := Vector2(box.position.x + 18.0, cy + 1.0)
			draw_arc(lp + Vector2(0, -3.5), 3.0, PI, TAU, 10, COL_LOCKED, 1.2, true)
			draw_rect(Rect2(lp + Vector2(-4.0, -2.5), Vector2(8.0, 6.5)), Color("#181a22"), true)
			draw_rect(Rect2(lp + Vector2(-4.0, -2.5), Vector2(8.0, 6.5)), COL_LOCKED, false, 1.0)
		elif focused:
			var reticle_col := COL_CRIMSON_BRIGHT if is_crimson else COL_BRONZE_BRIGHT
			GothicUI.draw_diamond(self, Vector2(box.position.x + 15.0, cy), 4.0, reticle_col, Color("#141210"))

		var text_col := COL_LOCKED if disabled else (Color("#fff8ea") if focused else COL_IVORY)
		var fnt := get_theme_font("font")
		var fsz := get_theme_font_size("font_size")
		var ty := cy + (fnt.get_ascent(fsz) - fnt.get_descent(fsz)) * 0.5
		GothicUI.draw_crisp_text(self, fnt, Vector2(0.0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsz, text_col, 1, Vector2(0.0, 1.0))


class ObsidianOptionTile extends Button:
	var selected: bool = false
	var endless_mode: bool = false
	var accent: Color = COL_BRONZE
	var _hovered: bool = false

	func _init(caption: String = "", callback: Callable = Callable()) -> void:
		text = caption
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(114, 38)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for ck in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ck, Color.TRANSPARENT)
		add_theme_font_override("font", GothicUI.UI_FONT_BOLD)
		add_theme_font_size_override("font_size", 11)

		if callback.is_valid():
			pressed.connect(func() -> void:
				GothicUI.play_cue(self)
				callback.call()
			)
		mouse_entered.connect(func() -> void:
			_hovered = true
			if not disabled and focus_mode != Control.FOCUS_NONE:
				grab_focus()
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func set_tile_state(caption: String, is_sel: bool, is_endless: bool, accent_col: Color = COL_BRONZE) -> void:
		text = caption
		selected = is_sel
		endless_mode = is_endless
		accent = accent_col
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 16.0 or r.size.y < 16.0:
			return
		var box := r.grow(-1.0)
		var focused := has_focus()

		var fill := COL_OBSIDIAN
		var border := COL_BRONZE_DIM
		var border_w := 1.0

		if selected:
			fill = COL_ENDLESS_FILL if endless_mode else COL_OBSIDIAN_SELECTED
			border = COL_CRIMSON_BRIGHT if endless_mode else COL_BRONZE
			border_w = 2.0
		elif focused:
			fill = COL_OBSIDIAN_HOVER
			border = COL_BRONZE_BRIGHT
			border_w = 2.0
		elif _hovered:
			fill = COL_OBSIDIAN_HOVER
			border = COL_BRONZE
			border_w = 1.0

		draw_rect(box, fill, true)
		draw_rect(box, border, false, border_w)

		# Crisp 3px accent marker at top-left when selected
		if selected:
			draw_rect(Rect2(box.position + Vector2(3, 3), Vector2(4, box.size.y - 6)), accent, true)

		if focused and not selected:
			draw_rect(box.grow(-3.0), Color(COL_BRONZE_BRIGHT.r, COL_BRONZE_BRIGHT.g, COL_BRONZE_BRIGHT.b, 0.45), false, 1.0)

		var fnt := get_theme_font("font")
		var fsz := get_theme_font_size("font_size")
		var cy := box.position.y + box.size.y * 0.5
		var ty := cy + (fnt.get_ascent(fsz) - fnt.get_descent(fsz)) * 0.5
		var text_col := COL_BRONZE_BRIGHT if (selected and not endless_mode) else (Color("#ffd8da") if (selected and endless_mode) else (COL_IVORY if focused or _hovered else COL_IVORY_MUTED))
		GothicUI.draw_crisp_text(self, fnt, Vector2(4.0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8.0, fsz, text_col, 1, Vector2(0.0, 1.0))


# =============================================================================
# Lifecycle
# =============================================================================
func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	PREFS.apply()
	add_child(AUDIO.new())

	# Lock SubViewport rendering & display
	pixel_viewport.size = Vector2i(480, 270)
	pixel_viewport.snap_2d_transforms_to_pixel = true
	pixel_viewport.snap_2d_vertices_to_pixel = true
	pixel_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	diorama_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	diorama_display.texture = pixel_viewport.get_texture()

	_cache_base_positions()
	_characters = CHAR_DB.get_all_characters()
	_init_picks_from_state()
	_build_title_view()
	_build_loadout_view()

	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)

	_apply_hero_visuals(false)
	_show_title_view(false)

	if UI.open_loadout_on_menu:
		UI.open_loadout_on_menu = false
		_open_loadout(GameState.is_endless and _is_endless_available())
	elif UI.return_to_endless:
		UI.return_to_endless = false
		if _is_endless_available() and is_instance_valid(_endless_btn):
			_endless_btn.grab_focus()
			_refresh_endless_preview()


func _cache_base_positions() -> void:
	_base_positions = {
		"sky": sky_backdrop.position,
		"cfar": clouds_far.position,
		"cnear": clouds_near.position,
		"citadel": citadel_group.position,
		"lightning": lightning_layer.position,
		"ruins": ruins_mid.position,
		"hero": hero_stage.position,
		"cliff": cliff_fg.position,
		"lantern": hanging_lantern_pivot.position,
	}
	_monolith_bases = {
		monolith_1: monolith_1.position,
		monolith_2: monolith_2.position,
		monolith_3: monolith_3.position,
	}


func _process(delta: float) -> void:
	_elapsed += delta
	if _dev_note_timer > 0.0:
		_dev_note_timer -= delta
		if _dev_note_timer <= 0.0:
			_update_footer()

	if launching:
		return

	# Smooth mouse parallax (-1..1), quantized cleanly to whole pixels per depth plane
	var vp_rect := get_viewport_rect()
	var target_norm := Vector2.ZERO
	if vp_rect.size.x > 0.0 and vp_rect.size.y > 0.0:
		var m := get_viewport().get_mouse_position()
		target_norm = Vector2(
			clampf((m.x / vp_rect.size.x) * 2.0 - 1.0, -1.0, 1.0),
			clampf((m.y / vp_rect.size.y) * 2.0 - 1.0, -1.0, 1.0)
		)
	var reduced := _is_reduced_motion()
	var parallax_amp := 2.0 if reduced else 6.0
	_parallax_norm = _parallax_norm.lerp(target_norm, clampf(delta * 5.0, 0.0, 1.0))

	sky_backdrop.position = _snapped_offset("sky", _parallax_norm * (parallax_amp * 0.16))
	clouds_far.position = _snapped_offset("cfar", _parallax_norm * (parallax_amp * 0.34))
	clouds_near.position = _snapped_offset("cnear", _parallax_norm * (parallax_amp * 0.50))
	citadel_group.position = _snapped_offset("citadel", _parallax_norm * (parallax_amp * 0.58))
	lightning_layer.position = _snapped_offset("lightning", _parallax_norm * (parallax_amp * 0.58))
	ruins_mid.position = _snapped_offset("ruins", _parallax_norm * (parallax_amp * 0.75))
	hero_stage.position = _snapped_offset("hero", _parallax_norm * parallax_amp)
	cliff_fg.position = _snapped_offset("cliff", _parallax_norm * parallax_amp)
	hanging_lantern_pivot.position = _snapped_offset("lantern", _parallax_norm * parallax_amp)

	# Staggered floating monoliths (quantized to integer pixels)
	monolith_1.position = (_monolith_bases[monolith_1] as Vector2) + Vector2(0.0, roundf(sin(_elapsed * 1.45) * 3.5))
	monolith_2.position = (_monolith_bases[monolith_2] as Vector2) + Vector2(0.0, roundf(sin(_elapsed * 1.15 + 1.8) * 4.0))
	monolith_3.position = (_monolith_bases[monolith_3] as Vector2) + Vector2(0.0, roundf(sin(_elapsed * 1.65 + 3.4) * 3.0))

	# Unshaded citadel window & crystal shimmer
	var win_flicker := 0.84 + 0.16 * sin(_elapsed * 3.7) * cos(_elapsed * 1.3)
	citadel_windows.modulate.a = win_flicker

	# Hanging lantern sine swing + warm radial glow flicker
	var wind_gust := sin(_elapsed * 1.8) * 0.065 + sin(_elapsed * 4.1) * 0.02
	hanging_lantern_pivot.rotation = wind_gust
	lantern_glow.modulate.a = 0.58 + 0.14 * sin(_elapsed * 6.3 + 0.4)

	# Quantized 1 px hero breathing (feet remain planted)
	var breath_px := roundf(sin(_elapsed * 2.1) * 0.5)
	var breath_vec := Vector2(0.0, breath_px)
	body_sprite.position = breath_vec
	wind_cloth_sprite.position = breath_vec
	primary_hand_socket.position = breath_vec
	secondary_back_socket.position = breath_vec

	# Kyle live blue-fire pulse
	if _selected_char_id == "kyle" and kyle_spectral_fx.visible:
		var pulse := 0.85 + 0.15 * sin(_elapsed * 9.5)
		primary_glow_sprite.modulate.a = pulse

	# Procedural lightning every 4.5s - 9.0s
	_lightning_cooldown -= delta
	if _lightning_cooldown <= 0.0:
		_trigger_lightning()
		_lightning_cooldown = randf_range(4.5, 9.0)


func _snapped_offset(key: String, delta_vec: Vector2) -> Vector2:
	var base: Vector2 = _base_positions.get(key, Vector2.ZERO)
	return Vector2(roundf(base.x + delta_vec.x), roundf(base.y + delta_vec.y))


# =============================================================================
# Loadout State & Hero Socket Swapping
# =============================================================================
func _init_picks_from_state() -> void:
	_selected_char_id = CHAR_DB.resolve_id(GameState.get_canonical_character_id())
	for char_data in _characters:
		var cid := String(char_data["id"])
		var pri := String(char_data.get("default_primary", ""))
		var sec := String(char_data.get("default_secondary", ""))
		if cid == _selected_char_id:
			var cur_pri: Dictionary = WEAPON_DB.WEAPONS.get(GameState.selected_primary, {})
			if String(cur_pri.get("character_id", "")) == cid and String(cur_pri.get("slot", "")) == "primary":
				pri = GameState.selected_primary
			var cur_sec: Dictionary = WEAPON_DB.WEAPONS.get(GameState.selected_secondary, {})
			if String(cur_sec.get("character_id", "")) == cid and String(cur_sec.get("slot", "")) == "secondary":
				sec = GameState.selected_secondary
		_weapon_picks[cid] = {"primary": pri, "secondary": sec}


func _load_tex(rel_path: String) -> Texture2D:
	var full := DIORAMA_DIR + rel_path
	if _texture_cache.has(full):
		return _texture_cache[full]
	if not ResourceLoader.exists(full):
		return null
	var tex := load(full) as Texture2D
	_texture_cache[full] = tex
	return tex


func _apply_hero_visuals(play_flash: bool) -> void:
	var char_data: Dictionary = CHAR_DB.get_character(_selected_char_id)
	var picks: Dictionary = _weapon_picks.get(_selected_char_id, {})
	var pri_id := String(picks.get("primary", char_data.get("default_primary", "")))
	var sec_id := String(picks.get("secondary", char_data.get("default_secondary", "")))

	GameState.selected_character = _selected_char_id
	GameState.selected_primary = pri_id
	GameState.selected_secondary = sec_id

	body_sprite.texture = _load_tex("heroes/%s_body.png" % _selected_char_id)
	wind_cloth_sprite.texture = _load_tex("heroes/%s_cloth.png" % _selected_char_id)
	(wind_cloth_sprite.material as ShaderMaterial).set_shader_parameter("pin_x", float(HERO_CLOTH_PIN_X.get(_selected_char_id, 0.48)))

	primary_weapon_sprite.texture = _load_tex("weapons/%s.png" % pri_id)
	primary_glow_sprite.texture = _load_tex("weapons/%s_glow.png" % pri_id)
	primary_glow_sprite.visible = primary_glow_sprite.texture != null
	primary_glow_sprite.modulate = Color.WHITE

	secondary_back_socket.texture = _load_tex("weapons/%s.png" % sec_id)
	secondary_glow_sprite.texture = _load_tex("weapons/%s_glow.png" % sec_id)
	secondary_glow_sprite.visible = secondary_glow_sprite.texture != null

	var is_kyle := _selected_char_id == "kyle"
	kyle_spectral_fx.visible = is_kyle
	blue_flame_particles.emitting = is_kyle
	aura_sparks.emitting = is_kyle
	if is_kyle:
		var fx_cfg: Dictionary = KYLE_FX_CONFIG.get(pri_id, {"pos": Vector2(-30, -56), "tint": Color("#38b6ff")})
		blue_flame_particles.position = fx_cfg["pos"]
		aura_sparks.position = (fx_cfg["pos"] as Vector2) + Vector2(-4, 6)
		kyle_spectral_fx.modulate = (fx_cfg["tint"] as Color).lerp(Color.WHITE, 0.55)

	if play_flash:
		_trigger_swap_flash()


func _trigger_swap_flash() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	var dur := 0.08 if _is_reduced_motion() else 0.12
	_set_swap_flash(1.0)
	hero_stage.scale = Vector2(1.03, 0.97)
	_flash_tween = create_tween().set_parallel(true)
	_flash_tween.tween_method(_set_swap_flash, 1.0, 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tween.tween_property(hero_stage, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_swap_flash(val: float) -> void:
	_swap_flash = val
	for node in [body_sprite, wind_cloth_sprite, primary_weapon_sprite, secondary_back_socket]:
		var mat := node.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("swap_flash", val)


# =============================================================================
# Left-Third Matte Obsidian UI Construction
# =============================================================================
func _build_title_view() -> void:
	for child in title_view.get_children():
		title_view.remove_child(child)
		child.queue_free()

	var title_box := VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 4)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_view.add_child(title_box)

	var line_top := GothicUI.make_label("UNTIL THE", 20, true, COL_BRONZE, HORIZONTAL_ALIGNMENT_CENTER)
	var line_main := GothicUI.make_label("CRIMSON FALLS", 32, true, COL_IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	title_box.add_child(line_top)
	title_box.add_child(line_main)
	title_box.add_child(GothicUI.GothicDivider.new("diamond", 14.0))

	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 9)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_view.add_child(stack)

	_play_btn = ObsidianMenuButton.new("PLAY", _open_loadout.bind(false), "gold", true)
	_endless_btn = ObsidianMenuButton.new("ENDLESS MODE", _open_loadout.bind(true), "crimson", true)
	_chronicles_btn = ObsidianMenuButton.new("ACHIEVEMENTS", _open_chronicles, "standard", true)
	_settings_btn = ObsidianMenuButton.new("SETTINGS", _open_settings, "standard", true)
	_exit_btn = ObsidianMenuButton.new("EXIT", _open_confirm_exit, "standard", true)

	for btn in [_play_btn, _endless_btn, _chronicles_btn, _settings_btn, _exit_btn]:
		stack.add_child(btn)
		if btn == _endless_btn:
			_endless_lock_note = GothicUI.make_label("Clear 15:00 to unlock Endless Mode", 12, false, COL_IVORY_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			_endless_lock_note.custom_minimum_size.y = 18
			stack.add_child(_endless_lock_note)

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

	_sync_endless_lock_ui()


func _sync_endless_lock_ui() -> void:
	var unlocked := _is_endless_available()
	if is_instance_valid(_endless_btn):
		_endless_btn.disabled = not unlocked
		_endless_btn.tooltip_text = "Dev unlock active [F9]" if (_dev_endless_override and not GameState.endless_unlocked) else ""
	if is_instance_valid(_endless_lock_note):
		_endless_lock_note.visible = not unlocked

	var nav_ring: Array[Control] = [_play_btn]
	if unlocked:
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

	var header := GothicUI.make_label("LOADOUT", 24, true, COL_BRONZE_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	loadout_view.add_child(header)

	_loadout_mode_lbl = GothicUI.make_label("STANDARD · 15:00", 12, true, COL_IVORY_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	loadout_view.add_child(_loadout_mode_lbl)
	loadout_view.add_child(GothicUI.GothicDivider.new("plain", 8.0))

	# Character row
	loadout_view.add_child(_make_section_label("CHARACTER"))
	var char_row := HBoxContainer.new()
	char_row.add_theme_constant_override("separation", 8)
	loadout_view.add_child(char_row)
	for c_data in _characters:
		var cid := String(c_data["id"])
		var tile := ObsidianOptionTile.new(String(c_data["name"]).to_upper(), _pick_character.bind(cid))
		char_row.add_child(tile)
		_char_tiles.append(tile)

	_char_summary = GothicUI.make_rich_summary(13, 22.0)
	loadout_view.add_child(_char_summary)

	# Primary row
	_primary_header = _make_section_label("PRIMARY (LMB)")
	loadout_view.add_child(_primary_header)
	var pri_row := HBoxContainer.new()
	pri_row.add_theme_constant_override("separation", 8)
	loadout_view.add_child(pri_row)
	for i in 3:
		var tile := ObsidianOptionTile.new("", _pick_weapon_index.bind("primary", i))
		pri_row.add_child(tile)
		_primary_tiles.append(tile)

	_primary_summary = GothicUI.make_rich_summary(13, 40.0)
	loadout_view.add_child(_primary_summary)

	# Secondary row
	_secondary_header = _make_section_label("SECONDARY (RMB)")
	loadout_view.add_child(_secondary_header)
	var sec_row := HBoxContainer.new()
	sec_row.add_theme_constant_override("separation", 8)
	loadout_view.add_child(sec_row)
	for i in 3:
		var tile := ObsidianOptionTile.new("", _pick_weapon_index.bind("secondary", i))
		sec_row.add_child(tile)
		_secondary_tiles.append(tile)

	_secondary_summary = GothicUI.make_rich_summary(13, 40.0)
	loadout_view.add_child(_secondary_summary)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loadout_view.add_child(spacer)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	loadout_view.add_child(actions)

	_back_btn = ObsidianMenuButton.new("BACK", _back, "standard", true)
	_back_btn.custom_minimum_size = Vector2(140, 44)
	_back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_back_btn)

	_start_btn = ObsidianMenuButton.new("START", _start, "gold", true)
	_start_btn.custom_minimum_size = Vector2(180, 44)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_start_btn)

	_wire_loadout_focus()


func _make_section_label(caption: String) -> Label:
	var lbl := GothicUI.make_label(caption, 12, true, COL_BRONZE, HORIZONTAL_ALIGNMENT_LEFT)
	lbl.custom_minimum_size.y = 18
	return lbl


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
			node.focus_neighbor_top = prev_row[mini(c_idx, prev_row.size() - 1)].get_path()
			node.focus_neighbor_bottom = next_row[mini(c_idx, next_row.size() - 1)].get_path()


func _sync_loadout_ui() -> void:
	var char_data: Dictionary = CHAR_DB.get_character(_selected_char_id)
	var picks: Dictionary = _weapon_picks.get(_selected_char_id, {})
	var pri_id := String(picks.get("primary", char_data.get("default_primary", "")))
	var sec_id := String(picks.get("secondary", char_data.get("default_secondary", "")))

	for i in _characters.size():
		var cid := String(_characters[i]["id"])
		var cname := String(_characters[i]["name"]).to_upper()
		_char_tiles[i].set_tile_state(cname, cid == _selected_char_id, endless, COL_CRIMSON_BRIGHT if endless else COL_BRONZE_BRIGHT)

	var spd_pct := roundi(float(char_data.get("speed_percent", 1.0)) * 100.0)
	_char_summary.text = "[color=#f0eee6]%s[/color]  [color=#8c7a56]·[/color]  [b][color=#e4c88c]HP %d · SPD %d%% · GRD %d[/color][/b]" % [
		String(char_data.get("title", "")),
		int(char_data.get("max_hp", 100)),
		spd_pct,
		int(char_data.get("max_guard", 100)),
	]

	var headings: Array = SLOT_HEADINGS.get(_selected_char_id, ["PRIMARY (LMB)", "SECONDARY (RMB)"])
	_primary_header.text = String(headings[0])
	_secondary_header.text = String(headings[1])

	var pri_ids: Array = char_data.get("primary_ids", [])
	for i in _primary_tiles.size():
		if i < pri_ids.size():
			var wid := String(pri_ids[i])
			var w: Dictionary = WEAPON_DB.get_weapon(wid, _selected_char_id, "primary")
			var wname := String(w.get("name", wid)).to_upper()
			_primary_tiles[i].set_tile_state(wname, wid == pri_id, endless, w.get("color", COL_BRONZE_BRIGHT))
			_primary_tiles[i].tooltip_text = String(w.get("description", ""))
	var active_pri: Dictionary = WEAPON_DB.get_weapon(pri_id, _selected_char_id, "primary")
	_primary_summary.text = "[b][color=#e4c88c]%s[/color][/b]  [color=#8c7a56]·[/color]  [color=#e4dfd4]%s[/color]" % [
		String(active_pri.get("name", "")),
		String(active_pri.get("description", "")),
	]

	var sec_ids: Array = char_data.get("secondary_ids", [])
	for i in _secondary_tiles.size():
		if i < sec_ids.size():
			var wid := String(sec_ids[i])
			var w: Dictionary = WEAPON_DB.get_weapon(wid, _selected_char_id, "secondary")
			var wname := String(w.get("name", wid)).to_upper()
			_secondary_tiles[i].set_tile_state(wname, wid == sec_id, endless, w.get("color", COL_BRONZE_BRIGHT))
			_secondary_tiles[i].tooltip_text = String(w.get("description", ""))
	var active_sec: Dictionary = WEAPON_DB.get_weapon(sec_id, _selected_char_id, "secondary")
	_secondary_summary.text = "[b][color=#e4c88c]%s[/color][/b]  [color=#8c7a56]·[/color]  [color=#e4dfd4]%s[/color]" % [
		String(active_sec.get("name", "")),
		String(active_sec.get("description", "")),
	]


# =============================================================================
# View Transitions & Interactive Actions
# =============================================================================
func _show_title_view(animate: bool) -> void:
	loadout = false
	_hovering_endless = false
	title_view.show()
	loadout_view.hide()
	_sync_endless_lock_ui()
	_update_footer()
	_set_endless_mood(false)
	if is_instance_valid(_play_btn):
		_play_btn.grab_focus()
	if animate:
		_animate_view_enter(title_view)


func _open_loadout(is_endless: bool) -> void:
	if launching or (is_endless and not _is_endless_available()):
		return
	endless = is_endless
	GameState.is_endless = endless
	loadout = true
	title_view.hide()
	loadout_view.show()

	_loadout_mode_lbl.text = "ENDLESS · BLOOD ABYSS" if endless else "STANDARD · 15:00"
	_loadout_mode_lbl.add_theme_color_override("font_color", COL_CRIMSON_BRIGHT if endless else COL_IVORY_MUTED)
	_start_btn.variant = "crimson" if endless else "gold"
	_start_btn.queue_redraw()

	_update_footer()
	_sync_loadout_ui()
	_apply_hero_visuals(false)
	_set_endless_mood(endless)
	_animate_view_enter(loadout_view)
	_start_btn.grab_focus()


func _pick_character(cid: String) -> void:
	if launching:
		return
	_selected_char_id = CHAR_DB.resolve_id(cid)
	_sync_loadout_ui()
	_apply_hero_visuals(true)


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
	_sync_loadout_ui()
	_apply_hero_visuals(true)


func _back() -> void:
	if launching or _active_modal != null:
		return
	_show_title_view(true)


func _start() -> void:
	if launching or _active_modal != null:
		return
	launching = true
	GothicUI.set_subtree_interactive(left_column, false)
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()

	var reduced := _is_reduced_motion()
	var start_pos := hero_stage.position
	var target_pos := Vector2(236.0, 134.0)
	var base_cam := diorama_camera.position

	var launch_tw := create_tween().set_parallel(true)
	# Slide left UI & scrim away cleanly
	launch_tw.tween_property(left_column, "position:x", -440.0, 0.16 if reduced else 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	launch_tw.tween_property(left_column, "modulate:a", 0.0, 0.14 if reduced else 0.22)
	launch_tw.tween_property(left_scrim, "modulate:a", 0.0, 0.18 if reduced else 0.26)

	if not reduced:
		# Crouch anticipation -> parabolic heroic leap toward distant Sanctum citadel
		launch_tw.tween_property(hero_stage, "scale", Vector2(1.08, 0.86), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		launch_tw.tween_method(func(t: float) -> void:
			var p := start_pos.lerp(target_pos, t)
			p.y -= 46.0 * sin(PI * t)
			hero_stage.position = p
			var s := lerpf(1.0, 0.16, t * t * 0.7 + t * 0.3)
			hero_stage.scale = Vector2(s, s)
			hero_stage.modulate.a = clampf(1.0 - maxf(0.0, (t - 0.72) / 0.28), 0.0, 1.0)
		, 0.0, 1.0, 0.56).set_delay(0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		launch_tw.tween_property(diorama_camera, "zoom", Vector2(1.18, 1.18), 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		launch_tw.tween_property(diorama_camera, "position", base_cam.lerp(Vector2(228.0, 128.0), 0.65), 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# Fade to black over 0.70s
	launch_tw.tween_property(blackout, "modulate:a", 1.0, 0.25 if reduced else 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await launch_tw.finished

	GameState.reset_run_stats()
	UI.switch_scene(get_tree(), ARENA)


func _animate_view_enter(view: Control) -> void:
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	var dur := 0.08 if _is_reduced_motion() else 0.16
	view.modulate.a = 0.25
	view.offset_transform_enabled = true
	view.offset_transform_position = Vector2(0.0 if _is_reduced_motion() else -16.0, 0.0)
	_slide_tween = create_tween().set_parallel(true)
	_slide_tween.tween_property(view, "offset_transform_position", Vector2.ZERO, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(view, "modulate:a", 1.0, dur)


# =============================================================================
# Endless Crimson Shift & Procedural Lightning
# =============================================================================
func _is_endless_available() -> bool:
	return GameState.endless_unlocked or _dev_endless_override


func _refresh_endless_preview() -> void:
	if not loadout and _active_modal == null and is_instance_valid(_endless_btn) and not _endless_btn.is_queued_for_deletion():
		if _is_endless_available():
			_set_endless_mood(_hovering_endless or _endless_btn.has_focus())
		else:
			_set_endless_mood(false)


func _set_endless_mood(active: bool) -> void:
	if _endless_preview == active:
		return
	_endless_preview = active
	if _tint_tween and _tint_tween.is_valid():
		_tint_tween.kill()
	var dur := 0.16 if _is_reduced_motion() else 0.35
	_tint_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tint_tween.tween_method(_apply_endless_blend, _endless_blend, 1.0 if active else 0.0, dur)


func _apply_endless_blend(t: float) -> void:
	_endless_blend = t
	for node in [sky_backdrop, clouds_far, clouds_near, body_sprite, wind_cloth_sprite, primary_weapon_sprite, secondary_back_socket]:
		var mat := node.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("endless_blend", t)

	var abyss_env := Color(1.06, 0.62, 0.66, 1.0)
	citadel_mid.modulate = Color.WHITE.lerp(abyss_env, t)
	ruins_mid.modulate = Color.WHITE.lerp(abyss_env, t)
	cliff_fg.modulate = Color.WHITE.lerp(Color(1.0, 0.72, 0.74, 1.0), t)
	monolith_1.modulate = Color.WHITE.lerp(Color(1.18, 0.56, 0.60, 1.0), t)
	monolith_2.modulate = Color.WHITE.lerp(Color(1.18, 0.56, 0.60, 1.0), t)
	monolith_3.modulate = Color.WHITE.lerp(Color(1.12, 0.62, 0.66, 1.0), t)
	embers_far.modulate = Color.WHITE.lerp(Color(1.1, 0.38, 0.42, 1.0), t)
	embers_near.modulate = Color.WHITE.lerp(Color(1.1, 0.38, 0.42, 1.0), t)


func _trigger_lightning() -> void:
	if _lightning_tween and _lightning_tween.is_valid():
		_lightning_tween.kill()

	var reduced := _is_reduced_motion()
	var peak := 0.35 if reduced else 1.0

	# Build 2 pixel-stepped jagged forks behind citadel/ruins
	var x1 := float(randi_range(135, 315))
	var pts1 := _build_lightning_points(x1, 8.0, randf_range(138.0, 178.0), 8)
	bolt_core_1.points = pts1
	bolt_glow_1.points = pts1
	bolt_core_1.visible = true
	bolt_glow_1.visible = true

	var branch_idx := clampi(pts1.size() / 2, 1, maxi(1, pts1.size() - 2))
	var start2 := pts1[branch_idx]
	var pts2 := _build_lightning_points(start2.x, start2.y, start2.y + randf_range(28.0, 52.0), 4)
	bolt_core_2.points = pts2
	bolt_glow_2.points = pts2
	bolt_core_2.visible = true
	bolt_glow_2.visible = true

	# Double flicker over ~0.16s
	_lightning_tween = create_tween()
	_lightning_tween.tween_method(_set_lightning_intensity, 0.0, peak, 0.03)
	_lightning_tween.tween_method(_set_lightning_intensity, peak, peak * 0.22, 0.04)
	_lightning_tween.tween_method(_set_lightning_intensity, peak * 0.22, peak * 0.92, 0.04)
	_lightning_tween.tween_method(_set_lightning_intensity, peak * 0.92, 0.0, 0.09)
	_lightning_tween.tween_callback(func() -> void:
		bolt_core_1.visible = false
		bolt_glow_1.visible = false
		bolt_core_2.visible = false
		bolt_glow_2.visible = false
	)


func _build_lightning_points(start_x: float, start_y: float, end_y: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cur_x := start_x
	var step_y := (end_y - start_y) / float(maxi(1, segments))
	pts.append(Vector2(roundf(cur_x), roundf(start_y)))
	for i in range(1, segments + 1):
		cur_x += float(randi_range(-10, 10))
		var py := start_y + step_y * float(i)
		# Step orthogonally like pixel art lightning
		pts.append(Vector2(roundf(cur_x), roundf(py - step_y * 0.35)))
		pts.append(Vector2(roundf(cur_x), roundf(py)))
	return pts


func _set_lightning_intensity(val: float) -> void:
	_lightning_flash = val
	for sky_node in [sky_backdrop, clouds_far, clouds_near]:
		var mat := sky_node.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("lightning_flash", val)
	for hero_node in [body_sprite, wind_cloth_sprite, primary_weapon_sprite, secondary_back_socket]:
		var mat := hero_node.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("lightning_rim", val)
	var bolt_alpha := clampf(val, 0.0, 1.0)
	bolt_core_1.modulate.a = bolt_alpha
	bolt_glow_1.modulate.a = bolt_alpha * 0.55
	bolt_core_2.modulate.a = bolt_alpha * 0.9
	bolt_glow_2.modulate.a = bolt_alpha * 0.45


# =============================================================================
# Modals, Footer, Safe Area & Input
# =============================================================================
func _push_modal(modal: Control) -> void:
	if is_instance_valid(_active_modal):
		return
	_restore_focus = get_viewport().gui_get_focus_owner()
	_active_modal = modal
	GothicUI.set_subtree_interactive(left_column, false)
	left_column.hide()
	modal_host.add_child(modal)


func _pop_modal() -> void:
	_active_modal = null
	left_column.show()
	GothicUI.set_subtree_interactive(left_column, true)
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
	scrim.color = Color(0.02, 0.022, 0.03, 0.82)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	modal.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)

	var panel := GothicUI.GothicPanel.new(34, 24, Color("#a9363d"))
	panel.custom_minimum_size = Vector2(400, 212)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	box.add_child(GothicUI.make_label("EXIT THE SANCTUM?", 24, true, COL_BRONZE_BRIGHT))
	box.add_child(GothicUI.GothicDivider.new("diamond", 10.0))
	box.add_child(GothicUI.make_label("Return to desktop?", 14, false, COL_IVORY_MUTED))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)

	var close_exit := func() -> void:
		modal.hide()
		modal.queue_free()
		_pop_modal()

	var cancel := ObsidianMenuButton.new("CANCEL", close_exit, "standard", true)
	cancel.custom_minimum_size = Vector2(146, 44)
	row.add_child(cancel)

	var quit_btn := ObsidianMenuButton.new("EXIT", get_tree().quit, "crimson", true)
	quit_btn.custom_minimum_size = Vector2(146, 44)
	row.add_child(quit_btn)

	_push_modal(modal)
	cancel.focus_neighbor_left = quit_btn.get_path()
	cancel.focus_neighbor_right = quit_btn.get_path()
	quit_btn.focus_neighbor_left = cancel.get_path()
	quit_btn.focus_neighbor_right = cancel.get_path()
	cancel.grab_focus()
	GothicUI.play_entrance(panel, scrim)


func _update_footer() -> void:
	if _dev_note_timer > 0.0:
		return
	if loadout:
		footer_label.text = "[ESC] BACK  ·  [ENTER] START  ·  [← →] SWAP"
	else:
		footer_label.text = "[ENTER] SELECT  ·  [↑↓] NAVIGATE  ·  [F9] DEV UNLOCK"


func _toggle_dev_endless_override() -> void:
	_dev_endless_override = not _dev_endless_override
	_sync_endless_lock_ui()
	_refresh_endless_preview()
	_dev_note_timer = 2.6
	if _dev_endless_override:
		footer_label.text = "DEV: Endless Mode temporarily unlocked [F9]"
		if not loadout and _active_modal == null and is_instance_valid(_endless_btn):
			_endless_btn.grab_focus()
	else:
		footer_label.text = "DEV: Endless Mode lock restored [F9]"
		if not loadout and _active_modal == null and is_instance_valid(_play_btn):
			_play_btn.grab_focus()


func _apply_safe_area() -> void:
	if not is_instance_valid(safe_margin) or not is_instance_valid(left_column):
		return
	var compact := size.y < 640.0
	left_column.custom_minimum_size.x = clampf(size.x * 0.29, 344.0, 388.0)
	safe_margin.add_theme_constant_override("margin_left", 24 if compact else 40)
	safe_margin.add_theme_constant_override("margin_top", 14 if compact else 28)
	safe_margin.add_theme_constant_override("margin_right", 24 if compact else 36)
	safe_margin.add_theme_constant_override("margin_bottom", 12 if compact else 24)


func _is_reduced_motion() -> bool:
	return String(PREFS.read("comfort", "flash_intensity", "Normal")) == "Reduced"


func _input(event: InputEvent) -> void:
	if launching:
		get_viewport().set_input_as_handled()
		return

	# Dev hotkey: F9 or Ctrl+Shift+E temporarily toggles Endless Mode unlock for testing
	if event is InputEventKey and event.pressed and not event.is_echo():
		var is_f9: bool = event.keycode == KEY_F9 or event.physical_keycode == KEY_F9
		var is_dev_combo: bool = (event.keycode == KEY_E or event.physical_keycode == KEY_E) and event.ctrl_pressed and event.shift_pressed
		if is_f9 or is_dev_combo:
			get_viewport().set_input_as_handled()
			_toggle_dev_endless_override()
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
		if focused_button and left_column.is_ancestor_of(focused_button) and not focused_button.disabled:
			get_viewport().set_input_as_handled()
			focused_button.pressed.emit()
			return

	if event is InputEventKey and event.pressed:
		var nav := {KEY_W: SIDE_TOP, KEY_A: SIDE_LEFT, KEY_S: SIDE_BOTTOM, KEY_D: SIDE_RIGHT}
		if nav.has(event.physical_keycode) or nav.has(event.keycode):
			get_viewport().set_input_as_handled()
			var focused := get_viewport().gui_get_focus_owner()
			if focused and left_column.is_ancestor_of(focused):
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
