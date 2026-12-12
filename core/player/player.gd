extends CharacterBody2D

signal hp_changed(current: float, max_hp: float)
signal guard_changed(current: float, max_guard: float, is_broken: bool)
signal xp_changed(current_xp: int, xp_to_next_level: int, level: int)
signal leveled_up(new_level: int)
signal parry_succeeded
signal died

const COLOR_PARRY_SHIELD: Color = Color("#ffd95a")
const COLOR_BLOCK_SHIELD: Color = Color(0.545098, 0.019608, 0.94902, 0.7) # Translucent #8b05f2
const COLOR_PARRY_FLASH: Color = Color(1.0, 0.99, 0.88, 1.0)

const BLOCK_SPEED_MULTIPLIER: float = 0.6 # 40% slower while blocking
const GUARD_REGEN_RATE: float = 22.0
const GUARD_BREAK_DURATION: float = 2.0
const PARRY_GUARD_REFUND: float = 25.0
const PARRY_HITSTOP_DURATION: float = 0.06
const PARRY_HITSTOP_TIMESCALE: float = 0.05
const INVULN_DURATION: float = 0.35
const XP_LEVEL_SCALING: float = 1.35

@export var aim_smooth_speed: float = 18.0
@export var swing_half_angle_deg: float = 70.0

@onready var body_visual: Polygon2D = $BodyVisual
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var weapon_visual: Polygon2D = $WeaponPivot/WeaponVisual
@onready var slash_area: Area2D = $WeaponPivot/SlashArea
@onready var slash_collision: CollisionShape2D = $WeaponPivot/SlashArea/SlashCollision
@onready var slash_visual: Polygon2D = $WeaponPivot/SlashArea/SlashVisual
@onready var parry_shield: Area2D = $ParryShield
@onready var parry_shield_collision: CollisionShape2D = $ParryShield/ParryShieldCollision
@onready var parry_shield_visual: Line2D = $ParryShield/ParryShieldVisual
@onready var pickup_magnet: Area2D = $PickupMagnet
@onready var parry_timer: Timer = $ParryTimer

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

var is_parrying: bool = false
var is_blocking: bool = false
var is_guard_broken: bool = false
var is_dead: bool = false

var _aim_angle: float = 0.0
var _swing_offset: float = 0.0
var _swing_dir: int = 1 # 1: +70° -> -70°, -1: -70° -> +70°
var _is_attacking: bool = false
var _attack_cooldown: float = 0.0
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
var _default_slash_color: Color


func _ready() -> void:
	add_to_group("player")
	_load_stats_from_game_state()
	_default_body_color = body_visual.color
	_default_weapon_color = weapon_visual.color
	_default_slash_color = slash_visual.color

	slash_collision.disabled = true
	slash_visual.visible = false
	_swing_offset = deg_to_rad(swing_half_angle_deg)

	parry_shield_collision.disabled = true
	parry_shield_visual.visible = false
	parry_timer.one_shot = true
	parry_timer.wait_time = parry_window

	slash_area.body_entered.connect(_on_slash_area_body_entered)
	parry_shield.area_entered.connect(_on_parry_shield_area_entered)
	parry_shield.body_entered.connect(_on_parry_shield_body_entered)
	pickup_magnet.area_entered.connect(_on_pickup_magnet_area_entered)
	parry_timer.timeout.connect(_on_parry_timer_timeout)

	call_deferred("_emit_initial_stats")


func _exit_tree() -> void:
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0


func _load_stats_from_game_state() -> void:
	var stats: Dictionary = GameState.get_active_character_stats()
	max_hp = float(stats["max_hp"])
	current_hp = max_hp
	move_speed = float(stats["move_speed"])
	attack_damage = float(stats["damage"])
	attack_speed = float(stats["attack_speed"])
	max_guard = float(stats["max_guard"])
	current_guard = max_guard
	parry_window = float(stats["parry_window"])


