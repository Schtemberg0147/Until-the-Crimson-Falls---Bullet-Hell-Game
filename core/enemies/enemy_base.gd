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

const COLOR_STUNNED: Color = Color(1.0, 0.88, 0.45, 1.0)
const COLOR_BURN_TINT: Color = Color(1.0, 0.48, 0.14, 1.0)
const COLOR_FROST_TINT: Color = Color(0.32, 0.88, 1.0, 1.0)
const BURN_TICK_INTERVAL: float = 0.5

@export var visual_id: String = ""
@export var is_boss: bool = false
@export var boss_name: String = ""
@export var max_hp: float = 35.0
@export var move_speed: float = 95.0
@export var contact_damage: float = 10.0
@export var xp_drop: int = 10
@export var knockback_decay: float = 650.0
@export var knockback_resistance: float = 0.0
@export var parry_knockback_force: float = 340.0
@export var contact_cooldown_duration: float = 0.6
@export var xp_gem_scene: PackedScene = preload("res://core/projectiles/xp_gem.tscn")

@onready var body_visual: Polygon2D = $BodyVisual
@onready var contact_area: Area2D = $ContactArea

var current_hp: float = 35.0
var target_player: Node2D = null

var _move_velocity: Vector2 = Vector2.ZERO
var _knockback_velocity: Vector2 = Vector2.ZERO
var _stun_timer: float = 0.0
var _contact_cooldown: float = 0.0
var _is_dead: bool = false
var _default_body_color: Color = Color.WHITE
var _hit_flash_tween: Tween
var _custom_visual: Node2D = null
var _custom_sprite: AnimatedSprite2D = null
var _has_directional_sync: bool = false
var _hidden_placeholders: Array[CanvasItem] = []

# Status effects
var _burn_timer: float = 0.0
var _burn_tick_accum: float = 0.0
var _burn_damage_per_tick: float = 0.0
var _frost_timer: float = 0.0
var _frost_slow_percent: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	if is_instance_valid(body_visual):
		_default_body_color = body_visual.color
	_load_visual_socket()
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


func _resolve_visual_scene_path(id: String) -> String:
	if VISUAL_SCENE_MAP.has(id):
		return String(VISUAL_SCENE_MAP[id])
	return "res://sprites/visuals/%s_visual.tscn" % id


func _clear_custom_visual() -> void:
	if _hit_flash_tween and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
		_hit_flash_tween = null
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
	if not ResourceLoader.exists(visual_path):
		_show_placeholder_visuals()
		push_warning("EnemyBase: Missing visual scene for visual_id '%s' (%s); using placeholder." % [visual_id, visual_path])
		return

	var scene := load(visual_path) as PackedScene
	if scene == null:
		_show_placeholder_visuals()
		push_warning("EnemyBase: Failed to load visual scene '%s'; using placeholder." % visual_path)
		return

	var inst := scene.instantiate() as Node2D
	if inst == null:
		_show_placeholder_visuals()
		push_warning("EnemyBase: Visual scene '%s' root is not Node2D; using placeholder." % visual_path)
		return

	var anim := inst.get_node_or_null("Sprite") as AnimatedSprite2D
	if anim != null and anim.sprite_frames != null and anim.sprite_frames.get_animation_names().size() > 0:
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	if _is_dead:
		return

	if not is_instance_valid(target_player):
		_acquire_player()

	_update_status_effects(delta)
	if _is_dead:
		return

	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)

	if _contact_cooldown > 0.0:
		_contact_cooldown = maxf(0.0, _contact_cooldown - delta)

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		velocity = _knockback_velocity
		move_and_slide()
		_update_custom_sprite_animation()
		if _stun_timer <= 0.0:
			_sync_body_color()
		return

	_update_ai(delta)
	velocity = (_move_velocity * get_speed_multiplier()) + _knockback_velocity
	move_and_slide()
	_update_custom_sprite_animation()
	_process_contact_damage()


