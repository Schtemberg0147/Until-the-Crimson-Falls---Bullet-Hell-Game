class_name EnemyBase
extends CharacterBody2D

signal enemy_died(enemy: EnemyBase)
signal boss_hp_changed(current: float, max_hp: float, boss_name: String)
signal boss_defeated(boss: EnemyBase)

const VISUAL_SCENE_MAP: Dictionary = {
	"thrall": "res://sprites/visuals/thrall_visual.tscn",
	"acolyte": "res://sprites/visuals/acolyte_visual.tscn",
	"weaver": "res://sprites/visuals/weaver_visual.tscn",
	"rift_hound": "res://sprites/visuals/rift_hound_visual.tscn",
	"briar_stalker": "res://sprites/visuals/briar_stalker_visual.tscn",
	"censer_warden": "res://sprites/visuals/censer_warden_visual.tscn",
	"hollow_lieutenant": "res://sprites/visuals/lieutenant_visual.tscn",
	"lieutenant_boss": "res://sprites/visuals/lieutenant_visual.tscn",
	"lieutenant": "res://sprites/visuals/lieutenant_visual.tscn",
	"red_eyed_architect": "res://sprites/visuals/villain_visual.tscn",
	"villain_boss": "res://sprites/visuals/villain_visual.tscn",
	"villain": "res://sprites/visuals/villain_visual.tscn",
}

const HIT_FLASH_SHADER: Shader = preload("res://core/vfx/hit_flash.gdshader")
const HIT_FLASH_HOLD_DURATION: float = 0.05
const KNOCKBACK_EXP_DAMPING: float = 18.0
const DEATH_POP_DURATION: float = 0.06

const COLOR_STUNNED: Color = Color(1.0, 0.88, 0.45, 1.0)
const COLOR_BURN_TINT: Color = Color(1.0, 0.48, 0.14, 1.0)
const COLOR_FROST_TINT: Color = Color(0.32, 0.88, 1.0, 1.0)
const COLOR_FROZEN_TINT: Color = Color(0.58, 0.93, 1.0, 1.0)
const BURN_TICK_INTERVAL: float = 0.5

static var _visual_bounds_cache: Dictionary = {}
static var _visual_scene_cache: Dictionary = {}
static var _ai_slot_counter: int = 0
static var _shared_flash_material: ShaderMaterial = null

const SQUASH_DURATION: float = 0.08

@export var visual_id: String = ""
@export var is_boss: bool = false
@export var boss_name: String = ""
@export var boss_phase_thresholds: Array[float] = []
@export var max_hp: float = 35.0
@export var move_speed: float = 95.0
@export var contact_damage: float = 10.0
## Melee mobs stop this far from the player's centre and strike from there instead of walking into them.
@export var engage_range: float = 38.0
## How far a regular mob's strike reaches; kept a little past engage_range so it lands from beside the player.
@export var attack_reach: float = 46.0
@export var xp_drop: int = 10
## Most of max HP one hit can take from an untouched enemy (1.0 = can be one-shot). Tougher types and elites resist burst.
@export_range(0.1, 1.0) var max_hit_fraction: float = 1.0
@export var knockback_decay: float = 650.0
@export var knockback_resistance: float = 0.0
@export var knockback_multiplier: float = 1.0 # 1.00 Swarm, 0.80 Ranged/Mid, 0.30 Boss cap
@export var knockback_stagger_duration: float = 0.08 # 0.08 Swarm, 0.07 Ranged/Mid, 0.0 Boss
@export var max_knockback_speed: float = 460.0 # 460 Mobs, 140 Boss cap
@export var parry_knockback_force: float = 340.0
@export var contact_cooldown_duration: float = 0.6
var damage_mult: float = 1.0 # set by the wave director from run time (and elite status)
var elite_regen_per_sec: float = 0.0 # fraction of max HP regained per second once left alone
var _since_hit: float = 0.0
const ELITE_REGEN_DELAY: float = 2.5
@export var xp_gem_scene: PackedScene = preload("res://core/projectiles/xp_gem.tscn")

@onready var body_visual: Polygon2D = $BodyVisual
@onready var contact_area: Area2D = $ContactArea
@onready var body_collision: CollisionShape2D = get_node_or_null("BodyCollision") as CollisionShape2D

var current_hp: float = 35.0
var target_player: Node2D = null

var _move_velocity: Vector2 = Vector2.ZERO
var _knockback_velocity: Vector2 = Vector2.ZERO
var _soft_separation: Vector2 = Vector2.ZERO
var _ai_slot: int = 0
var _kb_stagger_timer: float = 0.0
var _stun_timer: float = 0.0
var _contact_cooldown: float = 0.0
var _circle_side: float = 1.0 if randf() < 0.5 else -1.0 # which way it drifts round the player while holding
var _is_dead: bool = false
var _default_body_color: Color = Color.WHITE
var _hit_flash_tween: Tween
var _squash_timer: float = 0.0
var _squash_start_scale: Vector2 = Vector2.ONE
var _flash_timer: float = 0.0
var _last_hit_dir: Vector2 = Vector2.UP
var _custom_visual: Node2D = null
var _custom_sprite: AnimatedSprite2D = null
var _has_directional_sync: bool = false
var _visual_offscreen_paused: bool = false
var _hidden_placeholders: Array[CanvasItem] = []