func _emit_initial_stats() -> void:
	hp_changed.emit(current_hp, max_hp)
	guard_changed.emit(current_guard, max_guard, is_guard_broken)
	xp_changed.emit(current_xp, xp_to_next_level, level)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_handle_parry_and_block_input()
	_update_guard(delta)
	_update_invulnerability(delta)
	_handle_movement()
	_update_weapon_aim(delta)
	_handle_attack(delta)


func _handle_movement() -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var current_speed: float = move_speed
	if is_blocking and not is_parrying:
		current_speed *= BLOCK_SPEED_MULTIPLIER
	velocity = input_dir * current_speed
	move_and_slide()


func _update_weapon_aim(delta: float) -> void:
	var mouse_pos: Vector2 = get_global_mouse_position()
	var target_angle: float = (mouse_pos - global_position).angle()
	var weight: float = 1.0 - exp(-aim_smooth_speed * delta)
	_aim_angle = lerp_angle(_aim_angle, target_angle, weight)
	weapon_pivot.rotation = _aim_angle + _swing_offset


func _handle_attack(delta: float) -> void:
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	if Input.is_action_pressed("attack") and not _is_attacking and _attack_cooldown <= 0.0:
		_start_swing()


func _start_swing() -> void:
	_is_attacking = true
	_hit_bodies.clear()

	var attack_interval: float = 1.0 / maxf(attack_speed, 0.1)
	var swing_duration: float = clampf(attack_interval * 0.28, 0.10, 0.24)
	_attack_cooldown = attack_interval

	var start_angle: float = deg_to_rad(swing_half_angle_deg * float(_swing_dir))
	var end_angle: float = -start_angle
	_swing_offset = start_angle
	weapon_pivot.rotation = _aim_angle + _swing_offset

	slash_visual.scale.y = -float(_swing_dir)
	slash_visual.visible = true
	slash_collision.set_deferred("disabled", false)

	if _swing_tween and _swing_tween.is_valid():
		_swing_tween.kill()

	_swing_tween = create_tween()
	_swing_tween.set_trans(Tween.TRANS_CUBIC)
	_swing_tween.set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(self, "_swing_offset", end_angle, swing_duration)
	_swing_tween.finished.connect(_on_swing_finished)


func _on_swing_finished() -> void:
	slash_collision.set_deferred("disabled", true)
	slash_visual.visible = false
	_swing_dir *= -1
	_is_attacking = false


func _on_slash_area_body_entered(body: Node2D) -> void:
	if body in _hit_bodies:
		return
	_hit_bodies.append(body)

	print("[Player] Slash hit enemy '%s' for %.1f damage" % [body.name, attack_damage])
	_flash_hit()

	if body is EnemyBase:
		var kb_dir: Vector2 = (body.global_position - global_position).normalized()
		body.take_damage(attack_damage, kb_dir)
	elif body.has_method("take_damage"):
		body.take_damage(attack_damage)


func _flash_hit() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()

	weapon_visual.color = Color(1.0, 0.35, 0.35, 1.0)
	slash_visual.color = Color(1.0, 1.0, 1.0, 1.0)
	_flash_tween = create_tween().set_parallel(true)
	_flash_tween.tween_property(weapon_visual, "color", _default_weapon_color, 0.12)
	_flash_tween.tween_property(slash_visual, "color", _default_slash_color, 0.12)


func _handle_parry_and_block_input() -> void:
	if Input.is_action_just_pressed("parry"):
		if not is_guard_broken and current_guard > 0.0:
			_start_parry()
	elif Input.is_action_just_released("parry") or (is_blocking and not Input.is_action_pressed("parry")):
		_end_block_and_parry()


func _start_parry() -> void:
	if _shield_flash_tween and _shield_flash_tween.is_valid():
		_shield_flash_tween.kill()
	_parried_bodies.clear()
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
		_end_block_and_parry()
		return

	is_parrying = false
	if Input.is_action_pressed("parry") and not is_guard_broken and current_guard > 0.0:
		is_blocking = true
		parry_shield_visual.visible = true
		parry_shield_visual.modulate = COLOR_BLOCK_SHIELD
	else:
		_end_block_and_parry()


