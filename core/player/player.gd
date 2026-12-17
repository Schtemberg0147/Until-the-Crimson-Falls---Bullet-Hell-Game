extends CharacterBody2D

signal hp_changed(current: float, max_hp: float)
signal guard_changed(current: float, max_guard: float, is_broken: bool)
signal xp_changed(current_xp: int, xp_to_next_level: int, level: int)
signal leveled_up(new_level: int)
signal skills_updated(dash_cd: float, dash_max: float, parry_cd: float, q_cd: float, q_max: float, ult_energy: float, ult_active_left: float)
signal element_changed(active_element: String, previous_element: String)
signal kit_slot_changed(slot_index: int, kit_data: Dictionary)
signal kit_morph_started(slot_index: int, duration: float)
signal parry_succeeded
signal died

const PROJECTILE_SCENE: PackedScene = preload("res://core/projectiles/projectile.tscn")
const ECHO_WAVE_PATH: String = "res://core/projectiles/echo_wave.tscn"
const AEGIS_PULSE_PATH: String = "res://core/projectiles/aegis_pulse.tscn"
const PLAYER_ARROW_SCENE: PackedScene = preload("res://core/projectiles/player_arrow.tscn")
const ELEMENTAL_ORB_SCENE: PackedScene = preload("res://core/projectiles/elemental_orb.tscn")
const STARFALL_ZONE_PATH: String = "res://core/projectiles/starfall_zone.tscn"
const VEIL_RUNE_PATH: String = "res://core/projectiles/veil_rune.tscn"
const SERAPHIM_WISP_PATH: String = "res://core/companions/seraphim_wisp.tscn"
const HOMING_BOLT_SCENE: PackedScene = preload("res://core/projectiles/homing_bolt.tscn")
const SMITE_PILLAR_PATH: String = "res://core/projectiles/smite_pillar.tscn"
const ULT_AOE_STRIKE_PATH: String = "res://core/projectiles/ult_aoe_strike.tscn"

static var _lazy_scene_cache: Dictionary = {}


static func _get_lazy_scene(path: String) -> PackedScene:
	if _lazy_scene_cache.has(path):
		return _lazy_scene_cache[path] as PackedScene
	var ps := load(path) as PackedScene
	_lazy_scene_cache[path] = ps
	return ps

const COLOR_PARRY_SHIELD: Color = Color("#ffd95a")
const COLOR_BLOCK_SHIELD: Color = Color(0.545098, 0.019608, 0.94902, 0.7) # Translucent #8b05f2
const COLOR_PARRY_FLASH: Color = Color(1.0, 0.99, 0.88, 1.0)
const COLOR_PARRY_WHIFF: Color = Color(0.55, 0.55, 0.62, 0.8)
const COLOR_SLASH_DEFAULT: Color = Color(0.95, 0.25, 0.35, 0.65)
const COLOR_SLASH_FLAME: Color = Color(1.0, 0.58, 0.16, 0.78)
const COLOR_SLASH_FROST: Color = Color(0.32, 0.90, 1.0, 0.78)
const COLOR_SLASH_VENGEFUL: Color = Color(1.0, 0.85, 0.35, 0.88)
const COLOR_SLASH_CHARGED: Color = Color(1.0, 0.72, 0.38, 0.92)

const ELEMENT_COLORS: Dictionary = {
	"fire": Color("#ff6b2b"),
	"ice": Color("#5ce1ff"),
	"wind": Color("#6effb8"),
	"lightning": Color("#ffe853"),
}
const FIRE_ENCHANT_SPLASH_RADIUS: float = 65.0

const BASE_BLOCK_SPEED_MULTIPLIER: float = 0.6 # 40% slower while blocking
const CHARGE_SPEED_MULTIPLIER: float = 0.75
const BASE_GUARD_REGEN_RATE: float = 22.0
const GUARD_BREAK_DURATION: float = 2.0
const PARRY_GUARD_REFUND: float = 25.0
const PARRY_HITSTOP_DURATION: float = 0.06
const PARRY_HITSTOP_TIMESCALE: float = 0.05
const IMPERFECT_PARRY_COOLDOWN: float = 0.9
const INPUT_BUFFER_WINDOW: float = 0.12
const KYLE_MORPH_DURATION: float = 0.22
const HEAVY_MELEE_WEAPONS: Array[String] = ["aura_greatsword", "spear_halberd"]
## Kyle's projections take the look of his active aura form (ElementVfx.ORB keys).
const KYLE_FORM_LOOK: Dictionary = {"rend": "kyle_rend", "bulwark": "kyle_bulwark", "breaker": "kyle_breaker", "overdrive": "kyle_vortex"}
const HEAVY_RANGED_WEAPONS: Array[String] = ["bow_obsidianwarbow", "proj_soullance"]

enum SwingPhase {
	NONE,
	ANTICIPATION,
	ACTIVE,
	RECOVERY,
}
const INVULN_DURATION: float = 0.35
const XP_LEVEL_SCALING: float = 1.35

const MELEE_CHARGE_THRESHOLD: float = 0.45
const RANGED_CHARGE_THRESHOLD: float = 0.50
const CHARGE_BAR_SHOW_DELAY: float = 0.08
const BASE_KNOCKBACK: float = 340.0
const BASE_PICKUP_RADIUS: float = 150.0
const XP_STREAK_RESET_SEC: float = 0.35
const XP_STREAK_PITCHES: Array[float] = [1.0, 1.06, 1.12, 1.19, 1.26, 1.33, 1.41, 1.50]
const RIPOSTE_DURATION: float = 3.0
const RIPOSTE_ATTACK_SPEED_BONUS: float = 0.20
const LEVEL_DAMAGE_GROWTH: float = 0.02 # +2% base damage per level past 1 (linear)
const LEVEL_HP_GROWTH: float = 2.0 # +2 max HP per level past 1
const SHIROU_KIT_COOLDOWN: float = 2.0 # flat RMB formula cooldown, normal and charged alike
# Fully charged LMB multiplier per character, set against each one's base damage so a level-1 charged hit
# lands just under a fresh Thrall (38 HP): Frey 16 x2.0 = 32, Kyle 24 x0.92 x1.65 = 36, Shirou 20 x1.05 x1.8 = 38
const HEAVY_MELEE_MULT: Dictionary = {"frey": 2.0, "kyle": 1.65, "shirou": 1.8}
const CHARGED_ATTACK_COOLDOWN: float = 4.0 # shared by fully charged LMB and RMB; normal attacks ignore it
const COLOR_CHARGE_LOCKED: Color = Color(0.62, 0.36, 0.5, 0.85)
const KIT_SWITCH_COOLDOWN: float = 1.5 # between element / form changes, all characters
const ATTACK_SWITCH_DELAY: float = 1.0 # LMB <-> RMB transition lock, separate from each attack's own cooldown
const BASE_VISION_LIGHT_SCALE: float = 2.2
const BASE_VISION_LIGHT_ENERGY: float = 0.85

const DASH_INVULN_DURATION: float = 0.25
const Q_COOLDOWN_MAX: float = 7.5
const ULT_ENERGY_MAX: float = 100.0
const ADULT_MC_ULT_DURATION: float = 8.0
const ADULT_MC_ULT_FIRE_INTERVAL: float = 0.28
const KYLE_ULT_DURATION: float = 6.0
const KYLE_ULT_RUPTURE_INTERVAL: float = 0.70
const SHIROU_ULT_DURATION: float = 7.5
const ULT_CDR_MULTIPLIER: float = 2.5
const ULT_AOE_INTERVAL: float = 0.85
const ULT_ORB_SEEK_RADIUS: float = 650.0
const ULT_AOE_SEEK_RADIUS: float = 520.0
const MENTOR_AOE_MIN_PREFER_DIST: float = 120.0
const ELEMENT_CYCLE: Array[String] = ["fire", "lightning", "ice", "wind"]

const FLAME_DAMAGE_TABLE: Array[float] = [6.0, 10.0, 15.0, 21.0, 28.0]
const FROST_SLOW_TABLE: Array[float] = [0.25, 0.32, 0.38, 0.44, 0.50]
const STORM_TARGETS_TABLE: Array[int] = [2, 3, 4, 5, 6]
const SIPHON_CHANCE_TABLE: Array[float] = [0.06, 0.10, 0.15]
const PRISM_COUNT_TABLE: Array[int] = [3, 4, 5]
const AEGIS_RADIUS_TABLE: Array[float] = [140.0, 200.0, 260.0]
const VENGEFUL_MULT_TABLE: Array[float] = [2.0, 2.5, 3.0]
const WISP_INTERVAL_TABLE: Array[float] = [1.1, 0.9, 0.75]
const HALO_COUNT_TABLE: Array[int] = [2, 3, 4]
const FEATHER_COUNT_TABLE: Array[int] = [2, 3, 4]
const SMITE_INTERVAL_TABLE: Array[float] = [3.5, 2.7, 2.0]
const SMITE_MULT_TABLE: Array[float] = [1.8, 2.3, 2.8]
const SMITE_RANGE: float = 380.0

@export var aim_smooth_speed: float = 18.0
@export var swing_half_angle_deg: float = 70.0

@onready var body_visual: Polygon2D = $BodyVisual
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var weapon_visual: Polygon2D = $WeaponPivot/WeaponVisual
@onready var bow_visual: Node2D = $WeaponPivot/BowVisual
@onready var bow_arc: Line2D = $WeaponPivot/BowVisual/BowArc
@onready var nocked_arrow: Polygon2D = $WeaponPivot/BowVisual/NockedArrow
@onready var slash_area: Area2D = $WeaponPivot/SlashArea
@onready var slash_collision: CollisionShape2D = $WeaponPivot/SlashArea/SlashCollision
@onready var slash_visual: Polygon2D = $WeaponPivot/SlashArea/SlashVisual
@onready var elemental_orbit_pivot: Node2D = $ElementalOrbitPivot
@onready var parry_shield: Area2D = $ParryShield
@onready var parry_shield_collision: CollisionShape2D = $ParryShield/ParryShieldCollision
@onready var parry_shield_visual: Line2D = $ParryShield/ParryShieldVisual
@onready var tackle_area: Area2D = $TackleArea
@onready var tackle_collision: CollisionShape2D = $TackleArea/TackleCollision
@onready var pickup_magnet: Area2D = $PickupMagnet
@onready var halo_blades: HaloBlades = $HaloBlades
@onready var vision_light: PointLight2D = $VisionLight
@onready var charge_bar: ProgressBar = $ChargeBar
@onready var parry_timer: Timer = $ParryTimer

# Resolved character & loadout data (from GameState + CharacterDatabase / WeaponDatabase)
var character_id: String = "frey"
var character_data: Dictionary = {}
var primary_weapon: Dictionary = {}
var secondary_weapon: Dictionary = {}
var signature_awakened: bool = false

# Base character stats
var _base_max_hp: float = 100.0
var _base_move_speed: float = 210.0
var _base_attack_damage: float = 16.0
var _base_attack_speed: float = 1.35
var _base_max_guard: float = 100.0

# Effective stats
var max_hp: float = 100.0
var current_hp: float = 100.0
var move_speed: float = 210.0
var attack_damage: float = 16.0
var attack_speed: float = 1.35
var max_guard: float = 100.0
var current_guard: float = 100.0
var parry_window: float = 0.26
var pickup_radius: float = BASE_PICKUP_RADIUS
var pickup_radius_multiplier: float = 1.0
var knockback_force_multiplier: float = 1.0
var aoe_size_multiplier: float = 1.0
var draw_speed_multiplier: float = 1.0

var level: int = 1
var current_xp: int = 0
var xp_to_next_level: int = 20
var _xp_streak_index: int = 0
var _xp_streak_last_usec: int = 0

# Upgrade & passive tracking
var blessing_manager: BlessingManager = null
var _blessing_fx: BlessingEffects = null
var upgrade_ranks: Dictionary = {}
var swing_counter: int = 0
var vengeful_swings_left: int = 0

# Character-exclusive 4-slot kit state (1/2/3/4 + Q quick-switch)
var _kit_slots: Array[Dictionary] = []
var active_kit_slot: int = 1
var previous_kit_slot: int = 2
var active_kit_id: String = "fire"
var _is_morphing: bool = false
var _morph_timer: float = 0.0
var _pending_morph_slot: int = 1
var _last_bulwark_slam_usec: int = 0

# Legacy element fields (strictly active for Frey; index-mapped for HUD backwards-compatibility)
var active_element: String = "fire"
var previous_element: String = "ice"

# Skill cooldowns & energy
var dash_cd_max: float = 2.5
var dash_cd_left: float = 0.0
var parry_cd_left: float = 0.0
var q_cd_max: float = Q_COOLDOWN_MAX
var q_cd_left: float = 0.0
var ult_energy: float = 0.0
var ult_active_left: float = 0.0
var landed_parry_this_window: bool = false

var is_parrying: bool = false
var is_blocking: bool = false
var is_guard_broken: bool = false
var is_dead: bool = false

var _slash_scale: float = 1.0
var _knockback_mult: float = 1.0
var _guard_regen_rate: float = BASE_GUARD_REGEN_RATE
var _block_speed_multiplier: float = BASE_BLOCK_SPEED_MULTIPLIER
var _riposte_timer: float = 0.0
var _aegis_resonance_timer: float = 0.0
var _vision_boost_timer: float = 0.0
var _kyle_light_timer: float = 0.0
var _kyle_aura_hit_count: int = 0
var _frey_dash_volley_fired: bool = false
var _spectral_echo: SpectralEcho = null
var _sanctum_array: SanctumArray = null

var _active_weapon_mode: String = "melee"
var _aim_angle: float = 0.0
var _swing_offset: float = 0.0
var _swing_dir: int = 1 # 1: +70° -> -70°, -1: -70° -> +70°
var _is_attacking: bool = false
var _attack_cooldown: float = 0.0
var _ranged_cooldown: float = 0.0
var _ranged_cooldown_total: float = 0.0
var _switch_lock_timer: float = 0.0
var _charged_cd_timer: float = 0.0
var _kit_switch_cd: float = 0.0
var _kit_switch_nag_cd: float = 0.0 # throttles the 'not ready' pop-up
var _switch_locked_mode: String = "" # the attack side that is locked: "melee" or "ranged"
var _melee_waiting: bool = false # LMB was pressed during the lock
var _ranged_waiting: bool = false

# Dash state
var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_speed: float = 720.0
var _dash_invuln_timer: float = 0.0
var _afterimage_timer: float = 0.0
var _afterimages_left: int = 0
var _tackle_hit_bodies: Array[Node2D] = []

# Ultimate runtime state
var _ult_fire_timer: float = 0.0
var _ult_element_index: int = 0
var ult_aoe_timer: float = 0.0
var _ult_aoe_element_index: int = 0
var _kyle_overdrive_aura: SovereignOverdriveAura = null
var _shirou_transmutation_circle: TransmutationCircle = null
var _frey_convergence_aura: ElementalConvergenceAura = null

# Companion runtime state
var _active_wisps: Array[SeraphimWisp] = []
var _active_halo_count: int = 0
var _feather_attack_counter: int = 0
var _smite_timer: float = 0.5

# Charge state
var _charging_melee: bool = false
var _charging_ranged: bool = false
var _melee_charge_time: float = 0.0
var _ranged_charge_time: float = 0.0
var _charge_ready_flashed: bool = false

# Active swing payload
var _swing_phase: SwingPhase = SwingPhase.NONE
var _swing_phase_timer: float = 0.0
var _pending_swing_heavy: bool = false
var _pending_swing_vengeful: bool = false
var _pending_swing_vengeful_mult: float = 1.0
var _pending_swing_scale: float = 1.0
var _pending_swing_half_deg: float = 70.0
var _pending_swing_duration: float = 0.14
var _pending_swing_color: Color = COLOR_SLASH_DEFAULT
var _current_swing_damage: float = 16.0
var _current_swing_knockback: float = BASE_KNOCKBACK
var _current_swing_is_heavy: bool = false
var _current_swing_is_vengeful: bool = false
var _current_swing_triggers_storm: bool = false
var _storm_triggered_this_swing: bool = false
var _current_swing_element: String = "fire"

# Input buffers (0.12s) + micro-lunge / micro-recoil impulses
var _buffer_attack: float = 0.0
var _buffer_ranged: float = 0.0
var _buffer_dash: float = 0.0
var _lunge_velocity: Vector2 = Vector2.ZERO
var _recoil_velocity: Vector2 = Vector2.ZERO
var _squash_tween: Tween

# Mobile / Touch controls & Smart Auto-Aim + Drag-to-Aim state
const TOUCH_AUTO_AIM_RANGE: float = 640.0
var touch_aim_active: bool = false
var touch_move_vector: Vector2 = Vector2.ZERO
var touch_manual_aim_dir: Vector2 = Vector2.ZERO # magnitude 0..1 when dragging an attack/skill button
var touch_last_aim_dir: Vector2 = Vector2.RIGHT
var touch_auto_aim_target: Node2D = null
var _touch_held_actions: Dictionary = {}
var _touch_just_pressed_actions: Dictionary = {}
var _touch_just_released_actions: Dictionary = {}

var _guard_break_timer: float = 0.0
var _is_invulnerable: bool = false
var _invuln_timer: float = 0.0
var _hitstop_id: int = 0

var _swing_tween: Tween
var _flash_tween: Tween
var _shield_flash_tween: Tween
var _invuln_tween: Tween
var _hit_bodies: Array[Node2D] = []
var _parried_bodies: Array[Node2D] = []

var _default_body_color: Color
var _default_weapon_color: Color
var _default_bow_pos: Vector2

# Runtime visual sockets (loaded from res://sprites/visuals/)
var _custom_body_visual: Node2D = null
var _custom_body_sprite: AnimatedSprite2D = null
var _custom_sword_visual: Node2D = null
var _custom_sword_sprite: Sprite2D = null
var _blade_aura: Sprite2D = null # Frey's element sheath on the sword while she swings
var _custom_bow_visual: Node2D = null
var _custom_bow_sprite: Sprite2D = null


func _ready() -> void:
	add_to_group("player")
	_load_stats_from_game_state()
	if is_instance_valid(body_visual) and character_data.has("body_color"):
		body_visual.color = character_data["body_color"]
	_default_body_color = body_visual.color
	_default_weapon_color = weapon_visual.color
	_default_bow_pos = bow_visual.position

	if is_instance_valid(vision_light):
		vision_light.texture = SanctumDeployable.create_radial_light_texture(256)
		vision_light.texture_scale = BASE_VISION_LIGHT_SCALE
		vision_light.energy = BASE_VISION_LIGHT_ENERGY

	dash_cd_max = float(character_data.get("dash_cd", 2.5))

	slash_collision.disabled = true
	slash_visual.visible = false
	bow_visual.visible = false
	elemental_orbit_pivot.visible = false
	tackle_collision.disabled = true
	charge_bar.visible = false
	_swing_offset = deg_to_rad(swing_half_angle_deg)

	parry_shield_collision.disabled = true
	parry_shield_visual.visible = false
	parry_timer.one_shot = true
	parry_timer.wait_time = parry_window

	slash_area.body_entered.connect(_on_slash_area_body_entered)
	slash_area.area_entered.connect(_on_slash_area_area_entered)
	tackle_area.body_entered.connect(_on_tackle_area_body_entered)
	tackle_area.area_entered.connect(_on_tackle_area_area_entered)
	parry_shield.area_entered.connect(_on_parry_shield_area_entered)
	parry_shield.body_entered.connect(_on_parry_shield_body_entered)
	pickup_magnet.area_entered.connect(_on_pickup_magnet_area_entered)
	parry_timer.timeout.connect(_on_parry_timer_timeout)

	_load_visual_sockets()
	_apply_element_visuals()
	_ensure_unique_magnet_shape()
	blessing_manager = BlessingManager.new()
	blessing_manager.name = "BlessingManager"
	add_child(blessing_manager)
	_blessing_fx = BlessingEffects.new()
	_blessing_fx.setup(self, blessing_manager)
	recalculate_stats()
	var feel: Node = get_node_or_null("/root/CombatFeel")
	var cam := get_node_or_null("Camera2D") as Camera2D
	if feel != null and feel.has_method("register_camera") and cam != null:
		feel.register_camera(cam)
	call_deferred("_emit_initial_stats")