# Status effects
var _burn_timer: float = 0.0
var _burn_tick_accum: float = 0.0
var _burn_damage_per_tick: float = 0.0
var _frost_timer: float = 0.0
var _frost_slow_percent: float = 0.0
var _freeze_timer: float = 0.0
var _ice_trap: IceCrystalTrap = null
var _visual_local_rect: Rect2 = Rect2(-16.0, -24.0, 32.0, 40.0)
var _hurt_center_offset: Vector2 = Vector2.ZERO
var _hurt_size: Vector2 = Vector2(32.0, 40.0)
var _death_pop_timer: float = 0.0
var _death_pop_target: Node2D = null
var _is_pooled_mob: bool = false
var _pool_mob_id: String = ""
var _pool_owner: Node = null
var _base_scale: Vector2 = Vector2.ONE
var _base_max_hp: float = -1.0
var _base_xp_drop: int = 10
var _base_kb_resistance: float = 0.0
var _base_kb_multiplier: float = 1.0


static func prewarm_visual_scenes(visual_ids: Array[String]) -> void:
	for vid in visual_ids:
		if _visual_scene_cache.has(vid):
			continue
		var path: String = VISUAL_SCENE_MAP.get(vid, "res://sprites/visuals/%s_visual.tscn" % vid)
		_visual_scene_cache[vid] = load(path) as PackedScene if ResourceLoader.exists(path) else null


func _ready() -> void:
	add_to_group("enemies")
	_base_scale = scale
	if _base_max_hp < 0.0:
		_base_max_hp = max_hp
	_base_xp_drop = xp_drop
	_base_kb_resistance = knockback_resistance
	_base_kb_multiplier = knockback_multiplier
	current_hp = max_hp
	_ai_slot = _ai_slot_counter % 3
	_ai_slot_counter += 1
	if is_boss:
		knockback_resistance = maxf(knockback_resistance, 0.70)
		knockback_multiplier = minf(knockback_multiplier, 0.30)
		knockback_stagger_duration = 0.0
		max_knockback_speed = minf(max_knockback_speed, 140.0)
		set_meta("boss_phase", 1)
		set_meta("boss_phase_thresholds", boss_phase_thresholds)
	else:
		# Disable heavy mob-to-mob/player rigid collision & Area2D broadphase monitors so swarms stay at 60 FPS
		collision_mask = 1
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		max_slides = 2
		if is_instance_valid(contact_area):
			contact_area.monitoring = false
			contact_area.monitorable = false
			var cc := contact_area.get_node_or_null("ContactCollision") as CollisionShape2D
			if cc != null:
				cc.disabled = true
	if is_instance_valid(body_visual):
		_default_body_color = body_visual.color
	_load_visual_socket()
	_refresh_visual_bounds()
	_acquire_player()
	if is_boss:
		call_deferred("_emit_initial_boss_hp")


func _emit_initial_boss_hp() -> void:
	if _is_dead or not is_boss:
		return
	boss_hp_changed.emit(current_hp, max_hp, _get_effective_boss_name())


func _get_effective_boss_name() -> String:
	if not boss_name.is_empty():
		return boss_name
	return String(get_meta("boss_name", name))


func set_visual_id(id: String) -> void:
	if visual_id == id and is_instance_valid(_custom_visual):
		return
	visual_id = id
	if is_inside_tree():
		_load_visual_socket()
		_refresh_visual_bounds()
		if is_instance_valid(_ice_trap):
			_ice_trap.setup_for_bounds(_visual_local_rect)


func _resolve_visual_scene_path(id: String) -> String:
	if VISUAL_SCENE_MAP.has(id):
		return String(VISUAL_SCENE_MAP[id])
	return "res://sprites/visuals/%s_visual.tscn" % id


func _clear_custom_visual() -> void:
	if _hit_flash_tween and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
		_hit_flash_tween = null
	_squash_timer = 0.0
	if _freeze_timer > 0.0 or is_instance_valid(_ice_trap):
		_break_ice_trap(true)
	_flash_timer = 0.0
	if is_instance_valid(_custom_visual):
		if _custom_visual.get_parent() == self:
			remove_child(_custom_visual)
		_custom_visual.queue_free()
	_custom_visual = null
	_custom_sprite = null
	_has_directional_sync = false


func _load_visual_socket() -> void:
	_clear_custom_visual()
	if visual_id.is_empty():
		_show_placeholder_visuals()
		return

	var visual_path: String = _resolve_visual_scene_path(visual_id)
	var scene: PackedScene = null
	if _visual_scene_cache.has(visual_id):
		scene = _visual_scene_cache[visual_id] as PackedScene
	else:
		if ResourceLoader.exists(visual_path):
			scene = load(visual_path) as PackedScene
		_visual_scene_cache[visual_id] = scene
	if scene == null:
		_show_placeholder_visuals()
		push_warning("EnemyBase: Missing or failed visual scene for visual_id '%s'; using placeholder." % visual_id)
		return

	var inst := scene.instantiate() as Node2D
	if inst == null:
		_show_placeholder_visuals()
		push_warning("EnemyBase: Visual scene '%s' root is not Node2D; using placeholder." % visual_path)
		return

	var anim := inst.get_node_or_null("Sprite") as AnimatedSprite2D
	if anim != null and anim.sprite_frames != null and anim.sprite_frames.get_animation_names().size() > 0:
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# Keep anim.material null at rest so Godot batches 200+ enemy sprites; attach shared flash shader only while flashing
		anim.material = null
		add_child(inst)
		_custom_visual = inst
		_custom_sprite = anim

		var inst_script: Script = inst.get_script() as Script
		_has_directional_sync = inst_script != null and (
			inst_script.resource_path.ends_with("directional_sprite_sync.gd")
			or inst.has_method("direction_suffix")
		)

		_hide_placeholder_visuals()

		if _has_directional_sync:
			# Keep Sprite playing (with speed_scale = 0 set by directional_sprite_sync.gd)
			# so directional_sprite_sync owns 8-dir compass frames without interference.
			if anim.animation.is_empty() or not anim.sprite_frames.has_animation(anim.animation):
				var fallback_anim: String = "idle_s" if anim.sprite_frames.has_animation("idle_s") else anim.sprite_frames.get_animation_names()[0]
				anim.animation = fallback_anim
			anim.play()
		else:
			_play_custom_anim("idle")

		_sync_body_color()
	else:
		inst.queue_free()
		_show_placeholder_visuals()
		push_warning("EnemyBase: Visual scene '%s' has missing or empty Sprite SpriteFrames; using placeholder." % visual_path)


