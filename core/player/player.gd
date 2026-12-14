extends CharacterBody2D

signal hp_changed(current: float, max_hp: float)
signal guard_changed(current: float, max_guard: float, is_broken: bool)
signal xp_changed(current_xp: int, xp_to_next_level: int, level: int)
signal leveled_up(new_level: int)
signal skills_updated(dash_cd: float, dash_max: float, parry_cd: float, q_cd: float, q_max: float, ult_energy: float, ult_active_left: float)
signal element_changed(active_element: String, previous_element: String)
signal parry_succeeded
signal died

const PROJECTILE_SCENE: PackedScene = preload("res://core/projectiles/projectile.tscn")
const ECHO_WAVE_SCENE: PackedScene = preload("res://core/projectiles/echo_wave.tscn")
const AEGIS_PULSE_SCENE: PackedScene = preload("res://core/projectiles/aegis_pulse.tscn")
const PLAYER_ARROW_SCENE: PackedScene = preload("res://core/projectiles/player_arrow.tscn")
const ELEMENTAL_ORB_SCENE: PackedScene = preload("res://core/projectiles/elemental_orb.tscn")
const STARFALL_ZONE_SCENE: PackedScene = preload("res://core/projectiles/starfall_zone.tscn")
const VEIL_RUNE_SCENE: PackedScene = preload("res://core/projectiles/veil_rune.tscn")
const SERAPHIM_WISP_SCENE: PackedScene = preload("res://core/companions/seraphim_wisp.tscn")
const HOMING_BOLT_SCENE: PackedScene = preload("res://core/projectiles/homing_bolt.tscn")
const SMITE_PILLAR_SCENE: PackedScene = preload("res://core/projectiles/smite_pillar.tscn")
const ULT_AOE_STRIKE_SCENE: PackedScene = preload("res://core/projectiles/ult_aoe_strike.tscn")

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
const INVULN_DURATION: float = 0.35
const XP_LEVEL_SCALING: float = 1.35

const MELEE_CHARGE_THRESHOLD: float = 0.45
const RANGED_CHARGE_THRESHOLD: float = 0.50
const CHARGE_BAR_SHOW_DELAY: float = 0.08
const BASE_KNOCKBACK: float = 120.0
const RIPOSTE_DURATION: float = 3.0
const RIPOSTE_ATTACK_SPEED_BONUS: float = 0.20
const BASE_VISION_LIGHT_SCALE: float = 2.2
const BASE_VISION_LIGHT_ENERGY: float = 0.85

const DASH_INVULN_DURATION: float = 0.25
const Q_COOLDOWN_MAX: float = 7.5
const ULT_ENERGY_MAX: float = 100.0
const ADULT_MC_ULT_DURATION: float = 8.0
const ADULT_MC_ULT_FIRE_INTERVAL: float = 0.28
const MENTOR_ULT_DURATION: float = 5.0
const MENTOR_ULT_SPIN_DEG_PER_SEC: float = 720.0
const MENTOR_ULT_HIT_INTERVAL: float = 0.2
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

var level: int = 1
var current_xp: int = 0
var xp_to_next_level: int = 50

# Upgrade & passive tracking
var upgrade_ranks: Dictionary = {}
var swing_counter: int = 0
var vengeful_swings_left: int = 0

# Weapon enchantment state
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
var _tempest_hit_timer: float = 0.0
var ult_aoe_timer: float = 0.0
var _ult_aoe_element_index: int = 0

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
var _current_swing_damage: float = 16.0
var _current_swing_knockback: float = BASE_KNOCKBACK
var _current_swing_is_heavy: bool = false
var _current_swing_triggers_storm: bool = false
var _storm_triggered_this_swing: bool = false
var _current_swing_element: String = "fire"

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
	recalculate_stats()
	call_deferred("_emit_initial_stats")


func _load_visual_sockets() -> void:
	# Character visual socket (checks canonical + legacy visual scene names)
	var visual_candidates: Array = character_data.get("visual_ids", [character_id])
	for vid in visual_candidates:
		var char_path: String = "res://sprites/visuals/%s_visual.tscn" % String(vid)
		if not ResourceLoader.exists(char_path):
			continue
		var char_scene := load(char_path) as PackedScene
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

	# Sword visual socket
	var sword_path: String = "res://sprites/visuals/weapon_sword_visual.tscn"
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


func _load_stats_from_game_state() -> void:
	character_id = CharacterDatabase.resolve_id(GameState.selected_character)
	character_data = CharacterDatabase.get_character(character_id)
	primary_weapon = WeaponDatabase.get_weapon(GameState.selected_primary, character_id, "primary")
	secondary_weapon = WeaponDatabase.get_weapon(GameState.selected_secondary, character_id, "secondary")

	max_hp = float(character_data["max_hp"])
	current_hp = max_hp
	_base_move_speed = float(character_data["move_speed"])
	_base_attack_damage = float(character_data["damage"])
	_base_attack_speed = float(character_data["attack_speed"])
	_base_max_guard = float(character_data["max_guard"])
	max_guard = _base_max_guard
	current_guard = max_guard
	parry_window = float(character_data["parry_window"])
	GameState.awakening_progress = "0/3"