func _load_visual_sockets() -> void:
	# Character visual socket (checks canonical + legacy visual scene names)
	var visual_candidates: Array = character_data.get("visual_ids", [character_id])
	for vid in visual_candidates:
		var char_path: String = "res://sprites/visuals/%s_visual.tscn" % String(vid)
		if not ResourceLoader.exists(char_path):
			continue
		var char_scene := _get_lazy_scene(char_path)
		if char_scene == null:
			continue
		var inst := char_scene.instantiate() as Node2D
		if inst == null:
			continue
		var anim := inst.get_node_or_null("Sprite") as AnimatedSprite2D
		if anim != null and anim.sprite_frames != null and anim.sprite_frames.get_animation_names().size() > 0:
			add_child(inst)
			_custom_body_visual = inst
			_custom_body_sprite = anim
			body_visual.visible = false
			_play_custom_body_anim("idle")
			break
		else:
			inst.queue_free()

	# Sword / Aura Greatsword visual socket
	var is_greatsword: bool = String(primary_weapon.get("id", "")) == "aura_greatsword"
	var sword_path: String = "res://sprites/visuals/weapon_greatsword_visual.tscn" if (is_greatsword and ResourceLoader.exists("res://sprites/visuals/weapon_greatsword_visual.tscn")) else "res://sprites/visuals/weapon_sword_visual.tscn"
	if ResourceLoader.exists(sword_path):
		var sword_scene := load(sword_path) as PackedScene
		if sword_scene != null:
			var inst := sword_scene.instantiate() as Node2D
			if inst != null:
				var spr := inst.get_node_or_null("Sprite") as Sprite2D
				if spr != null and spr.texture != null:
					inst.position = weapon_visual.position
					weapon_pivot.add_child(inst)
					_custom_sword_visual = inst
					_custom_sword_sprite = spr
					weapon_visual.visible = false
					if is_greatsword:
						# Show greatsword cleanly as a swing effect so it doesn't double Kyle's idle arm
						inst.set_meta("swing_only_visual", true)
						inst.visible = false
					else:
						inst.visible = (_active_weapon_mode == "melee")
				else:
					inst.queue_free()

	# Bow visual socket
	var bow_path: String = "res://sprites/visuals/weapon_bow_visual.tscn"
	if ResourceLoader.exists(bow_path):
		var bow_scene := load(bow_path) as PackedScene
		if bow_scene != null:
			var inst := bow_scene.instantiate() as Node2D
			if inst != null:
				var spr := inst.get_node_or_null("Sprite") as Sprite2D
				if spr != null and spr.texture != null:
					inst.position = _default_bow_pos
					weapon_pivot.add_child(inst)
					_custom_bow_visual = inst
					_custom_bow_sprite = spr
					bow_visual.visible = false
					inst.visible = (_active_weapon_mode == "ranged")
				else:
					inst.queue_free()


func _get_active_sword_node() -> Node2D:
	return _custom_sword_visual if is_instance_valid(_custom_sword_visual) else weapon_visual


func _get_active_bow_node() -> Node2D:
	return _custom_bow_visual if is_instance_valid(_custom_bow_visual) else bow_visual


func _play_custom_body_anim(preferred: String) -> void:
	if not is_instance_valid(_custom_body_sprite) or _custom_body_sprite.sprite_frames == null:
		return
	var frames: SpriteFrames = _custom_body_sprite.sprite_frames
	var anim_name: String = ""
	if frames.has_animation(preferred):
		anim_name = preferred
	elif preferred == "walk" and frames.has_animation("run"):
		anim_name = "run"
	elif frames.has_animation("idle"):
		anim_name = "idle"
	else:
		var names: PackedStringArray = frames.get_animation_names()
		if names.size() > 0:
			anim_name = names[0]

	if not anim_name.is_empty() and (_custom_body_sprite.animation != anim_name or not _custom_body_sprite.is_playing()):
		_custom_body_sprite.play(anim_name)


func _update_custom_body_animation() -> void:
	if not is_instance_valid(_custom_body_sprite):
		return
	if velocity.length() > 10.0:
		_play_custom_body_anim("walk")
	else:
		_play_custom_body_anim("idle")

	if absf(velocity.x) > 5.0:
		_custom_body_sprite.flip_h = velocity.x < 0.0
	else:
		_custom_body_sprite.flip_h = cos(_aim_angle) < 0.0


func _exit_tree() -> void:
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
	for wisp in _active_wisps:
		if is_instance_valid(wisp):
			wisp.queue_free()
	_active_wisps.clear()
	if is_instance_valid(_spectral_echo):
		_spectral_echo.queue_free()
	if is_instance_valid(_sanctum_array):
		_sanctum_array.queue_free()
	if is_instance_valid(_kyle_overdrive_aura):
		_kyle_overdrive_aura.queue_free()
	if is_instance_valid(_shirou_transmutation_circle):
		_shirou_transmutation_circle.queue_free()
	if is_instance_valid(_frey_convergence_aura):
		_frey_convergence_aura.queue_free()


func _load_stats_from_game_state() -> void:
	character_id = CharacterDatabase.resolve_id(GameState.selected_character)
	character_data = CharacterDatabase.get_character(character_id)
	primary_weapon = WeaponDatabase.get_weapon(GameState.selected_primary, character_id, "primary")
	secondary_weapon = WeaponDatabase.get_weapon(GameState.selected_secondary, character_id, "secondary")

	_base_max_hp = float(character_data["max_hp"])
	max_hp = _base_max_hp
	current_hp = max_hp
	_base_move_speed = float(character_data["move_speed"])
	_base_attack_damage = float(character_data["damage"])
	_base_attack_speed = float(character_data["attack_speed"])
	_base_max_guard = float(character_data["max_guard"])
	max_guard = _base_max_guard
	current_guard = max_guard
	parry_window = float(character_data["parry_window"])
	level = 1
	current_xp = 0
	xp_to_next_level = calculate_xp_for_level(1)
	_kit_slots = CharacterKitData.get_slots_for_character(character_id)
	active_kit_slot = 1
	previous_kit_slot = 2
	active_kit_id = String(_kit_slots[0]["id"])
	active_element = active_kit_id if character_id == "frey" else "fire"
	previous_element = String(_kit_slots[1]["id"]) if character_id == "frey" else "ice"
	_is_morphing = false
	_morph_timer = 0.0
	_pending_morph_slot = 1
	GameState.current_level = 1
	GameState.awakening_progress = "0/3"


func get_kit_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in _kit_slots:
		out.append((s as Dictionary).duplicate())
	return out


func get_active_kit_data() -> Dictionary:
	if _kit_slots.is_empty():
		return CharacterKitData.get_slot(character_id, active_kit_slot)
	return (_kit_slots[clampi(active_kit_slot - 1, 0, _kit_slots.size() - 1)] as Dictionary).duplicate()


static func calculate_xp_for_level(lvl: int) -> int:
	# Quadratic curve paced against the wave director's XP income: Lv 10 ~5:00, Lv 20 ~11:00, Lv 25 ~15:00.
	# Lv 1 = 156, Lv 10 = 1020, Lv 20 = 3120, Lv 30 = 6420.
	var l: int = maxi(1, lvl)
	return 120 + 30 * l + 6 * l * l


func _ensure_unique_magnet_shape() -> void:
	if not is_instance_valid(pickup_magnet):
		return
	var col := pickup_magnet.get_node_or_null("PickupMagnetCollision") as CollisionShape2D
	if col != null and col.shape is CircleShape2D:
		col.shape = (col.shape as CircleShape2D).duplicate()
		(col.shape as CircleShape2D).radius = pickup_radius


func _sync_pickup_magnet_radius() -> void:
	if not is_instance_valid(pickup_magnet):
		return
	var col := pickup_magnet.get_node_or_null("PickupMagnetCollision") as CollisionShape2D
	if col != null and col.shape is CircleShape2D:
		(col.shape as CircleShape2D).radius = pickup_radius


func get_upgrade_rank(upgrade_id: String) -> int:
	return int(upgrade_ranks.get(upgrade_id, 0))


func get_level_up_choices(count: int = 4) -> Array:
	if is_instance_valid(blessing_manager):
		return blessing_manager.roll_level_up_choices(count)
	var pool: Array = UpgradeDatabase.get_finite_choices(upgrade_ranks)
	for sig in SignatureBlessingDatabase.get_unowned_pieces(character_id, upgrade_ranks):
		pool.append(sig)
	pool.shuffle()
	if pool.size() > count:
		pool.resize(count)
	if pool.size() < count:
		var used: Array = []
		for item in pool:
			used.append(String(item["id"]))
		for mastery in UpgradeDatabase.get_mastery_choices(count - pool.size(), used):
			pool.append(mastery)
	return pool


func compute_blessing_hit_payload(target: Node2D, raw_damage: float, already_crit: bool, proc_depth: int = 0) -> Dictionary:
	if _blessing_fx != null:
		return _blessing_fx.compute_hit_payload(target, raw_damage, already_crit, proc_depth)
	return {"damage": raw_damage, "is_crit": already_crit, "super_crit": false}


func on_projectile_landed(target: Node2D, hit_dir: Vector2, dmg: float, is_crit: bool, elem_type: String, is_charged: bool, proc_depth: int = 0) -> void:
	if proc_depth == 0:
		apply_on_hit_buffs(target, is_charged, elem_type)
		add_ult_energy(2.0)
	else:
		add_ult_energy(0.5)
	if _blessing_fx != null:
		_blessing_fx.on_hit_landed(target, hit_dir, dmg, is_crit, false, proc_depth)


func grant_relic_chest_blessing() -> Dictionary:
	var piece: Dictionary = SignatureBlessingDatabase.get_guaranteed_relic_choice(character_id, upgrade_ranks)
	if piece.is_empty():
		return {}
	apply_upgrade(String(piece["id"]))
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_relic_chest_open")
	return piece


func apply_upgrade(upgrade_id: String) -> void:
	# 1. Check new 110-entry BlessingCatalog (48 Universal + 48 Character-Exclusive + 8 Synergies + 6 Mastery)
	if BlessingCatalog.has_blessing(upgrade_id) and is_instance_valid(blessing_manager):
		var bdata: Dictionary = blessing_manager.grant_blessing(upgrade_id)
		if bdata.is_empty():
			return
		upgrade_ranks[upgrade_id] = blessing_manager.get_rank(upgrade_id)
		if upgrade_id == "iron_veil":
			current_hp += 40.0
			current_guard += 35.0
		elif upgrade_id == "iron_stance":
			current_guard += 40.0
		elif upgrade_id == "mastery_vitality":
			current_hp += 35.0
		elif upgrade_id == "aegis_pulse_ward" and _blessing_fx != null:
			_blessing_fx.aegis_barrier_ready = true
		recalculate_stats()
		current_hp = minf(current_hp, max_hp)
		current_guard = minf(current_guard, max_guard)
		hp_changed.emit(current_hp, max_hp)
		guard_changed.emit(current_guard, max_guard, is_guard_broken)
		if _blessing_fx != null:
			_blessing_fx.sync_orbitals()
		print("[Player] Acquired Blessing '%s' [%s] (Rank %d)" % [bdata["title"], bdata["tree_name"], blessing_manager.get_rank(upgrade_id)])
		return

	var is_sig: bool = SignatureBlessingDatabase.is_signature_blessing(upgrade_id)
	var data: Dictionary = SignatureBlessingDatabase.get_blessing(upgrade_id) if is_sig else UpgradeDatabase.get_upgrade(upgrade_id)
	if data.is_empty():
		push_warning("Player: Unknown upgrade '%s'" % upgrade_id)
		return

	var current_rank: int = get_upgrade_rank(upgrade_id)
	var max_rank: int = int(data.get("max_rank", 1))
	var is_infinite: bool = bool(data.get("is_infinite", false)) or max_rank < 0
	if not is_infinite and current_rank >= max_rank:
		return

	upgrade_ranks[upgrade_id] = current_rank + 1
	if upgrade_id == "unbreakable_ward":
		current_guard += 40.0
	elif upgrade_id == "unbroken_vow":
		current_guard += 30.0
	elif upgrade_id == "mastery_vitality":
		current_hp += 25.0

	if is_sig:
		var owned_count: int = SignatureBlessingDatabase.get_owned_count(character_id, upgrade_ranks)
		GameState.awakening_progress = "%d/3" % owned_count
		if owned_count >= 3 and not signature_awakened:
			_activate_signature_awakening()

	recalculate_stats()
	current_hp = minf(current_hp, max_hp)
	current_guard = minf(current_guard, max_guard)
	hp_changed.emit(current_hp, max_hp)
	guard_changed.emit(current_guard, max_guard, is_guard_broken)
	var max_str: String = "∞" if is_infinite else str(max_rank)
	print("[Player] Applied '%s' -> Rank %d/%s (Awakening: %s)" % [
		data["name"], current_rank + 1, max_str, GameState.awakening_progress
	])


func _activate_signature_awakening() -> void:
	signature_awakened = true
	GameState.awakening_progress = "3/3"
	var set_data: Dictionary = SignatureBlessingDatabase.get_set_for_character(character_id)
	print("[Player] 3/3 AWAKENING UNLOCKED: %s!" % set_data.get("awakening_title", character_id))

	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null:
		bus.signature_set_completed.emit(character_id)

	var parent_node: Node = get_parent()
	if character_id == "kyle" and not is_instance_valid(_spectral_echo) and parent_node != null:
		_spectral_echo = SpectralEcho.new()
		_spectral_echo.owner_player = self
		_spectral_echo.global_position = global_position + Vector2(-46, -30)
		parent_node.call_deferred("add_child", _spectral_echo)
	elif character_id == "shirou" and not is_instance_valid(_sanctum_array) and parent_node != null:
		_sanctum_array = SanctumArray.new()
		_sanctum_array.owner_player = self
		parent_node.call_deferred("add_child", _sanctum_array)


func recalculate_stats() -> void:
	var tempo_rank: int = get_upgrade_rank("relentless_tempo")
	var titan_rank: int = get_upgrade_rank("titan_cleave")
	var ward_rank: int = get_upgrade_rank("unbreakable_ward")

	var might_rank: int = get_upgrade_rank("mastery_might")
	var vel_rank: int = get_upgrade_rank("mastery_velocity")
	var force_rank: int = get_upgrade_rank("mastery_force")
	var reach_rank: int = get_upgrade_rank("mastery_reach")
	var vit_rank: int = get_upgrade_rank("mastery_vitality")

	var riposte_mult: float = 1.0 + RIPOSTE_ATTACK_SPEED_BONUS if _riposte_timer > 0.0 else 1.0
	var resonance_mult: float = 1.15 if _aegis_resonance_timer > 0.0 else 1.0
	var frey_awake_as: float = 1.30 if (character_id == "frey" and signature_awakened) else 1.0
	var frey_awake_ms: float = 1.25 if (character_id == "frey" and signature_awakened) else 1.0
	var kyle_awake_regen: float = 1.35 if (character_id == "kyle" and signature_awakened) else 1.0
	var veil_shard_scale: float = 1.15 if get_upgrade_rank("veil_edged_shard") > 0 else 1.0

	var guard_ratio: float = current_guard / maxf(max_guard, 1.0)
	var b_hp_bonus: float = _blessing_fx.get_max_hp_bonus() if _blessing_fx != null else 0.0
	var b_hp_mult: float = _blessing_fx.get_max_hp_multiplier() if _blessing_fx != null else 1.0
	var b_guard_bonus: float = _blessing_fx.get_max_guard_bonus() if _blessing_fx != null else 0.0
	var b_guard_mult: float = _blessing_fx.get_max_guard_multiplier() if _blessing_fx != null else 1.0
	var b_guard_regen_mult: float = _blessing_fx.get_guard_regen_multiplier() if _blessing_fx != null else 1.0
	var b_dmg_mult: float = _blessing_fx.get_damage_multiplier(guard_ratio) if _blessing_fx != null else 1.0
	var b_as_mult: float = _blessing_fx.get_attack_speed_multiplier(guard_ratio) if _blessing_fx != null else 1.0
	var b_draw_mult: float = _blessing_fx.get_draw_speed_multiplier() if _blessing_fx != null else 1.0
	var b_ms_mult: float = _blessing_fx.get_move_speed_multiplier(_is_attacking or _is_charging()) if _blessing_fx != null else 1.0
	var b_kb_mult: float = _blessing_fx.get_knockback_multiplier() if _blessing_fx != null else 1.0
	var b_size_mult: float = _blessing_fx.get_size_multiplier() if _blessing_fx != null else 1.0
	var b_melee_scale: float = _blessing_fx.get_melee_scale_multiplier() if _blessing_fx != null else 1.0
	var b_pickup_mult: float = _blessing_fx.get_pickup_radius_multiplier() if _blessing_fx != null else 1.0
	var b_dash_cd_mult: float = _blessing_fx.get_dash_cd_multiplier() if _blessing_fx != null else 1.0

	# Masteries are owned by BlessingEffects; only use legacy UpgradeDatabase multipliers when _blessing_fx is absent
	var legacy_might: float = 1.0 if _blessing_fx != null else (1.0 + 0.15 * float(might_rank))
	var legacy_vel: float = 1.0 if _blessing_fx != null else (1.0 + 0.12 * float(vel_rank))
	var legacy_force_size: float = 1.0 if _blessing_fx != null else (1.0 + 0.10 * float(force_rank))
	var legacy_force_kb: float = 1.0 if _blessing_fx != null else (1.0 + 0.25 * float(force_rank))
	var legacy_reach_ms: float = 1.0 if _blessing_fx != null else (1.0 + 0.06 * float(reach_rank))
	var legacy_reach_pick: float = 1.0 if _blessing_fx != null else (1.0 + 0.20 * float(reach_rank))
	var legacy_vit_hp: float = 0.0 if _blessing_fx != null else (20.0 * float(vit_rank))

	var kit_as_mult: float = 1.0
	var kit_draw_mult: float = 1.0
	var kit_kb_mult: float = 1.0
	if character_id == "frey":
		if active_kit_id == "wind":
			kit_as_mult = 1.22
			kit_draw_mult = 1.28
		elif active_kit_id == "lightning":
			kit_as_mult = 1.12
		elif active_kit_id == "fire":
			kit_kb_mult = 1.35
	elif character_id == "kyle":
		if active_kit_id == "rend":
			kit_as_mult = 1.18
		elif active_kit_id == "bulwark":
			kit_kb_mult = 1.55

	var kyle_ult_mult: float = 1.25 if _is_kyle_overdrive_active() else 1.0
	var frey_ult_mult: float = 1.20 if _is_frey_convergence_active() else 1.0
	var lvl_steps: float = float(maxi(0, level - 1))
	max_hp = maxf(40.0, (_base_max_hp + legacy_vit_hp + b_hp_bonus + LEVEL_HP_GROWTH * lvl_steps) * b_hp_mult)
	attack_damage = _base_attack_damage * legacy_might * b_dmg_mult * (1.0 + LEVEL_DAMAGE_GROWTH * lvl_steps)
	draw_speed_multiplier = clampf(legacy_vel * b_draw_mult * kit_draw_mult, 0.50, 2.50)
	attack_speed = clampf(
		_base_attack_speed * (1.0 + 0.16 * float(tempo_rank)) * legacy_vel * b_as_mult * kit_as_mult * riposte_mult * resonance_mult * frey_awake_as * kyle_ult_mult * frey_ult_mult,
		_base_attack_speed * 0.45,
		_base_attack_speed * 2.75
	)
	move_speed = clampf(
		_base_move_speed * (1.0 + 0.06 * float(tempo_rank)) * legacy_reach_ms * b_ms_mult * frey_awake_ms * kyle_ult_mult * frey_ult_mult,
		_base_move_speed * 0.65,
		_base_move_speed * 1.85
	)

	var base_dash_cd: float = float(character_data.get("dash_cd", 2.5))
	dash_cd_max = base_dash_cd * (0.80 if get_upgrade_rank("eclipse_step") > 0 else 1.0) * b_dash_cd_mult

	aoe_size_multiplier = clampf(legacy_force_size * b_size_mult, 0.65, 2.0)
	_slash_scale = clampf((1.0 + 0.18 * float(titan_rank)) * veil_shard_scale * b_melee_scale, 0.70, 2.35)
	knockback_force_multiplier = clampf((1.0 + 0.20 * float(titan_rank)) * legacy_force_kb * b_kb_mult * kit_kb_mult, 0.50, 3.2)
	_knockback_mult = knockback_force_multiplier

	pickup_radius_multiplier = clampf(legacy_reach_pick * b_pickup_mult, 0.80, 2.5)
	pickup_radius = BASE_PICKUP_RADIUS * pickup_radius_multiplier
	_sync_pickup_magnet_radius()

	var vow_guard_bonus: float = 30.0 if get_upgrade_rank("unbroken_vow") > 0 else 0.0
	max_guard = maxf(35.0, (_base_max_guard + 40.0 * float(ward_rank) + vow_guard_bonus + b_guard_bonus) * b_guard_mult)
	_guard_regen_rate = BASE_GUARD_REGEN_RATE * (1.0 + 0.40 * float(ward_rank)) * kyle_awake_regen * b_guard_regen_mult
	_block_speed_multiplier = minf(0.95, BASE_BLOCK_SPEED_MULTIPLIER + 0.12 * float(ward_rank))

	var sword_node: Node2D = _get_active_sword_node()
	if is_instance_valid(sword_node) and not _charging_melee:
		sword_node.scale = Vector2.ONE * _slash_scale

	_sync_companions()