func _hide_placeholder_visuals() -> void:
	_hidden_placeholders.clear()
	for child in get_children():
		if child == _custom_visual:
			continue
		if child is Polygon2D or child.name in ["EyesPivot", "DorsalDots"]:
			var item := child as CanvasItem
			if item != null:
				item.visible = false
				_hidden_placeholders.append(item)


func _show_placeholder_visuals() -> void:
	for item in _hidden_placeholders:
		if is_instance_valid(item):
			item.visible = true
	_hidden_placeholders.clear()
	if is_instance_valid(body_visual):
		body_visual.visible = true


func _refresh_visual_bounds() -> void:
	if is_instance_valid(_custom_sprite) and _custom_sprite.sprite_frames != null:
		if not visual_id.is_empty() and _visual_bounds_cache.has(visual_id):
			_visual_local_rect = _visual_bounds_cache[visual_id]
			_update_cached_hurt_bounds()
			return
		var computed: Rect2 = _measure_sprite_local_rect(_custom_sprite)
		if computed.size.x >= 4.0 and computed.size.y >= 4.0:
			_visual_local_rect = computed
			if not visual_id.is_empty():
				_visual_bounds_cache[visual_id] = computed
			_update_cached_hurt_bounds()
			return

	# Fallback to placeholder BodyVisual polygon extents
	if is_instance_valid(body_visual) and body_visual.polygon.size() >= 3:
		var min_v: Vector2 = body_visual.polygon[0]
		var max_v: Vector2 = body_visual.polygon[0]
		for pt in body_visual.polygon:
			min_v.x = minf(min_v.x, pt.x)
			min_v.y = minf(min_v.y, pt.y)
			max_v.x = maxf(max_v.x, pt.x)
			max_v.y = maxf(max_v.y, pt.y)
		var sz: Vector2 = Vector2(maxf(max_v.x - min_v.x, 24.0), maxf(max_v.y - min_v.y, 28.0))
		_visual_local_rect = Rect2(min_v + body_visual.position, sz)
	else:
		_visual_local_rect = Rect2(-16.0, -24.0, 32.0, 40.0)
	_update_cached_hurt_bounds()


func _update_cached_hurt_bounds() -> void:
	var g_scale := Vector2(absf(scale.x), absf(scale.y))
	_hurt_size = Vector2(maxf(_visual_local_rect.size.x * g_scale.x, 26.0), maxf(_visual_local_rect.size.y * g_scale.y, 30.0))
	_hurt_center_offset = _visual_local_rect.get_center() * scale


func _measure_sprite_local_rect(anim: AnimatedSprite2D) -> Rect2:
	var frames: SpriteFrames = anim.sprite_frames
	if frames == null:
		return Rect2()
	var sample_anim: StringName = &"idle_s" if frames.has_animation(&"idle_s") else (
		anim.animation if frames.has_animation(anim.animation) else (
			frames.get_animation_names()[0] if frames.get_animation_names().size() > 0 else &""
		)
	)
	if sample_anim == &"" or frames.get_frame_count(sample_anim) <= 0:
		return Rect2()
	var tex: Texture2D = frames.get_frame_texture(sample_anim, 0)
	if tex == null:
		return Rect2()

	var tex_size: Vector2 = tex.get_size()
	var used: Rect2 = Rect2(Vector2.ZERO, tex_size)
	var img: Image = tex.get_image()
	if img != null and not img.is_empty():
		var used_i: Rect2i = img.get_used_rect()
		if used_i.size.x > 0 and used_i.size.y > 0:
			used = Rect2(Vector2(used_i.position), Vector2(used_i.size))

	var top_left: Vector2 = used.position
	if anim.centered:
		top_left -= tex_size * 0.5
	top_left += anim.offset

	var s_scale: Vector2 = anim.scale
	if is_instance_valid(_custom_visual):
		s_scale *= _custom_visual.scale
	var origin: Vector2 = anim.position + (_custom_visual.position if is_instance_valid(_custom_visual) else Vector2.ZERO)
	var final_pos: Vector2 = origin + top_left * s_scale
	var final_size: Vector2 = used.size * Vector2(absf(s_scale.x), absf(s_scale.y))
	return Rect2(final_pos, final_size)


func get_visual_local_rect() -> Rect2:
	return _visual_local_rect


