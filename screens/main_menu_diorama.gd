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
const LOADING_SCENE := "res://screens/loading_screen.tscn"
const LOADING = preload("res://screens/loading_screen.gd")
const CLICK_SFX_PATH := "res://assets/audio/Items/shovel_dig.wav"
const START_SFX_PATH := "res://assets/audio/sound pack/WAV Files/SFX/Doors Gates and Chests/Chest Open 1.wav"
const DIORAMA_DIR := "res://assets/ui/menu/diorama/"
const TITLE_GRAD_SHADER := preload("res://assets/ui/menu/diorama/shaders/title_bevel_gradient.gdshader")

# Ornate Dark-Fantasy Palette
const COL_SLATE_TOP := Color("#13151c")
const COL_SLATE_BOT := Color("#1a1c26")
const COL_SLATE_ACTIVE := Color("#231418")
const COL_CRIMSON_GLOW := Color("#4e171f")
const COL_CRIMSON_DARK := Color("#2b1015")
const COL_GOLD_ANTIQUE := Color("#c8ab72")
const COL_GOLD_TRACKED := Color("#d4af37")
const COL_GOLD_BRIGHT := Color("#f4d68c")
const COL_GOLD_DIM := Color("#6b593a")
const COL_CRIMSON_RIM := Color("#c94b54")
const COL_CRIMSON_BRIGHT := Color("#ee6d75")
const COL_IVORY := Color("#f2ede0")
const COL_IVORY_MUTED := Color("#bdb6a6")
const COL_LOCKED := Color("#747068")

const SLOT_HEADINGS := {
	"frey": ["PRIMARY (LMB) · SWORD", "SECONDARY (RMB) · BOW"],
	"kyle": ["PRIMARY (LMB) · AURA FORM", "SECONDARY (RMB) · PROJECTION"],
	"shirou": ["PRIMARY (LMB) · SPEAR", "SECONDARY (RMB) · TACTICAL KIT"],
}

const KYLE_FX_CONFIG := {
	"aura_nocturneclaw": {"pos": Vector2(-24, -56), "tint": Color("#38b6ff")},
	"aura_greatsword": {"pos": Vector2(-26, -46), "tint": Color("#5ce8ff")},
	"aura_phantompalm": {"pos": Vector2(-26, -50), "tint": Color("#74f0ff")},
}

@onready var pixel_viewport: SubViewport = $PixelViewport
@onready var diorama_camera: Camera2D = $PixelViewport/DioramaCamera
@onready var sky_backdrop: Sprite2D = $PixelViewport/SkyBackdrop
@onready var clouds_far: Sprite2D = $PixelViewport/CloudsFar
@onready var clouds_near: Sprite2D = $PixelViewport/CloudsNear
@onready var mountains_far: Sprite2D = $PixelViewport/MountainsFar
@onready var citadel_group: Node2D = $PixelViewport/CitadelGroup
@onready var citadel_mid: Sprite2D = $PixelViewport/CitadelGroup/CitadelMid
@onready var citadel_windows: Sprite2D = $PixelViewport/CitadelGroup/CitadelWindows
@onready var citadel_crystals: Sprite2D = $PixelViewport/CitadelGroup/CitadelCrystals
@onready var monolith_1: Sprite2D = $PixelViewport/CitadelGroup/Monolith1
@onready var monolith_2: Sprite2D = $PixelViewport/CitadelGroup/Monolith2
@onready var monolith_3: Sprite2D = $PixelViewport/CitadelGroup/Monolith3
@onready var valley_mist: Sprite2D = $PixelViewport/ValleyMist
@onready var chasm_water: Sprite2D = $PixelViewport/ChasmWater
@onready var chasm_mid_far: Sprite2D = $PixelViewport/ChasmMidFar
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
@onready var body_sprite: Sprite2D = $PixelViewport/HeroStage/BodySprite
@onready var hero_glow_sprite: Sprite2D = $PixelViewport/HeroStage/HeroGlowSprite
@onready var primary_hand_socket: Node2D = $PixelViewport/HeroStage/PrimaryHandSocket
@onready var primary_weapon_sprite: Sprite2D = $PixelViewport/HeroStage/PrimaryHandSocket/PrimaryWeaponSprite
@onready var primary_glow_sprite: Sprite2D = $PixelViewport/HeroStage/PrimaryHandSocket/PrimaryGlowSprite
@onready var frey_celestial_sparks: GPUParticles2D = $PixelViewport/HeroStage/PrimaryHandSocket/WeaponAuraFX/FreyCelestialSparks
@onready var kyle_spectral_fx: Node2D = $PixelViewport/HeroStage/PrimaryHandSocket/WeaponAuraFX/KyleSpectralFX
@onready var blue_flame_particles: GPUParticles2D = $PixelViewport/HeroStage/PrimaryHandSocket/WeaponAuraFX/KyleSpectralFX/BlueFlameParticles
@onready var aura_sparks: GPUParticles2D = $PixelViewport/HeroStage/PrimaryHandSocket/WeaponAuraFX/KyleSpectralFX/AuraSparks
@onready var shirou_alchemy_motes: GPUParticles2D = $PixelViewport/HeroStage/PrimaryHandSocket/WeaponAuraFX/ShirouAlchemyMotes
@onready var cliff_fg: Sprite2D = $PixelViewport/CliffFG
@onready var ground_crystals_back: Sprite2D = $PixelViewport/GroundCrystalsBack
@onready var crystal_ground_glow: Sprite2D = $PixelViewport/CrystalGroundGlow
@onready var ground_crystals_front: Sprite2D = $PixelViewport/GroundCrystalsFront
@onready var fg_branch_frame: Sprite2D = $PixelViewport/FGBranchFrame
@onready var hanging_lantern_pivot: Node2D = $PixelViewport/HangingLanternPivot
@onready var lantern_glow: Sprite2D = $PixelViewport/HangingLanternPivot/LanternGlow
@onready var embers_near: GPUParticles2D = $PixelViewport/EmbersNear

@onready var diorama_display: TextureRect = $DioramaDisplay
@onready var left_scrim: TextureRect = $UILayer/UIRoot/LeftScrim
@onready var gothic_banner: TextureRect = $UILayer/UIRoot/GothicBanner
@onready var menu_ember_emitter: GPUParticles2D = $UILayer/UIRoot/MenuEmberEmitter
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

var _title_main_lbl: Label
var _title_grad_mat: ShaderMaterial
var _play_btn: OrnateGothicButton
var _endless_btn: OrnateGothicButton
var _endless_lock_note: Label
var _chronicles_btn: OrnateGothicButton
var _settings_btn: OrnateGothicButton
var _exit_btn: OrnateGothicButton

var _loadout_panel: OrnateLoadoutPanel
var _loadout_mode_lbl: Label
var _char_tiles: Array[OrnateOptionTile] = []
var _stats_bar: OrnateStatsBar
var _primary_header: OrnateCategoryHeader
var _primary_tiles: Array[OrnateOptionTile] = []
var _secondary_header: OrnateCategoryHeader
var _secondary_tiles: Array[OrnateOptionTile] = []
var _primary_summary: RichTextLabel
var _secondary_summary: RichTextLabel
var _back_btn: OrnateGothicButton
var _start_btn: OrnateGothicButton