func _sync_companions() -> void:
	# Seraphim Wisps (1/2/3 wisps, 1.1s/0.9s/0.75s interval)
	var wisp_rank: int = get_upgrade_rank("seraphim_wisp")
	var desired_wisps: int = wisp_rank
	if desired_wisps > 0:
		var wisp_interval: float = WISP_INTERVAL_TABLE[mini(wisp_rank - 1, WISP_INTERVAL_TABLE.size() - 1)]
		var wisp_parent: Node = get_parent()
		while _active_wisps.size() < desired_wisps and wisp_parent != null:
			var wisp := _get_lazy_scene(SERAPHIM_WISP_PATH).instantiate() as SeraphimWisp
			if wisp == null:
				break
			wisp.owner_player = self
			wisp.global_position = global_position + Vector2.from_angle(randf() * TAU) * 44.0
			wisp_parent.call_deferred("add_child", wisp)
			_active_wisps.append(wisp)
		for i in range(_active_wisps.size()):
			var w: SeraphimWisp = _active_wisps[i]
			if is_instance_valid(w):
				w.slot_index = i
				w.total_wisps = _active_wisps.size()
				w.fire_interval = wisp_interval

	# Halo Blades (2/3/4 orbiting spectral blades at 95px radius)
	var halo_rank: int = get_upgrade_rank("halo_blades")
	var desired_blades: int = HALO_COUNT_TABLE[mini(halo_rank - 1, HALO_COUNT_TABLE.size() - 1)] if halo_rank > 0 else 0
	if desired_blades != _active_halo_count and is_instance_valid(halo_blades):
		_active_halo_count = desired_blades
		halo_blades.set_blade_count(desired_blades, self)


func _emit_initial_stats() -> void:
	hp_changed.emit(current_hp, max_hp)
	guard_changed.emit(current_guard, max_guard, is_guard_broken)
	xp_changed.emit(current_xp, xp_to_next_level, level)
	element_changed.emit(active_element, previous_element)
	var kit_data: Dictionary = get_active_kit_data()
	kit_slot_changed.emit(active_kit_slot, kit_data)
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("kit_slot_changed"):
		bus.kit_slot_changed.emit(active_kit_slot, kit_data)
	_emit_skills_updated()


func _emit_skills_updated() -> void:
	skills_updated.emit(dash_cd_left, dash_cd_max, parry_cd_left, q_cd_left, q_cd_max, ult_energy, ult_active_left)


func add_ult_energy(amount: float) -> void:
	if is_dead or ult_active_left > 0.0 or amount <= 0.0:
		return
	var gained: float = amount
	if character_id == "kyle" and _blessing_fx != null and _blessing_fx.has_b("aura_overflow"):
		gained *= 1.35
	var prev: float = ult_energy
	ult_energy = minf(ULT_ENERGY_MAX, ult_energy + gained)
	if int(ult_energy) != int(prev) or (ult_energy >= ULT_ENERGY_MAX and prev < ULT_ENERGY_MAX):
		_emit_skills_updated()


func fill_ult_energy() -> void:
	if is_dead:
		return
	ult_energy = ULT_ENERGY_MAX
	_emit_skills_updated()
	print("[Player] Dev: Ultimate Energy filled to 100%%!")


func _is_kyle_overdrive_active() -> bool:
	return ult_active_left > 0.0 and character_id == "kyle"


func _is_frey_convergence_active() -> bool:
	return ult_active_left > 0.0 and character_id == "frey"


func _physics_process(delta: float) -> void:
	if is_dead:
		_clear_touch_frame_edges()
		return

	if touch_aim_active:
		touch_auto_aim_target = _find_nearest_enemy_for_aim(TOUCH_AUTO_AIM_RANGE)
	else:
		touch_auto_aim_target = null

	_update_timers(delta)
	_capture_input_buffers()
	_handle_element_switch_inputs()
	_handle_skill_inputs()
	_handle_parry_and_block_input()
	_update_guard(delta)
	_update_invulnerability(delta)
	_update_active_ultimate(delta)
	_update_skyward_smite(delta)
	_update_swing_phase(delta)
	if _blessing_fx != null:
		_blessing_fx.tick(delta, _is_attacking or _is_charging())

	if _is_dashing:
		_update_dash(delta)
	else:
		_handle_combat_input(delta)
		_handle_movement()

	_update_weapon_aim(delta)
	_update_custom_body_animation()
	_clear_touch_frame_edges()


func set_touch_aim_mode(enabled: bool) -> void:
	if touch_aim_active == enabled:
		return
	touch_aim_active = enabled
	if not enabled:
		clear_touch_inputs()
		touch_auto_aim_target = null


func set_touch_move_vector(vec: Vector2) -> void:
	touch_move_vector = vec.limit_length(1.0)
	if touch_move_vector.length_squared() > 0.04 and touch_manual_aim_dir.length_squared() <= 0.04 and not is_instance_valid(touch_auto_aim_target):
		touch_last_aim_dir = touch_move_vector.normalized()


func set_touch_manual_aim(dir: Vector2) -> void:
	touch_manual_aim_dir = dir.limit_length(1.0)
	if touch_manual_aim_dir.length_squared() > 0.04:
		touch_last_aim_dir = touch_manual_aim_dir.normalized()


func set_touch_action(action: StringName, pressed: bool) -> void:
	var was_held: bool = bool(_touch_held_actions.get(action, false))
	if pressed and not was_held:
		_touch_held_actions[action] = true
		_touch_just_pressed_actions[action] = true
	elif not pressed and was_held:
		_touch_held_actions.erase(action)
		_touch_just_released_actions[action] = true


func pulse_touch_action(action: StringName) -> void:
	_touch_just_pressed_actions[action] = true


func clear_touch_inputs() -> void:
	for action: StringName in _touch_held_actions.keys():
		_touch_just_released_actions[action] = true
	_touch_held_actions.clear()
	_touch_just_pressed_actions.clear()
	touch_move_vector = Vector2.ZERO
	touch_manual_aim_dir = Vector2.ZERO


func _clear_touch_frame_edges() -> void:
	if not _touch_just_pressed_actions.is_empty():
		_touch_just_pressed_actions.clear()
	if not _touch_just_released_actions.is_empty():
		_touch_just_released_actions.clear()


func _get_move_input() -> Vector2:
	var kb_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if touch_move_vector.length_squared() > 0.001:
		return (kb_dir + touch_move_vector).limit_length(1.0)
	return kb_dir


func _is_action_down(action: StringName) -> bool:
	if touch_aim_active and (action == &"attack" or action == &"attack_ranged"):
		return bool(_touch_held_actions.get(action, false))
	return Input.is_action_pressed(action) or bool(_touch_held_actions.get(action, false))


func _is_action_just_pressed(action: StringName) -> bool:
	if touch_aim_active and (action == &"attack" or action == &"attack_ranged"):
		return _touch_just_pressed_actions.has(action)
	return Input.is_action_just_pressed(action) or _touch_just_pressed_actions.has(action)


func _is_action_just_released(action: StringName) -> bool:
	if touch_aim_active and (action == &"attack" or action == &"attack_ranged"):
		return _touch_just_released_actions.has(action)
	return Input.is_action_just_released(action) or _touch_just_released_actions.has(action)


func _find_nearest_enemy_for_aim(max_range: float) -> Node2D:
	var best: Node2D = null
	var best_dist_sq: float = max_range * max_range
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node2D) or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if node.get("is_dead") == true:
			continue
		var d_sq: float = global_position.distance_squared_to(node.global_position)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best = node
	return best


func _get_aim_direction() -> Vector2:
	if not touch_aim_active:
		var mouse_dir: Vector2 = get_global_mouse_position() - global_position
		if mouse_dir.length_squared() > 0.0001:
			return mouse_dir.normalized()
		return Vector2.from_angle(_aim_angle)
	if touch_manual_aim_dir.length_squared() > 0.04:
		touch_last_aim_dir = touch_manual_aim_dir.normalized()
		return touch_last_aim_dir
	var target: Node2D = touch_auto_aim_target
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		target = _find_nearest_enemy_for_aim(TOUCH_AUTO_AIM_RANGE)
		touch_auto_aim_target = target
	if is_instance_valid(target):
		var to_enemy: Vector2 = target.global_position - global_position
		if to_enemy.length_squared() > 0.0001:
			touch_last_aim_dir = to_enemy.normalized()
			return touch_last_aim_dir
	var move_dir: Vector2 = _get_move_input()
	if move_dir.length_squared() > 0.04:
		touch_last_aim_dir = move_dir.normalized()
		return touch_last_aim_dir
	return touch_last_aim_dir if touch_last_aim_dir.length_squared() > 0.01 else Vector2.RIGHT


func _get_aim_target_position(default_range: float = 280.0, max_range: float = 460.0) -> Vector2:
	if not touch_aim_active:
		return get_global_mouse_position()
	if touch_manual_aim_dir.length_squared() > 0.04:
		var strength: float = clampf(touch_manual_aim_dir.length(), 0.25, 1.0)
		var dist: float = lerpf(minf(120.0, max_range), max_range, strength)
		return global_position + touch_manual_aim_dir.normalized() * dist
	var target: Node2D = touch_auto_aim_target
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		target = _find_nearest_enemy_for_aim(max_range)
	if is_instance_valid(target) and global_position.distance_to(target.global_position) <= max_range:
		return target.global_position
	return global_position + _get_aim_direction() * minf(default_range, max_range)


func _capture_input_buffers() -> void:
	if _is_action_just_pressed(&"attack"):
		_buffer_attack = INPUT_BUFFER_WINDOW
	if _is_action_just_pressed(&"attack_ranged"):
		_buffer_ranged = INPUT_BUFFER_WINDOW
	if _is_action_just_pressed(&"skill_dash"):
		_buffer_dash = INPUT_BUFFER_WINDOW


func _update_timers(delta: float) -> void:
	var skills_dirty: bool = false

	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _ranged_cooldown > 0.0:
		_ranged_cooldown = maxf(0.0, _ranged_cooldown - delta)
		if character_id == "shirou" and _ranged_cooldown_total > 0.0 and not _charging_melee and not _charging_ranged and is_instance_valid(charge_bar):
			# Grey refilling bar under Shirou while his formula throw recharges
			charge_bar.visible = _ranged_cooldown > 0.0
			charge_bar.value = 1.0 - _ranged_cooldown / _ranged_cooldown_total
			charge_bar.modulate = Color(0.55, 0.58, 0.66, 0.75)
	_kit_switch_cd = maxf(0.0, _kit_switch_cd - delta)
	_kit_switch_nag_cd = maxf(0.0, _kit_switch_nag_cd - delta)
	if _charged_cd_timer > 0.0:
		_charged_cd_timer = maxf(0.0, _charged_cd_timer - delta)
		if _charged_cd_timer <= 0.0 and not _charging_melee and not _charging_ranged:
			# Weapon flash = charged attacks are available again (while charging, the charge code flashes instead)
			if _active_weapon_mode == "ranged":
				_flash_charge_ready(_get_active_bow_node(), Color.WHITE)
			else:
				_flash_charge_ready(_get_active_sword_node(), Color.WHITE if is_instance_valid(_custom_sword_visual) else _default_weapon_color)
	if _switch_lock_timer > 0.0:
		_switch_lock_timer = maxf(0.0, _switch_lock_timer - delta)
		if (_melee_waiting or _ranged_waiting) and not _charging_melee and not _charging_ranged and is_instance_valid(charge_bar):
			# Red refilling bar when the player tries the other attack too soon
			charge_bar.visible = _switch_lock_timer > 0.0
			charge_bar.value = 1.0 - _switch_lock_timer / ATTACK_SWITCH_DELAY
			charge_bar.modulate = Color(0.95, 0.42, 0.42, 0.8)
	if _dash_invuln_timer > 0.0:
		_dash_invuln_timer = maxf(0.0, _dash_invuln_timer - delta)

	if _buffer_attack > 0.0:
		_buffer_attack = maxf(0.0, _buffer_attack - delta)
	if _buffer_ranged > 0.0:
		_buffer_ranged = maxf(0.0, _buffer_ranged - delta)
	if _buffer_dash > 0.0:
		_buffer_dash = maxf(0.0, _buffer_dash - delta)

	if _is_morphing:
		_morph_timer -= delta
		if _morph_timer <= 0.0:
			_is_morphing = false
			_morph_timer = 0.0
			_commit_kit_slot(_pending_morph_slot)

	if _lunge_velocity.length_squared() > 16.0:
		_lunge_velocity *= exp(-26.0 * delta)
	else:
		_lunge_velocity = Vector2.ZERO

	if _recoil_velocity.length_squared() > 16.0:
		_recoil_velocity *= exp(-24.0 * delta)
	else:
		_recoil_velocity = Vector2.ZERO

	var cd_rate: float = ULT_CDR_MULTIPLIER if ult_active_left > 0.0 else 1.0
	if dash_cd_left > 0.0:
		dash_cd_left = maxf(0.0, dash_cd_left - delta * cd_rate)
		skills_dirty = true
	if parry_cd_left > 0.0:
		parry_cd_left = maxf(0.0, parry_cd_left - delta * cd_rate)
		skills_dirty = true
	if q_cd_left > 0.0:
		q_cd_left = maxf(0.0, q_cd_left - delta * cd_rate)
		skills_dirty = true

	if _riposte_timer > 0.0:
		_riposte_timer = maxf(0.0, _riposte_timer - delta)
		if _riposte_timer <= 0.0:
			recalculate_stats()
	if _aegis_resonance_timer > 0.0:
		_aegis_resonance_timer = maxf(0.0, _aegis_resonance_timer - delta)
		if _aegis_resonance_timer <= 0.0:
			recalculate_stats()
	if _vision_boost_timer > 0.0:
		_vision_boost_timer = maxf(0.0, _vision_boost_timer - delta)
	if _kyle_light_timer > 0.0:
		_kyle_light_timer = maxf(0.0, _kyle_light_timer - delta)
	_update_vision_light(delta)

	if skills_dirty:
		_emit_skills_updated()


func _update_vision_light(delta: float) -> void:
	if not is_instance_valid(vision_light):
		return
	var target_scale: float = BASE_VISION_LIGHT_SCALE
	var target_energy: float = BASE_VISION_LIGHT_ENERGY
	if _vision_boost_timer > 0.0:
		target_scale = BASE_VISION_LIGHT_SCALE * 1.65
		target_energy = 1.25
	elif _kyle_light_timer > 0.0:
		target_scale = BASE_VISION_LIGHT_SCALE * 1.45
		target_energy = 1.20
	var w: float = 1.0 - exp(-6.0 * delta)
	vision_light.texture_scale = lerpf(vision_light.texture_scale, target_scale, w)
	vision_light.energy = lerpf(vision_light.energy, target_energy, w)


func _handle_element_switch_inputs() -> void:
	if _is_action_just_pressed(&"element_fire"):
		switch_kit_slot(1)
	elif _is_action_just_pressed(&"element_ice"):
		switch_kit_slot(2)
	elif _is_action_just_pressed(&"element_wind"):
		switch_kit_slot(3)
	elif _is_action_just_pressed(&"element_lightning"):
		switch_kit_slot(4)
	elif _is_action_just_pressed(&"element_prev"):
		switch_kit_slot(previous_kit_slot)


func switch_kit_slot(slot_index: int) -> void:
	var target: int = clampi(slot_index, 1, 4)
	if not _is_morphing and target == active_kit_slot:
		return
	if _is_morphing and target == _pending_morph_slot:
		return
	if _kit_switch_cd > 0.0:
		if _kit_switch_nag_cd <= 0.0:
			_kit_switch_nag_cd = 0.5
			_show_float_text("%.1fs" % _kit_switch_cd, Color(0.7, 0.7, 0.76), -58.0, -64.0, 11)
		return
	_kit_switch_cd = KIT_SWITCH_COOLDOWN

	# Kyle Form-Switch Morph Delay (0.22s, -30% with Surge Tempo, Dash-cancellable!)
	if character_id == "kyle":
		_cancel_charge()
		_cancel_active_swing()
		var has_surge: bool = _blessing_fx != null and _blessing_fx.has_b("surge_tempo")
		var morph_dur: float = KYLE_MORPH_DURATION * (0.70 if has_surge else 1.0)
		_is_morphing = true
		_morph_timer = morph_dur
		_pending_morph_slot = target

		var target_kit: Dictionary = CharacterKitData.get_slot("kyle", target)
		var accent: Color = target_kit.get("accent_color", Color("#38b6ff"))
		_play_kyle_morph_visual(accent, morph_dur)

		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("play"):
			audio.play("sfx_form_switch")

		kit_morph_started.emit(target, morph_dur)
		var bus: Node = get_node_or_null("/root/EventBus")
		if bus != null and bus.has_signal("kit_morph_started"):
			bus.kit_morph_started.emit(target, morph_dur)
		return

	_commit_kit_slot(target)


func _play_kyle_morph_visual(accent: Color, duration: float) -> void:
	var played_anim: bool = false
	if is_instance_valid(_custom_body_sprite) and _custom_body_sprite.sprite_frames != null:
		var suffix: String = "s"
		if is_instance_valid(_custom_body_visual) and _custom_body_visual.has_method("direction_suffix"):
			suffix = String(_custom_body_visual.direction_suffix(Vector2.from_angle(_aim_angle)))
		var anim_name: String = "form_switch_%s" % suffix
		if _custom_body_sprite.sprite_frames.has_animation(anim_name):
			if is_instance_valid(_custom_body_visual) and _custom_body_visual.has_method("play_action"):
				_custom_body_visual.play_action("form_switch", duration)
			else:
				_custom_body_sprite.play(anim_name)
			played_anim = true

	if not played_anim:
		_apply_body_squash(Vector2(0.88, 1.14), duration)
	# Keep unshaded azure-flame forearm burst visible in Eclipse Fog of War
	KitVfx.spawn_kyle_morph_burst(_get_projectiles_parent(), global_position, _aim_angle, accent, duration)


func _commit_kit_slot(slot_index: int) -> void:
	var target: int = clampi(slot_index, 1, 4)
	var switched: bool = target != active_kit_slot
	if switched:
		previous_kit_slot = active_kit_slot
		active_kit_slot = target

	var kit_data: Dictionary = get_active_kit_data()
	active_kit_id = String(kit_data.get("id", "fire"))

	# Keep element_changed emitting cleanly for legacy HUD compatibility while strictly restricting
	# Fire/Ice/Wind/Lightning combat behaviors to Frey.
	const LEGACY_SLOTS: Array[String] = ["fire", "ice", "wind", "lightning"]
	active_element = active_kit_id if character_id == "frey" else LEGACY_SLOTS[active_kit_slot - 1]
	previous_element = String(CharacterKitData.get_slot("frey", previous_kit_slot)["id"]) if character_id == "frey" else LEGACY_SLOTS[previous_kit_slot - 1]

	_apply_element_visuals()
	recalculate_stats()
	if switched: # the new element's name pops above the head in its own colour
		_show_float_text(String(kit_data.get("label", active_kit_id.to_upper())), kit_data.get("accent_color", Color.WHITE), -58.0, -70.0, 13)
	element_changed.emit(active_element, previous_element)
	kit_slot_changed.emit(active_kit_slot, kit_data)
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("kit_slot_changed"):
		bus.kit_slot_changed.emit(active_kit_slot, kit_data)


func _apply_element_visuals() -> void:
	var kit_data: Dictionary = get_active_kit_data()
	var col: Color = kit_data.get("accent_color", Color("#ff6b2b"))
	_default_weapon_color = col
	if is_instance_valid(weapon_visual):
		weapon_visual.color = col
	if is_instance_valid(_custom_sword_sprite):
		_custom_sword_sprite.modulate = Color.WHITE.lerp(col, 0.45)
	if is_instance_valid(bow_arc):
		bow_arc.default_color = col
	if is_instance_valid(nocked_arrow):
		nocked_arrow.color = col.lerp(Color.WHITE, 0.35)
	if is_instance_valid(_custom_bow_sprite):
		_custom_bow_sprite.modulate = Color.WHITE.lerp(col, 0.45)
	if is_instance_valid(slash_visual):
		slash_visual.color = Color(col.r, col.g, col.b, 0.78)


func _handle_skill_inputs() -> void:
	if _buffer_dash > 0.0 and dash_cd_left <= 0.0 and not _is_dashing:
		_buffer_dash = 0.0
		_start_dash()

	if _is_action_just_pressed(&"skill_q") and q_cd_left <= 0.0:
		_activate_q_skill()

	if _is_action_just_pressed(&"skill_ult") and ult_energy >= ULT_ENERGY_MAX and ult_active_left <= 0.0:
		_activate_ultimate()