func get_hurt_center_global() -> Vector2:
	return global_position + _hurt_center_offset


func get_hurt_world_rect() -> Rect2:
	var center: Vector2 = global_position + _hurt_center_offset
	return Rect2(center - _hurt_size * 0.5, _hurt_size)


func get_hurt_radius_global() -> float:
	var wr: Rect2 = get_hurt_world_rect()
	return maxf(maxf(wr.size.x, wr.size.y) * 0.52, 18.0)


func _play_custom_anim(preferred: String) -> void:
	if _has_directional_sync or not is_instance_valid(_custom_sprite) or _custom_sprite.sprite_frames == null:
		return
	var frames: SpriteFrames = _custom_sprite.sprite_frames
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

	if not anim_name.is_empty() and (_custom_sprite.animation != anim_name or not _custom_sprite.is_playing()):
		_custom_sprite.play(anim_name)


func _update_custom_sprite_animation() -> void:
	# Do not fight directional_sprite_sync.gd when it controls 8-direction strips
	if _has_directional_sync or not is_instance_valid(_custom_sprite):
		return
	if velocity.length() > 10.0:
		_play_custom_anim("walk")
	else:
		_play_custom_anim("idle")

	if absf(velocity.x) > 5.0:
		_custom_sprite.flip_h = velocity.x < 0.0
	elif is_instance_valid(target_player):
		_custom_sprite.flip_h = target_player.global_position.x < global_position.x


func _acquire_player() -> void:
	target_player = get_tree().get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	if _flash_timer > 0.0:
		_update_hit_flash_timer(delta)
	if _squash_timer > 0.0:
		_update_squash_timer(delta)
	if _is_dead:
		if _death_pop_timer > 0.0:
			_death_pop_timer = maxf(0.0, _death_pop_timer - delta)
			var p: float = 1.0 - (_death_pop_timer / DEATH_POP_DURATION)
			if is_instance_valid(_death_pop_target):
				_death_pop_target.scale = Vector2.ONE * lerpf(1.0, 1.26, p)
				_death_pop_target.modulate.a = 1.0 - p
			if _death_pop_timer <= 0.0:
				if _is_pooled_mob:
					deactivate_to_pool()
				else:
					queue_free()
		return

	var frame: int = Engine.get_physics_frames()
	var is_ai_tick: bool = ((frame + _ai_slot) % 3) == 0
	var is_half_tick: bool = ((frame + _ai_slot) & 1) == 0
	if not is_boss and not is_ai_tick and _freeze_timer <= 0.0 and _stun_timer <= 0.0 and _kb_stagger_timer <= 0.0 and _knockback_velocity.length_squared() <= 36.0 and not _needs_full_rate_ai():
		if _burn_timer > 0.0 or _frost_timer > 0.0:
			_update_status_effects(delta)
			if _is_dead:
				return
		if _contact_cooldown > 0.0:
			_contact_cooldown = maxf(0.0, _contact_cooldown - delta)
		return

	if not is_instance_valid(target_player):
		_acquire_player()

	if _burn_timer > 0.0 or _frost_timer > 0.0:
		_update_status_effects(delta)
		if _is_dead:
			return

	# Snappy exponential knockback damping (~0.12-0.16s crisp halt instead of floaty sliding)
	if _knockback_velocity.length_squared() > 36.0:
		_knockback_velocity *= exp(-KNOCKBACK_EXP_DAMPING * delta)
	else:
		_knockback_velocity = Vector2.ZERO

	if _contact_cooldown > 0.0:
		_contact_cooldown = maxf(0.0, _contact_cooldown - delta)

	# Frozen inside Ice Crystal: completely immobilized, cannot act or deal contact damage
	if _freeze_timer > 0.0:
		_freeze_timer = maxf(0.0, _freeze_timer - delta)
		if is_instance_valid(_ice_trap):
			_ice_trap.set_cracking(_freeze_timer <= 0.45)
		velocity = _knockback_velocity * 0.35
		if is_boss:
			move_and_slide()
		elif is_half_tick and velocity.length_squared() > 1.0:
			move_and_collide(velocity * (delta * 2.0))
		if _freeze_timer <= 0.0:
			_break_ice_trap(false)
		return

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		velocity = _knockback_velocity
		if is_boss:
			move_and_slide()
		elif is_half_tick and velocity.length_squared() > 1.0:
			move_and_collide(velocity * (delta * 2.0))
		if not _has_directional_sync:
			_update_custom_sprite_animation()
		if _stun_timer <= 0.0:
			_sync_body_color()
		return

	# Knockback micro-stagger: briefly pauses chase AI velocity during peak impulse
	if _kb_stagger_timer > 0.0:
		_kb_stagger_timer = maxf(0.0, _kb_stagger_timer - delta)
		velocity = _knockback_velocity
		if is_boss:
			move_and_slide()
		elif is_half_tick and velocity.length_squared() > 1.0:
			move_and_collide(velocity * (delta * 2.0))
		if not _has_directional_sync:
			_update_custom_sprite_animation()
		return

	var full_rate: bool = _needs_full_rate_ai()
	if full_rate:
		_update_ai(delta)
	elif is_ai_tick:
		_update_ai(delta * 3.0)

	if _soft_separation.length_squared() > 1.0:
		_soft_separation *= maxf(0.0, 1.0 - delta * 8.0)
	else:
		_soft_separation = Vector2.ZERO

	var spd_mult: float = 1.0 if _frost_timer <= 0.0 else clampf(1.0 - _frost_slow_percent, 0.15, 1.0)
	velocity = (_move_velocity * spd_mult) + (Vector2.ZERO if is_boss else _soft_separation) + _knockback_velocity
	if is_boss:
		move_and_slide()
	else:
		var dist_sq_player: float = global_position.distance_squared_to(target_player.global_position) if is_instance_valid(target_player) else 0.0
		var has_vis: bool = is_instance_valid(_custom_visual)
		# Pause unseen sprite animation ticks beyond Fog-of-War radius (>420px) to keep mobs locked at 60 FPS
		if has_vis:
			var should_pause_vis: bool = dist_sq_player > 176400.0
			if should_pause_vis != _visual_offscreen_paused:
				_visual_offscreen_paused = should_pause_vis
				if not _has_directional_sync:
					_custom_visual.set_physics_process(not should_pause_vis)
					_custom_visual.set_process(not should_pause_vis)
			if is_ai_tick and _has_directional_sync and not _visual_offscreen_paused:
				_custom_visual.step_mob_anim(delta * 3.0)

		var use_full_step: bool = full_rate or _knockback_velocity.length_squared() > 1.0
		if use_full_step:
			if velocity.length_squared() > 1.0:
				if full_rate:
					move_and_collide(velocity * delta)
				elif is_half_tick:
					move_and_collide(velocity * (delta * 2.0))
		elif dist_sq_player > 176400.0:
			if is_ai_tick and velocity.length_squared() > 1.0:
				global_position = (global_position + velocity * (delta * 3.0)).clamp(Vector2(-1160.0, -1160.0), Vector2(1160.0, 1160.0))
		elif is_ai_tick and velocity.length_squared() > 1.0:
			move_and_collide(velocity * (delta * 3.0))

	if not _has_directional_sync and not _visual_offscreen_paused:
		_update_custom_sprite_animation()
	if elite_regen_per_sec > 0.0:
		# Elites knit back together when not pressured, so chip damage from range is not enough
		_since_hit += delta
		if _since_hit >= ELITE_REGEN_DELAY and current_hp < max_hp:
			current_hp = minf(max_hp, current_hp + max_hp * elite_regen_per_sec * delta)
	if _contact_cooldown <= 0.0:
		_process_contact_damage()