func _update_status_effects(delta: float) -> void:
	var visual_changed: bool = false

	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick_accum += delta
		while _burn_tick_accum >= BURN_TICK_INTERVAL and not _is_dead:
			_burn_tick_accum -= BURN_TICK_INTERVAL
			take_damage(_burn_damage_per_tick, Vector2.ZERO, 0.0)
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
	if _stun_timer > 0.0:
		return COLOR_STUNNED
	var col: Color = _default_body_color
	if _burn_timer > 0.0:
		col = col.lerp(COLOR_BURN_TINT, 0.45)
	if _frost_timer > 0.0:
		col = col.lerp(COLOR_FROST_TINT, 0.45)
	return col


func _get_status_modulate_color() -> Color:
	if _stun_timer > 0.0:
		return COLOR_STUNNED
	var col: Color = Color.WHITE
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
	var dir: Vector2 = (target_player.global_position - global_position).normalized()
	_move_velocity = dir * move_speed


func _process_contact_damage() -> void:
	if _contact_cooldown > 0.0 or not is_instance_valid(contact_area):
		return

	for body in contact_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(contact_damage, self)
			_contact_cooldown = contact_cooldown_duration
			return

	for area in contact_area.get_overlapping_areas():
		if area.name == "Hurtbox" and area.get_parent() and area.get_parent().is_in_group("player"):
			var player_node: Node = area.get_parent()
			if player_node.has_method("take_damage"):
				player_node.take_damage(contact_damage, self)
				_contact_cooldown = contact_cooldown_duration
				return


func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 120.0) -> void:
	if _is_dead or amount <= 0.0:
		return

	current_hp = maxf(0.0, current_hp - amount)
	if knockback_dir.length_squared() > 0.0 and knockback_force > 0.0:
		var effective_kb: float = knockback_force * clampf(1.0 - knockback_resistance, 0.0, 1.0)
		if effective_kb > 0.0:
			_knockback_velocity = knockback_dir.normalized() * effective_kb

	_flash_white()

	if is_boss:
		boss_hp_changed.emit(current_hp, max_hp, _get_effective_boss_name())

	if current_hp <= 0.0:
		_die()


func on_parried(source_pos: Vector2, stun_duration: float = 1.0) -> void:
	if _is_dead:
		return

	var away_dir: Vector2 = global_position - source_pos
	if away_dir.length_squared() < 0.001:
		away_dir = Vector2.RIGHT
	_knockback_velocity = away_dir.normalized() * parry_knockback_force
	_move_velocity = Vector2.ZERO
	_stun_timer = maxf(_stun_timer, stun_duration)

	if _hit_flash_tween and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
		_hit_flash_tween = null
	_sync_body_color()

	_on_stunned()


func _on_stunned() -> void:
	pass


func _flash_white() -> void:
	if _hit_flash_tween and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
		_hit_flash_tween = null

	if is_instance_valid(_custom_visual):
		var restore_mod: Color = _get_status_modulate_color()
		_custom_visual.modulate = Color(2.2, 2.2, 2.2, 1.0)
		_hit_flash_tween = create_tween()
		_hit_flash_tween.tween_property(_custom_visual, "modulate", restore_mod, 0.1)
		_hit_flash_tween.finished.connect(_on_hit_flash_finished)
	elif is_instance_valid(body_visual):
		var restore_color: Color = _get_status_body_color()
		body_visual.color = Color(1.0, 1.0, 1.0, 1.0)
		_hit_flash_tween = create_tween()
		_hit_flash_tween.tween_property(body_visual, "color", restore_color, 0.1)
		_hit_flash_tween.finished.connect(_on_hit_flash_finished)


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
	queue_free()


func _spawn_xp_gem() -> void:
	if xp_gem_scene == null or xp_drop <= 0:
		return
	var gem := xp_gem_scene.instantiate() as XpGem
	if gem == null:
		return
	gem.global_position = global_position
	gem.xp_value = xp_drop

	var pickups_parent: Node = get_tree().get_first_node_in_group("pickups_container")
	if pickups_parent == null:
		pickups_parent = get_parent()
	if pickups_parent != null:
		pickups_parent.call_deferred("add_child", gem)