func _start_dash() -> void:
	# Dash-Cancel Safety for Kyle's morph delay: immediately cancel lock & finish form switch!
	if _is_morphing:
		_is_morphing = false
		_morph_timer = 0.0
		_commit_kit_slot(_pending_morph_slot)
	if is_instance_valid(_custom_body_visual) and _custom_body_visual.get("_special") == "form_switch":
		_custom_body_visual.set("_special", "")
	_cancel_charge()
	_cancel_active_swing()
	_end_block_and_parry(true)

	var dir: Vector2 = _get_move_input()
	if dir.length_squared() < 0.01:
		dir = _get_aim_direction()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT

	_dash_dir = dir.normalized()
	_is_dashing = true
	_dash_invuln_timer = DASH_INVULN_DURATION
	dash_cd_left = dash_cd_max
	_afterimages_left = 3
	_afterimage_timer = 0.0
	_tackle_hit_bodies.clear()
	_frey_dash_volley_fired = false

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_dash_whoosh")
	var feel: Node = get_node_or_null("/root/CombatFeel")
	if feel != null and feel.has_method("shake_directional"):
		feel.shake_directional(_dash_dir, 3.2, 0.09)
	_apply_body_squash(Vector2(1.12, 0.90), 0.10)

	if character_id == "kyle":
		# Iron Tackle
		_dash_speed = 580.0
		_dash_timer = 0.22
		tackle_collision.disabled = false
	else:
		# Veil Step (Frey & Shirou)
		_dash_speed = 720.0
		_dash_timer = 0.16
		_spawn_veil_rune()
		if character_id == "frey":
			ElementVfx.spawn_dash(_get_projectiles_parent(), global_position, global_position + _dash_dir * _dash_speed * _dash_timer, active_kit_id)
			if active_kit_id == "fire":
				ElementVfx.attach_fire_spin(self, _dash_timer + 0.1)
		if character_id == "frey" and (get_upgrade_rank("eclipse_step") > 0 or signature_awakened):
			tackle_collision.disabled = false

	_spawn_dash_afterimage()
	_afterimages_left -= 1
	_afterimage_timer = _dash_timer / 3.0
	if _blessing_fx != null:
		_blessing_fx.on_dash(_dash_dir)
		recalculate_stats()
	_emit_skills_updated()


func _update_dash(delta: float) -> void:
	_dash_timer -= delta
	velocity = _dash_dir * _dash_speed
	move_and_slide()

	if _afterimages_left > 0:
		_afterimage_timer -= delta
		if _afterimage_timer <= 0.0:
			_spawn_dash_afterimage()
			_afterimages_left -= 1
			_afterimage_timer = 0.055

	if _dash_timer <= 0.0:
		_end_dash()


func _end_dash() -> void:
	_is_dashing = false
	_dash_timer = 0.0
	tackle_collision.set_deferred("disabled", true)
	_tackle_hit_bodies.clear()


func _spawn_dash_afterimage() -> void:
	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent == null or not is_instance_valid(body_visual):
		return

	# Frey & Shirou ghosts take the active element's colour; Kyle keeps his Azure Aura tint.
	var col: Color = get_active_kit_data().get("accent_color", Color(0.68, 0.35, 1.0)) if character_id in ["frey", "shirou"] else Color("#38b6ff")
	col.a = 0.55
	var ghost: Node2D
	var spr: AnimatedSprite2D = _custom_body_visual.get_node_or_null("Sprite") as AnimatedSprite2D if is_instance_valid(_custom_body_visual) else null
	if spr != null and spr.sprite_frames != null:
		# A glowing copy of the character's current frame instead of the placeholder box.
		var s := Sprite2D.new()
		s.texture = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
		s.centered = spr.centered
		s.offset = spr.offset
		s.flip_h = spr.flip_h
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var glow := CanvasItemMaterial.new()
		glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		s.material = glow
		s.modulate = col
		ghost = s
	else:
		var poly := Polygon2D.new()
		poly.polygon = body_visual.polygon
		poly.color = col
		ghost = poly
	ghost.z_index = -1
	fx_parent.add_child(ghost)
	if ghost is Sprite2D:
		ghost.global_transform = spr.global_transform
	else:
		ghost.global_position = global_position

	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.22)
	tw.tween_callback(ghost.queue_free)


func _spawn_veil_rune() -> void:
	var rune := _get_lazy_scene(VEIL_RUNE_PATH).instantiate() as VeilRune
	if rune == null:
		return
	rune.global_position = global_position
	rune.damage = attack_damage * 1.8
	rune.fuse_duration = 0.4
	rune.owner_player = self

	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent != null:
		fx_parent.add_child(rune)


func _on_tackle_area_body_entered(body: Node2D) -> void:
	if not _is_dashing:
		return
	if body.has_method("get_prop_root"):
		body = body.get_prop_root()
		if not is_instance_valid(body):
			return
	if body in _tackle_hit_bodies:
		return

	if character_id == "kyle":
		_tackle_hit_bodies.append(body)
		body.set_meta("last_hit_by", "player")
		body.set_meta("last_hit_proc_depth", 0)
		var dmg: float = attack_damage * 1.6
		if body is EnemyBase:
			body.take_damage(dmg, _dash_dir, 320.0)
		elif body.has_method("take_damage"):
			body.take_damage(dmg)
		_on_kyle_aura_hit()
		apply_on_hit_buffs(body, false)
		add_ult_energy(2.0)
	elif character_id == "frey" and (get_upgrade_rank("eclipse_step") > 0 or signature_awakened):
		_tackle_hit_bodies.append(body)
		body.set_meta("last_hit_by", "player")
		body.set_meta("last_hit_proc_depth", 0)
		if get_upgrade_rank("eclipse_step") > 0:
			var step_dmg: float = attack_damage * 1.4
			if body is EnemyBase:
				body.take_damage(step_dmg, _dash_dir, 140.0)
			elif body.has_method("take_damage"):
				body.take_damage(step_dmg)
			_refund_guard(10.0)
		if signature_awakened and not _frey_dash_volley_fired:
			_frey_dash_volley_fired = true
			_trigger_frey_awakening_volley()


func _on_tackle_area_area_entered(area: Area2D) -> void:
	if not _is_dashing or character_id != "kyle":
		return
	if area is Projectile and not area.is_reflected:
		area.consume()


func _activate_q_skill() -> void:
	q_cd_left = q_cd_max
	_emit_skills_updated()

	match character_id:
		"kyle":
			# Aura Implosion: condensing azure vortex pulling mobs inward, clearing bullets, shredding armor
			var implosion := AuraImplosion.new()
			implosion.global_position = global_position
			implosion.radius = 190.0 * aoe_size_multiplier
			implosion.damage = attack_damage * 2.4
			implosion.knockback_force = 180.0 * knockback_force_multiplier
			implosion.owner_player = self
			var fx_parent: Node = _get_projectiles_parent()
			if fx_parent != null:
				fx_parent.add_child(implosion)
			_refund_guard(20.0)
			_kyle_light_timer = maxf(_kyle_light_timer, 3.5)
			print("[Player] Kyle F: Aura Implosion!")
		"shirou":
			# Catalyst Concoction: hurls a supercharged flask adapting to active 1-4 Formula
			var max_throw: float = 420.0
			var offset: Vector2 = _get_aim_target_position(280.0, max_throw) - global_position
			if offset.length() > max_throw:
				offset = offset.normalized() * max_throw
			var flask := CatalystConcoction.new()
			flask.start_pos = global_position + Vector2(0.0, -40.0)
			flask.target_pos = global_position + offset
			flask.formula = active_kit_id
			flask.base_damage = attack_damage
			flask.aoe_mult = aoe_size_multiplier
			flask.owner_player = self
			var fx_parent: Node = _get_projectiles_parent()
			if fx_parent != null:
				fx_parent.add_child(flask)
			if is_instance_valid(_custom_body_visual) and _custom_body_visual.has_method("play_action"):
				_custom_body_visual.play_action("bow3", 0.45)
			if get_upgrade_rank("aegis_resonance") > 0:
				_refund_guard(12.0)
				_aegis_resonance_timer = 4.0
				recalculate_stats()
			print("[Player] Shirou F: Catalyst Concoction (%s)!" % active_kit_id)
		_:
			# Frey: Element-Reactive Starfall Volley — 135px AoE zone at cursor (max 460px) ticking 6 times + elemental finale
			var max_cast: float = 460.0
			var offset: Vector2 = _get_aim_target_position(280.0, max_cast) - global_position
			if offset.length() > max_cast:
				offset = offset.normalized() * max_cast
			var zone := _get_lazy_scene(STARFALL_ZONE_PATH).instantiate() as StarfallZone
			if zone != null:
				zone.global_position = global_position + offset
				zone.element_type = active_kit_id
				zone.radius = 135.0 * aoe_size_multiplier
				zone.tick_damage = attack_damage * 0.85
				zone.total_ticks = 6
				zone.total_duration = 1.5
				zone.owner_player = self
				var fx_parent: Node = _get_projectiles_parent()
				if fx_parent != null:
					fx_parent.add_child(zone)
			print("[Player] Frey F: Starfall Volley (%s)!" % active_kit_id)


func _activate_ultimate() -> void:
	ult_energy = 0.0
	ult_aoe_timer = 0.25
	_ult_aoe_element_index = 0
	_spawn_ult_aura_flash()
	var feel_ult: Node = get_node_or_null("/root/CombatFeel")
	if feel_ult != null:
		feel_ult.hitstop_heavy()
		feel_ult.shake_radial(9.0, 0.18)
	var audio_ult: Node = get_node_or_null("/root/AudioManager")
	if audio_ult != null and audio_ult.has_method("play"):
		audio_ult.play("sfx_ult_" + character_id, -1.0, 2.0)

	match character_id:
		"kyle":
			# Sovereign Overdrive (6.0s): Azure Aura Ascension with full LMB/RMB/1-4 control
			ult_active_left = KYLE_ULT_DURATION
			is_guard_broken = false
			_guard_break_timer = 0.0
			_refund_guard(40.0)
			_kyle_light_timer = maxf(_kyle_light_timer, KYLE_ULT_DURATION)
			elemental_orbit_pivot.visible = false

			var clear_r: float = 160.0 * aoe_size_multiplier
			var clear_r_sq: float = clear_r * clear_r
			for p_cont in get_tree().get_nodes_in_group("projectiles_container"):
				for child in p_cont.get_children():
					if child is Projectile and not child.is_reflected and not child.is_consumed():
						if child.global_position.distance_squared_to(global_position) <= clear_r_sq:
							child.consume()
			var fx_parent: Node = _get_projectiles_parent()
			if fx_parent != null:
				KitVfx.spawn_circular_blast(fx_parent, global_position, clear_r, Color("#38b6ff"))

			if is_instance_valid(_kyle_overdrive_aura):
				_kyle_overdrive_aura.queue_free()
			_kyle_overdrive_aura = SovereignOverdriveAura.new()
			add_child(_kyle_overdrive_aura)
			recalculate_stats()
			print("[Player] ULTIMATE: Sovereign Overdrive (6.0s)!")
		"shirou":
			# Grand Transmutation Circle (7.5s): illuminated alchemy domain dispelling Fog & bullets
			ult_active_left = SHIROU_ULT_DURATION
			_vision_boost_timer = maxf(_vision_boost_timer, SHIROU_ULT_DURATION)
			elemental_orbit_pivot.visible = false
			if is_instance_valid(_shirou_transmutation_circle):
				_shirou_transmutation_circle.begin_fade_out()
			var circle := TransmutationCircle.new()
			circle.global_position = global_position
			circle.radius = 320.0 * aoe_size_multiplier
			circle.duration = SHIROU_ULT_DURATION
			circle.owner_player = self
			var fx_parent: Node = _get_projectiles_parent()
			if fx_parent != null:
				fx_parent.add_child(circle)
			_shirou_transmutation_circle = circle
			print("[Player] ULTIMATE: Grand Transmutation Circle (7.5s)!")
		_:
			# Frey: Elemental Convergence (8.0s) — Prismatic nova, +20% speed/atk speed, halo, homing orbs & strikes
			ult_active_left = ADULT_MC_ULT_DURATION
			_ult_fire_timer = 0.05
			_ult_element_index = 0
			_vision_boost_timer = maxf(_vision_boost_timer, ADULT_MC_ULT_DURATION)
			is_guard_broken = false
			_guard_break_timer = 0.0
			_refund_guard(25.0)
			elemental_orbit_pivot.visible = true

			var clear_r: float = 160.0 * aoe_size_multiplier
			var clear_r_sq: float = clear_r * clear_r
			for p_cont in get_tree().get_nodes_in_group("projectiles_container"):
				for child in p_cont.get_children():
					if child is Projectile and not child.is_reflected and not child.is_consumed():
						if child.global_position.distance_squared_to(global_position) <= clear_r_sq:
							child.consume()
			var fx_parent: Node = _get_projectiles_parent()
			if fx_parent != null:
				ElementVfx.spawn_hit(fx_parent, global_position, active_kit_id, 0.0, clear_r)

			if is_instance_valid(_frey_convergence_aura):
				_frey_convergence_aura.queue_free()
			_frey_convergence_aura = ElementalConvergenceAura.new()
			add_child(_frey_convergence_aura)
			recalculate_stats()
			print("[Player] ULTIMATE: Elemental Convergence (8.0s)!")

	_emit_skills_updated()


func _spawn_ult_aura_flash() -> void:
	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent == null:
		return
	var ring := Polygon2D.new()
	ring.global_position = global_position
	var flash_col: Color = Color(0.28, 0.78, 1.0, 0.58) if character_id == "kyle" else (Color(0.95, 0.85, 0.35, 0.55) if character_id == "shirou" else Color(1.0, 0.85, 0.35, 0.55))
	ring.color = flash_col
	var pts := PackedVector2Array()
	for i in range(20):
		var a: float = TAU * float(i) / 20.0
		pts.append(Vector2.from_angle(a) * 95.0)
	ring.polygon = pts
	ring.scale = Vector2(0.2, 0.2)
	fx_parent.add_child(ring)

	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2.ONE, 0.25)
	tw.tween_property(ring, "modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(ring.queue_free)


func _update_active_ultimate(delta: float) -> void:
	if ult_active_left <= 0.0:
		return

	ult_active_left = maxf(0.0, ult_active_left - delta)

	match character_id:
		"kyle":
			_refund_guard(24.0 * delta)
			_kyle_light_timer = maxf(_kyle_light_timer, 0.5)
			ult_aoe_timer -= delta
			if ult_aoe_timer <= 0.0 and ult_active_left > 0.0:
				_spawn_ult_aoe_strike()
				ult_aoe_timer = KYLE_ULT_RUPTURE_INTERVAL
			if ult_active_left <= 0.0:
				_end_kyle_overdrive()
		"shirou":
			if ult_active_left <= 0.0:
				_end_shirou_transmutation()
		_:
			ult_aoe_timer -= delta
			if ult_aoe_timer <= 0.0 and ult_active_left > 0.0:
				_spawn_ult_aoe_strike()
				ult_aoe_timer = ULT_AOE_INTERVAL
			elemental_orbit_pivot.rotation += delta * 4.5
			_ult_fire_timer -= delta
			if _ult_fire_timer <= 0.0 and ult_active_left > 0.0:
				_ult_fire_timer = ADULT_MC_ULT_FIRE_INTERVAL
				_fire_convergence_orb()
			if ult_active_left <= 0.0:
				_end_frey_convergence()

	_emit_skills_updated()


func _end_frey_convergence() -> void:
	elemental_orbit_pivot.visible = false
	if is_instance_valid(_frey_convergence_aura):
		_frey_convergence_aura.fade_out_and_free()
	_frey_convergence_aura = null
	recalculate_stats()
	_apply_element_visuals()


func _end_kyle_overdrive() -> void:
	if is_instance_valid(_kyle_overdrive_aura):
		_kyle_overdrive_aura.fade_out_and_free()
	_kyle_overdrive_aura = null
	recalculate_stats()
	_apply_element_visuals()


func _end_shirou_transmutation() -> void:
	if is_instance_valid(_shirou_transmutation_circle):
		_shirou_transmutation_circle.begin_fade_out()
	_shirou_transmutation_circle = null


func _fire_convergence_orb() -> void:
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	var element: String = ELEMENT_CYCLE[_ult_element_index % ELEMENT_CYCLE.size()]
	_ult_element_index += 1

	var chosen_target: Node2D = _pick_convergence_orb_target()
	var aim_dir: Vector2
	if is_instance_valid(chosen_target):
		aim_dir = (chosen_target.global_position - global_position).normalized()
	else:
		aim_dir = _get_aim_direction()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2.from_angle(_aim_angle)

	var spread_rad: float = deg_to_rad(randf_range(-8.0, 8.0))
	var shot_dir: Vector2 = aim_dir.rotated(spread_rad)

	var orb := ELEMENTAL_ORB_SCENE.instantiate() as ElementalOrb
	if orb == null:
		return
	orb.element_type = element
	orb.global_position = global_position + shot_dir * 32.0
	orb.direction = shot_dir
	orb.target_enemy = chosen_target
	orb.damage = attack_damage * 1.15
	orb.owner_player = self
	proj_parent.add_child(orb)


func _pick_convergence_orb_target() -> Node2D:
	var candidates: Array[Node2D] = []
	var range_sq: float = ULT_ORB_SEEK_RADIUS * ULT_ORB_SEEK_RADIUS
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and not node.is_queued_for_deletion():
			if global_position.distance_squared_to(node.global_position) <= range_sq:
				candidates.append(node)

	if candidates.is_empty():
		return null

	candidates.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)
	var pool_size: int = mini(5, candidates.size())
	return candidates[randi() % pool_size]


func _spawn_ult_aoe_strike() -> void:
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	var nearby: Array[Node2D] = []
	var far_preferred: Array[Node2D] = []
	var range_sq: float = ULT_AOE_SEEK_RADIUS * ULT_AOE_SEEK_RADIUS
	var min_far_sq: float = MENTOR_AOE_MIN_PREFER_DIST * MENTOR_AOE_MIN_PREFER_DIST

	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and not node.is_queued_for_deletion():
			var d_sq: float = global_position.distance_squared_to(node.global_position)
			if d_sq <= range_sq:
				nearby.append(node)
				if d_sq > min_far_sq:
					far_preferred.append(node)

	if nearby.is_empty():
		return

	var target: Node2D
	if character_id == "kyle" and not far_preferred.is_empty():
		target = far_preferred[randi() % far_preferred.size()]
	else:
		target = nearby[randi() % nearby.size()]

	var strike := _get_lazy_scene(ULT_AOE_STRIKE_PATH).instantiate() as UltAoeStrike
	if strike == null:
		return

	strike.owner_player = self
	if character_id == "kyle":
		var monarch_mult: float = 1.25 if (_blessing_fx != null and _blessing_fx.has_b("ashen_monarch")) else 1.0
		strike.element_type = "azure_aura"
		strike.damage = attack_damage * monarch_mult
		strike.radius = 105.0 * aoe_size_multiplier
	else:
		strike.element_type = ELEMENT_CYCLE[_ult_aoe_element_index % ELEMENT_CYCLE.size()]
		_ult_aoe_element_index += 1
		strike.damage = attack_damage
		strike.radius = 100.0 * aoe_size_multiplier

	strike.global_position = target.global_position
	proj_parent.add_child(strike)


func _update_skyward_smite(delta: float) -> void:
	var smite_rank: int = get_upgrade_rank("skyward_smite")
	if smite_rank <= 0:
		return

	_smite_timer -= delta
	if _smite_timer > 0.0:
		return

	var nearby: Array[Node2D] = []
	var range_sq: float = SMITE_RANGE * SMITE_RANGE
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and not node.is_queued_for_deletion():
			if global_position.distance_squared_to(node.global_position) <= range_sq:
				nearby.append(node)

	if nearby.is_empty():
		_smite_timer = 0.25
		return

	var chosen: Node2D = nearby[randi() % nearby.size()]
	var pillar := _get_lazy_scene(SMITE_PILLAR_PATH).instantiate() as SmitePillar
	if pillar != null:
		var mult: float = SMITE_MULT_TABLE[mini(smite_rank - 1, SMITE_MULT_TABLE.size() - 1)]
		pillar.global_position = chosen.global_position
		pillar.damage = attack_damage * mult
		pillar.owner_player = self
		var fx_parent: Node = _get_projectiles_parent()
		if fx_parent != null:
			fx_parent.add_child(pillar)

	_smite_timer = SMITE_INTERVAL_TABLE[mini(smite_rank - 1, SMITE_INTERVAL_TABLE.size() - 1)]


func _try_trigger_phantom_feathers(aim_dir: Vector2) -> void:
	var feather_rank: int = get_upgrade_rank("phantom_feathers")
	if feather_rank <= 0:
		return

	_feather_attack_counter += 1
	if _feather_attack_counter % 2 != 0:
		return

	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	var count: int = FEATHER_COUNT_TABLE[mini(feather_rank - 1, FEATHER_COUNT_TABLE.size() - 1)]
	var nearby: Array[Node2D] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and not node.is_queued_for_deletion():
			if global_position.distance_to(node.global_position) <= 520.0:
				nearby.append(node)
	nearby.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)

	var base_dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.0 else Vector2.from_angle(_aim_angle)
	var spread_span: float = 90.0
	for i in range(count):
		var frac: float = 0.5 if count == 1 else float(i) / float(count - 1)
		var angle_offset: float = deg_to_rad(lerpf(-spread_span * 0.5, spread_span * 0.5, frac))
		var launch_dir: Vector2 = base_dir.rotated(angle_offset)

		var bolt := HOMING_BOLT_SCENE.instantiate() as HomingBolt
		if bolt == null:
			continue
		bolt.style = "feather"
		bolt.global_position = global_position + launch_dir * 20.0
		bolt.direction = launch_dir
		bolt.speed = 500.0
		bolt.turn_speed = 10.5
		bolt.damage = attack_damage * 0.65
		bolt.owner_player = self
		if not nearby.is_empty():
			bolt.target_enemy = nearby[i % nearby.size()]
		proj_parent.add_child(bolt)