func _end_block_and_parry() -> void:
	if _shield_flash_tween and _shield_flash_tween.is_valid():
		_shield_flash_tween.kill()
	is_parrying = false
	is_blocking = false
	_parried_bodies.clear()
	parry_timer.stop()
	parry_shield_collision.set_deferred("disabled", true)
	parry_shield_visual.visible = false


func _update_guard(delta: float) -> void:
	if is_guard_broken:
		_guard_break_timer = maxf(0.0, _guard_break_timer - delta)
		if _guard_break_timer <= 0.0:
			is_guard_broken = false
			print("[Player] Guard recovered!")
			guard_changed.emit(current_guard, max_guard, is_guard_broken)
		return

	if not is_blocking and current_guard < max_guard:
		current_guard = minf(max_guard, current_guard + GUARD_REGEN_RATE * delta)
		guard_changed.emit(current_guard, max_guard, is_guard_broken)


func _drain_guard(amount: float) -> void:
	current_guard = maxf(0.0, current_guard - amount)
	if current_guard <= 0.0:
		is_guard_broken = true
		_guard_break_timer = GUARD_BREAK_DURATION
		_end_block_and_parry()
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


func _parry_melee_enemy(enemy: Node2D) -> void:
	if enemy in _parried_bodies:
		return
	_parried_bodies.append(enemy)

	enemy.on_parried(global_position, 1.0)
	_refund_guard(PARRY_GUARD_REFUND)
	parry_succeeded.emit()
	print("[Player] PERFECT PARRY (melee '%s')! Guard: %.0f/%.0f" % [enemy.name, current_guard, max_guard])
	_flash_parry_shield()
	_trigger_hitstop(PARRY_HITSTOP_DURATION)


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


func receive_projectile(proj: Projectile) -> void:
	if is_dead or not is_instance_valid(proj) or proj.is_reflected or proj.is_consumed():
		return

	if is_parrying:
		_refund_guard(PARRY_GUARD_REFUND)
		parry_succeeded.emit()

		var reflect_dir: Vector2 = get_global_mouse_position() - proj.global_position
		if reflect_dir.length_squared() < 16.0:
			reflect_dir = -proj.direction
		proj.reflect(reflect_dir.normalized())

		print("[Player] PERFECT PARRY! Guard: %.0f/%.0f" % [current_guard, max_guard])
		_flash_parry_shield()
		_trigger_hitstop(PARRY_HITSTOP_DURATION)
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


func take_damage(amount: float, source: Node2D = null) -> void:
	if is_dead or amount <= 0.0:
		return

	if is_parrying:
		if source != null and source.has_method("on_parried"):
			_parry_melee_enemy(source)
			return
		_refund_guard(PARRY_GUARD_REFUND)
		parry_succeeded.emit()
		print("[Player] PERFECT PARRY (direct)! Guard: %.0f/%.0f" % [current_guard, max_guard])
		_flash_parry_shield()
		_trigger_hitstop(PARRY_HITSTOP_DURATION)
		return

	if is_blocking:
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
	var reduction: float = 0.85 if GameState.selected_character == "mentor" else 0.70
	var chip_damage: float = incoming_damage * (1.0 - reduction)
	_drain_guard(incoming_damage * 1.5)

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
	_invuln_tween.tween_property(body_visual, "color", Color(1.0, 0.35, 0.35, 0.45), duration / 6.0)
	_invuln_tween.tween_property(body_visual, "color", _default_body_color, duration / 6.0)


func _update_invulnerability(delta: float) -> void:
	if not _is_invulnerable:
		return
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _invuln_timer <= 0.0:
		_is_invulnerable = false
		body_visual.color = _default_body_color


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	_end_block_and_parry()
	slash_collision.set_deferred("disabled", true)
	slash_visual.visible = false
	body_visual.color = Color(0.35, 0.35, 0.4, 0.7)
	print("[Player] Died!")
	died.emit()