func get_upgrade_rank(upgrade_id: String) -> int:
	return int(upgrade_ranks.get(upgrade_id, 0))


func get_level_up_choices(count: int = 3) -> Array:
	var pool: Array = UpgradeDatabase.get_random_choices(upgrade_ranks, 99)
	for sig in SignatureBlessingDatabase.get_unowned_pieces(character_id, upgrade_ranks):
		pool.append(sig)
	pool.shuffle()
	if pool.size() > count:
		pool.resize(count)
	return pool


func grant_relic_chest_blessing() -> Dictionary:
	var piece: Dictionary = SignatureBlessingDatabase.get_guaranteed_relic_choice(character_id, upgrade_ranks)
	if piece.is_empty():
		return {}
	apply_upgrade(String(piece["id"]))
	return piece


func apply_upgrade(upgrade_id: String) -> void:
	var is_sig: bool = SignatureBlessingDatabase.is_signature_blessing(upgrade_id)
	var data: Dictionary = SignatureBlessingDatabase.get_blessing(upgrade_id) if is_sig else UpgradeDatabase.get_upgrade(upgrade_id)
	if data.is_empty():
		push_warning("Player: Unknown upgrade '%s'" % upgrade_id)
		return

	var current_rank: int = get_upgrade_rank(upgrade_id)
	var max_rank: int = int(data["max_rank"])
	if current_rank >= max_rank:
		return

	upgrade_ranks[upgrade_id] = current_rank + 1
	if upgrade_id == "unbreakable_ward":
		current_guard += 40.0
	elif upgrade_id == "unbroken_vow":
		current_guard += 30.0

	if is_sig:
		var owned_count: int = SignatureBlessingDatabase.get_owned_count(character_id, upgrade_ranks)
		GameState.awakening_progress = "%d/3" % owned_count
		if owned_count >= 3 and not signature_awakened:
			_activate_signature_awakening()

	recalculate_stats()
	current_guard = minf(current_guard, max_guard)
	guard_changed.emit(current_guard, max_guard, is_guard_broken)
	print("[Player] Applied '%s' -> Rank %d/%d (Awakening: %s)" % [
		data["name"], current_rank + 1, max_rank, GameState.awakening_progress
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

	var riposte_mult: float = 1.0 + RIPOSTE_ATTACK_SPEED_BONUS if _riposte_timer > 0.0 else 1.0
	var resonance_mult: float = 1.15 if _aegis_resonance_timer > 0.0 else 1.0
	var frey_awake_as: float = 1.30 if (character_id == "frey" and signature_awakened) else 1.0
	var frey_awake_ms: float = 1.25 if (character_id == "frey" and signature_awakened) else 1.0
	var kyle_awake_regen: float = 1.35 if (character_id == "kyle" and signature_awakened) else 1.0
	var veil_shard_scale: float = 1.15 if get_upgrade_rank("veil_edged_shard") > 0 else 1.0

	attack_damage = _base_attack_damage
	attack_speed = _base_attack_speed * (1.0 + 0.16 * float(tempo_rank)) * riposte_mult * resonance_mult * frey_awake_as
	move_speed = _base_move_speed * (1.0 + 0.06 * float(tempo_rank)) * frey_awake_ms

	var base_dash_cd: float = float(character_data.get("dash_cd", 2.5))
	dash_cd_max = base_dash_cd * (0.80 if get_upgrade_rank("eclipse_step") > 0 else 1.0)

	_slash_scale = (1.0 + 0.18 * float(titan_rank)) * veil_shard_scale
	_knockback_mult = 1.0 + 0.20 * float(titan_rank)

	var vow_guard_bonus: float = 30.0 if get_upgrade_rank("unbroken_vow") > 0 else 0.0
	max_guard = _base_max_guard + 40.0 * float(ward_rank) + vow_guard_bonus
	_guard_regen_rate = BASE_GUARD_REGEN_RATE * (1.0 + 0.40 * float(ward_rank)) * kyle_awake_regen
	_block_speed_multiplier = minf(0.95, BASE_BLOCK_SPEED_MULTIPLIER + 0.12 * float(ward_rank))

	var sword_node: Node2D = _get_active_sword_node()
	if is_instance_valid(sword_node) and not _charging_melee and not _is_mentor_tempest_active():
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
			var wisp := SERAPHIM_WISP_SCENE.instantiate() as SeraphimWisp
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
	_emit_skills_updated()


func _emit_skills_updated() -> void:
	skills_updated.emit(dash_cd_left, dash_cd_max, parry_cd_left, q_cd_left, q_cd_max, ult_energy, ult_active_left)


func add_ult_energy(amount: float) -> void:
	if is_dead or ult_active_left > 0.0 or amount <= 0.0:
		return
	var prev: float = ult_energy
	ult_energy = minf(ULT_ENERGY_MAX, ult_energy + amount)
	if ult_energy != prev:
		_emit_skills_updated()


func fill_ult_energy() -> void:
	if is_dead:
		return
	ult_energy = ULT_ENERGY_MAX
	_emit_skills_updated()
	print("[Player] Dev: Ultimate Energy filled to 100%%!")


func _is_mentor_tempest_active() -> bool:
	return ult_active_left > 0.0 and character_id == "kyle"


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_update_timers(delta)
	_handle_element_switch_inputs()
	_handle_skill_inputs()
	_handle_parry_and_block_input()
	_update_guard(delta)
	_update_invulnerability(delta)
	_update_active_ultimate(delta)
	_update_skyward_smite(delta)

	if _is_dashing:
		_update_dash(delta)
	else:
		_handle_combat_input(delta)
		_handle_movement()

	_update_weapon_aim(delta)
	_update_custom_body_animation()


func _update_timers(delta: float) -> void:
	var skills_dirty: bool = false

	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _ranged_cooldown > 0.0:
		_ranged_cooldown = maxf(0.0, _ranged_cooldown - delta)
	if _dash_invuln_timer > 0.0:
		_dash_invuln_timer = maxf(0.0, _dash_invuln_timer - delta)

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
	if Input.is_action_just_pressed("element_fire"):
		_switch_element("fire")
	elif Input.is_action_just_pressed("element_ice"):
		_switch_element("ice")
	elif Input.is_action_just_pressed("element_wind"):
		_switch_element("wind")
	elif Input.is_action_just_pressed("element_lightning"):
		_switch_element("lightning")
	elif Input.is_action_just_pressed("element_prev"):
		var temp: String = active_element
		active_element = previous_element
		previous_element = temp
		_apply_element_visuals()
		element_changed.emit(active_element, previous_element)


func _switch_element(new_element: String) -> void:
	if new_element == active_element or not ELEMENT_COLORS.has(new_element):
		return
	previous_element = active_element
	active_element = new_element
	_apply_element_visuals()
	element_changed.emit(active_element, previous_element)


func _apply_element_visuals() -> void:
	var col: Color = ELEMENT_COLORS.get(active_element, Color("#ff6b2b"))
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
	if is_instance_valid(slash_visual) and not _is_mentor_tempest_active():
		slash_visual.color = Color(col.r, col.g, col.b, 0.78)


func _handle_skill_inputs() -> void:
	if Input.is_action_just_pressed("skill_dash") and dash_cd_left <= 0.0 and not _is_dashing:
		_start_dash()

	if Input.is_action_just_pressed("skill_q") and q_cd_left <= 0.0:
		_activate_q_skill()

	if Input.is_action_just_pressed("skill_ult") and ult_energy >= ULT_ENERGY_MAX and ult_active_left <= 0.0:
		_activate_ultimate()


func _start_dash() -> void:
	_cancel_charge()
	_end_block_and_parry(true)

	var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir.length_squared() < 0.01:
		dir = (get_global_mouse_position() - global_position).normalized()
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
		if character_id == "frey" and (get_upgrade_rank("eclipse_step") > 0 or signature_awakened):
			tackle_collision.disabled = false

	_spawn_dash_afterimage()
	_afterimages_left -= 1
	_afterimage_timer = _dash_timer / 3.0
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

	var ghost := Polygon2D.new()
	ghost.global_position = global_position
	ghost.polygon = body_visual.polygon
	ghost.color = Color(0.68, 0.35, 1.0, 0.55) if character_id == "frey" else Color(1.0, 0.72, 0.35, 0.55)
	ghost.z_index = -1
	fx_parent.add_child(ghost)

	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.22)
	tw.tween_callback(ghost.queue_free)


func _spawn_veil_rune() -> void:
	var rune := VEIL_RUNE_SCENE.instantiate() as VeilRune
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
	if body in _tackle_hit_bodies:
		return

	if character_id == "kyle":
		_tackle_hit_bodies.append(body)
		body.set_meta("last_hit_by", "player")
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

	if character_id == "kyle":
		# Earthshatter Slam: 160px expanding ring deleting enemy projectiles, 2.5x damage, 1.5s stun
		var pulse := AEGIS_PULSE_SCENE.instantiate() as AegisPulse
		if pulse != null:
			pulse.global_position = global_position
			pulse.max_radius = 160.0
			pulse.duration = 0.3
			pulse.delete_projectiles = true
			pulse.damage = attack_damage * 2.5
			pulse.stun_duration = 1.5
			pulse.knockback_force = 280.0
			pulse.ring_color = Color(1.0, 0.52, 0.22, 0.95)
			pulse.owner_player = self
			var fx_parent: Node = _get_projectiles_parent()
			if fx_parent != null:
				fx_parent.add_child(pulse)
		print("[Player] Kyle F: Earthshatter Slam!")
	else:
		# Starfall Volley: targeted 110px AoE zone at mouse position ticking 6 times over 1.5s
		var zone := STARFALL_ZONE_SCENE.instantiate() as StarfallZone
		if zone != null:
			zone.global_position = get_global_mouse_position()
			zone.tick_damage = attack_damage * 0.75
			zone.total_ticks = 6
			zone.total_duration = 1.5
			zone.owner_player = self
			var fx_parent: Node = _get_projectiles_parent()
			if fx_parent != null:
				fx_parent.add_child(zone)
		print("[Player] %s F: Starfall Volley!" % character_id.capitalize())


func _activate_ultimate() -> void:
	ult_energy = 0.0
	ult_aoe_timer = 0.25
	_ult_aoe_element_index = 0
	_spawn_ult_aura_flash()

	if character_id == "kyle":
		# Guillotine Tempest (5.0s)
		ult_active_left = MENTOR_ULT_DURATION
		_tempest_hit_timer = 0.0
		_cancel_charge()
		if _swing_tween and _swing_tween.is_valid():
			_swing_tween.kill()
		_is_attacking = false
		_set_weapon_mode("melee")

		var tempest_scale: Vector2 = Vector2.ONE * _slash_scale * 2.2
		_get_active_sword_node().scale = tempest_scale
		slash_area.scale = tempest_scale
		slash_visual.color = Color(1.0, 0.78, 0.28, 0.85)
		slash_visual.visible = true
		slash_area.collision_mask = 12 # Layer 3 enemies + Layer 4 enemy_projectiles
		slash_collision.set_deferred("disabled", false)
		print("[Player] ULTIMATE: Guillotine Tempest (5.0s)!")
	else:
		# Elemental Convergence (8.0s)
		ult_active_left = ADULT_MC_ULT_DURATION
		_ult_fire_timer = 0.05
		_ult_element_index = 0
		elemental_orbit_pivot.visible = true
		print("[Player] ULTIMATE: Elemental Convergence (8.0s)!")

	_emit_skills_updated()


func _spawn_ult_aura_flash() -> void:
	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent == null:
		return
	var ring := Polygon2D.new()
	ring.global_position = global_position
	ring.color = Color(1.0, 0.85, 0.35, 0.55)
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

	ult_aoe_timer -= delta
	if ult_aoe_timer <= 0.0 and ult_active_left > 0.0:
		_spawn_ult_aoe_strike()
		ult_aoe_timer = ULT_AOE_INTERVAL

	if character_id == "kyle":
		weapon_pivot.rotation += deg_to_rad(MENTOR_ULT_SPIN_DEG_PER_SEC) * delta
		_tempest_hit_timer -= delta
		if _tempest_hit_timer <= 0.0:
			_tempest_hit_timer = MENTOR_ULT_HIT_INTERVAL
			_do_tempest_damage_tick()

		if ult_active_left <= 0.0:
			_end_mentor_tempest()
	else:
		elemental_orbit_pivot.rotation += delta * 4.5
		_ult_fire_timer -= delta
		if _ult_fire_timer <= 0.0 and ult_active_left > 0.0:
			_ult_fire_timer = ADULT_MC_ULT_FIRE_INTERVAL
			_fire_convergence_orb()

		if ult_active_left <= 0.0:
			elemental_orbit_pivot.visible = false

	_emit_skills_updated()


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
		aim_dir = (get_global_mouse_position() - global_position).normalized()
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

	var strike := ULT_AOE_STRIKE_SCENE.instantiate() as UltAoeStrike
	if strike == null:
		return

	if character_id == "kyle":
		strike.element_type = "iron"
	else:
		strike.element_type = ELEMENT_CYCLE[_ult_aoe_element_index % ELEMENT_CYCLE.size()]
		_ult_aoe_element_index += 1

	strike.global_position = target.global_position
	strike.damage = attack_damage
	strike.radius = 95.0
	proj_parent.add_child(strike)


func _do_tempest_damage_tick() -> void:
	var dmg: float = attack_damage * 1.15
	var kb: float = BASE_KNOCKBACK * _knockback_mult
	for body in slash_area.get_overlapping_bodies():
		if not is_instance_valid(body):
			continue
		if body is EnemyBase:
			var push: Vector2 = (body.global_position - global_position).normalized()
			body.take_damage(dmg, push, kb)
		elif body.has_method("take_damage"):
			body.take_damage(dmg)
		apply_on_hit_buffs(body, false)


func _end_mentor_tempest() -> void:
	slash_area.collision_mask = 12 # Keep Layer 3 enemies + Layer 4 enemy_projectiles for melee slicing
	slash_collision.set_deferred("disabled", true)
	slash_visual.visible = false
	slash_area.scale = Vector2.ONE * _slash_scale
	recalculate_stats()
	_apply_element_visuals()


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
	var pillar := SMITE_PILLAR_SCENE.instantiate() as SmitePillar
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
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var current_speed: float = move_speed
	if is_blocking and not is_parrying:
		current_speed *= _block_speed_multiplier
	elif _is_charging():
		current_speed *= CHARGE_SPEED_MULTIPLIER
	velocity = input_dir * current_speed
	move_and_slide()


func _update_weapon_aim(delta: float) -> void:
	if _is_mentor_tempest_active():
		return
	var mouse_pos: Vector2 = get_global_mouse_position()
	var target_angle: float = (mouse_pos - global_position).angle()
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
		sword_node.visible = true
		bow_node.visible = false


func _handle_combat_input(delta: float) -> void:
	if is_blocking or is_parrying or _is_mentor_tempest_active():
		return

	# Melee input (Left-Click)
	if Input.is_action_just_pressed("attack") and not _is_attacking and not _charging_ranged:
		_set_weapon_mode("melee")
		_charging_melee = true
		_melee_charge_time = 0.0
		_charge_ready_flashed = false

	if _charging_melee:
		if Input.is_action_pressed("attack"):
			_melee_charge_time += delta
			var ratio: float = clampf(_melee_charge_time / MELEE_CHARGE_THRESHOLD, 0.0, 1.0)
			if _melee_charge_time >= CHARGE_BAR_SHOW_DELAY:
				charge_bar.visible = true
				charge_bar.value = ratio
				charge_bar.modulate = Color("#ffd95a") if ratio >= 1.0 else Color(0.85, 0.85, 0.95, 0.9)

			var pulse: float = 1.0 + 0.18 * ratio + (0.06 * sin(_melee_charge_time * 26.0) if ratio >= 1.0 else 0.0)
			_get_active_sword_node().scale = Vector2.ONE * _slash_scale * pulse

			if ratio >= 1.0 and not _charge_ready_flashed:
				_charge_ready_flashed = true
				_flash_charge_ready(_get_active_sword_node(), Color.WHITE if is_instance_valid(_custom_sword_visual) else _default_weapon_color)
		else:
			var is_heavy: bool = _melee_charge_time >= MELEE_CHARGE_THRESHOLD
			_cancel_charge()
			if is_heavy or _attack_cooldown <= 0.0:
				_start_swing(is_heavy)
		return

	# Ranged input (Right-Click)
	if Input.is_action_just_pressed("attack_ranged") and not _is_attacking and not _charging_melee:
		_set_weapon_mode("ranged")
		_charging_ranged = true
		_ranged_charge_time = 0.0
		_charge_ready_flashed = false

	if _charging_ranged:
		var ranged_threshold: float = RANGED_CHARGE_THRESHOLD * (0.80 if get_upgrade_rank("quiver_of_echoes") > 0 else 1.0)
		if Input.is_action_pressed("attack_ranged"):
			_ranged_charge_time += delta
			var ratio: float = clampf(_ranged_charge_time / ranged_threshold, 0.0, 1.0)
			if _ranged_charge_time >= CHARGE_BAR_SHOW_DELAY:
				charge_bar.visible = true
				charge_bar.value = ratio
				charge_bar.modulate = Color("#ffd95a") if ratio >= 1.0 else Color(0.75, 0.65, 1.0, 0.9)

			_get_active_bow_node().position = _default_bow_pos - Vector2(8.0 * ratio, 0.0)

			if ratio >= 1.0 and not _charge_ready_flashed:
				_charge_ready_flashed = true
				_flash_charge_ready(_get_active_bow_node(), Color.WHITE)
		else:
			var is_charged: bool = _ranged_charge_time >= ranged_threshold
			_cancel_charge()
			if is_charged or _ranged_cooldown <= 0.0:
				_fire_ranged_attack(is_charged)


func _cancel_charge() -> void:
	_charging_melee = false
	_charging_ranged = false
	_melee_charge_time = 0.0
	_ranged_charge_time = 0.0
	_charge_ready_flashed = false
	if is_instance_valid(charge_bar):
		charge_bar.visible = false
		charge_bar.value = 0.0
	if not _is_mentor_tempest_active():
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
	var col: Color = ELEMENT_COLORS.get(active_element, COLOR_SLASH_DEFAULT)
	return Color(col.r, col.g, col.b, 0.78)


func _start_swing(is_heavy: bool = false) -> void:
	_set_weapon_mode("melee")
	_is_attacking = true
	_hit_bodies.clear()
	swing_counter += 1
	_current_swing_is_heavy = is_heavy
	_current_swing_element = active_element
	_storm_triggered_this_swing = false
	_current_swing_triggers_storm = get_upgrade_rank("storm_conduit") > 0 and (is_heavy or swing_counter % 3 == 0)

	var is_vengeful: bool = false
	var vengeful_mult: float = 1.0
	if vengeful_swings_left > 0:
		vengeful_swings_left -= 1
		is_vengeful = true
		var v_rank: int = maxi(1, get_upgrade_rank("vengeful_edge"))
		vengeful_mult = VENGEFUL_MULT_TABLE[mini(v_rank - 1, VENGEFUL_MULT_TABLE.size() - 1)]

	var heavy_dmg_mult: float = 2.2 if is_heavy else 1.0
	var heavy_kb_mult: float = 2.0 if is_heavy else 1.0
	var heavy_scale_mult: float = 1.5 if is_heavy else 1.0
	var vengeful_scale_mult: float = 1.4 if is_vengeful else 1.0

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

	_current_swing_damage = attack_damage * w_dmg_mult * sig_melee_mult * heavy_dmg_mult * vengeful_mult
	_current_swing_knockback = BASE_KNOCKBACK * _knockback_mult * w_kb_mult * heavy_kb_mult

	var total_scale: float = _slash_scale * w_scale_mult * heavy_scale_mult * vengeful_scale_mult
	slash_area.scale = Vector2.ONE * total_scale

	var slash_color: Color = _get_base_slash_color()
	if is_vengeful:
		slash_color = COLOR_SLASH_VENGEFUL
	elif is_heavy:
		slash_color = slash_color.lerp(Color.WHITE, 0.25)

	slash_visual.color = slash_color

	var eff_attack_speed: float = maxf(attack_speed * w_spd_mult, 0.1)
	var attack_interval: float = 1.0 / eff_attack_speed
	var swing_duration: float = clampf(attack_interval * (0.36 if is_heavy else 0.28), 0.09, 0.28)
	_attack_cooldown = attack_interval * (0.85 if is_heavy else 1.0)

	var half_deg: float = maxf(120.0, w_half_deg * 1.4) if is_heavy else w_half_deg # 240° sweep for Heavy Cleave
	var start_angle: float = deg_to_rad(half_deg * float(_swing_dir))
	var end_angle: float = -start_angle
	_swing_offset = start_angle
	weapon_pivot.rotation = _aim_angle + _swing_offset

	slash_visual.scale.y = -float(_swing_dir)
	slash_visual.visible = true
	slash_collision.set_deferred("disabled", false)

	if is_heavy:
		_flash_heavy_burst()

	# Luminous Javelin heavy cleave launches a bonus piercing spear bolt
	if is_heavy and String(primary_weapon.get("id", "")) == "spear_javelin":
		_spawn_echo_wave(_current_swing_damage * 0.75, 0.9, 180.0 * _knockback_mult, Color("#6effb8"), 680.0)

	# Wind enchantment: melee slashes launch a fast translucent emerald wind-wave forward
	if active_element == "wind":
		var wind_dmg: float = attack_damage * 0.65 * vengeful_mult
		_spawn_echo_wave(wind_dmg, 0.95 * vengeful_scale_mult, 140.0 * _knockback_mult, Color(0.431373, 1.0, 0.721569, 0.78), 620.0)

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

	if _swing_tween and _swing_tween.is_valid():
		_swing_tween.kill()

	_swing_tween = create_tween()
	_swing_tween.set_trans(Tween.TRANS_CUBIC)
	_swing_tween.set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(self, "_swing_offset", end_angle, swing_duration)
	_swing_tween.finished.connect(_on_swing_finished)


func _on_swing_finished() -> void:
	if not _is_mentor_tempest_active():
		slash_collision.set_deferred("disabled", true)
		slash_visual.visible = false
	_swing_dir *= -1
	_is_attacking = false


func _fire_ranged_attack(is_charged: bool) -> void:
	_set_weapon_mode("ranged")
	var mouse_pos: Vector2 = get_global_mouse_position()
	var aim_dir: Vector2 = (mouse_pos - global_position).normalized()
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

	# Shirou Deployable Tactical Kits (Volatile Flask / Scroll of Warding)
	if sec_kind == "deployable":
		_deploy_sanctum_kit(mouse_pos, is_charged, vengeful_mult)
		_try_trigger_phantom_feathers(aim_dir)
		_ranged_cooldown = (0.75 if is_charged else 0.90) / maxf(attack_speed * w_spd_mult, 0.1)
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
	var shot_kb: float = 120.0 * float(secondary_weapon.get("knockback_mult", 1.0)) * _knockback_mult
	var is_wave: bool = bool(secondary_weapon.get("is_spectral_wave", false))

	# Wind enchantment: +20% arrow speed, +2 pierce on quick shots, +4 extra pierce on charged shots
	if active_element == "wind":
		shot_speed *= 1.2
		shot_pierce += 4 if is_charged else 2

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
		proj.damage = attack_damage * w_dmg_mult * undertow_dmg_mult * charge_dmg_mult * vengeful_mult
		proj.pierce_left = shot_pierce
		proj.knockback_force = shot_kb
		proj.owner_player = self
		proj_parent.add_child(proj)

	# Kyle 3/3 Awakening: Spectral Echo mimics RMB at 70% power
	if character_id == "kyle" and signature_awakened and is_instance_valid(_spectral_echo):
		_spectral_echo.mimic_ranged(aim_dir, secondary_weapon, attack_damage * vengeful_mult, is_charged, active_element)

	# Phantom Feathers (every 2nd melee swing or arrow shot)
	_try_trigger_phantom_feathers(aim_dir)

	_ranged_cooldown = (0.34 if is_charged else 0.42) / maxf(attack_speed * w_spd_mult, 0.1)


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
	var base_radius: float = float(secondary_weapon.get("charged_radius" if is_charged else "radius", 85.0))
	var base_duration: float = float(secondary_weapon.get("duration", 6.0))

	var deploy := SanctumDeployable.new()
	deploy.global_position = global_position + offset
	deploy.deploy_type = String(secondary_weapon.get("deploy_type", "flask"))
	deploy.radius = base_radius * (1.25 if has_phosphor else 1.0)
	deploy.duration = base_duration + (2.0 if has_phosphor else 0.0)
	deploy.light_scale = 1.35 if has_phosphor else 1.0
	deploy.is_charged = is_charged
	deploy.tick_damage = attack_damage * float(secondary_weapon.get("damage_mult", 0.6)) * (1.35 if is_charged else 1.0) * (1.25 if has_pike else 1.0) * vengeful_mult
	deploy.owner_player = self
	fx_parent.add_child(deploy)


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
		proj.element_type = active_element
		proj.is_charged = false
		proj.is_vengeful_crit = true
		proj.speed = 680.0
		proj.damage = attack_damage * 1.15
		proj.pierce_left = 2
		proj.knockback_force = 120.0 * _knockback_mult
		proj.owner_player = self
		proj_parent.call_deferred("add_child", proj)


func _spawn_echo_wave(dmg: float, wave_scale: float, kb_force: float, col: Color, wave_speed: float = 460.0) -> void:
	var wave := ECHO_WAVE_SCENE.instantiate() as EchoWave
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
	if _is_mentor_tempest_active():
		return
	if body in _hit_bodies:
		return
	_hit_bodies.append(body)

	print("[Player] Slash hit enemy '%s' for %.1f damage" % [body.name, _current_swing_damage])
	_flash_hit()

	body.set_meta("last_hit_by", "player")
	if body is EnemyBase:
		var kb_dir: Vector2 = (body.global_position - global_position).normalized()
		body.take_damage(_current_swing_damage, kb_dir, _current_swing_knockback)
	elif body.has_method("take_damage"):
		body.take_damage(_current_swing_damage)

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

	if _is_mentor_tempest_active():
		var away: Vector2 = (area.global_position - global_position).normalized()
		if away.length_squared() < 0.01:
			away = -area.direction
		area.reflect(away)
		return

	# Normal/Heavy melee slash slices enemy projectiles out of the air (no reflect, no Parry Ult energy)
	_spawn_slice_spark(area.global_position)
	area.consume()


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
	if character_id == "kyle" and not weapon_element.is_empty() and _active_weapon_mode == "ranged":
		_on_kyle_aura_hit()

	var flame_rank: int = get_upgrade_rank("seraphim_flame")
	var frost_rank: int = get_upgrade_rank("frost_sigil")
	var storm_rank: int = get_upgrade_rank("storm_conduit")

	# Active weapon enchantment effects (Fire / Ice / Lightning)
	if weapon_element == "fire":
		var bonus_burn: float = FLAME_DAMAGE_TABLE[mini(flame_rank - 1, FLAME_DAMAGE_TABLE.size() - 1)] if flame_rank > 0 else 0.0
		if target.has_method("apply_burn"):
			target.apply_burn(12.0 + bonus_burn, 3.0)
		var splash_mult: float = 0.50 + 0.08 * float(flame_rank)
		_trigger_fire_enchant_splash(target, attack_damage * splash_mult, 12.0 + bonus_burn)
	elif flame_rank > 0 and target.has_method("apply_burn"):
		var burn_dmg: float = FLAME_DAMAGE_TABLE[mini(flame_rank - 1, FLAME_DAMAGE_TABLE.size() - 1)]
		target.apply_burn(burn_dmg, 3.0)

	if weapon_element == "ice":
		var slow_pct: float = minf(0.70, 0.35 + 0.06 * float(frost_rank))
		if target.has_method("apply_frost"):
			target.apply_frost(slow_pct, 2.5)
	elif frost_rank > 0 and target.has_method("apply_frost"):
		var slow_pct: float = FROST_SLOW_TABLE[mini(frost_rank - 1, FROST_SLOW_TABLE.size() - 1)]
		target.apply_frost(slow_pct, 2.5)

	if weapon_element == "lightning":
		if randf() < 0.30 and target.has_method("apply_stun"):
			target.apply_stun(0.45)
		var chain_count: int = 2 + storm_rank
		var chain_mult: float = 0.55 + 0.05 * float(storm_rank)
		_trigger_lightning_chain(target, chain_count, attack_damage * chain_mult, Color("#ffe853"))
	elif storm_rank > 0 and trigger_storm:
		var max_targets: int = STORM_TARGETS_TABLE[mini(storm_rank - 1, STORM_TARGETS_TABLE.size() - 1)]
		_trigger_lightning_chain(target, max_targets, attack_damage * 0.70, Color(0.55, 0.92, 1.0, 1.0))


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

	var fx_parent: Node = _get_projectiles_parent()
	if fx_parent != null:
		var ring := Polygon2D.new()
		ring.global_position = center
		ring.color = Color(1.0, 0.42, 0.17, 0.45)
		var pts := PackedVector2Array()
		for i in range(16):
			pts.append(Vector2.from_angle(TAU * float(i) / 16.0) * FIRE_ENCHANT_SPLASH_RADIUS)
		ring.polygon = pts
		ring.scale = Vector2(0.25, 0.25)
		fx_parent.add_child(ring)
		var tw := ring.create_tween().set_parallel(true)
		tw.tween_property(ring, "scale", Vector2.ONE, 0.15)
		tw.tween_property(ring, "modulate:a", 0.0, 0.16)
		tw.chain().tween_callback(ring.queue_free)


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

	if Input.is_action_just_pressed("parry"):
		_cancel_charge() # Defensive reflexes always take priority
		if parry_cd_left <= 0.0 and not is_guard_broken and current_guard > 0.0:
			_start_parry()
	elif Input.is_action_just_released("parry") or (is_blocking and not Input.is_action_pressed("parry")):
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

	if Input.is_action_pressed("parry") and not is_guard_broken and current_guard > 0.0:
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


func _on_perfect_parry_effects() -> void:
	landed_parry_this_window = true
	parry_cd_left = 0.0
	_refund_guard(PARRY_GUARD_REFUND)
	add_ult_energy(25.0)
	parry_succeeded.emit()
	_emit_skills_updated()
	_flash_parry_shield()
	_trigger_hitstop(PARRY_HITSTOP_DURATION)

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
	var pulse := AEGIS_PULSE_SCENE.instantiate() as AegisPulse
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
	_on_perfect_parry_effects()
	print("[Player] PERFECT PARRY (melee '%s')! Guard: %.0f/%.0f" % [enemy.name, current_guard, max_guard])


func _on_pickup_magnet_area_entered(area: Area2D) -> void:
	if is_dead:
		return
	if area.has_method("start_magnet"):
		area.start_magnet(self)


func gain_xp(amount: int) -> void:
	if is_dead or amount <= 0:
		return

	current_xp += amount
	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		level += 1
		xp_to_next_level = int(round(float(xp_to_next_level) * XP_LEVEL_SCALING))
		print("[Player] LEVEL UP! Level %d (next: %d XP)" % [level, xp_to_next_level])
		leveled_up.emit(level)

	xp_changed.emit(current_xp, xp_to_next_level, level)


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
		xp_to_next_level = int(round(float(xp_to_next_level) * XP_LEVEL_SCALING))
		print("[Player] BONUS LEVEL UP! Level %d" % level)
		leveled_up.emit(level)
	xp_changed.emit(current_xp, xp_to_next_level, level)


func receive_projectile(proj: Projectile) -> void:
	if is_dead or _dash_invuln_timer > 0.0 or not is_instance_valid(proj) or proj.is_reflected or proj.is_consumed():
		return

	if is_parrying:
		var reflect_dir: Vector2 = get_global_mouse_position() - proj.global_position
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

		_on_perfect_parry_effects()
		print("[Player] PERFECT PARRY! Guard: %.0f/%.0f" % [current_guard, max_guard])
		return

	if is_blocking:
		var incoming_damage: float = proj.damage
		proj.consume()
		_apply_blocked_hit(incoming_damage)
		return

	if _is_invulnerable:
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
	_cancel_charge()
	_end_dash()
	_end_block_and_parry(true)
	if _is_mentor_tempest_active():
		_end_mentor_tempest()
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