func _is_charging() -> bool:
	return _charging_melee or _charging_ranged


func _handle_movement() -> void:
	var input_dir: Vector2 = _get_move_input()
	var current_speed: float = move_speed
	if is_blocking and not is_parrying:
		current_speed *= _block_speed_multiplier
	elif _is_charging() and (_blessing_fx == null or not _blessing_fx.ignores_attack_move_slow()):
		current_speed *= CHARGE_SPEED_MULTIPLIER
	velocity = (input_dir * current_speed) + _lunge_velocity + _recoil_velocity
	move_and_slide()


func _update_weapon_aim(delta: float) -> void:
	var target_angle: float = _get_aim_direction().angle()
	var weight: float = 1.0 - exp(-aim_smooth_speed * delta)
	_aim_angle = lerp_angle(_aim_angle, target_angle, weight)

	if _active_weapon_mode == "ranged":
		weapon_pivot.rotation = _aim_angle
	else:
		weapon_pivot.rotation = _aim_angle + _swing_offset


func _set_weapon_mode(mode: String) -> void:
	if _active_weapon_mode == mode:
		return
	_active_weapon_mode = mode
	var sword_node: Node2D = _get_active_sword_node()
	var bow_node: Node2D = _get_active_bow_node()
	if mode == "ranged":
		sword_node.visible = false
		bow_node.visible = true
	else:
		sword_node.visible = not bool(sword_node.get_meta("swing_only_visual", false))
		bow_node.visible = false


func _handle_combat_input(delta: float) -> void:
	if _is_morphing or is_blocking or is_parrying:
		return

	var can_start_new_action: bool = (not _is_attacking) or (_swing_phase == SwingPhase.RECOVERY and _attack_cooldown <= 0.0)

	# Melee input (Left-Click — supports 0.12s input buffering and immediate recovery cancel)
	# Locked for ATTACK_SWITCH_DELAY after a right-click; a press during the lock fires once it ends if still held
	if _switch_lock_timer > 0.0 and _switch_locked_mode == "melee":
		if _buffer_attack > 0.0:
			_melee_waiting = true
		_buffer_attack = 0.0
	elif _melee_waiting:
		_melee_waiting = false
		if _is_action_down(&"attack"):
			_buffer_attack = INPUT_BUFFER_WINDOW
	if _buffer_attack > 0.0 and can_start_new_action and not _charging_ranged and not _charging_melee:
		_buffer_attack = 0.0
		if _swing_phase == SwingPhase.RECOVERY:
			_cancel_active_swing()
		_set_weapon_mode("melee")
		if _is_action_down(&"attack"):
			_charging_melee = true
			_melee_charge_time = 0.0
			_charge_ready_flashed = false
		elif _attack_cooldown <= 0.0:
			_start_swing(false)
			return

	if _charging_melee:
		var melee_threshold: float = MELEE_CHARGE_THRESHOLD / maxf(draw_speed_multiplier, 0.5)
		if _is_action_down(&"attack"):
			_melee_charge_time += delta
			var ratio: float = clampf(_melee_charge_time / melee_threshold, 0.0, 1.0)
			# Full but on the charged cooldown: the bar turns muted and shows the cooldown refilling instead
			var charge_ready: bool = ratio >= 1.0 and _charged_cd_timer <= 0.0
			if _melee_charge_time >= CHARGE_BAR_SHOW_DELAY:
				charge_bar.visible = true
				charge_bar.value = ratio if (ratio < 1.0 or charge_ready) else 1.0 - _charged_cd_timer / CHARGED_ATTACK_COOLDOWN
				charge_bar.modulate = Color("#ffd95a") if charge_ready else (COLOR_CHARGE_LOCKED if ratio >= 1.0 else Color(0.85, 0.85, 0.95, 0.9))

			var pulse: float = 1.0 + 0.18 * ratio + (0.06 * sin(_melee_charge_time * 26.0) if charge_ready else 0.0)
			_get_active_sword_node().scale = Vector2.ONE * _slash_scale * pulse

			if charge_ready and not _charge_ready_flashed:
				_charge_ready_flashed = true
				_flash_charge_ready(_get_active_sword_node(), Color.WHITE if is_instance_valid(_custom_sword_visual) else _default_weapon_color)
		else:
			var is_heavy: bool = _melee_charge_time >= melee_threshold and _charged_cd_timer <= 0.0 # on cooldown it lands as a normal swing
			_cancel_charge()
			if is_heavy or _attack_cooldown <= 0.0:
				_start_swing(is_heavy)
			else:
				_buffer_attack = INPUT_BUFFER_WINDOW
		return

	# Ranged input (Right-Click — supports 0.12s input buffering)
	# Shirou's formula throw is locked for its whole cooldown; holding RMB through it starts the next charge once it ends
	var kit_locked: bool = character_id == "shirou" and _ranged_cooldown > 0.0
	var switch_locked: bool = _switch_lock_timer > 0.0 and _switch_locked_mode == "ranged"
	if switch_locked or kit_locked:
		if switch_locked and _buffer_ranged > 0.0:
			_ranged_waiting = true
		_buffer_ranged = 0.0
	elif character_id == "shirou" and not _charging_ranged and _is_action_down(&"attack_ranged"):
		_buffer_ranged = maxf(_buffer_ranged, 0.01)
	elif _ranged_waiting:
		if _is_action_down(&"attack_ranged"):
			_buffer_ranged = INPUT_BUFFER_WINDOW
	if not switch_locked:
		_ranged_waiting = false
	if _buffer_ranged > 0.0 and can_start_new_action and not _charging_melee and not _charging_ranged:
		_buffer_ranged = 0.0
		if _swing_phase == SwingPhase.RECOVERY:
			_cancel_active_swing()
		_set_weapon_mode("ranged")
		if _is_action_down(&"attack_ranged"):
			_charging_ranged = true
			_ranged_charge_time = 0.0
			_charge_ready_flashed = false
		elif _ranged_cooldown <= 0.0:
			_fire_ranged_attack(false)
			return

	if _charging_ranged:
		var ranged_threshold: float = (RANGED_CHARGE_THRESHOLD * (0.80 if get_upgrade_rank("quiver_of_echoes") > 0 else 1.0)) / maxf(draw_speed_multiplier, 0.5)
		if _is_action_down(&"attack_ranged"):
			_ranged_charge_time += delta
			var ratio: float = clampf(_ranged_charge_time / ranged_threshold, 0.0, 1.0)
			var charge_ready: bool = ratio >= 1.0 and _charged_cd_timer <= 0.0
			if _ranged_charge_time >= CHARGE_BAR_SHOW_DELAY:
				charge_bar.visible = true
				charge_bar.value = ratio if (ratio < 1.0 or charge_ready) else 1.0 - _charged_cd_timer / CHARGED_ATTACK_COOLDOWN
				charge_bar.modulate = Color("#ffd95a") if charge_ready else (COLOR_CHARGE_LOCKED if ratio >= 1.0 else Color(0.75, 0.65, 1.0, 0.9))

			_get_active_bow_node().position = _default_bow_pos - Vector2(8.0 * ratio, 0.0)
			if character_id == "shirou":
				FormulaVfx.charge_aura(self, active_kit_id, ratio)

			if charge_ready and not _charge_ready_flashed:
				_charge_ready_flashed = true
				_flash_charge_ready(_get_active_bow_node(), Color.WHITE)
		else:
			var is_charged: bool = _ranged_charge_time >= ranged_threshold and _charged_cd_timer <= 0.0
			_cancel_charge()
			if _ranged_cooldown <= 0.0 or (is_charged and character_id != "shirou"):
				_fire_ranged_attack(is_charged)
			elif character_id != "shirou":
				_buffer_ranged = INPUT_BUFFER_WINDOW


func _cancel_charge() -> void:
	_charging_melee = false
	_charging_ranged = false
	_melee_charge_time = 0.0
	_ranged_charge_time = 0.0
	_charge_ready_flashed = false
	FormulaVfx.clear_aura(self)
	if is_instance_valid(charge_bar):
		charge_bar.visible = false
		charge_bar.value = 0.0
	var sword_node: Node2D = _get_active_sword_node()
	if is_instance_valid(sword_node):
		sword_node.scale = Vector2.ONE * _slash_scale
	if is_instance_valid(weapon_visual):
		weapon_visual.color = _default_weapon_color
	if is_instance_valid(_custom_sword_visual):
		_custom_sword_visual.modulate = Color.WHITE
	var bow_node: Node2D = _get_active_bow_node()
	if is_instance_valid(bow_node):
		bow_node.position = _default_bow_pos
		bow_node.modulate = Color.WHITE


func _flash_charge_ready(target_node: CanvasItem, restore_color: Color) -> void:
	if target_node is Polygon2D:
		target_node.color = Color(1.0, 0.95, 0.65, 1.0)
		var tw := create_tween()
		tw.tween_property(target_node, "color", restore_color, 0.14)
	else:
		target_node.modulate = Color(1.5, 1.35, 0.85, 1.0)
		var tw := create_tween()
		tw.tween_property(target_node, "modulate", restore_color, 0.14)


func _get_base_slash_color() -> Color:
	var col: Color = get_active_kit_data().get("accent_color", COLOR_SLASH_DEFAULT)
	return Color(col.r, col.g, col.b, 0.78)