var loadout: bool = false
var endless: bool = false
var launching: bool = false
var _dev_endless_override: bool = false
var _hovering_endless: bool = false
var _endless_preview: bool = false
var _endless_blend: float = 0.0
var _crystal_red_preview: bool = false
var _crystal_red_blend: float = 0.0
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
var _crystal_tween: Tween
var _hero_facing: String = "castle"
var _turn_tween: Tween
var _rim_tween: Tween
var _flash_tween: Tween
var _slide_tween: Tween
var _lightning_tween: Tween


# =============================================================================
# Ornate Dark-Fantasy Custom Controls (StyleBoxFlat + Filigree Metalwork)
# =============================================================================
static func make_obsidian_stylebox(bg: Color, border: Color, border_px: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_px)
	sb.set_corner_radius_all(2)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	return sb


class OrnateFiligreeDivider extends Control:
	var style: String = "medallion" # "medallion" | "flourish"

	func _init(div_style: String = "medallion", min_h: float = 16.0) -> void:
		style = div_style
		custom_minimum_size = Vector2(0, min_h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cx := size.x * 0.5
		var cy := size.y * 0.5
		var span := minf(cx - 8.0, 152.0)
		var gap := 18.0 if style == "medallion" else 12.0

		draw_line(Vector2(cx - span, cy), Vector2(cx - gap, cy), COL_GOLD_DIM, 1.2, true)
		draw_line(Vector2(cx + gap, cy), Vector2(cx + span, cy), COL_GOLD_DIM, 1.2, true)
		draw_line(Vector2(cx - span * 0.65, cy - 2.5), Vector2(cx - gap - 4.0, cy - 2.5), Color(COL_GOLD_ANTIQUE.r, COL_GOLD_ANTIQUE.g, COL_GOLD_ANTIQUE.b, 0.45), 1.0, true)
		draw_line(Vector2(cx + gap + 4.0, cy - 2.5), Vector2(cx + span * 0.65, cy - 2.5), Color(COL_GOLD_ANTIQUE.r, COL_GOLD_ANTIQUE.g, COL_GOLD_ANTIQUE.b, 0.45), 1.0, true)

		# End scroll curls
		for dir: float in [-1.0, 1.0]:
			var ex: float = cx + dir * span
			draw_polyline(PackedVector2Array([
				Vector2(ex, cy),
				Vector2(ex - dir * 8.0, cy - 3.5),
				Vector2(ex - dir * 13.0, cy),
			]), COL_GOLD_ANTIQUE, 1.1, true)
			GothicUI.draw_diamond(self, Vector2(cx + dir * gap, cy), 2.5, COL_GOLD_ANTIQUE)

		# Center spiked medallion
		GothicUI.draw_diamond(self, Vector2(cx, cy), 6.2, Color("#241518"), COL_GOLD_ANTIQUE)
		GothicUI.draw_diamond(self, Vector2(cx, cy), 2.6, COL_GOLD_BRIGHT)


class OrnateCategoryHeader extends Control:
	var title_text: String = ""

	func _init(caption: String = "") -> void:
		title_text = caption
		custom_minimum_size = Vector2(0, 20)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_title(caption: String) -> void:
		title_text = caption
		queue_redraw()

	func _draw() -> void:
		var cy := size.y * 0.5
		var fnt := GothicUI.display_tracked(2)
		var fsz := 11
		var tw := fnt.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var ascent := fnt.get_ascent(fsz)
		var descent := fnt.get_descent(fsz)
		GothicUI.draw_crisp_text(self, fnt, Vector2(2.0, cy + (ascent - descent) * 0.5), title_text, HORIZONTAL_ALIGNMENT_LEFT, size.x, fsz, COL_GOLD_TRACKED, 1, Vector2(0.0, 1.0))

		var bar_x := tw + 12.0
		if bar_x < size.x - 14.0:
			GothicUI.draw_diamond(self, Vector2(bar_x, cy), 2.6, COL_GOLD_ANTIQUE)
			draw_line(Vector2(bar_x + 5.0, cy), Vector2(size.x - 6.0, cy), COL_GOLD_DIM, 1.0, true)
			GothicUI.draw_diamond(self, Vector2(size.x - 4.0, cy), 2.0, COL_GOLD_DIM)


class OrnateLoadoutPanel extends PanelContainer:
	var is_endless: bool = false

	func _init() -> void:
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
		add_theme_stylebox_override("panel", sb)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func set_endless_mode(val: bool) -> void:
		is_endless = val
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 32.0 or r.size.y < 32.0:
			return
		var outer := r.grow(-1.0)
		var rim := COL_CRIMSON_RIM if is_endless else COL_GOLD_ANTIQUE
		var inner_rim := Color("#6b2b32") if is_endless else COL_GOLD_DIM

		# Textured dark slate-obsidian backdrop
		draw_rect(outer, Color(0.068, 0.075, 0.105, 0.94), true)
		draw_rect(Rect2(outer.position + Vector2(2, 2), Vector2(outer.size.x - 4, 48.0)), Color(rim.r, rim.g, rim.b, 0.08), true)
		draw_rect(outer, rim, false, 1.8)
		draw_rect(outer.grow(-4.0), inner_rim, false, 1.0)

		# 4 Ornate Gothic Corner Filigree Brackets + Rivets
		var arm := 16.0
		var corners := [
			[outer.position + Vector2(3, 3), Vector2(1, 0), Vector2(0, 1)],
			[Vector2(outer.end.x - 3, outer.position.y + 3), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(outer.position.x + 3, outer.end.y - 3), Vector2(1, 0), Vector2(0, -1)],
			[outer.end - Vector2(3, 3), Vector2(-1, 0), Vector2(0, -1)],
		]
		for c in corners:
			var p: Vector2 = c[0]
			var dx: Vector2 = c[1]
			var dy: Vector2 = c[2]
			draw_line(p, p + dx * arm, COL_GOLD_BRIGHT if not is_endless else COL_CRIMSON_BRIGHT, 1.6, true)
			draw_line(p, p + dy * arm, COL_GOLD_BRIGHT if not is_endless else COL_CRIMSON_BRIGHT, 1.6, true)
			draw_line(p + dx * 4.0 + dy * 4.0, p + dx * 10.0 + dy * 4.0, rim, 1.0, true)
			draw_line(p + dx * 4.0 + dy * 4.0, p + dx * 4.0 + dy * 10.0, rim, 1.0, true)
			GothicUI.draw_diamond(self, p + (dx + dy) * 3.0, 2.8, COL_GOLD_BRIGHT)


class OrnateGothicButton extends Button:
	var variant: String = "standard" # "standard" | "gold" | "crimson"
	var _hovered: bool = false
	var _pressed_down: bool = false
	var on_focused_cb: Callable

	func _init(caption: String = "", callback: Callable = Callable(), btn_variant: String = "standard", font_sz: int = 17) -> void:
		text = caption
		variant = btn_variant
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(328, 44)
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for ck in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ck, Color.TRANSPARENT)
		add_theme_font_override("font", GothicUI.display_tracked(2, 700))
		add_theme_font_size_override("font_size", font_sz)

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
		focus_entered.connect(func() -> void:
			if on_focused_cb.is_valid():
				on_focused_cb.call(self)
			queue_redraw()
		)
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
		if r.size.x < 24.0 or r.size.y < 20.0:
			return
		var y_shift := 1.0 if _pressed_down and not disabled else 0.0
		var box := Rect2(Vector2(2.0, 1.0 + y_shift), r.size - Vector2(4.0, 2.0))
		var focused := has_focus()
		var is_crimson := variant == "crimson"
		var is_gold := variant == "gold"

		var top_col := COL_SLATE_TOP
		var bot_col := COL_SLATE_BOT
		var border := COL_GOLD_ANTIQUE if is_gold else (Color("#78363c") if is_crimson else COL_GOLD_DIM)
		var inner_border := Color(border.r, border.g, border.b, 0.36)
		var border_w := 1.4

		if disabled:
			top_col = Color("#0e1016")
			bot_col = Color("#13151d")
			border = Color("#3a352c")
			inner_border = Color("#24221e")
		elif focused:
			top_col = COL_CRIMSON_GLOW if is_crimson else Color("#36171d")
			bot_col = COL_CRIMSON_DARK if is_crimson else Color("#1b1316")
			border = COL_CRIMSON_BRIGHT if is_crimson else COL_GOLD_BRIGHT
			inner_border = Color(1.0, 0.84, 0.48, 0.65)
			border_w = 2.0
		elif _hovered:
			top_col = Color("#2e151b") if is_crimson else Color("#211f2a")
			bot_col = COL_SLATE_TOP
			border = COL_CRIMSON_RIM if is_crimson else COL_GOLD_ANTIQUE
			border_w = 1.6
		elif is_crimson:
			top_col = Color("#241116")
			bot_col = Color("#160e12")
		elif is_gold:
			top_col = Color("#1d1915")
			bot_col = Color("#14141b")

		if _pressed_down and not disabled:
			top_col = top_col.darkened(0.22)
			bot_col = bot_col.darkened(0.22)

		# Gradient slate/crimson body
		var poly := PackedVector2Array([
			box.position,
			Vector2(box.end.x, box.position.y),
			box.end,
			Vector2(box.position.x, box.end.y),
		])
		draw_polygon(poly, PackedColorArray([top_col, top_col, bot_col, bot_col]))
		# Top bevel specular sheen
		draw_line(box.position + Vector2(2, 1), Vector2(box.end.x - 2, box.position.y + 1), Color(1.0, 0.94, 0.78, 0.16 if not disabled else 0.04), 1.0)
		draw_rect(box, border, false, border_w)
		draw_rect(box.grow(-3.0), inner_border, false, 1.0)

		# 4 Ornate Corner Brackets + Rivets
		var b_arm := 9.0
		var bracket_col := COL_GOLD_BRIGHT if (focused and not disabled) else border
		for corner in [
			[box.position, Vector2(1, 0), Vector2(0, 1)],
			[Vector2(box.end.x, box.position.y), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(box.position.x, box.end.y), Vector2(1, 0), Vector2(0, -1)],
			[box.end, Vector2(-1, 0), Vector2(0, -1)],
		]:
			var p: Vector2 = corner[0]
			var dx: Vector2 = corner[1]
			var dy: Vector2 = corner[2]
			draw_line(p, p + dx * b_arm, bracket_col, 2.0, true)
			draw_line(p, p + dy * b_arm, bracket_col, 2.0, true)
			draw_circle(p + (dx + dy) * 3.0, 1.3, bracket_col)

		var cy := box.position.y + box.size.y * 0.5
		if disabled:
			# Ornate iron padlock icon
			var lp := Vector2(box.position.x + 22.0, cy + 1.0)
			draw_arc(lp + Vector2(0, -3.5), 3.3, PI, TAU, 10, COL_LOCKED, 1.4, true)
			draw_rect(Rect2(lp + Vector2(-4.5, -2.5), Vector2(9.0, 7.5)), Color("#191b22"), true)
			draw_rect(Rect2(lp + Vector2(-4.5, -2.5), Vector2(9.0, 7.5)), COL_LOCKED, false, 1.1)
			draw_circle(lp + Vector2(0, 1.0), 1.2, COL_LOCKED)
		elif focused:
			# Ornate mini skull-and-diamond crest prefix icon
			var sc := Vector2(box.position.x + 22.0, cy)
			GothicUI.draw_diamond(self, sc, 7.2, Color("#241115"), COL_GOLD_BRIGHT)
			draw_circle(sc + Vector2(0, -1.2), 3.0, Color("#e8dcc2"))
			draw_rect(Rect2(sc + Vector2(-2.0, 0.8), Vector2(4.0, 2.2)), Color("#d6c7aa"), true)
			draw_rect(Rect2(sc + Vector2(-1.8, -1.6), Vector2(1.3, 1.3)), Color("#d62834"), true)
			draw_rect(Rect2(sc + Vector2(0.5, -1.6), Vector2(1.3, 1.3)), Color("#d62834"), true)
			# Subtle right diamond counter-accent
			GothicUI.draw_diamond(self, Vector2(box.end.x - 18.0, cy), 3.2, COL_GOLD_BRIGHT, Color("#241115"))

		var text_col := COL_LOCKED if disabled else (COL_GOLD_BRIGHT if (focused and not is_crimson) else (Color("#fff2e6") if focused else COL_IVORY))
		var fnt := get_theme_font("font")
		var fsz := get_theme_font_size("font_size")
		var ty := cy + (fnt.get_ascent(fsz) - fnt.get_descent(fsz)) * 0.5
		GothicUI.draw_crisp_text(self, fnt, Vector2(0.0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsz, text_col, 2, Vector2(0.0, 1.5))


class OrnateOptionTile extends Button:
	var selected: bool = false
	var endless_mode: bool = false
	var accent: Color = COL_GOLD_ANTIQUE
	var icon_kind: String = "diamond"
	var _hovered: bool = false
	var on_focused_cb: Callable

	func _init(caption: String = "", callback: Callable = Callable()) -> void:
		text = caption
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(104, 34)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for ck in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ck, Color.TRANSPARENT)
		add_theme_font_override("font", GothicUI.UI_FONT_BOLD)
		add_theme_font_size_override("font_size", 10)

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
		focus_entered.connect(func() -> void:
			if on_focused_cb.is_valid():
				on_focused_cb.call(self)
			queue_redraw()
		)
		focus_exited.connect(queue_redraw)

	func set_tile_state(caption: String, is_sel: bool, is_endless: bool, accent_col: Color, glyph_kind: String) -> void:
		text = caption
		selected = is_sel
		endless_mode = is_endless
		accent = accent_col
		icon_kind = glyph_kind
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 16.0 or r.size.y < 16.0:
			return
		var box := r.grow(-1.0)
		var focused := has_focus()

		var top_col := COL_SLATE_TOP
		var bot_col := COL_SLATE_BOT
		var border := COL_GOLD_DIM
		var border_w := 1.1

		if selected:
			top_col = COL_CRIMSON_GLOW if endless_mode else Color("#2d2217")
			bot_col = COL_CRIMSON_DARK if endless_mode else Color("#191512")
			border = COL_CRIMSON_BRIGHT if endless_mode else COL_GOLD_BRIGHT
			border_w = 1.8
		elif focused:
			top_col = Color("#261b1e")
			bot_col = COL_SLATE_TOP
			border = COL_GOLD_BRIGHT
			border_w = 1.6
		elif _hovered:
			top_col = Color("#1e202b")
			bot_col = COL_SLATE_TOP
			border = COL_GOLD_ANTIQUE

		var poly := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		draw_polygon(poly, PackedColorArray([top_col, top_col, bot_col, bot_col]))
		draw_rect(box, border, false, border_w)
		draw_rect(box.grow(-2.5), Color(border.r, border.g, border.b, 0.25), false, 1.0)

		# Corner ticks
		for cp in [box.position, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y), box.end]:
			draw_circle(cp, 1.2, border)

		# Antique mini icon on the left
		var ic := Vector2(box.position.x + 11.0, box.position.y + box.size.y * 0.5)
		var gcol := accent.lightened(0.25) if selected else COL_GOLD_ANTIQUE
		_draw_mini_icon(ic, gcol)

		# Top-center active diamond gem
		if selected:
			GothicUI.draw_diamond(self, Vector2(r.size.x * 0.5, box.position.y), 3.2, border, Color("#15110d"))

		var fnt := get_theme_font("font")
		var fsz := get_theme_font_size("font_size")
		var avail_w := size.x - 24.0
		while fsz > 8 and fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > avail_w:
			fsz -= 1
		var ty := ic.y + (fnt.get_ascent(fsz) - fnt.get_descent(fsz)) * 0.5
		var text_col := COL_GOLD_BRIGHT if (selected and not endless_mode) else (Color("#ffdedf") if (selected and endless_mode) else (COL_IVORY if focused or _hovered else COL_IVORY_MUTED))
		GothicUI.draw_crisp_text(self, fnt, Vector2(20.0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, avail_w, fsz, text_col, 1, Vector2(0.0, 1.0))

	func _draw_mini_icon(c: Vector2, col: Color) -> void:
		match icon_kind:
			"frey", "sword":
				draw_line(c + Vector2(-4, 4), c + Vector2(4, -4), col, 1.6, true)
				draw_line(c + Vector2(-3, 0), c + Vector2(0, 3), COL_GOLD_ANTIQUE, 1.5, true)
			"kyle", "claw":
				for d: float in [-2.5, 0.0, 2.5]:
					draw_line(c + Vector2(-3, 3 + d * 0.4), c + Vector2(4, -3 + d), col, 1.3, true)
			"shirou", "flask":
				draw_rect(Rect2(c + Vector2(-1.5, -4.5), Vector2(3, 2.5)), COL_GOLD_ANTIQUE, true)
				draw_circle(c + Vector2(0, 1.5), 3.5, col)
			"bow":
				draw_arc(c + Vector2(-1.5, 0), 4.5, -PI * 0.45, PI * 0.45, 10, col, 1.5, true)
				draw_line(c + Vector2(0.5, -4.2), c + Vector2(0.5, 4.2), COL_IVORY_MUTED, 1.0, true)
			"greatsword":
				draw_line(c + Vector2(-4.5, 4.5), c + Vector2(4.5, -4.5), col, 2.4, true)
				draw_line(c + Vector2(-3.5, -0.5), c + Vector2(0.5, 3.5), COL_GOLD_ANTIQUE, 1.8, true)
			"palm", "buckler":
				draw_circle(c, 4.2, Color("#242934"))
				draw_arc(c, 4.2, 0.0, TAU, 14, col, 1.4, true)
				draw_circle(c, 1.5, COL_GOLD_BRIGHT)
			"spear", "lance":
				draw_line(c + Vector2(-4.5, 4.5), c + Vector2(4.0, -4.0), col, 1.4, true)
				GothicUI.draw_diamond(self, c + Vector2(3.5, -3.5), 2.2, col)
			"halberd":
				draw_line(c + Vector2(-4.0, 4.5), c + Vector2(4.0, -4.0), COL_GOLD_ANTIQUE, 1.4, true)
				draw_arc(c + Vector2(2.0, -2.0), 3.5, -PI * 0.2, PI * 0.7, 8, col, 1.6, true)
			"scroll":
				draw_rect(Rect2(c + Vector2(-3.0, -4.0), Vector2(6.0, 8.0)), Color("#dfd4b8"), true)
				draw_rect(Rect2(c + Vector2(-3.0, -4.0), Vector2(6.0, 8.0)), col, false, 1.1)
			_:
				GothicUI.draw_diamond(self, c, 3.4, col)


class OrnateStatsBar extends Control:
	var char_title: String = ""
	var hp_val: int = 100
	var spd_val: int = 100
	var grd_val: int = 100

	func _init() -> void:
		custom_minimum_size = Vector2(0, 32)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_stats(title_str: String, hp: int, spd_pct: int, grd: int) -> void:
		char_title = title_str
		hp_val = hp
		spd_val = spd_pct
		grd_val = grd
		queue_redraw()

	func _draw() -> void:
		var fnt := GothicUI.UI_FONT
		var bfnt := GothicUI.UI_FONT_BOLD
		# Row 1: Character Title
		GothicUI.draw_crisp_text(self, fnt, Vector2(0.0, 11.0), char_title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, COL_IVORY_MUTED, 1, Vector2(0.0, 1.0))

		# Row 2: Custom mini antique icons for HP (Heart), SPD (Winged Boot), GRD (Aegis Shield)
		var ry := 25.0
		var col_w := size.x / 3.0
		var items := [
			["heart", "HP %d" % hp_val, Color("#e05a62")],
			["boot", "SPD %d%%" % spd_val, COL_GOLD_BRIGHT],
			["shield", "GRD %d" % grd_val, Color("#7fc8f8")],
		]
		for i in 3:
			var cx := col_w * (float(i) + 0.5)
			var icon_pos := Vector2(cx - 28.0, ry - 4.0)
			var ic_col: Color = items[i][2]
			var kind: String = items[i][0]
			if kind == "heart":
				draw_circle(icon_pos + Vector2(-2.2, -1.5), 2.4, ic_col)
				draw_circle(icon_pos + Vector2(2.2, -1.5), 2.4, ic_col)
				draw_colored_polygon(PackedVector2Array([icon_pos + Vector2(-4.4, -0.5), icon_pos + Vector2(4.4, -0.5), icon_pos + Vector2(0, 4.5)]), ic_col)
			elif kind == "boot":
				# Winged boot silhouette
				draw_colored_polygon(PackedVector2Array([
					icon_pos + Vector2(-3.5, -4.0), icon_pos + Vector2(0.5, -4.0),
					icon_pos + Vector2(0.5, 1.0), icon_pos + Vector2(4.5, 1.5),
					icon_pos + Vector2(4.5, 4.0), icon_pos + Vector2(-3.5, 4.0),
				]), ic_col)
				draw_line(icon_pos + Vector2(-5.5, -2.5), icon_pos + Vector2(-1.5, -1.0), COL_IVORY, 1.2, true)
				draw_line(icon_pos + Vector2(-5.0, -0.5), icon_pos + Vector2(-1.5, 0.5), COL_IVORY, 1.1, true)
			else:
				# Aegis shield
				var sh := PackedVector2Array([
					icon_pos + Vector2(-4.0, -4.0), icon_pos + Vector2(0.0, -5.0), icon_pos + Vector2(4.0, -4.0),
					icon_pos + Vector2(3.2, 1.5), icon_pos + Vector2(0.0, 4.8), icon_pos + Vector2(-3.2, 1.5),
				])
				draw_colored_polygon(sh, Color("#1f2a38"))
				var loop := sh.duplicate()
				loop.append(sh[0])
				draw_polyline(loop, ic_col, 1.3, true)
				draw_line(icon_pos + Vector2(0, -3.5), icon_pos + Vector2(0, 3.5), COL_GOLD_BRIGHT, 1.0, true)

			GothicUI.draw_crisp_text(self, bfnt, Vector2(cx - 18.0, ry), String(items[i][1]), HORIZONTAL_ALIGNMENT_LEFT, 70.0, 11, COL_IVORY, 1, Vector2(0.0, 1.0))


# =============================================================================
# Lifecycle
# =============================================================================
func _ready() -> void:
	get_tree().paused = false
	get_tree().set_quit_on_go_back(false)
	Engine.time_scale = 1.0
	PREFS.apply()
	add_child(AUDIO.new())
	AudioManager.play_music(AudioManager.MAIN_MENU_MUSIC)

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

	# Quietly prewarm shared arena scenes & highlighted hero in background threads after the menu settles.
	if not OS.has_feature("web"):
		get_tree().create_timer(0.15).timeout.connect(func() -> void:
			if is_inside_tree():
				LOADING.warm_shared_arena()
				var cdata: Dictionary = CHAR_DB.get_character(_selected_char_id)
				var picks: Dictionary = _weapon_picks.get(_selected_char_id, {})
				var pri_id := String(picks.get("primary", cdata.get("default_primary", "")))
				var sec_id := String(picks.get("secondary", cdata.get("default_secondary", "")))
				LOADING.warm_hero_loadout(_selected_char_id, pri_id, sec_id)
		)


func _cache_base_positions() -> void:
	_base_positions = {
		"sky": sky_backdrop.position,
		"cfar": clouds_far.position,
		"cnear": clouds_near.position,
		"mtn": mountains_far.position,
		"citadel": citadel_group.position,
		"lightning": lightning_layer.position,
		"mist": valley_mist.position,
		"water": chasm_water.position,
		"chasm": chasm_mid_far.position,
		"ruins": ruins_mid.position,
		"hero": hero_stage.position,
		"cliff": cliff_fg.position,
		"crys_back": ground_crystals_back.position,
		"crys_glow": crystal_ground_glow.position,
		"crys_front": ground_crystals_front.position,
		"fg_frame": fg_branch_frame.position,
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

	sky_backdrop.position = _snapped_offset("sky", _parallax_norm * (parallax_amp * 0.08))
	clouds_far.position = _snapped_offset("cfar", _parallax_norm * (parallax_amp * 0.18))
	clouds_near.position = _snapped_offset("cnear", _parallax_norm * (parallax_amp * 0.28))
	mountains_far.position = _snapped_offset("mtn", _parallax_norm * (parallax_amp * 0.34))
	citadel_group.position = _snapped_offset("citadel", _parallax_norm * (parallax_amp * 0.42))
	lightning_layer.position = _snapped_offset("lightning", _parallax_norm * (parallax_amp * 0.42))
	valley_mist.position = _snapped_offset("mist", _parallax_norm * (parallax_amp * 0.50))
	chasm_water.position = _snapped_offset("water", _parallax_norm * (parallax_amp * 0.58))
	chasm_mid_far.position = _snapped_offset("chasm", _parallax_norm * (parallax_amp * 0.62))
	ruins_mid.position = _snapped_offset("ruins", _parallax_norm * (parallax_amp * 0.78))
	hero_stage.position = _snapped_offset("hero", _parallax_norm * parallax_amp)
	cliff_fg.position = _snapped_offset("cliff", _parallax_norm * parallax_amp)
	ground_crystals_back.position = _snapped_offset("crys_back", _parallax_norm * parallax_amp)
	crystal_ground_glow.position = _snapped_offset("crys_glow", _parallax_norm * parallax_amp)
	ground_crystals_front.position = _snapped_offset("crys_front", _parallax_norm * parallax_amp)
	fg_branch_frame.position = _snapped_offset("fg_frame", _parallax_norm * (parallax_amp * 1.14))
	hanging_lantern_pivot.position = _snapped_offset("lantern", _parallax_norm * (parallax_amp * 1.14))

	# Staggered floating monoliths (quantized to integer pixels)
	monolith_1.position = (_monolith_bases[monolith_1] as Vector2) + Vector2(0.0, roundf(sin(_elapsed * 1.45) * 3.5))
	monolith_2.position = (_monolith_bases[monolith_2] as Vector2) + Vector2(0.0, roundf(sin(_elapsed * 1.15 + 1.8) * 4.0))
	monolith_3.position = (_monolith_bases[monolith_3] as Vector2) + Vector2(0.0, roundf(sin(_elapsed * 1.65 + 3.4) * 3.0))

	# Unshaded citadel window & crystal shimmer
	citadel_windows.modulate.a = 0.84 + 0.16 * sin(_elapsed * 3.7) * cos(_elapsed * 1.3)
	var crys_pulse := 0.88 + 0.12 * sin(_elapsed * 2.6 + 0.5)
	var crys_tint := Color(0.24, 0.94, 0.80, 0.56).lerp(Color(1.0, 0.16, 0.22, 0.74), _crystal_red_blend)
	crystal_ground_glow.modulate = Color(crys_tint.r, crys_tint.g, crys_tint.b, crys_tint.a * crys_pulse)

	# Hanging lantern sine swing + warm radial glow flicker
	hanging_lantern_pivot.rotation = sin(_elapsed * 1.8) * 0.065 + sin(_elapsed * 4.1) * 0.02
	lantern_glow.modulate.a = 0.58 + 0.14 * sin(_elapsed * 6.3 + 0.4)

	# 4-frame pixel idle (breathing + wind + sparks are baked into the sheets); boots stay planted
	var idle_f := int(floor(_elapsed * 6.0)) % 4
	body_sprite.frame = idle_f
	hero_glow_sprite.frame = idle_f
	var sock_y := 1.0 if (idle_f == 1 or idle_f == 2) else 0.0
	primary_hand_socket.position = Vector2(0.0, sock_y)
	secondary_back_socket.position = Vector2(0.0, sock_y)

	if _selected_char_id == "kyle" and kyle_spectral_fx.visible:
		primary_glow_sprite.modulate.a = 0.85 + 0.15 * sin(_elapsed * 9.5)

	# Procedural lightning every 4.5s - 9.0s
	_lightning_cooldown -= delta
	if _lightning_cooldown <= 0.0:
		_trigger_lightning()
		_lightning_cooldown = randf_range(4.5, 9.0)

	# Harvest finished background arena/hero preloads (full speed during the 0.70s launch zoom)
	LOADING.poll_background_warm(12 if launching else 6)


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
	if _elapsed >= 0.15:
		LOADING.warm_hero_loadout(_selected_char_id, pri_id, sec_id)

	body_sprite.texture = _load_tex("characters/%s_%s_sheet.png" % [_selected_char_id, _hero_facing])
	hero_glow_sprite.texture = _load_tex("characters/%s_%s_glow_sheet.png" % [_selected_char_id, _hero_facing])
	hero_glow_sprite.visible = hero_glow_sprite.texture != null

	primary_weapon_sprite.texture = _load_tex("weapons_hld/%s_%s.png" % [pri_id, _hero_facing])
	primary_glow_sprite.texture = _load_tex("weapons_hld/%s_%s_glow.png" % [pri_id, _hero_facing])
	primary_glow_sprite.visible = primary_glow_sprite.texture != null
	primary_glow_sprite.modulate = Color.WHITE

	secondary_back_socket.texture = _load_tex("weapons_hld/%s_%s.png" % [sec_id, _hero_facing])
	secondary_glow_sprite.texture = _load_tex("weapons_hld/%s_%s_glow.png" % [sec_id, _hero_facing])
	secondary_glow_sprite.visible = secondary_glow_sprite.texture != null
	# Back weapon sits over the back when facing castle, behind body for Frey/Kyle in camera pose,
	# and on Shirou's left forearm/hand in front when facing camera (Aegis Buckler / Volatile Flask / Scroll)
	secondary_back_socket.z_index = 2 if (_selected_char_id == "shirou" and _hero_facing == "camera") else (1 if _hero_facing == "castle" else 0)
	primary_hand_socket.z_index = 2

	# Per-hero floating weapon/aura particle emitters
	var is_frey := _selected_char_id == "frey"
	var is_kyle := _selected_char_id == "kyle"
	var is_shirou := _selected_char_id == "shirou"

	frey_celestial_sparks.visible = is_frey
	frey_celestial_sparks.emitting = is_frey
	kyle_spectral_fx.visible = is_kyle
	blue_flame_particles.emitting = is_kyle
	aura_sparks.emitting = is_kyle
	shirou_alchemy_motes.visible = is_shirou
	shirou_alchemy_motes.emitting = is_shirou

	if is_kyle:
		var fx_cfg: Dictionary = KYLE_FX_CONFIG.get(pri_id, {"pos": Vector2(-24, -56), "tint": Color("#38b6ff")})
		blue_flame_particles.position = fx_cfg["pos"]
		aura_sparks.position = (fx_cfg["pos"] as Vector2) + Vector2(-4, 6)
		kyle_spectral_fx.modulate = (fx_cfg["tint"] as Color).lerp(Color.WHITE, 0.55)
	frey_celestial_sparks.position = Vector2(-28, -26)
	shirou_alchemy_motes.position = Vector2(-30, -108)

	if play_flash:
		_trigger_swap_flash()


func _set_hero_facing(new_facing: String, animate: bool) -> void:
	if _turn_tween and _turn_tween.is_valid():
		_turn_tween.kill()
		hero_stage.scale = Vector2.ONE
	if new_facing == _hero_facing:
		_apply_hero_visuals(false)
		return
	if animate and not _is_reduced_motion():
		_turn_tween = create_tween()
		_turn_tween.tween_property(hero_stage, "scale:x", 0.12, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_turn_tween.tween_callback(func() -> void:
			_hero_facing = new_facing
			_apply_hero_visuals(false)
			_flash_rim_only()
		)
		_turn_tween.tween_property(hero_stage, "scale:x", 1.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_hero_facing = new_facing
		_apply_hero_visuals(false)


func _flash_rim_only() -> void:
	if _rim_tween and _rim_tween.is_valid():
		_rim_tween.kill()
	_set_swap_flash(1.0)
	_rim_tween = create_tween()
	_rim_tween.tween_method(_set_swap_flash, 1.0, 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	for node in [body_sprite, primary_weapon_sprite, secondary_back_socket]:
		var mat := node.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("swap_flash", val)


# =============================================================================
# Ornate Dark-Fantasy UI Construction
# =============================================================================
func _build_title_view() -> void:
	for child in title_view.get_children():
		title_view.remove_child(child)
		child.queue_free()

	var header := VBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 2)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_view.add_child(header)

	# Spider-and-Skull Spiked Crest at top of banner
	var crest := TextureRect.new()
	crest.texture = _load_tex("ui/spider_skull_crest.png")
	crest.custom_minimum_size = Vector2(98, 98)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(crest)

	var line_top := GothicUI.make_label("UNTIL THE", 14, true, COL_GOLD_TRACKED, HORIZONTAL_ALIGNMENT_CENTER)
	line_top.add_theme_font_override("font", GothicUI.display_tracked(4, 650))
	header.add_child(line_top)

	_title_main_lbl = GothicUI.make_label("CRIMSON FALLS", 33, true, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_title_main_lbl.add_theme_font_override("font", GothicUI.display_tracked(2, 750))
	_title_main_lbl.add_theme_constant_override("outline_size", 3)
	_title_main_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.025, 0.035, 0.96))
	_title_main_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	_title_main_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_title_grad_mat = ShaderMaterial.new()
	_title_grad_mat.shader = TITLE_GRAD_SHADER
	_title_grad_mat.set_shader_parameter("label_height_px", 38.0)
	_title_main_lbl.material = _title_grad_mat
	header.add_child(_title_main_lbl)

	header.add_child(OrnateFiligreeDivider.new("medallion", 18.0))

	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 8)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_view.add_child(stack)

	_play_btn = OrnateGothicButton.new("PLAY", _open_loadout.bind(false), "gold", 18)
	_endless_btn = OrnateGothicButton.new("ENDLESS MODE", _open_loadout.bind(true), "crimson", 18)
	_chronicles_btn = OrnateGothicButton.new("ACHIEVEMENTS", _open_chronicles, "standard", 17)
	_settings_btn = OrnateGothicButton.new("SETTINGS", _open_settings, "standard", 17)
	var lobby_buttons: Array[OrnateGothicButton] = [_play_btn, _endless_btn, _chronicles_btn, _settings_btn]
	if not OS.has_feature("web"):
		_exit_btn = OrnateGothicButton.new("EXIT", _open_confirm_exit, "standard", 17)
		lobby_buttons.append(_exit_btn)
	else:
		_exit_btn = null
	# Click sound on the main lobby buttons only (not modal or close buttons)
	var click_stream: AudioStream = load(CLICK_SFX_PATH) as AudioStream if ResourceLoader.exists(CLICK_SFX_PATH) else null
	if click_stream != null:
		var click := AudioStreamPlayer.new()
		click.stream = click_stream
		click.bus = &"SFX"
		click.volume_db = -6.0
		add_child(click)
		for b in lobby_buttons:
			b.pressed.connect(click.play)

	for btn in lobby_buttons:
		btn.on_focused_cb = _move_menu_embers_to
		stack.add_child(btn)
		if btn == _endless_btn:
			_endless_lock_note = GothicUI.make_label("Clear 15:00 to unlock", 11, false, COL_GOLD_ANTIQUE, HORIZONTAL_ALIGNMENT_CENTER)
			_endless_lock_note.custom_minimum_size.y = 14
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
	if is_instance_valid(_exit_btn):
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

	_loadout_panel = OrnateLoadoutPanel.new()
	_loadout_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loadout_view.add_child(_loadout_panel)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 5)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loadout_panel.add_child(inner)

	# Header flanked by bronze flourishes
	var hdr_row := HBoxContainer.new()
	hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_row.add_theme_constant_override("separation", 8)
	inner.add_child(hdr_row)
	var left_fl := OrnateFiligreeDivider.new("flourish", 14.0)
	left_fl.custom_minimum_size.x = 68
	hdr_row.add_child(left_fl)
	var hdr_lbl := GothicUI.make_label("LOADOUT", 22, true, COL_GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	hdr_row.add_child(hdr_lbl)
	var right_fl := OrnateFiligreeDivider.new("flourish", 14.0)
	right_fl.custom_minimum_size.x = 68
	hdr_row.add_child(right_fl)

	_loadout_mode_lbl = GothicUI.make_label("STANDARD · 15:00", 11, true, COL_IVORY_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	inner.add_child(_loadout_mode_lbl)
	inner.add_child(OrnateFiligreeDivider.new("medallion", 12.0))

	# Character row
	inner.add_child(OrnateCategoryHeader.new("CHARACTER"))
	var char_row := HBoxContainer.new()
	char_row.add_theme_constant_override("separation", 6)
	inner.add_child(char_row)
	for c_data in _characters:
		var cid := String(c_data["id"])
		var tile := OrnateOptionTile.new(String(c_data["name"]).to_upper(), _pick_character.bind(cid))
		tile.on_focused_cb = _move_menu_embers_to
		char_row.add_child(tile)
		_char_tiles.append(tile)

	_stats_bar = OrnateStatsBar.new()
	inner.add_child(_stats_bar)

	# Primary row
	_primary_header = OrnateCategoryHeader.new("PRIMARY (LMB)")
	inner.add_child(_primary_header)
	var pri_row := HBoxContainer.new()
	pri_row.add_theme_constant_override("separation", 6)
	inner.add_child(pri_row)
	for i in 3:
		var tile := OrnateOptionTile.new("", _pick_weapon_index.bind("primary", i))
		tile.on_focused_cb = _move_menu_embers_to
		pri_row.add_child(tile)
		_primary_tiles.append(tile)

	_primary_summary = GothicUI.make_rich_summary(12, 34.0)
	inner.add_child(_primary_summary)

	# Secondary row
	_secondary_header = OrnateCategoryHeader.new("SECONDARY (RMB)")
	inner.add_child(_secondary_header)
	var sec_row := HBoxContainer.new()
	sec_row.add_theme_constant_override("separation", 6)
	inner.add_child(sec_row)
	for i in 3:
		var tile := OrnateOptionTile.new("", _pick_weapon_index.bind("secondary", i))
		tile.on_focused_cb = _move_menu_embers_to
		sec_row.add_child(tile)
		_secondary_tiles.append(tile)

	_secondary_summary = GothicUI.make_rich_summary(12, 34.0)
	inner.add_child(_secondary_summary)

	inner.add_child(OrnateFiligreeDivider.new("flourish", 10.0))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	inner.add_child(actions)

	_back_btn = OrnateGothicButton.new("BACK", _back, "standard", 16)
	_back_btn.custom_minimum_size = Vector2(126, 42)
	_back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back_btn.on_focused_cb = _move_menu_embers_to
	actions.add_child(_back_btn)

	_start_btn = OrnateGothicButton.new("START", _start, "crimson", 18)
	_start_btn.custom_minimum_size = Vector2(190, 42)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.on_focused_cb = _move_menu_embers_to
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
			node.focus_neighbor_top = prev_row[mini(c_idx, prev_row.size() - 1)].get_path()
			node.focus_neighbor_bottom = next_row[mini(c_idx, next_row.size() - 1)].get_path()


func _weapon_glyph_kind(wid: String) -> String:
	if wid.begins_with("sword_"):
		return "greatsword" if wid == "sword_cinderfang" else "sword"
	if wid.begins_with("bow_"):
		return "bow"
	if wid == "aura_nocturneclaw" or wid == "proj_riftgrasp" or wid == "proj_veillash":
		return "claw"
	if wid == "aura_greatsword":
		return "greatsword"
	if wid == "aura_phantompalm":
		return "palm"
	if wid == "proj_soullance" or wid == "spear_vanguardpike" or wid == "spear_javelin":
		return "spear"
	if wid == "spear_halberd":
		return "halberd"
	if wid == "kit_aegisbuckler":
		return "buckler"
	if wid == "kit_wardscroll":
		return "scroll"
	return "flask"


func _sync_loadout_ui() -> void:
	var char_data: Dictionary = CHAR_DB.get_character(_selected_char_id)
	var picks: Dictionary = _weapon_picks.get(_selected_char_id, {})
	var pri_id := String(picks.get("primary", char_data.get("default_primary", "")))
	var sec_id := String(picks.get("secondary", char_data.get("default_secondary", "")))

	for i in _characters.size():
		var cid := String(_characters[i]["id"])
		var cname := String(_characters[i]["name"]).to_upper()
		_char_tiles[i].set_tile_state(cname, cid == _selected_char_id, endless, COL_CRIMSON_BRIGHT if endless else COL_GOLD_BRIGHT, cid)

	var spd_pct := roundi(float(char_data.get("speed_percent", 1.0)) * 100.0)
	_stats_bar.set_stats(
		String(char_data.get("title", "")),
		int(char_data.get("max_hp", 100)),
		spd_pct,
		int(char_data.get("max_guard", 100))
	)

	var headings: Array = SLOT_HEADINGS.get(_selected_char_id, ["PRIMARY (LMB)", "SECONDARY (RMB)"])
	_primary_header.set_title(String(headings[0]))
	_secondary_header.set_title(String(headings[1]))

	var pri_ids: Array = char_data.get("primary_ids", [])
	for i in _primary_tiles.size():
		if i < pri_ids.size():
			var wid := String(pri_ids[i])
			var w: Dictionary = WEAPON_DB.get_weapon(wid, _selected_char_id, "primary")
			var wname := String(w.get("name", wid)).to_upper()
			_primary_tiles[i].set_tile_state(wname, wid == pri_id, endless, w.get("color", COL_GOLD_BRIGHT), _weapon_glyph_kind(wid))
			_primary_tiles[i].tooltip_text = String(w.get("description", ""))
	var active_pri: Dictionary = WEAPON_DB.get_weapon(pri_id, _selected_char_id, "primary")
	_primary_summary.text = "[b][color=#f4d68c]%s[/color][/b]  [color=#8c7a56]·[/color]  [color=#e4dfd4]%s[/color]" % [
		String(active_pri.get("name", "")),
		String(active_pri.get("description", "")),
	]

	var sec_ids: Array = char_data.get("secondary_ids", [])
	for i in _secondary_tiles.size():
		if i < sec_ids.size():
			var wid := String(sec_ids[i])
			var w: Dictionary = WEAPON_DB.get_weapon(wid, _selected_char_id, "secondary")
			var wname := String(w.get("name", wid)).to_upper()
			_secondary_tiles[i].set_tile_state(wname, wid == sec_id, endless, w.get("color", COL_GOLD_BRIGHT), _weapon_glyph_kind(wid))
			_secondary_tiles[i].tooltip_text = String(w.get("description", ""))
	var active_sec: Dictionary = WEAPON_DB.get_weapon(sec_id, _selected_char_id, "secondary")
	_secondary_summary.text = "[b][color=#f4d68c]%s[/color][/b]  [color=#8c7a56]·[/color]  [color=#e4dfd4]%s[/color]" % [
		String(active_sec.get("name", "")),
		String(active_sec.get("description", "")),
	]


func _move_menu_embers_to(ctrl: Control) -> void:
	if not is_instance_valid(menu_ember_emitter) or not is_instance_valid(ctrl) or _is_reduced_motion():
		return
	var rect := ctrl.get_global_rect()
	if rect.size.x > 0.0:
		menu_ember_emitter.position = rect.position + rect.size * 0.5


# =============================================================================
# View Transitions & Interactive Actions
# =============================================================================
func _show_title_view(animate: bool) -> void:
	loadout = false
	_hovering_endless = false
	title_view.show()
	loadout_view.hide()
	gothic_banner.modulate.a = 0.92
	_set_hero_facing("castle", animate)
	_sync_endless_lock_ui()
	_update_footer()
	_set_endless_mood(false)
	_set_crystal_red_mood(false)
	if is_instance_valid(_play_btn):
		_play_btn.grab_focus()
		call_deferred("_move_menu_embers_to", _play_btn)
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
	gothic_banner.modulate.a = 0.25

	_loadout_panel.set_endless_mode(endless)
	_loadout_mode_lbl.text = "ENDLESS · BLOOD ABYSS" if endless else "STANDARD · 15:00"
	_loadout_mode_lbl.add_theme_color_override("font_color", COL_CRIMSON_BRIGHT if endless else COL_IVORY_MUTED)
	_start_btn.variant = "crimson"
	_start_btn.queue_redraw()

	_update_footer()
	_sync_loadout_ui()
	_set_hero_facing("camera", true)
	_set_endless_mood(endless)
	_set_crystal_red_mood(endless)
	_animate_view_enter(loadout_view)
	_start_btn.grab_focus()
	call_deferred("_move_menu_embers_to", _start_btn)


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
	# Ensure shared arena + final chosen loadout are preloading during the 0.70s launch animation.
	LOADING.warm_shared_arena()
	LOADING.warm_hero_loadout(GameState.selected_character, GameState.selected_primary, GameState.selected_secondary)
	var start_stream: AudioStream = load(START_SFX_PATH) as AudioStream if ResourceLoader.exists(START_SFX_PATH) else null
	if start_stream != null:
		AudioManager.play_stream(start_stream, -3.0)
	AudioManager.stop_music(0.9) # menu music fades to silence over the launch, before the arena loads
	_set_hero_facing("castle", false)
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
	launch_tw.tween_property(left_column, "position:x", -440.0, 0.16 if reduced else 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	launch_tw.tween_property(left_column, "modulate:a", 0.0, 0.14 if reduced else 0.22)
	launch_tw.tween_property(gothic_banner, "modulate:a", 0.0, 0.14 if reduced else 0.22)
	launch_tw.tween_property(left_scrim, "modulate:a", 0.0, 0.18 if reduced else 0.26)
	menu_ember_emitter.emitting = false

	if not reduced:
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

	launch_tw.tween_property(blackout, "modulate:a", 1.0, 0.25 if reduced else 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await launch_tw.finished

	GameState.reset_run_stats()
	LOADING.target_path = ARENA
	UI.switch_scene(get_tree(), LOADING_SCENE)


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
		var hovered_or_focused := _hovering_endless or _endless_btn.has_focus()
		# Ground & sanctum crystals ALWAYS shift to blood-red on Endless hover (even while locked!)
		_set_crystal_red_mood(hovered_or_focused)
		if _is_endless_available():
			_set_endless_mood(hovered_or_focused)
		else:
			_set_endless_mood(false)


func _set_crystal_red_mood(active: bool) -> void:
	if _crystal_red_preview == active:
		return
	_crystal_red_preview = active
	if _crystal_tween and _crystal_tween.is_valid():
		_crystal_tween.kill()
	var dur := 0.14 if _is_reduced_motion() else 0.30
	_crystal_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_crystal_tween.tween_method(_apply_crystal_red_blend, _crystal_red_blend, 1.0 if active else 0.0, dur)


func _apply_crystal_red_blend(t: float) -> void:
	_crystal_red_blend = t
	var crys_mat := ground_crystals_front.material as ShaderMaterial
	if crys_mat:
		crys_mat.set_shader_parameter("crimson_blend", t)
	var crys_tint := Color(0.24, 0.94, 0.80, 0.56).lerp(Color(1.0, 0.16, 0.22, 0.74), t)
	crystal_ground_glow.modulate = crys_tint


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
	for node in [sky_backdrop, clouds_far, clouds_near, valley_mist, chasm_water, body_sprite, primary_weapon_sprite, secondary_back_socket]:
		var mat := node.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("endless_blend", t)
	if is_instance_valid(_title_grad_mat):
		_title_grad_mat.set_shader_parameter("endless_blend", t)

	var abyss_far := Color(1.08, 0.54, 0.58, 1.0)
	var abyss_env := Color(1.06, 0.62, 0.66, 1.0)
	mountains_far.modulate = Color.WHITE.lerp(abyss_far, t)
	citadel_mid.modulate = Color.WHITE.lerp(abyss_env, t)
	chasm_mid_far.modulate = Color.WHITE.lerp(abyss_env, t)
	ruins_mid.modulate = Color.WHITE.lerp(abyss_env, t)
	cliff_fg.modulate = Color.WHITE.lerp(Color(1.0, 0.72, 0.74, 1.0), t)
	fg_branch_frame.modulate = Color.WHITE.lerp(Color(1.0, 0.74, 0.76, 1.0), t)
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
		pts.append(Vector2(roundf(cur_x), roundf(py - step_y * 0.35)))
		pts.append(Vector2(roundf(cur_x), roundf(py)))
	return pts


func _set_lightning_intensity(val: float) -> void:
	_lightning_flash = val
	for env_node in [sky_backdrop, clouds_far, clouds_near, valley_mist, chasm_water, ground_crystals_front]:
		var mat := env_node.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("lightning_flash", val)
	for hero_node in [body_sprite, primary_weapon_sprite, secondary_back_socket]:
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
	gothic_banner.hide()
	menu_ember_emitter.emitting = false
	modal_host.add_child(modal)


func _pop_modal() -> void:
	_active_modal = null
	left_column.show()
	gothic_banner.show()
	menu_ember_emitter.emitting = not _is_reduced_motion()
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
	if OS.has_feature("web"):
		return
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

	box.add_child(GothicUI.make_label("EXIT THE SANCTUM?", 24, true, COL_GOLD_BRIGHT))
	box.add_child(OrnateFiligreeDivider.new("medallion", 14.0))
	box.add_child(GothicUI.make_label("Return to desktop?", 14, false, COL_IVORY_MUTED))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)

	var close_exit := func() -> void:
		modal.hide()
		modal.queue_free()
		_pop_modal()

	var cancel := OrnateGothicButton.new("CANCEL", close_exit, "standard", 16)
	cancel.custom_minimum_size = Vector2(146, 44)
	row.add_child(cancel)

	var quit_btn := OrnateGothicButton.new("EXIT", get_tree().quit, "crimson", 16)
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
	var notch_left := 0
	var notch_right := 0
	if DisplayServer.get_name() != "headless":
		var win_sz := Vector2(DisplayServer.window_get_size())
		var safe := DisplayServer.get_display_safe_area()
		if win_sz.x > 1.0 and safe.size.x > 0:
			var sx := size.x / win_sz.x
			notch_left = clampi(roundi(float(safe.position.x) * sx), 0, 96)
			notch_right = clampi(roundi(float(win_sz.x - safe.end.x) * sx), 0, 96)
	left_column.custom_minimum_size.x = clampf(size.x * 0.29, 344.0, 380.0)
	safe_margin.add_theme_constant_override("margin_left", (24 if compact else 38) + notch_left)
	safe_margin.add_theme_constant_override("margin_top", 12 if compact else 20)
	safe_margin.add_theme_constant_override("margin_right", (24 if compact else 36) + notch_right)
	safe_margin.add_theme_constant_override("margin_bottom", 12 if compact else 18)


func _is_reduced_motion() -> bool:
	return String(PREFS.read("comfort", "flash_intensity", "Normal")) == "Reduced"


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or launching:
		return
	if is_instance_valid(_active_modal):
		if _active_modal.name == "ExitConfirmModal":
			_active_modal.hide()
			_active_modal.queue_free()
			_pop_modal()
		return
	if loadout:
		_back()
	else:
		_open_confirm_exit()


func _input(event: InputEvent) -> void:
	if launching:
		get_viewport().set_input_as_handled()
		return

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