func _needs_full_rate_ai() -> bool:
	return is_boss


func _update_hit_flash_timer(delta: float) -> void:
	if _flash_timer <= 0.0:
		return
	var real_dt: float = minf(delta / maxf(Engine.time_scale, 0.04), 0.04)
	_flash_timer -= real_dt
	if _flash_timer <= 0.0:
		_flash_timer = 0.0
		_set_flash_amount(0.0)
		if not _is_dead:
			_sync_body_color()


static func _get_shared_flash_material(intensity: float) -> ShaderMaterial:
	if _shared_flash_material == null:
		_shared_flash_material = ShaderMaterial.new()
		_shared_flash_material.shader = HIT_FLASH_SHADER
	_shared_flash_material.set_shader_parameter("flash_amount", clampf(intensity, 0.0, 1.0))
	return _shared_flash_material


func _set_flash_amount(val: float) -> void:
	if is_instance_valid(_custom_sprite):
		var boost: float = 1.0 + 1.8 * clampf(val, 0.0, 1.0)
		_custom_sprite.modulate = Color(boost, boost, boost, 1.0) if val > 0.01 else Color.WHITE
	elif is_instance_valid(body_visual):
		if val > 0.01:
			body_visual.color = _get_status_body_color().lerp(Color.WHITE, clampf(val, 0.0, 1.0))
		else:
			body_visual.color = _get_status_body_color()


func _update_squash_timer(delta: float) -> void:
	_squash_timer = maxf(0.0, _squash_timer - delta)
	var target: Node2D = _custom_visual if is_instance_valid(_custom_visual) else body_visual
	if not is_instance_valid(target):
		_squash_timer = 0.0
		return
	if _squash_timer <= 0.0:
		target.scale = Vector2.ONE
		return
	var t: float = 1.0 - (_squash_timer / SQUASH_DURATION)
	target.scale = _squash_start_scale.lerp(Vector2.ONE, t * t)


func _update_status_effects(delta: float) -> void:
	var visual_changed: bool = false

	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick_accum += delta
		while _burn_tick_accum >= BURN_TICK_INTERVAL and not _is_dead:
			_burn_tick_accum -= BURN_TICK_INTERVAL
			take_damage(_burn_damage_per_tick, Vector2.ZERO, 0.0, false, true)
		if _burn_timer <= 0.0:
			_burn_damage_per_tick = 0.0
			_burn_tick_accum = 0.0
			visual_changed = true

	if _frost_timer > 0.0:
		_frost_timer = maxf(0.0, _frost_timer - delta)
		if _frost_timer <= 0.0:
			_frost_slow_percent = 0.0
			visual_changed = true

	if visual_changed and not _is_dead:
		_sync_body_color()


func apply_burn(total_damage: float, duration: float = 3.0) -> void:
	if _is_dead or total_damage <= 0.0 or duration <= 0.0:
		return
	var tick_count: float = maxf(1.0, duration / BURN_TICK_INTERVAL)
	var new_tick_dmg: float = total_damage / tick_count
	_burn_damage_per_tick = maxf(_burn_damage_per_tick, new_tick_dmg)
	_burn_timer = maxf(_burn_timer, duration)
	_sync_body_color()