func _apply_body_squash(target_scale: Vector2, return_duration: float = 0.09) -> void:
	var visual: Node2D = _custom_body_visual if is_instance_valid(_custom_body_visual) else body_visual
	if not is_instance_valid(visual):
		return
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()
	visual.scale = target_scale
	if return_duration > 0.0:
		_squash_tween = create_tween()
		_squash_tween.tween_property(visual, "scale", Vector2.ONE, return_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _cancel_active_swing() -> void:
	if _swing_tween and _swing_tween.is_valid():
		_swing_tween.kill()
	slash_collision.set_deferred("disabled", true)
	slash_visual.visible = false
	if is_instance_valid(_custom_sword_visual) and _custom_sword_visual.get_meta("swing_only_visual", false) == true:
		_custom_sword_visual.visible = false
	if _swing_phase == SwingPhase.ACTIVE or _swing_phase == SwingPhase.RECOVERY:
		_swing_dir *= -1
	_swing_phase = SwingPhase.NONE
	_swing_phase_timer = 0.0
	_is_attacking = false


func _update_swing_phase(delta: float) -> void:
	_update_blade_aura()
	if _swing_phase == SwingPhase.ANTICIPATION:
		_swing_phase_timer -= delta
		if _swing_phase_timer <= 0.0:
			_execute_swing_active_snap()
	elif _swing_phase == SwingPhase.ACTIVE:
		_sweep_melee_arc()
	elif _swing_phase == SwingPhase.RECOVERY:
		_swing_phase_timer -= delta
		if _swing_phase_timer <= 0.0:
			_swing_phase = SwingPhase.NONE
			_is_attacking = false


## Frey's sword is drawn into her body art, so the active element shows as a sheath riding the swing.
func _update_blade_aura() -> void:
	var show: bool = character_id == "frey" and _swing_phase != SwingPhase.NONE and ElementVfx.BLADE.has(active_kit_id)
	if show and not is_instance_valid(_blade_aura):
		_blade_aura = ElementVfx.make_blade_sprite()
		_blade_aura.position = Vector2(36.0, 0.0) # over the blade, where WeaponVisual sits
		weapon_pivot.add_child(_blade_aura)
	if is_instance_valid(_blade_aura):
		_blade_aura.visible = show
		if show:
			_blade_aura.texture = ElementVfx.get_blade_texture(active_kit_id)
			_blade_aura.frame = int(Time.get_ticks_msec() / 70) % ElementVfx.BLADE_FRAMES


func _start_swing(is_heavy: bool = false) -> void:
	_set_weapon_mode("melee")
	_lock_attack_switch("ranged")
	if is_heavy:
		_charged_cd_timer = CHARGED_ATTACK_COOLDOWN
	_is_attacking = true
	_hit_bodies.clear()
	swing_counter += 1
	_current_swing_is_heavy = is_heavy
	_current_swing_element = active_kit_id if character_id == "frey" else ""
	_storm_triggered_this_swing = false
	_current_swing_triggers_storm = get_upgrade_rank("storm_conduit") > 0 and (is_heavy or swing_counter % 3 == 0)

	var is_vengeful: bool = false
	var vengeful_mult: float = 1.0
	if vengeful_swings_left > 0:
		vengeful_swings_left -= 1
		is_vengeful = true
		var v_rank: int = maxi(1, get_upgrade_rank("vengeful_edge"))
		vengeful_mult = VENGEFUL_MULT_TABLE[mini(v_rank - 1, VENGEFUL_MULT_TABLE.size() - 1)]
	_current_swing_is_vengeful = is_vengeful

	var heavy_dmg_mult: float = float(HEAVY_MELEE_MULT.get(character_id, 1.8)) if is_heavy else 1.0
	var heavy_kb_mult: float = 1.24 if is_heavy else 1.0 # 340 normal -> ~420 heavy melee cleave impulse
	var heavy_scale_mult: float = 1.5 if is_heavy else 1.0
	var vengeful_scale_mult: float = 1.4 if is_vengeful else 1.0

	var w_id: String = String(primary_weapon.get("id", ""))
	var w_dmg_mult: float = float(primary_weapon.get("damage_mult", 1.0))
	var w_spd_mult: float = float(primary_weapon.get("speed_mult", 1.0))
	var w_scale_mult: float = float(primary_weapon.get("scale_mult", 1.0))
	var w_kb_mult: float = float(primary_weapon.get("knockback_mult", 1.0))
	var w_half_deg: float = float(primary_weapon.get("sweep_half_deg", swing_half_angle_deg))

	var sig_melee_mult: float = 1.0
	if get_upgrade_rank("veil_edged_shard") > 0:
		sig_melee_mult *= 1.18
	if get_upgrade_rank("inscribed_pike") > 0:
		sig_melee_mult *= 1.22

	var kit_melee_dmg: float = 1.18 if (character_id == "frey" and active_kit_id == "fire") else 1.0
	_current_swing_damage = attack_damage * w_dmg_mult * sig_melee_mult * heavy_dmg_mult * vengeful_mult * kit_melee_dmg
	_current_swing_knockback = BASE_KNOCKBACK * _knockback_mult * w_kb_mult * heavy_kb_mult

	var total_scale: float = _slash_scale * w_scale_mult * heavy_scale_mult * vengeful_scale_mult
	var slash_color: Color = _get_base_slash_color()
	if is_vengeful:
		slash_color = COLOR_SLASH_VENGEFUL
	elif is_heavy:
		slash_color = slash_color.lerp(Color.WHITE, 0.25)

	var eff_attack_speed: float = maxf(attack_speed * w_spd_mult, 0.1)
	var attack_interval: float = 1.0 / eff_attack_speed
	var is_heavy_profile: bool = is_heavy or (w_id in HEAVY_MELEE_WEAPONS)
	var anticipation_dur: float = 0.08 if is_heavy_profile else 0.052
	var active_dur: float = clampf(attack_interval * (0.28 if is_heavy_profile else 0.20), 0.07, 0.20)
	_attack_cooldown = attack_interval * (0.85 if is_heavy else 0.92)

	_pending_swing_heavy = is_heavy
	_pending_swing_vengeful = is_vengeful
	_pending_swing_vengeful_mult = vengeful_mult
	_pending_swing_scale = total_scale
	_pending_swing_half_deg = maxf(120.0, w_half_deg * 1.4) if is_heavy else w_half_deg
	_pending_swing_duration = active_dur
	_pending_swing_color = slash_color

	# Phase 1: Crisp Anticipation (0.05-0.085s wind-up squash-stretch + 4-8px step/lunge toward aim)
	_swing_phase = SwingPhase.ANTICIPATION
	_swing_phase_timer = anticipation_dur
	_swing_offset = deg_to_rad(_pending_swing_half_deg * float(_swing_dir))
	weapon_pivot.rotation = _aim_angle + _swing_offset
	_apply_body_squash(Vector2(0.92, 1.08), 0.0)
	var aim_dir: Vector2 = Vector2.from_angle(_aim_angle)
	_lunge_velocity = aim_dir * (175.0 if is_heavy_profile else 120.0)


func _execute_swing_active_snap() -> void:
	if _swing_phase != SwingPhase.ANTICIPATION:
		return
	_swing_phase = SwingPhase.ACTIVE
	var is_heavy: bool = _pending_swing_heavy
	var is_vengeful: bool = _pending_swing_vengeful
	var vengeful_mult: float = _pending_swing_vengeful_mult
	var vengeful_scale_mult: float = 1.4 if is_vengeful else 1.0
	var total_scale: float = _pending_swing_scale
	var half_deg: float = _pending_swing_half_deg
	var slash_color: Color = _pending_swing_color

	slash_area.scale = Vector2.ONE * total_scale
	# Frey's element swings leave the element's own crescent instead of the plain slash and smear.
	var element_slash: bool = character_id == "frey" and ElementVfx.SLASH.has(active_kit_id)
	var kyle_slash: bool = character_id == "kyle" # his own claw rake, a four-claw cleave when charged
	var shirou_slash: bool = character_id == "shirou" # spear thrust and sweep in turn (as his body animation does), a drill lance when charged
	slash_visual.color = slash_color
	slash_visual.scale.y = -float(_swing_dir)
	slash_visual.visible = not (element_slash or kyle_slash or shirou_slash)
	slash_collision.set_deferred("disabled", false)
	if is_instance_valid(_custom_sword_visual) and _custom_sword_visual.get_meta("swing_only_visual", false) == true:
		_custom_sword_visual.visible = true

	# Instant 1-frame snap smear aligned to aim angle (character-themed & Unshaded)
	var el_tint: Color = get_active_kit_data().get("accent_color", Color.WHITE)
	if element_slash:
		ElementVfx.spawn_slash(_get_projectiles_parent(), global_position, _aim_angle, active_kit_id, _swing_dir, total_scale * (1.25 if is_heavy else 1.0))
	elif kyle_slash:
		ElementVfx.spawn_slash(_get_projectiles_parent(), global_position, _aim_angle, "kyle_heavy" if is_heavy else "kyle", _swing_dir, total_scale)
	elif shirou_slash:
		var spear_key: String = "shirou_heavy" if is_heavy else ("shirou_thrust" if swing_counter % 2 == 1 else "shirou_sweep")
		ElementVfx.spawn_slash(_get_projectiles_parent(), global_position, _aim_angle, spear_key, _swing_dir, total_scale)
	else:
		SlashSmear.spawn(
			_get_projectiles_parent(),
			global_position,
			_aim_angle,
			character_id,
			_swing_dir,
			total_scale,
			is_heavy,
			is_vengeful,
			el_tint
		)
	_apply_body_squash(Vector2(1.08, 0.94), 0.08)

	# Layered swing SFX
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		var w_id: String = String(primary_weapon.get("id", ""))
		if character_id == "kyle" and not is_heavy and w_id != "aura_greatsword":
			audio.play("sfx_aura_swing")
		elif is_heavy or (w_id in HEAVY_MELEE_WEAPONS):
			audio.play("sfx_swing_heavy")
		else:
			audio.play("sfx_swing_light")
		if character_id == "frey" and is_heavy: # Frey's charged blade carries her element's spell under the swing
			audio.play("sfx_cast_" + active_kit_id, -1.0, -3.0)

	if is_heavy:
		_flash_heavy_burst()

	# Luminous Javelin heavy cleave launches a bonus piercing spear bolt
	if is_heavy and String(primary_weapon.get("id", "")) == "spear_javelin":
		_spawn_echo_wave(_current_swing_damage * 0.75, 0.9, 180.0 * _knockback_mult, Color("#6effb8"), 680.0)

	# Wind enchantment (Frey ONLY): melee slashes launch a fast translucent emerald wind-wave forward
	if character_id == "frey" and active_kit_id == "wind":
		var wind_dmg: float = attack_damage * 0.65 * vengeful_mult
		_spawn_echo_wave(wind_dmg, 0.95 * vengeful_scale_mult, 140.0 * _knockback_mult, Color(0.431373, 1.0, 0.721569, 0.78), 620.0)

	# Frey Elemental Convergence LMB prismatic crescent wave
	if _is_frey_convergence_active() and _blessing_fx != null:
		var pool_f := PlayerProjectilePool.get_or_create(get_tree())
		if pool_f != null:
			var conv_el: String = ELEMENT_CYCLE[_ult_element_index % ELEMENT_CYCLE.size()]
			var conv_col: Color = ELEMENT_COLORS.get(conv_el, Color("#ffd95a"))
			var fp: Dictionary = _blessing_fx.build_pooled_shot_params("wave", _current_swing_damage * 0.70, 640.0, 220.0 * _knockback_mult, is_heavy, is_vengeful, conv_el, conv_col)
			fp["detonate_on_contact"] = false
			fp["clears_bullets"] = true
			fp["pierce_left"] = int(fp["pierce_left"]) + 3
			pool_f.spawn_volley(global_position, Vector2.from_angle(_aim_angle), _blessing_fx.get_total_volley_count(1), 10.0, fp, _blessing_fx.has_b("split_fan"))

	# Kyle Azure Aura Form melee manifestations & Sovereign Overdrive wave
	if character_id == "kyle":
		var pool_k := PlayerProjectilePool.get_or_create(get_tree())
		if pool_k != null:
			var aim_vec: Vector2 = Vector2.from_angle(_aim_angle)
			var monarch_mult: float = 1.25 if (_blessing_fx != null and _blessing_fx.has_b("ashen_monarch")) else 1.0
			if active_kit_id == "rend":
				var rp: Dictionary = _blessing_fx.build_pooled_shot_params("wave", _current_swing_damage * 0.65, 560.0, 220.0 * _knockback_mult, false, is_vengeful, "", Color("#38b6ff"))
				rp["clears_bullets"] = true
				rp["vfx_look"] = "kyle_rend"
				rp["pierce_left"] = int(rp["pierce_left"]) + 2
				pool_k.spawn_volley(global_position, aim_vec, _blessing_fx.get_total_volley_count(1), 10.0, rp, _blessing_fx.has_b("split_fan"))
			elif active_kit_id == "overdrive":
				var op: Dictionary = _blessing_fx.build_pooled_shot_params("vortex", attack_damage * 0.72, 540.0, 175.0 * _knockback_mult, false, is_vengeful, "", Color("#5ce8ff"))
				op["vfx_look"] = "kyle_vortex"
				pool_k.spawn_radial_burst(global_position, 4, op, _aim_angle)
			if _is_kyle_overdrive_active() and _blessing_fx != null:
				var od_p: Dictionary = _blessing_fx.build_pooled_shot_params("wave", _current_swing_damage * 0.85 * monarch_mult, 620.0, 260.0 * _knockback_mult, is_heavy, is_vengeful, "", Color("#5ce8ff"))
				od_p["clears_bullets"] = true
				od_p["vfx_look"] = "kyle_rend"
				od_p["pierce_left"] = int(od_p["pierce_left"]) + 4
				pool_k.spawn_volley(global_position, aim_vec, _blessing_fx.get_total_volley_count(1), 10.0, od_p, _blessing_fx.has_b("split_fan"))

	# Echo Crescent (every 2nd swing)
	var echo_rank: int = get_upgrade_rank("echo_crescent")
	if echo_rank > 0 and swing_counter % 2 == 0:
		var echo_dmg: float = attack_damage * (0.55 + 0.12 * float(echo_rank)) * vengeful_mult
		var echo_scale: float = (0.85 + 0.12 * float(echo_rank)) * vengeful_scale_mult
		_spawn_echo_wave(echo_dmg, echo_scale, BASE_KNOCKBACK * _knockback_mult, slash_color)

	# Kyle heavy 3rd-swing aura wave
	if character_id == "kyle" and swing_counter % 3 == 0:
		var arc_dmg: float = attack_damage * 1.15 * vengeful_mult
		var arc_kb: float = 280.0 * _knockback_mult
		_spawn_echo_wave(arc_dmg, 1.35 * vengeful_scale_mult, arc_kb, Color(0.88, 0.68, 1.0, 0.85))

	# Kyle 3/3 Awakening: Spectral Echo mimics LMB at 70% power
	if character_id == "kyle" and signature_awakened and is_instance_valid(_spectral_echo):
		_spectral_echo.mimic_melee(_aim_angle, _current_swing_damage, total_scale, half_deg, _current_swing_element)

	# Phantom Feathers (every 2nd melee swing or arrow shot)
	_try_trigger_phantom_feathers(Vector2.from_angle(_aim_angle))

	if _blessing_fx != null:
		_blessing_fx.on_attack_performed(Vector2.from_angle(_aim_angle), true, _current_swing_damage, is_heavy, is_vengeful, el_tint)

	var end_angle: float = -deg_to_rad(half_deg * float(_swing_dir))
	if _swing_tween and _swing_tween.is_valid():
		_swing_tween.kill()

	_swing_tween = create_tween()
	_swing_tween.set_trans(Tween.TRANS_CUBIC)
	_swing_tween.set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(self, "_swing_offset", end_angle, _pending_swing_duration)
	_swing_tween.finished.connect(_on_swing_finished)

	# Immediately sweep enemies in the melee arc so swings NEVER skip enemies on Frame 1
	_sweep_melee_arc()


func _sweep_melee_arc() -> void:
	if _swing_phase != SwingPhase.ACTIVE:
		return
	var total_scale: float = maxf(_pending_swing_scale, 0.75)
	var reach: float = 82.0 * total_scale
	var point_blank_r: float = 40.0 * clampf(total_scale, 1.0, 1.8)
	var half_rad: float = deg_to_rad(_pending_swing_half_deg + 16.0)
	var aim_vec: Vector2 = Vector2.from_angle(_aim_angle)

	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as EnemyBase
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if e in _hit_bodies:
			continue
		var wr: Rect2 = e.get_hurt_world_rect()
		var closest_pt: Vector2 = Vector2(
			clampf(global_position.x, wr.position.x, wr.position.x + wr.size.x),
			clampf(global_position.y, wr.position.y, wr.position.y + wr.size.y)
		)
		var to_pt: Vector2 = closest_pt - global_position
		var dist: float = to_pt.length()
		if dist <= point_blank_r:
			_on_slash_area_body_entered(e)
			continue
		if dist <= reach:
			var center_vec: Vector2 = e.get_hurt_center_global() - global_position
			var angle_diff_pt: float = absf(aim_vec.angle_to(to_pt))
			var angle_diff_center: float = absf(aim_vec.angle_to(center_vec)) if center_vec.length_squared() > 1.0 else 0.0
			if minf(angle_diff_pt, angle_diff_center) <= half_rad:
				_on_slash_area_body_entered(e)

	for n in get_tree().get_nodes_in_group("destructible_props"):
		var prop := n as Node2D
		if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
			continue
		if prop.has_method("is_destructible_intact") and not prop.is_destructible_intact():
			continue
		if prop in _hit_bodies:
			continue
		var wr: Rect2 = prop.get_hurt_world_rect() if prop.has_method("get_hurt_world_rect") else Rect2(prop.global_position - Vector2(24.0, 24.0), Vector2(48.0, 48.0))
		var closest_pt: Vector2 = Vector2(
			clampf(global_position.x, wr.position.x, wr.position.x + wr.size.x),
			clampf(global_position.y, wr.position.y, wr.position.y + wr.size.y)
		)
		var to_pt: Vector2 = closest_pt - global_position
		var dist: float = to_pt.length()
		if dist <= point_blank_r:
			_on_slash_area_body_entered(prop)
			continue
		if dist <= reach:
			var center_vec: Vector2 = wr.get_center() - global_position
			var angle_diff_pt: float = absf(aim_vec.angle_to(to_pt))
			var angle_diff_center: float = absf(aim_vec.angle_to(center_vec)) if center_vec.length_squared() > 1.0 else 0.0
			if minf(angle_diff_pt, angle_diff_center) <= half_rad:
				_on_slash_area_body_entered(prop)


func _on_swing_finished() -> void:
	slash_collision.set_deferred("disabled", true)
	slash_visual.visible = false
	if is_instance_valid(_custom_sword_visual) and _custom_sword_visual.get_meta("swing_only_visual", false) == true:
		_custom_sword_visual.visible = false
	_swing_dir *= -1
	# Phase 3: Brief Cancellable Recovery (shorter on Frey Wind & Sleight of Steel)
	_swing_phase = SwingPhase.RECOVERY
	var rec_mult: float = 0.72 if (character_id == "frey" and active_kit_id == "wind") else 1.0
	if _blessing_fx != null:
		rec_mult *= _blessing_fx.get_recovery_multiplier()
	_swing_phase_timer = 0.075 * rec_mult


func _lock_attack_switch(locked_mode: String) -> void:
	# Starts at the attack itself, so the lock never cuts an animation short: the other side opens once it runs out
	_switch_locked_mode = locked_mode
	_switch_lock_timer = ATTACK_SWITCH_DELAY


func _fire_ranged_attack(is_charged: bool) -> void:
	_set_weapon_mode("ranged")
	_lock_attack_switch("melee")
	if is_charged:
		_charged_cd_timer = CHARGED_ATTACK_COOLDOWN
	var mouse_pos: Vector2 = _get_aim_target_position(260.0, 420.0)
	var aim_dir: Vector2 = _get_aim_direction()
	if aim_dir.length_squared() == 0.0:
		aim_dir = Vector2.from_angle(_aim_angle)

	var is_vengeful: bool = false
	var vengeful_mult: float = 1.0
	if vengeful_swings_left > 0:
		vengeful_swings_left -= 1
		is_vengeful = true
		var v_rank: int = maxi(1, get_upgrade_rank("vengeful_edge"))
		vengeful_mult = VENGEFUL_MULT_TABLE[mini(v_rank - 1, VENGEFUL_MULT_TABLE.size() - 1)]

	var sec_kind: String = String(secondary_weapon.get("kind", "ranged"))
	var w_spd_mult: float = float(secondary_weapon.get("speed_mult", 1.0))

	# Shirou Aegis Resonance bonus on tactical kit casts
	if character_id == "shirou" and get_upgrade_rank("aegis_resonance") > 0:
		_refund_guard(12.0)
		_aegis_resonance_timer = 4.0
		recalculate_stats()

	# Shirou Tactical Alchemy Formulas (RMB deploys active formula: Acid / Flare / Shrapnel / Ward)
	if character_id == "shirou" or sec_kind == "deployable":
		_deploy_sanctum_kit(mouse_pos, is_charged, vengeful_mult)
		_try_trigger_phantom_feathers(aim_dir)
		var audio_kit: Node = get_node_or_null("/root/AudioManager")
		if audio_kit != null and audio_kit.has_method("play"):
			audio_kit.play("sfx_formula_" + active_kit_id) # Acid hiss / Flare spray / Shrapnel crack / Ward ice-wall
		if is_charged: # a full-charge throw kicks back like the charged bow shot
			_recoil_velocity = -aim_dir * 120.0
			_apply_body_squash(Vector2(0.9, 1.08), 0.1)
			var feel_kit: Node = get_node_or_null("/root/CombatFeel")
			if feel_kit != null and feel_kit.has_method("shake_directional"):
				feel_kit.shake_directional(-aim_dir, 4.0, 0.1)
		var kit_cd_pen: float = 1.20 if (_blessing_fx != null and _blessing_fx.has_b("needle_storm")) else 1.0
		if character_id == "shirou":
			_ranged_cooldown = SHIROU_KIT_COOLDOWN * kit_cd_pen
		else:
			_ranged_cooldown = ((0.68 if is_charged else 0.82) * kit_cd_pen) / maxf(attack_speed * w_spd_mult, 0.1)
		_ranged_cooldown_total = _ranged_cooldown
		return

	# Aegis Buckler restores +10 Guard on cast
	if String(secondary_weapon.get("id", "")) == "kit_aegisbuckler":
		_refund_guard(10.0)

	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	var base_count: int = int(secondary_weapon.get("proj_count", 1))
	if character_id == "frey" and get_upgrade_rank("quiver_of_echoes") > 0:
		base_count += 1
	var spread_deg: float = float(secondary_weapon.get("spread_deg", 0.0))
	if base_count > 1 and spread_deg <= 0.0:
		spread_deg = 10.0

	var w_dmg_mult: float = float(secondary_weapon.get("damage_mult", 0.85))
	var undertow_dmg_mult: float = 1.20 if (character_id == "kyle" and get_upgrade_rank("spectral_undertow") > 0) else 1.0
	var undertow_pierce_bonus: int = 2 if (character_id == "kyle" and get_upgrade_rank("spectral_undertow") > 0) else 0
	var charge_dmg_mult: float = 2.5 if is_charged else 0.85

	var shot_speed: float = float(secondary_weapon.get("charged_proj_speed" if is_charged else "proj_speed", 520.0))
	var shot_pierce: int = int(secondary_weapon.get("charged_pierce" if is_charged else "pierce", 0)) + undertow_pierce_bonus
	var sec_id_kb: String = String(secondary_weapon.get("id", ""))
	var is_heavy_ranged_shot: bool = is_charged or (sec_id_kb in HEAVY_RANGED_WEAPONS) or (character_id == "frey" and active_kit_id == "fire") or (character_id == "kyle" and active_kit_id == "bulwark")
	var base_ranged_kb: float = 350.0 if is_heavy_ranged_shot else 190.0
	var shot_kb: float = base_ranged_kb * float(secondary_weapon.get("knockback_mult", 1.0)) * knockback_force_multiplier
	var is_wave: bool = bool(secondary_weapon.get("is_spectral_wave", false))
	var extra_kit_params: Dictionary = {}

	# Strictly Character-Exclusive RMB Kit Rules:
	if character_id == "frey":
		match active_kit_id:
			"fire":
				shot_speed *= 0.82 # Slower explosive arrow — explodes on contact, NEVER pierces
				shot_pierce = 0
				extra_kit_params["detonate_on_contact"] = true
				extra_kit_params["aoe_blast_type"] = "fire"
				extra_kit_params["aoe_blast_radius"] = (118.0 if is_charged else 84.0) * aoe_size_multiplier
			"ice":
				shot_speed *= 0.88 # Leaves freezing frost trails + shatters in freeze blast on contact, NEVER pierces
				shot_pierce = 0
				extra_kit_params["detonate_on_contact"] = true
				extra_kit_params["leaves_frost_trail"] = true
				extra_kit_params["aoe_blast_type"] = "ice"
				extra_kit_params["aoe_blast_radius"] = (118.0 if is_charged else 84.0) * aoe_size_multiplier
			"wind":
				shot_speed *= 1.32 # Noticeably faster + ONLY Frey element that pierces through enemies
				shot_pierce += 4 if is_charged else 3
			"lightning":
				shot_speed *= 1.26 # Nearly same speed as Wind + electric burst & Chain Lightning on contact, NEVER pierces
				shot_pierce = 0
				extra_kit_params["detonate_on_contact"] = true
				extra_kit_params["aoe_blast_type"] = "lightning"
				extra_kit_params["aoe_blast_radius"] = (96.0 if is_charged else 64.0) * aoe_size_multiplier
		if _is_frey_convergence_active():
			base_count += 1
			spread_deg = maxf(spread_deg, 10.0)
			extra_kit_params["clears_bullets"] = true
	elif character_id == "kyle":
		# Each form attacks its own way: Rend a close claw fan, Bulwark a slow wall, Breaker an instant rail, Overdrive a vortex.
		match active_kit_id:
			"rend": # point-blank fan of short claws that shreds what is in front of him
				is_wave = true
				extra_kit_params["clears_bullets"] = true
				base_count = maxi(base_count, 5 if is_charged else 3)
				spread_deg = 15.0 if is_charged else 18.0
				shot_speed = 820.0
				extra_kit_params["lifetime"] = 0.30 if is_charged else 0.24
			"bulwark": # a broad aura wall that creeps forward, shoving foes and soaking bullets
				is_wave = true
				shot_kb *= 1.6
				base_count = 1
				shot_speed = 250.0 if is_charged else 210.0
				shot_pierce = 99
				extra_kit_params["clears_bullets"] = true
				extra_kit_params["size_scale"] = 2.4 if is_charged else 1.9
				extra_kit_params["lifetime"] = 1.25 if is_charged else 1.0
			"breaker":
				is_wave = false
			"overdrive":
				is_wave = true
		if _is_kyle_overdrive_active():
			base_count += 2
			spread_deg = maxf(spread_deg, 14.0)
			extra_kit_params["clears_bullets"] = true
		extra_kit_params["vfx_look"] = KYLE_FORM_LOOK.get(active_kit_id, "kyle_rend") # "_charged" is added on a full charge

	# Fire through 210-slot PlayerProjectilePool (supports Multi-Shot, Split Fan, Echo Barrage, Fusillade, Pierce, Ricochet, Prism)
	var elem_col: Color = get_active_kit_data().get("accent_color", Color("#ffd95a"))
	var kyle_monarch_mult: float = 1.25 if (_is_kyle_overdrive_active() and _blessing_fx != null and _blessing_fx.has_b("ashen_monarch")) else 1.0
	var bolt_dmg: float = attack_damage * w_dmg_mult * undertow_dmg_mult * charge_dmg_mult * vengeful_mult * kyle_monarch_mult
	var active_elem_tag: String = active_kit_id if character_id == "frey" else ""
	if character_id == "kyle" and active_kit_id == "breaker":
		_kyle_rail_strike(aim_dir, bolt_dmg * 1.15, shot_kb, is_charged)
		if _blessing_fx != null:
			_blessing_fx.on_attack_performed(aim_dir, false, bolt_dmg, is_charged, is_vengeful, elem_col)
	elif character_id == "kyle" and active_kit_id == "overdrive":
		_kyle_vortex_snare(aim_dir, bolt_dmg * 1.2, is_charged)
		if _blessing_fx != null:
			_blessing_fx.on_attack_performed(aim_dir, false, bolt_dmg, is_charged, is_vengeful, elem_col)
	elif _blessing_fx != null:
		extra_kit_params["bonus_pierce_override"] = shot_pierce
		_blessing_fx.fire_pooled_ranged_volley(
			aim_dir, base_count, spread_deg, bolt_dmg, shot_speed, shot_kb, is_charged, is_vengeful, is_wave, active_elem_tag, elem_col, extra_kit_params
		)
		_blessing_fx.on_attack_performed(aim_dir, false, bolt_dmg, is_charged, is_vengeful, elem_col)
	else:
		for i in range(base_count):
			var angle_offset_deg: float = 0.0
			if base_count > 1:
				var total_span: float = spread_deg * float(base_count - 1)
				angle_offset_deg = lerpf(-total_span * 0.5, total_span * 0.5, float(i) / float(base_count - 1))
			var shot_dir: Vector2 = aim_dir.rotated(deg_to_rad(angle_offset_deg))

			var proj := PLAYER_ARROW_SCENE.instantiate() as PlayerArrow
			if proj == null:
				continue
			proj.global_position = global_position + shot_dir * 26.0
			proj.direction = shot_dir
			proj.element_type = active_element
			proj.is_charged = is_charged
			proj.is_spectral_wave = is_wave
			proj.is_vengeful_crit = is_vengeful
			proj.speed = shot_speed
			proj.damage = bolt_dmg
			proj.pierce_left = shot_pierce
			proj.knockback_force = shot_kb
			proj.owner_player = self
			proj_parent.add_child(proj)

	# Kyle 3/3 Awakening: Spectral Echo mimics RMB at 70% power
	if character_id == "kyle" and signature_awakened and is_instance_valid(_spectral_echo):
		_spectral_echo.mimic_ranged(aim_dir, secondary_weapon, attack_damage * vengeful_mult, is_charged, active_element)

	# Phantom Feathers (every 2nd melee swing or arrow shot)
	_try_trigger_phantom_feathers(aim_dir)

	# Ranged release SFX + micro-recoil ONLY on heavy charged shots (Obsidian Warbow, Soul Lance, charged RMB)
	var sec_id: String = String(secondary_weapon.get("id", ""))
	var audio_r: Node = get_node_or_null("/root/AudioManager")
	if audio_r != null and audio_r.has_method("play"):
		if character_id == "kyle":
			audio_r.play("sfx_aura_shot")
			audio_r.play("sfx_aura_swing", -1.0, -4.0)
			if is_charged: # a full charge lands heavier
				audio_r.play("sfx_spell_impact", -1.0, -5.0)
		elif is_wave:
			audio_r.play("sfx_aura_cast")
		else:
			audio_r.play("sfx_bow_release", 0.86 if is_charged else -1.0)
			if character_id == "frey": # element layer under the string snap, louder on charged shots
				audio_r.play("sfx_cast_" + active_kit_id, -1.0, -2.0 if is_charged else -7.0)
	if is_charged or (sec_id in HEAVY_RANGED_WEAPONS):
		_recoil_velocity = -aim_dir * (145.0 if is_charged else 85.0)
		_apply_body_squash(Vector2(0.92, 1.06), 0.08)
		var feel_r: Node = get_node_or_null("/root/CombatFeel")
		if feel_r != null and feel_r.has_method("shake_directional"):
			feel_r.shake_directional(-aim_dir, 5.2 if is_charged else 2.8, 0.10)

	_ranged_cooldown = (0.34 if is_charged else 0.42) / maxf(attack_speed * w_spd_mult, 0.1)


## Breaker right-click: an instant rail of aura that strikes every foe along the line at once.
func _kyle_rail_strike(aim_dir: Vector2, dmg: float, kb: float, is_charged: bool) -> void:
	var fx_parent: Node = _get_projectiles_parent()
	var start: Vector2 = global_position + aim_dir * 22.0
	var length: float = 620.0 if is_charged else 470.0
	var half_w: float = 24.0 if is_charged else 16.0
	var end: Vector2 = start + aim_dir * length
	var targets: Array = get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructible_props")
	for node in targets:
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion() or e.get("_is_dead") == true:
			continue
		if e.has_method("is_destructible_intact") and not e.is_destructible_intact():
			continue
		if Geometry2D.get_closest_point_to_segment(e.global_position, start, end).distance_to(e.global_position) > half_w + 12.0:
			continue
		var final_dmg: float = dmg * (1.28 if e.get("is_boss") == true else 1.0)
		var is_crit: bool = false
		if e.is_in_group("enemies"):
			var payload: Dictionary = compute_blessing_hit_payload(e, final_dmg, false)
			final_dmg = float(payload.get("damage", final_dmg))
			is_crit = bool(payload.get("is_crit", false))
			e.set_meta("last_hit_by", "player")
		if e is EnemyBase:
			e.take_damage(final_dmg, aim_dir, kb, is_crit)
		elif e.has_method("take_damage"):
			e.take_damage(final_dmg)
		if fx_parent != null:
			ElementVfx.spawn_hit(fx_parent, e.global_position, "kyle_breaker", aim_dir.angle(), 28.0)
	if fx_parent == null:
		return
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var beam := Node2D.new()
	beam.z_index = 8
	fx_parent.add_child(beam)
	for layer in [[half_w * 1.4, Color("#1830a0")], [half_w * 0.8, Color("#4f8cff")], [half_w * 0.3, Color("#e0ecff")]]:
		var line := Line2D.new()
		line.material = mat
		line.points = PackedVector2Array([start, end])
		line.width = layer[0]
		line.default_color = layer[1]
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		beam.add_child(line)
	ElementVfx.spawn_hit(fx_parent, end, "kyle_breaker", aim_dir.angle(), 34.0)
	var tw := beam.create_tween()
	tw.tween_property(beam, "modulate:a", 0.0, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(beam.queue_free)


## Overdrive right-click: a vortex flung ahead that spins in place, drags foes into it, then bursts.
func _kyle_vortex_snare(aim_dir: Vector2, dmg: float, is_charged: bool) -> void:
	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent == null:
		return
	var vortex := AuraImplosion.new()
	vortex.radius = (130.0 if is_charged else 92.0) * aoe_size_multiplier
	vortex.pull_duration = 0.55 if is_charged else 0.40
	vortex.damage = dmg
	vortex.knockback_force = 140.0 * knockback_force_multiplier
	vortex.owner_player = self
	vortex.cast_sfx = ""
	vortex.stun_duration = 0.0
	vortex.armor_shred = false
	vortex.ult_cap = 3.0
	vortex.global_position = global_position + aim_dir * (260.0 if is_charged else 210.0)
	fx_parent.add_child(vortex)
	ElementVfx.spawn_hit(fx_parent, vortex.global_position, "kyle_vortex", aim_dir.angle(), vortex.radius * 0.5)


func _deploy_sanctum_kit(target_pos: Vector2, is_charged: bool, vengeful_mult: float) -> void:
	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent == null:
		return

	var max_range: float = float(secondary_weapon.get("max_range", 340.0))
	var offset: Vector2 = target_pos - global_position
	if offset.length() > max_range:
		offset = offset.normalized() * max_range

	var has_phosphor: bool = get_upgrade_rank("phosphor_reagent") > 0
	var has_pike: bool = get_upgrade_rank("inscribed_pike") > 0
	var formula: String = active_kit_id if character_id == "shirou" else String(secondary_weapon.get("deploy_type", "acid"))
	var base_radius: float = float(secondary_weapon.get("charged_radius" if is_charged else "radius", 90.0)) * aoe_size_multiplier
	var base_duration: float = float(secondary_weapon.get("duration", 6.0))
	if _blessing_fx != null and _blessing_fx.has_b("inscribed_scroll") and formula == "ward":
		base_radius *= 1.30
		base_duration += 3.0
		_refund_guard(15.0)
	if _blessing_fx != null and _blessing_fx.has_b("concentrated_vial") and formula == "acid":
		base_radius *= 1.25

	# Enforce Ward active turret cap (default max 2, expandable via blessings)
	if formula == "ward":
		var max_wards: int = 2
		if _blessing_fx != null and _blessing_fx.has_b("inscribed_scroll"):
			max_wards += 1
		if _blessing_fx != null and _blessing_fx.has_b("luminous_leylines"):
			max_wards += 1
		var existing_wards: Array[Node] = get_tree().get_nodes_in_group("shirou_wards")
		while existing_wards.size() >= max_wards:
			var oldest: Node = existing_wards.pop_front()
			if is_instance_valid(oldest):
				oldest.queue_free()

	var deploy := SanctumDeployable.new()
	deploy.global_position = global_position + offset
	deploy.deploy_type = formula
	deploy.radius = base_radius * (1.25 if has_phosphor else 1.0)
	deploy.duration = base_duration + (2.0 if has_phosphor else 0.0)
	deploy.light_scale = 1.35 if has_phosphor else 1.0
	deploy.is_charged = is_charged
	deploy.tick_damage = attack_damage * float(secondary_weapon.get("damage_mult", 0.65)) * (1.35 if is_charged else 1.0) * (1.25 if has_pike else 1.0) * vengeful_mult
	deploy.owner_player = self
	# The formula only takes effect where the thrown flask lands. A full charge is thrown from overhead
	# and bursts in its element as it leaves his hand.
	var land := func() -> void:
		if is_instance_valid(fx_parent):
			fx_parent.add_child(deploy)
	var hand: Vector2 = global_position + Vector2(0.0, -40.0 if is_charged else -22.0)
	if is_charged:
		ElementVfx.spawn_hit(fx_parent, hand, FormulaVfx.key_of(formula), (deploy.global_position - hand).angle(), 26.0)
	FormulaVfx.throw(fx_parent, hand, deploy.global_position, formula, is_charged, land)


func _on_kyle_aura_hit() -> void:
	if character_id != "kyle":
		return
	var bonus_guard: float = 3.0 if get_upgrade_rank("kindled_bandage") > 0 else 0.0
	_refund_guard(4.0 + bonus_guard)
	_kyle_light_timer = 2.0

	if get_upgrade_rank("kindled_bandage") > 0:
		_kyle_aura_hit_count += 1
		if _kyle_aura_hit_count % 5 == 0 and current_hp < max_hp:
			current_hp = minf(max_hp, current_hp + 1.0)
			hp_changed.emit(current_hp, max_hp)


func _trigger_frey_awakening_volley() -> void:
	_vision_boost_timer = 5.0
	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent == null:
		return

	var chosen: Node2D = _pick_convergence_orb_target()
	var aim_dir: Vector2 = (chosen.global_position - global_position).normalized() if is_instance_valid(chosen) else (get_global_mouse_position() - global_position).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2.from_angle(_aim_angle)

	for deg in [-14.0, 0.0, 14.0]:
		var shot_dir: Vector2 = aim_dir.rotated(deg_to_rad(deg))
		var proj := PLAYER_ARROW_SCENE.instantiate() as PlayerArrow
		if proj == null:
			continue
		proj.global_position = global_position + shot_dir * 26.0
		proj.direction = shot_dir
		proj.element_type = active_kit_id if character_id == "frey" else ""
		proj.is_charged = false
		proj.is_vengeful_crit = true
		proj.speed = 680.0
		proj.damage = attack_damage * 1.15
		proj.pierce_left = 2 if (character_id != "frey" or active_kit_id == "wind") else 0
		proj.knockback_force = 120.0 * _knockback_mult
		proj.owner_player = self
		proj_parent.call_deferred("add_child", proj)


func _spawn_echo_wave(dmg: float, wave_scale: float, kb_force: float, col: Color, wave_speed: float = 460.0) -> void:
	var wave := _get_lazy_scene(ECHO_WAVE_PATH).instantiate() as EchoWave
	if wave == null:
		return
	var dir: Vector2 = Vector2.from_angle(_aim_angle)
	wave.global_position = global_position + dir * 28.0
	wave.direction = dir
	wave.speed = wave_speed
	wave.damage = dmg
	wave.wave_scale = wave_scale
	wave.knockback_force = kb_force
	wave.wave_color = col
	wave.owner_player = self

	var proj_parent: Node = _get_projectiles_parent()
	if proj_parent != null:
		proj_parent.add_child(wave)


func _get_projectiles_parent() -> Node:
	var container: Node = get_tree().get_first_node_in_group("projectiles_container")
	if container != null:
		return container
	return get_parent()


func _on_slash_area_body_entered(body: Node2D) -> void:
	if body.has_method("get_prop_root"):
		body = body.get_prop_root()
		if not is_instance_valid(body):
			return
	if body in _hit_bodies:
		return
	_hit_bodies.append(body)
	_flash_hit()
	if character_id == "frey":
		ElementVfx.spawn_hit(_get_projectiles_parent(), body.global_position, "fire_arrow" if _current_swing_element == "fire" else _current_swing_element, _aim_angle, 26.0)
	elif character_id == "kyle":
		ElementVfx.spawn_hit(_get_projectiles_parent(), body.global_position, "kyle_hit_charged" if _current_swing_is_heavy else "kyle_hit", _aim_angle, 44.0 if _current_swing_is_heavy else 30.0)
	elif character_id == "shirou":
		ElementVfx.spawn_hit(_get_projectiles_parent(), body.global_position, "shirou_hit_charged" if _current_swing_is_heavy else "shirou_hit", _aim_angle, 44.0 if _current_swing_is_heavy else 28.0)

	body.set_meta("last_hit_by", "player")
	body.set_meta("last_hit_proc_depth", 0)
	var kb_dir: Vector2 = (body.global_position - global_position).normalized()
	var w_id: String = String(primary_weapon.get("id", ""))
	var is_heavy_hit: bool = _current_swing_is_heavy or (w_id in HEAVY_MELEE_WEAPONS)
	var is_crit_hit: bool = _current_swing_is_vengeful or (signature_awakened and _current_swing_is_heavy)
	var melee_dmg: float = _current_swing_damage * (_blessing_fx.get_melee_damage_multiplier() if _blessing_fx != null else 1.0)
	var super_crit: bool = false
	if _blessing_fx != null:
		var resolved: Dictionary = _blessing_fx.compute_hit_payload(body, melee_dmg, is_crit_hit)
		melee_dmg = float(resolved.get("damage", melee_dmg))
		is_crit_hit = bool(resolved.get("is_crit", is_crit_hit))
		super_crit = bool(resolved.get("super_crit", false))
	if body is EnemyBase:
		body.take_damage(melee_dmg, kb_dir, _current_swing_knockback, is_crit_hit)
	elif body.has_method("take_damage"):
		body.take_damage(melee_dmg)
	if _blessing_fx != null:
		_blessing_fx.on_hit_landed(body, kb_dir, melee_dmg, is_crit_hit, super_crit)

	var feel_hit: Node = get_node_or_null("/root/CombatFeel")
	if feel_hit != null:
		if is_crit_hit or is_heavy_hit:
			feel_hit.hitstop_heavy()
			feel_hit.shake_directional(kb_dir, 6.2 if is_crit_hit else 4.8, 0.11)
		else:
			feel_hit.hitstop_light()
			feel_hit.shake_directional(kb_dir, 2.8, 0.09)

	add_ult_energy(2.0)

	# Weapon & character on-hit passives
	if String(primary_weapon.get("id", "")) == "sword_cinderfang" and body.has_method("apply_burn"):
		body.apply_burn(10.0, 3.0)
	if character_id == "kyle":
		_on_kyle_aura_hit()

	var trigger_storm: bool = _current_swing_triggers_storm and not _storm_triggered_this_swing
	if trigger_storm:
		_storm_triggered_this_swing = true
	apply_on_hit_buffs(body, trigger_storm, _current_swing_element)


func _on_slash_area_area_entered(area: Area2D) -> void:
	if (area.collision_layer & 8) == 0: # Layer 4 enemy_projectiles
		return
	if not (area is Projectile) or area.is_reflected or area.is_consumed():
		return

	# Normal/Heavy melee slash slices enemy projectiles out of the air (no reflect, no Parry Ult energy)
	_spawn_slice_spark(area.global_position)
	area.consume()
	if _blessing_fx != null:
		_blessing_fx.on_bullet_sliced()
		recalculate_stats()


func _spawn_slice_spark(world_pos: Vector2) -> void:
	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent == null:
		return
	var spark := Polygon2D.new()
	spark.global_position = world_pos
	spark.z_index = 8
	spark.color = Color(1.0, 1.0, 1.0, 0.95)
	spark.polygon = PackedVector2Array(
		[Vector2(0, -10), Vector2(3, -3), Vector2(10, 0), Vector2(3, 3), Vector2(0, 10), Vector2(-3, 3), Vector2(-10, 0), Vector2(-3, -3)]
	)
	spark.rotation = randf() * TAU
	fx_parent.add_child(spark)
	var tw := spark.create_tween().set_parallel(true)
	tw.tween_property(spark, "scale", Vector2(1.5, 1.5), 0.12)
	tw.tween_property(spark, "modulate:a", 0.0, 0.14)
	tw.chain().tween_callback(spark.queue_free)


func apply_on_hit_buffs(target: Node2D, trigger_storm: bool = false, weapon_element: String = "") -> void:
	if not is_instance_valid(target):
		return

	# Kyle Passive also triggers on RMB Aura Projection hits
	if character_id == "kyle" and _active_weapon_mode == "ranged":
		_on_kyle_aura_hit()

	var flame_rank: int = get_upgrade_rank("seraphim_flame")
	var frost_rank: int = get_upgrade_rank("frost_sigil")
	var storm_rank: int = get_upgrade_rank("storm_conduit")

	# Character-Exclusive On-Hit Kit Effects:
	# - Kyle: Rend armor shred (+20% taken), Bulwark bonus Guard (+4..+6) + palm slam shockwave
	if character_id == "kyle":
		if active_kit_id == "rend":
			target.set_meta("armor_shred_until", Time.get_ticks_usec() + 4_000_000)
			target.set_meta("armor_shred_mult", 1.20)
		elif active_kit_id == "bulwark":
			_refund_guard(6.0 if (_blessing_fx != null and _blessing_fx.has_b("iron_stance")) else 4.0)
			_trigger_kyle_bulwark_slam(target)
	# - Shirou: Acid armor shred accent on LMB hits when Acid formula active
	elif character_id == "shirou":
		if active_kit_id == "acid":
			target.set_meta("armor_shred_until", Time.get_ticks_usec() + 3_000_000)
			target.set_meta("armor_shred_mult", 1.25)

	# - Frey ONLY: Seraphim Elemental Veil (Fire / Ice / Wind / Lightning)
	var effective_element: String = weapon_element if character_id == "frey" else ""
	if effective_element == "fire":
		var bonus_burn: float = FLAME_DAMAGE_TABLE[mini(flame_rank - 1, FLAME_DAMAGE_TABLE.size() - 1)] if flame_rank > 0 else 0.0
		if target.has_method("apply_burn"):
			target.apply_burn(12.0 + bonus_burn, 3.0)
		var splash_mult: float = 0.50 + 0.08 * float(flame_rank)
		_trigger_fire_enchant_splash(target, attack_damage * splash_mult, 12.0 + bonus_burn)
	elif flame_rank > 0 and target.has_method("apply_burn"):
		var burn_dmg: float = FLAME_DAMAGE_TABLE[mini(flame_rank - 1, FLAME_DAMAGE_TABLE.size() - 1)]
		target.apply_burn(burn_dmg, 3.0)

	if effective_element == "ice":
		var slow_pct: float = minf(0.70, 0.35 + 0.06 * float(frost_rank))
		if target.has_method("apply_frost"):
			target.apply_frost(slow_pct, 2.5)
		if target.has_method("apply_freeze"):
			var freeze_chance: float = 0.28 + 0.06 * float(frost_rank) + (0.15 if (_blessing_fx != null and _blessing_fx.has_b("flash_freeze")) else 0.0)
			target.apply_freeze(2.0, clampf(freeze_chance, 0.0, 0.85))
	elif frost_rank > 0 and target.has_method("apply_frost"):
		var slow_pct: float = FROST_SLOW_TABLE[mini(frost_rank - 1, FROST_SLOW_TABLE.size() - 1)]
		target.apply_frost(slow_pct, 2.5)
		if target.has_method("apply_freeze"):
			target.apply_freeze(1.6, 0.14 + 0.04 * float(frost_rank))

	if effective_element == "lightning":
		if randf() < 0.30 and target.has_method("apply_stun"):
			target.apply_stun(0.45)
		var chain_count: int = 2 + storm_rank + (2 if (_blessing_fx != null and _blessing_fx.has_b("arc_conduit")) else 0)
		var chain_mult: float = 0.55 + 0.05 * float(storm_rank)
		_trigger_lightning_chain(target, chain_count, attack_damage * chain_mult, Color("#ffe853"))
	elif storm_rank > 0 and trigger_storm:
		var max_targets: int = STORM_TARGETS_TABLE[mini(storm_rank - 1, STORM_TARGETS_TABLE.size() - 1)]
		_trigger_lightning_chain(target, max_targets, attack_damage * 0.70, Color(0.55, 0.92, 1.0, 1.0))


func _trigger_kyle_bulwark_slam(primary_target: Node2D) -> void:
	var now_usec: int = Time.get_ticks_usec()
	if now_usec - _last_bulwark_slam_usec < 220_000:
		return
	_last_bulwark_slam_usec = now_usec

	var center: Vector2 = primary_target.global_position
	var slam_radius: float = 100.0
	var slam_radius_sq: float = slam_radius * slam_radius
	var slam_dmg: float = attack_damage * 0.45
	var slam_kb: float = 380.0 * knockback_force_multiplier
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and node != primary_target and is_instance_valid(node) and not node.is_queued_for_deletion():
			if node.global_position.distance_squared_to(center) <= slam_radius_sq:
				node.set_meta("last_hit_by", "player")
				var push: Vector2 = (node.global_position - center).normalized()
				if push.length_squared() < 0.01:
					push = (node.global_position - global_position).normalized()
				if node is EnemyBase:
					node.take_damage(slam_dmg, push, slam_kb)
				elif node.has_method("take_damage"):
					node.take_damage(slam_dmg)

	for prop_n in get_tree().get_nodes_in_group("destructible_props"):
		var prop := prop_n as Node2D
		if prop != null and prop != primary_target and is_instance_valid(prop) and not prop.is_queued_for_deletion():
			if (not prop.has_method("is_destructible_intact") or prop.is_destructible_intact()) and prop.global_position.distance_squared_to(center) <= slam_radius_sq:
				if prop.has_method("take_damage"):
					prop.take_damage(slam_dmg)

	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent != null:
		ElementVfx.spawn_hit(fx_parent, center, "kyle_bulwark_slam", 0.0, slam_radius)


func _trigger_fire_enchant_splash(primary_target: Node2D, splash_damage: float, burn_dmg: float) -> void:
	var center: Vector2 = primary_target.global_position
	var radius_sq: float = FIRE_ENCHANT_SPLASH_RADIUS * FIRE_ENCHANT_SPLASH_RADIUS
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and node != primary_target and is_instance_valid(node) and not node.is_queued_for_deletion():
			if node.global_position.distance_squared_to(center) <= radius_sq:
				node.set_meta("last_hit_by", "player")
				var push: Vector2 = (node.global_position - center).normalized()
				if node is EnemyBase:
					node.take_damage(splash_damage, push, 75.0)
				elif node.has_method("take_damage"):
					node.take_damage(splash_damage)
				if node.has_method("apply_burn"):
					node.apply_burn(burn_dmg, 3.0)

	for prop_n in get_tree().get_nodes_in_group("destructible_props"):
		var prop := prop_n as Node2D
		if prop != null and prop != primary_target and is_instance_valid(prop) and not prop.is_queued_for_deletion():
			if (not prop.has_method("is_destructible_intact") or prop.is_destructible_intact()) and prop.global_position.distance_squared_to(center) <= radius_sq:
				if prop.has_method("take_damage"):
					prop.take_damage(splash_damage)

	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent != null:
		ElementVfx.spawn_hit(fx_parent, center, "fire", 0.0, FIRE_ENCHANT_SPLASH_RADIUS)


func _trigger_lightning_chain(origin_enemy: Node2D, max_targets: int, chain_damage: float, bolt_color: Color) -> void:
	var candidates: Array[Node2D] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and node != origin_enemy and is_instance_valid(node) and not node.is_queued_for_deletion() and node.has_method("take_damage"):
			if node.global_position.distance_to(origin_enemy.global_position) <= 280.0:
				candidates.append(node)

	candidates.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(origin_enemy.global_position) < b.global_position.distance_squared_to(origin_enemy.global_position)
	)

	var bolt_points: Array[Vector2] = [global_position, origin_enemy.global_position]
	var hit_count: int = 0
	for enemy in candidates:
		if hit_count >= max_targets:
			break
		bolt_points.append(enemy.global_position)
		enemy.set_meta("last_hit_by", "player")
		if enemy is EnemyBase:
			enemy.take_damage(chain_damage, Vector2.ZERO, 40.0)
		else:
			enemy.take_damage(chain_damage)
		hit_count += 1

	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent != null and bolt_points.size() >= 2:
		LightningBolt.spawn_arc(fx_parent, bolt_points, bolt_color)


func on_enemy_killed(enemy: Node2D) -> void:
	if is_dead:
		return
	var is_companion_kill: bool = is_instance_valid(enemy) and enemy.get_meta("last_hit_by", "player") == "companion"
	add_ult_energy(1.0 if is_companion_kill else 4.0)
	if _blessing_fx != null:
		_blessing_fx.on_enemy_killed(enemy)
		if _blessing_fx.has_b("blood_momentum"):
			recalculate_stats()

	var siphon_rank: int = get_upgrade_rank("soul_siphon")
	if siphon_rank <= 0:
		return
	var chance: float = SIPHON_CHANCE_TABLE[mini(siphon_rank - 1, SIPHON_CHANCE_TABLE.size() - 1)]
	if randf() < chance:
		current_hp = minf(max_hp, current_hp + 4.0)
		current_guard = minf(max_guard, current_guard + 15.0)
		hp_changed.emit(current_hp, max_hp)
		guard_changed.emit(current_guard, max_guard, is_guard_broken)
		print("[Player] Soul Siphon proc! +4 HP, +15 Guard")


func _flash_hit() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()

	var restore_slash: Color = slash_visual.color
	weapon_visual.color = Color(1.0, 0.35, 0.35, 1.0)
	slash_visual.color = Color(1.0, 1.0, 1.0, 1.0)
	_flash_tween = create_tween().set_parallel(true)
	_flash_tween.tween_property(weapon_visual, "color", _default_weapon_color, 0.12)
	_flash_tween.tween_property(slash_visual, "color", restore_slash, 0.12)


func _flash_heavy_burst() -> void:
	var restore_slash: Color = slash_visual.color
	weapon_visual.color = Color(1.0, 0.96, 0.72, 1.0)
	slash_visual.color = Color(1.0, 1.0, 0.85, 1.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(weapon_visual, "color", _default_weapon_color, 0.2)
	tw.tween_property(slash_visual, "color", restore_slash, 0.2)


func _handle_parry_and_block_input() -> void:
	if _is_dashing:
		return

	if _is_action_just_pressed(&"parry"):
		_cancel_charge() # Defensive reflexes always take priority
		_cancel_active_swing()
		if parry_cd_left <= 0.0 and not is_guard_broken and current_guard > 0.0:
			_start_parry()
	elif _is_action_just_released(&"parry") or (is_blocking and not _is_action_down(&"parry")):
		_end_block_and_parry(false)


func _start_parry() -> void:
	if _shield_flash_tween and _shield_flash_tween.is_valid():
		_shield_flash_tween.kill()
	_parried_bodies.clear()
	landed_parry_this_window = false
	is_parrying = true
	is_blocking = true
	parry_shield_collision.disabled = false
	parry_shield_visual.visible = true
	parry_shield_visual.modulate = COLOR_PARRY_SHIELD
	parry_timer.wait_time = parry_window
	parry_timer.start()


func _on_parry_timer_timeout() -> void:
	if _shield_flash_tween and _shield_flash_tween.is_valid():
		_shield_flash_tween.kill()

	if is_dead:
		_end_block_and_parry(true)
		return

	var whiffed: bool = is_parrying and not landed_parry_this_window
	is_parrying = false
	if whiffed:
		_trigger_imperfect_parry_penalty()

	if _is_action_down(&"parry") and not is_guard_broken and current_guard > 0.0:
		is_blocking = true
		parry_shield_visual.visible = true
		if whiffed:
			parry_shield_visual.modulate = COLOR_PARRY_WHIFF
			_shield_flash_tween = create_tween()
			_shield_flash_tween.tween_property(parry_shield_visual, "modulate", COLOR_BLOCK_SHIELD, 0.16)
		else:
			parry_shield_visual.modulate = COLOR_BLOCK_SHIELD
	else:
		_end_block_and_parry(true)


func _end_block_and_parry(skip_penalty: bool = false) -> void:
	if _shield_flash_tween and _shield_flash_tween.is_valid():
		_shield_flash_tween.kill()

	var whiffed: bool = (not skip_penalty) and is_parrying and not landed_parry_this_window
	is_parrying = false
	is_blocking = false
	_parried_bodies.clear()
	parry_timer.stop()
	parry_shield_collision.set_deferred("disabled", true)
	parry_shield_visual.visible = false

	if whiffed:
		_trigger_imperfect_parry_penalty()


func _trigger_imperfect_parry_penalty() -> void:
	parry_cd_left = IMPERFECT_PARRY_COOLDOWN
	_emit_skills_updated()
	# Brief dim gray flash on body so the player feels the whiff recovery
	if is_instance_valid(_custom_body_sprite):
		_custom_body_sprite.modulate = COLOR_PARRY_WHIFF
		var tw := create_tween()
		tw.tween_property(_custom_body_sprite, "modulate", Color.WHITE, 0.18)
	elif is_instance_valid(body_visual):
		body_visual.color = COLOR_PARRY_WHIFF
		var tw := create_tween()
		tw.tween_property(body_visual, "color", _default_body_color, 0.18)


func _update_guard(delta: float) -> void:
	if is_guard_broken:
		_guard_break_timer = maxf(0.0, _guard_break_timer - delta)
		if _guard_break_timer <= 0.0:
			is_guard_broken = false
			print("[Player] Guard recovered!")
			guard_changed.emit(current_guard, max_guard, is_guard_broken)
		return

	if not is_blocking and current_guard < max_guard:
		current_guard = minf(max_guard, current_guard + _guard_regen_rate * delta)
		guard_changed.emit(current_guard, max_guard, is_guard_broken)


func _drain_guard(amount: float) -> void:
	current_guard = maxf(0.0, current_guard - amount)
	if current_guard <= 0.0:
		is_guard_broken = true
		_guard_break_timer = GUARD_BREAK_DURATION
		_end_block_and_parry(true)
		print("[Player] GUARD BROKEN! (%.1fs cooldown)" % GUARD_BREAK_DURATION)
	guard_changed.emit(current_guard, max_guard, is_guard_broken)


func _refund_guard(amount: float) -> void:
	current_guard = minf(max_guard, current_guard + amount)
	guard_changed.emit(current_guard, max_guard, is_guard_broken)


func _on_parry_shield_area_entered(area: Area2D) -> void:
	if is_dead or not is_blocking:
		return
	if area is Projectile and not area.is_reflected:
		receive_projectile(area)


func _on_parry_shield_body_entered(body: Node2D) -> void:
	if is_dead or not is_parrying:
		return
	if body.has_method("on_parried"):
		_parry_melee_enemy(body)


func _on_perfect_parry_effects(impact_dir: Vector2 = Vector2.ZERO) -> void:
	landed_parry_this_window = true
	parry_cd_left = 0.0
	_refund_guard(PARRY_GUARD_REFUND)
	add_ult_energy(25.0)
	parry_succeeded.emit()
	_emit_skills_updated()
	_flash_parry_shield()

	var parry_dir: Vector2 = impact_dir.normalized() if impact_dir.length_squared() > 0.001 else Vector2.from_angle(_aim_angle)
	var feel: Node = get_node_or_null("/root/CombatFeel")
	if feel != null:
		feel.hitstop_parry()
		feel.shake_directional(parry_dir, 10.5, 0.14)
	else:
		_trigger_hitstop(PARRY_HITSTOP_DURATION)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_parry_clang")

	# Crisp antique-gold parry spark burst + subtle defensive micro-recoil
	CombatVfx.spawn_hit_sparks(get_tree(), global_position + parry_dir * 26.0, parry_dir, Color("#ffd95a"), true)
	_recoil_velocity = -parry_dir * 95.0
	_apply_body_squash(Vector2(1.12, 0.90), 0.10)
	if _blessing_fx != null:
		_blessing_fx.on_perfect_parry(parry_dir)

	# Vengeful Edge upgrade
	if get_upgrade_rank("vengeful_edge") > 0:
		vengeful_swings_left = 3

	# Aegis Pulse upgrade
	var aegis_rank: int = get_upgrade_rank("aegis_pulse")
	if aegis_rank > 0:
		var radius: float = AEGIS_RADIUS_TABLE[mini(aegis_rank - 1, AEGIS_RADIUS_TABLE.size() - 1)]
		_spawn_aegis_pulse(radius, true, 1.0, Color(0.95, 0.78, 0.35, 0.9))

	# Frey Passive: Perfect Parry fires a short shockwave and grants +20% attack speed for 3s
	if character_id == "frey":
		_riposte_timer = RIPOSTE_DURATION
		recalculate_stats()
		if aegis_rank <= 0:
			_spawn_aegis_pulse(150.0, false, 0.75, Color(0.68, 0.25, 1.0, 0.85))
		# Frey 3/3 Awakening: free 3-arrow Phantom Volley + widen vision ring for 5s
		if signature_awakened:
			_trigger_frey_awakening_volley()


func _spawn_aegis_pulse(radius: float, delete_bullets: bool, stun_dur: float, col: Color) -> void:
	var pulse := _get_lazy_scene(AEGIS_PULSE_PATH).instantiate() as AegisPulse
	if pulse == null:
		return
	pulse.global_position = global_position
	pulse.max_radius = radius
	pulse.delete_projectiles = delete_bullets
	pulse.stun_duration = stun_dur
	pulse.ring_color = col

	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent != null:
		fx_parent.call_deferred("add_child", pulse)


func _parry_melee_enemy(enemy: Node2D) -> void:
	if enemy in _parried_bodies:
		return
	_parried_bodies.append(enemy)

	enemy.on_parried(global_position, 1.0)
	_on_perfect_parry_effects((enemy.global_position - global_position).normalized())
	print("[Player] PERFECT PARRY (melee '%s')! Guard: %.0f/%.0f" % [enemy.name, current_guard, max_guard])


func _on_pickup_magnet_area_entered(area: Area2D) -> void:
	if is_dead:
		return
	if area.has_method("start_magnet"):
		area.start_magnet(self)


func gain_xp(amount: int) -> void:
	if is_dead or amount <= 0:
		return

	# Rising-pitch pickup SFX streak (resets after 0.35s of no pickups)
	var now_usec: int = Time.get_ticks_usec()
	if _xp_streak_last_usec > 0 and float(now_usec - _xp_streak_last_usec) / 1_000_000.0 <= XP_STREAK_RESET_SEC:
		_xp_streak_index = mini(_xp_streak_index + 1, XP_STREAK_PITCHES.size() - 1)
	else:
		_xp_streak_index = 0
	_xp_streak_last_usec = now_usec

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_xp_pickup", XP_STREAK_PITCHES[_xp_streak_index])

	var xp_mult: float = _blessing_fx.get_xp_gain_multiplier() if _blessing_fx != null else 1.0
	current_xp += maxi(1, roundi(float(amount) * xp_mult))
	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		level += 1
		GameState.current_level = level
		xp_to_next_level = calculate_xp_for_level(level)
		_apply_level_growth()
		_show_level_up_text()
		if _blessing_fx != null:
			_blessing_fx.on_level_up()
		print("[Player] LEVEL UP! LV %d (next: %d XP)" % [level, xp_to_next_level])
		leveled_up.emit(level)

	xp_changed.emit(current_xp, xp_to_next_level, level)


func _apply_level_growth() -> void:
	# The max HP gained on a level-up is also healed, so the stat bump is felt at once
	var old_max: float = max_hp
	recalculate_stats()
	current_hp = minf(max_hp, current_hp + maxf(0.0, max_hp - old_max))
	hp_changed.emit(current_hp, max_hp)


func _show_level_up_text() -> void:
	_show_float_text("LEVEL UP!", Color("#ffd95a"), 46.0, 38.0) # just under the charge bar


func _show_float_text(text: String, col: Color, y_from: float, y_to: float, font_size: int = 12) -> void:
	# Child of the player so it follows them; fades in, drifts, fades out
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.1, 0.9))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.size = Vector2(120.0, 18.0)
	lbl.position = Vector2(-60.0, y_from)
	lbl.z_index = 60
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.modulate.a = 0.0
	add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(lbl, "position:y", y_to, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.35)
	tw.tween_callback(lbl.queue_free)


func full_heal() -> void:
	if is_dead:
		return
	current_hp = max_hp
	current_guard = max_guard
	is_guard_broken = false
	_guard_break_timer = 0.0
	hp_changed.emit(current_hp, max_hp)
	guard_changed.emit(current_guard, max_guard, is_guard_broken)
	print("[Player] Full Heal! HP: %.0f/%.0f | Guard: %.0f/%.0f" % [current_hp, max_hp, current_guard, max_guard])


func grant_free_level_ups(count: int) -> void:
	if is_dead or count <= 0:
		return
	for _i in range(count):
		level += 1
		GameState.current_level = level
		xp_to_next_level = calculate_xp_for_level(level)
		_apply_level_growth()
		_show_level_up_text()
		print("[Player] BONUS LEVEL UP! LV %d" % level)
		leveled_up.emit(level)
	xp_changed.emit(current_xp, xp_to_next_level, level)


func receive_projectile(proj: Projectile) -> void:
	if is_dead or _dash_invuln_timer > 0.0 or not is_instance_valid(proj) or proj.is_reflected or proj.is_consumed():
		return

	if is_parrying:
		var reflect_target: Vector2 = _get_aim_target_position(360.0, TOUCH_AUTO_AIM_RANGE)
		var reflect_dir: Vector2 = reflect_target - proj.global_position
		if reflect_dir.length_squared() < 16.0:
			reflect_dir = -proj.direction
		reflect_dir = reflect_dir.normalized()

		# Prism Reflect upgrade: split reflected bullet into 3/4/5 symmetric fan projectiles
		var prism_rank: int = get_upgrade_rank("prism_reflect")
		if prism_rank > 0:
			var total_count: int = PRISM_COUNT_TABLE[mini(prism_rank - 1, PRISM_COUNT_TABLE.size() - 1)]
			var total_spread_deg: float = 12.0 * float(total_count - 1)
			var half_spread: float = total_spread_deg * 0.5
			var proj_parent: Node = _get_projectiles_parent()
			var main_idx: int = total_count / 2
			var main_angle: float = lerpf(-half_spread, half_spread, float(main_idx) / float(total_count - 1))
			proj.reflect(reflect_dir.rotated(deg_to_rad(main_angle)))

			for i in range(total_count):
				if i == main_idx:
					continue
				var angle_deg: float = lerpf(-half_spread, half_spread, float(i) / float(total_count - 1))
				var fan_dir: Vector2 = reflect_dir.rotated(deg_to_rad(angle_deg))
				var clone := PROJECTILE_SCENE.instantiate() as Projectile
				if clone != null and proj_parent != null:
					clone.global_position = proj.global_position
					clone.speed = proj.speed
					clone.damage = proj.damage
					clone.direction = fan_dir
					clone.is_reflected = true
					proj_parent.call_deferred("add_child", clone)
		else:
			proj.reflect(reflect_dir)

		_on_perfect_parry_effects(reflect_dir)
		print("[Player] PERFECT PARRY! Guard: %.0f/%.0f" % [current_guard, max_guard])
		return

	if is_blocking:
		var incoming_damage: float = proj.damage
		proj.consume()
		_apply_blocked_hit(incoming_damage)
		return

	if _is_invulnerable:
		return

	if _blessing_fx != null and _blessing_fx.try_consume_aegis_barrier():
		proj.consume()
		_start_invulnerability(0.35)
		return

	var dmg: float = proj.damage
	proj.consume()
	take_damage(dmg)