func apply_frost(slow_percent: float, duration: float = 2.5) -> void:
	if _is_dead or slow_percent <= 0.0 or duration <= 0.0:
		return
	_frost_slow_percent = maxf(_frost_slow_percent, clampf(slow_percent, 0.0, 0.85))
	_frost_timer = maxf(_frost_timer, duration)
	_sync_body_color()


func is_frozen() -> bool:
	return _freeze_timer > 0.0


func apply_freeze(duration: float = 2.0, chance: float = 1.0) -> bool:
	if _is_dead or duration <= 0.0:
		return false
	# Bosses are immune to being frozen solid — they receive a crisp Frost slow instead
	if is_boss:
		apply_frost(0.42, maxf(duration, 2.5))
		return false
	if chance < 1.0 and randf() > chance:
		return false

	var was_frozen: bool = _freeze_timer > 0.0
	_freeze_timer = maxf(_freeze_timer, duration)
	_move_velocity = Vector2.ZERO
	apply_frost(0.45, duration + 1.5)

	if is_instance_valid(_custom_sprite):
		_custom_sprite.pause()
	if is_instance_valid(_custom_visual):
		_custom_visual.set_process(false)

	if not is_instance_valid(_ice_trap):
		_ice_trap = IceCrystalTrap.new()
		_ice_trap.name = "IceCrystalTrap"
		add_child(_ice_trap)
		_ice_trap.setup_for_bounds(_visual_local_rect)
	_ice_trap.set_cracking(_freeze_timer <= 0.45)
	if not was_frozen:
		_ice_trap.play_erupt()
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("play"):
			audio.play("sfx_crystal_shatter", randf_range(1.42, 1.62), -8.5)

	_sync_body_color()
	_on_stunned()
	return true


func _break_ice_trap(from_death: bool) -> void:
	_freeze_timer = 0.0
	if is_instance_valid(_ice_trap):
		_ice_trap.queue_free()
		_ice_trap = null

	var fx_parent: Node = get_tree().get_first_node_in_group("projectiles_container")
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent != null:
		var wr: Rect2 = get_hurt_world_rect()
		IceCrystalTrap.spawn_shatter_vfx(fx_parent, wr.get_center(), wr.size, true)

	if not from_death and not _is_dead:
		if is_instance_valid(_custom_visual):
			_visual_offscreen_paused = false
			if not _has_directional_sync:
				_custom_visual.set_process(true)
				_custom_visual.set_physics_process(true)
		if is_instance_valid(_custom_sprite):
			_custom_sprite.play()
		apply_frost(0.35, 1.5)
		_sync_body_color()


func apply_stun(duration: float) -> void:
	if _is_dead or duration <= 0.0:
		return
	_move_velocity = Vector2.ZERO
	_stun_timer = maxf(_stun_timer, duration)
	if _hit_flash_tween and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
		_hit_flash_tween = null
	_sync_body_color()
	_on_stunned()


func get_speed_multiplier() -> float:
	if _frost_timer > 0.0:
		return clampf(1.0 - _frost_slow_percent, 0.15, 1.0)
	return 1.0


func get_cooldown_rate() -> float:
	if _frost_timer > 0.0:
		return clampf(1.0 - _frost_slow_percent, 0.15, 1.0)
	return 1.0


func _get_status_body_color() -> Color:
	if _freeze_timer > 0.0:
		return _default_body_color.lerp(COLOR_FROZEN_TINT, 0.58)
	if _stun_timer > 0.0:
		return COLOR_STUNNED
	var col: Color = _default_body_color
	if _burn_timer > 0.0:
		col = col.lerp(COLOR_BURN_TINT, 0.45)
	if _frost_timer > 0.0:
		col = col.lerp(COLOR_FROST_TINT, 0.45)
	return col


func _get_status_modulate_color() -> Color:
	if _freeze_timer > 0.0:
		return COLOR_FROZEN_TINT
	if _stun_timer > 0.0:
		return COLOR_STUNNED
	var col: Color = get_meta("base_tint", Color.WHITE)
	if _burn_timer > 0.0:
		col = col.lerp(COLOR_BURN_TINT, 0.45)
	if _frost_timer > 0.0:
		col = col.lerp(COLOR_FROST_TINT, 0.45)
	return col


func _sync_body_color() -> void:
	if _hit_flash_tween and _hit_flash_tween.is_valid():
		return
	if is_instance_valid(_custom_visual):
		_custom_visual.modulate = _get_status_modulate_color()
		if is_instance_valid(_custom_sprite):
			_custom_sprite.modulate = Color.WHITE
	elif is_instance_valid(body_visual):
		body_visual.color = _get_status_body_color()


func _update_ai(_delta: float) -> void:
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return
	var to_player: Vector2 = target_player.global_position - global_position
	_move_velocity = _melee_approach_velocity(to_player)


## Close in, then hold at engage_range beside the player: ease to a stop at the ring, back off if pushed inside it,
## and drift slowly sideways so a crowd spreads round the player instead of stacking on one spot.
func _melee_approach_velocity(to_player: Vector2) -> Vector2:
	var dist: float = to_player.length()
	if dist < 0.001:
		return Vector2.ZERO
	var dir: Vector2 = to_player / dist
	if dist > engage_range:
		return dir * move_speed * clampf((dist - engage_range) / 14.0, 0.3, 1.0)
	if dist < engage_range * 0.8:
		return -dir * move_speed * 0.6
	return dir.orthogonal() * (move_speed * 0.22 * _circle_side)


func _process_contact_damage() -> void:
	if _contact_cooldown > 0.0:
		return
	if not is_boss:
		if not is_instance_valid(target_player):
			return
		var hit_r: float = attack_reach
		if global_position.distance_squared_to(target_player.global_position) <= hit_r * hit_r and target_player.has_method("take_damage"):
			target_player.take_damage(contact_damage * damage_mult, self)
			_contact_cooldown = contact_cooldown_duration
		return

	if not is_instance_valid(contact_area):
		return

	for body in contact_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(contact_damage * damage_mult, self)
			_contact_cooldown = contact_cooldown_duration
			return

	for area in contact_area.get_overlapping_areas():
		if area.name == "Hurtbox" and area.get_parent() and area.get_parent().is_in_group("player"):
			var player_node: Node = area.get_parent()
			if player_node.has_method("take_damage"):
				player_node.take_damage(contact_damage * damage_mult, self)
				_contact_cooldown = contact_cooldown_duration
				return


func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 120.0, is_crit: bool = false, is_dot: bool = false) -> void:
	if _is_dead or amount <= 0.0:
		return
	if max_hit_fraction < 1.0 and not is_dot and current_hp >= max_hp:
		amount = minf(amount, max_hp * max_hit_fraction)

	current_hp = maxf(0.0, current_hp - amount)
	_since_hit = 0.0
	var hit_dir: Vector2 = knockback_dir.normalized() if knockback_dir.length_squared() > 0.0001 else Vector2.UP
	if knockback_dir.length_squared() > 0.0001:
		_last_hit_dir = hit_dir
	elif is_instance_valid(target_player):
		_last_hit_dir = (global_position - target_player.global_position).normalized()
		hit_dir = _last_hit_dir

	if knockback_dir.length_squared() > 0.0 and knockback_force > 0.0:
		var effective_mult: float = minf(knockback_multiplier, 0.30) if is_boss else maxf(knockback_multiplier, 0.0)
		var speed_cap: float = minf(max_knockback_speed, 140.0) if is_boss else max_knockback_speed
		var effective_kb: float = knockback_force * effective_mult
		if effective_kb > 0.0:
			# Soft-capped impulse blending so rapid multi-shots feel punchy without launching mobs off-screen
			_knockback_velocity = (_knockback_velocity * 0.35 + hit_dir * effective_kb).limit_length(speed_cap)
		if not is_boss and knockback_stagger_duration > 0.0:
			_kb_stagger_timer = maxf(_kb_stagger_timer, knockback_stagger_duration)
			if effective_kb >= 140.0 or knockback_force >= 220.0 or is_crit:
				_on_knockback_interrupt()

	_flash_white()
	if not is_dot:
		_apply_impact_squash(hit_dir)
		var spark_col: Color = Color("#ffd95a") if is_crit else Color(1.0, 0.9, 0.72, 1.0)
		CombatVfx.spawn_hit_sparks(get_tree(), global_position, hit_dir, spark_col, is_crit)
		if is_crit:
			AudioManager.play("sfx_crit_impact")
		elif is_boss or knockback_resistance >= 0.4:
			AudioManager.play("sfx_hit_armor")
		else:
			AudioManager.play("sfx_hit_flesh")

	CombatVfx.spawn_damage_number(get_tree(), global_position, amount, is_crit, is_dot)

	if is_boss:
		set_meta("boss_phase_thresholds", boss_phase_thresholds)
		boss_hp_changed.emit(current_hp, max_hp, _get_effective_boss_name())

	if current_hp <= 0.0:
		_die()


func on_parried(source_pos: Vector2, stun_duration: float = 1.0) -> void:
	if _is_dead:
		return

	var away_dir: Vector2 = global_position - source_pos
	if away_dir.length_squared() < 0.001:
		away_dir = Vector2.RIGHT
	away_dir = away_dir.normalized()
	_last_hit_dir = away_dir
	var kb_mult: float = clampf(1.0 - knockback_resistance * 0.6, 0.25, 1.0)
	_knockback_velocity = away_dir * parry_knockback_force * 1.35 * kb_mult
	_move_velocity = Vector2.ZERO
	_stun_timer = maxf(_stun_timer, stun_duration)

	if _hit_flash_tween and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
		_hit_flash_tween = null
	_flash_white()
	_apply_impact_squash(away_dir)
	CombatVfx.spawn_hit_sparks(get_tree(), global_position, away_dir, Color("#ffd95a"), true)
	_sync_body_color()

	_on_stunned()


func _on_stunned() -> void:
	pass


func _on_knockback_interrupt() -> void:
	pass


func _flash_white() -> void:
	var intensity: float = CombatFeel.get_flash_intensity()
	_flash_timer = HIT_FLASH_HOLD_DURATION
	_set_flash_amount(intensity)


func _apply_impact_squash(hit_dir: Vector2) -> void:
	var target: Node2D = _custom_visual if is_instance_valid(_custom_visual) else body_visual
	if not is_instance_valid(target):
		return
	var horiz_hit: bool = absf(hit_dir.x) >= absf(hit_dir.y)
	_squash_start_scale = Vector2(0.84, 1.18) if horiz_hit else Vector2(1.18, 0.84)
	target.scale = _squash_start_scale
	_squash_timer = SQUASH_DURATION