func take_damage(amount: float, source: Node2D = null, can_parry: bool = true) -> void:
	if is_dead or _dash_invuln_timer > 0.0 or amount <= 0.0:
		return

	if is_parrying and can_parry:
		if source != null and source.has_method("on_parried"):
			_parry_melee_enemy(source)
			return
		_on_perfect_parry_effects()
		print("[Player] PERFECT PARRY (direct)! Guard: %.0f/%.0f" % [current_guard, max_guard])
		return

	if is_blocking or (is_parrying and not can_parry):
		_apply_blocked_hit(amount)
		return

	if _is_invulnerable:
		return

	if _blessing_fx != null and _blessing_fx.try_consume_aegis_barrier():
		_start_invulnerability(0.35)
		return

	current_hp = maxf(0.0, current_hp - amount)
	hp_changed.emit(current_hp, max_hp)
	print("[Player] Took %.1f damage! HP: %.1f/%.1f" % [amount, current_hp, max_hp])

	if current_hp <= 0.0:
		_die()
	else:
		_start_invulnerability(INVULN_DURATION)


func _apply_blocked_hit(incoming_damage: float) -> void:
	var has_vow: bool = get_upgrade_rank("unbroken_vow") > 0
	var reduction: float = 0.85 if (character_id == "kyle" or has_vow) else 0.70
	var chip_damage: float = incoming_damage * (1.0 - reduction)
	var guard_drain_mult: float = 0.75 if has_vow else 1.0
	_drain_guard(incoming_damage * 1.5 * guard_drain_mult)

	if chip_damage > 0.0:
		current_hp = maxf(0.0, current_hp - chip_damage)
		hp_changed.emit(current_hp, max_hp)

	print("[Player] Blocked hit! Chip dmg: %.1f | HP: %.1f/%.1f | Guard: %.0f/%.0f" % [
		chip_damage, current_hp, max_hp, current_guard, max_guard
	])

	if current_hp <= 0.0:
		_die()


func _flash_parry_shield() -> void:
	if _shield_flash_tween and _shield_flash_tween.is_valid():
		_shield_flash_tween.kill()

	parry_shield_visual.modulate = COLOR_PARRY_FLASH
	var target_color: Color = COLOR_PARRY_SHIELD if is_parrying else COLOR_BLOCK_SHIELD
	_shield_flash_tween = create_tween()
	_shield_flash_tween.tween_property(parry_shield_visual, "modulate", target_color, 0.14)


func _trigger_hitstop(duration: float) -> void:
	_hitstop_id += 1
	var my_id: int = _hitstop_id
	Engine.time_scale = PARRY_HITSTOP_TIMESCALE
	await get_tree().create_timer(duration, true, false, true).timeout
	if _hitstop_id == my_id:
		Engine.time_scale = 1.0


func _start_invulnerability(duration: float) -> void:
	_is_invulnerable = true
	_invuln_timer = duration

	if _invuln_tween and _invuln_tween.is_valid():
		_invuln_tween.kill()

	_invuln_tween = create_tween()
	_invuln_tween.set_loops(3)
	if is_instance_valid(_custom_body_sprite):
		_invuln_tween.tween_property(_custom_body_sprite, "modulate", Color(1.0, 0.45, 0.45, 0.45), duration / 6.0)
		_invuln_tween.tween_property(_custom_body_sprite, "modulate", Color.WHITE, duration / 6.0)
	else:
		_invuln_tween.tween_property(body_visual, "color", Color(1.0, 0.35, 0.35, 0.45), duration / 6.0)
		_invuln_tween.tween_property(body_visual, "color", _default_body_color, duration / 6.0)


func _update_invulnerability(delta: float) -> void:
	if not _is_invulnerable:
		return
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _invuln_timer <= 0.0:
		_is_invulnerable = false
		if is_instance_valid(_custom_body_sprite):
			_custom_body_sprite.modulate = Color.WHITE
		body_visual.color = _default_body_color


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	clear_touch_inputs()
	_cancel_charge()
	_cancel_active_swing()
	_end_dash()
	_end_block_and_parry(true)
	if is_instance_valid(_kyle_overdrive_aura):
		_end_kyle_overdrive()
	if is_instance_valid(_shirou_transmutation_circle):
		_end_shirou_transmutation()
	if is_instance_valid(_frey_convergence_aura):
		_end_frey_convergence()
	ult_active_left = 0.0
	elemental_orbit_pivot.visible = false
	slash_collision.set_deferred("disabled", true)
	slash_visual.visible = false
	if is_instance_valid(_custom_body_sprite):
		_custom_body_sprite.modulate = Color(0.45, 0.45, 0.5, 0.7)
		_custom_body_sprite.stop()
	body_visual.color = Color(0.35, 0.35, 0.4, 0.7)
	print("[Player] Died!")
	died.emit()