func _on_hit_flash_finished() -> void:
	_hit_flash_tween = null
	if not _is_dead:
		_sync_body_color()


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	if _hit_flash_tween and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
		_hit_flash_tween = null
	_squash_timer = 0.0
	if _freeze_timer > 0.0 or is_instance_valid(_ice_trap):
		_break_ice_trap(true)

	# Disable collisions immediately so dying enemies never hurt or block the player
	if is_instance_valid(body_collision):
		body_collision.set_deferred("disabled", true)
	if is_instance_valid(contact_area):
		contact_area.set_deferred("monitoring", false)
		var contact_col := contact_area.get_node_or_null("ContactCollision") as CollisionShape2D
		if contact_col != null:
			contact_col.set_deferred("disabled", true)

	if is_instance_valid(_custom_sprite):
		_custom_sprite.stop()
	if is_boss:
		boss_hp_changed.emit(0.0, max_hp, _get_effective_boss_name())
		boss_defeated.emit(self)
	GameState.kills += 1
	enemy_died.emit(self)
	if is_instance_valid(target_player) and target_player.has_method("on_enemy_killed"):
		target_player.on_enemy_killed(self)
	_spawn_xp_gem()

	# Satisfying death burst + audio + brief 0.06s white pop-expand
	AudioManager.play("sfx_enemy_death_pop", 0.78 if is_boss else -1.0, 2.0 if is_boss else 0.0)

	if is_boss:
		CombatFeel.hitstop_parry()
		CombatFeel.shake_directional(_last_hit_dir, 11.0, 0.18)
	else:
		CombatFeel.hitstop_light()
		CombatFeel.shake_directional(_last_hit_dir, 3.6, 0.09)

	var burst_tint: Color = Color(1.0, 0.72, 0.36, 1.0) if is_boss else Color(0.86, 0.24, 0.44, 1.0)
	CombatVfx.spawn_death_burst(get_tree(), global_position, _last_hit_dir, burst_tint, is_boss)

	var flash_val: float = CombatFeel.get_flash_intensity()
	_set_flash_amount(flash_val)
	var pop_target: Node2D = _custom_visual if is_instance_valid(_custom_visual) else body_visual
	if is_instance_valid(pop_target):
		_death_pop_target = pop_target
		_death_pop_timer = DEATH_POP_DURATION
	elif _is_pooled_mob:
		deactivate_to_pool()
	else:
		queue_free()


func _reset_subclass_state(_density_bonus: int = 0) -> void:
	pass


func deactivate_to_pool() -> void:
	visible = false
	set_physics_process(false)
	set_process(false)
	if is_in_group("enemies"):
		remove_from_group("enemies")
	global_position = Vector2(99999.0, 99999.0)
	_death_pop_timer = 0.0
	_death_pop_target = null
	_flash_timer = 0.0
	_squash_timer = 0.0
	_set_flash_amount(0.0)
	_reset_subclass_state(0)
	if is_instance_valid(_pool_owner) and _pool_owner.has_method("return_pooled_mob"):
		_pool_owner.call("return_pooled_mob", _pool_mob_id, self)
	else:
		queue_free()


func reactivate_from_pool(spawn_pos: Vector2, hp_mult: float, density_bonus: int = 0) -> void:
	_is_dead = false
	scale = _base_scale
	max_hp = _base_max_hp * hp_mult
	current_hp = max_hp
	xp_drop = _base_xp_drop
	knockback_resistance = _base_kb_resistance
	knockback_multiplier = _base_kb_multiplier
	_move_velocity = Vector2.ZERO
	_knockback_velocity = Vector2.ZERO
	_soft_separation = Vector2.ZERO
	_kb_stagger_timer = 0.0
	_stun_timer = 0.0
	_contact_cooldown = 0.0
	_burn_timer = 0.0
	_burn_tick_accum = 0.0
	_burn_damage_per_tick = 0.0
	_frost_timer = 0.0
	_frost_slow_percent = 0.0
	_freeze_timer = 0.0
	_flash_timer = 0.0
	_squash_timer = 0.0
	_death_pop_timer = 0.0
	_death_pop_target = null
	_visual_offscreen_paused = false
	if has_meta("last_hit_by"):
		remove_meta("last_hit_by")
	if has_meta("last_hit_proc_depth"):
		remove_meta("last_hit_proc_depth")
	if has_meta("armor_shred_until"):
		remove_meta("armor_shred_until")
	_set_flash_amount(0.0)
	if is_instance_valid(_custom_visual):
		_custom_visual.scale = Vector2.ONE
		_custom_visual.modulate = Color.WHITE
	if is_instance_valid(_custom_sprite):
		_custom_sprite.modulate = Color.WHITE
		_custom_sprite.material = null
		_custom_sprite.play()
	if is_instance_valid(body_visual):
		body_visual.scale = Vector2.ONE
		body_visual.modulate = Color.WHITE
	_sync_body_color()
	_update_cached_hurt_bounds()
	if is_instance_valid(body_collision):
		body_collision.set_deferred("disabled", false)
	_reset_subclass_state(density_bonus)
	global_position = spawn_pos
	if not is_in_group("enemies"):
		add_to_group("enemies")
	visible = true
	set_physics_process(true)


func _spawn_xp_gem() -> void:
	if xp_drop <= 0:
		return
	PickupManager.spawn_xp_gem(get_tree(), global_position, xp_drop)
