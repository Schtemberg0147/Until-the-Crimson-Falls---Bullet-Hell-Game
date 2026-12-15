extends EnemyBase

@export var lunge_trigger_range: float = 320.0
@export var telegraph_duration: float = 0.6
@export var lunge_speed: float = 480.0
@export var lunge_duration: float = 0.55
@export var lunge_cooldown: float = 1.4
@export var parry_stagger_damage: float = 40.0
@export var parry_lunge_stun: float = 1.5

@onready var telegraph_line: Line2D = $TelegraphLine
@onready var dorsal_dots: Node2D = $DorsalDots

var _is_telegraphing: bool = false
var _is_lunging: bool = false
var _telegraph_timer: float = 0.0
var _lunge_timer: float = 0.0
var _dash_cooldown: float = 0.5
var _lunge_dir: Vector2 = Vector2.RIGHT


func _ready() -> void:
	super._ready()
	if is_instance_valid(telegraph_line):
		telegraph_line.visible = false


func _update_ai(delta: float) -> void:
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	if _dash_cooldown > 0.0:
		_dash_cooldown = maxf(0.0, _dash_cooldown - delta * get_cooldown_rate())

	if _is_lunging:
		_move_velocity = _lunge_dir * lunge_speed
		_orient_visuals(_lunge_dir)
		_lunge_timer -= delta
		if _lunge_timer <= 0.0:
			_end_lunge()
		return

	if _is_telegraphing:
		_move_velocity = Vector2.ZERO
		_orient_visuals(_lunge_dir)
		_telegraph_timer -= delta * get_cooldown_rate()
		if _telegraph_timer <= 0.0:
			_start_lunge()
		return

	var to_player: Vector2 = target_player.global_position - global_position
	var dist: float = to_player.length()
	if dist > 0.001:
		var dir: Vector2 = to_player / dist
		_orient_visuals(dir)
		if dist <= lunge_trigger_range and _dash_cooldown <= 0.0:
			_start_telegraph(dir)
		else:
			_move_velocity = dir * move_speed


func _orient_visuals(dir: Vector2) -> void:
	var angle: float = dir.angle()
	if is_instance_valid(body_visual):
		body_visual.rotation = angle
	if is_instance_valid(dorsal_dots):
		dorsal_dots.rotation = angle


func _start_telegraph(dir: Vector2) -> void:
	_is_telegraphing = true
	_telegraph_timer = telegraph_duration
	_lunge_dir = dir.normalized()
	_move_velocity = Vector2.ZERO
	if is_instance_valid(telegraph_line):
		telegraph_line.points = PackedVector2Array([Vector2.ZERO, _lunge_dir * (lunge_speed * lunge_duration)])
		telegraph_line.visible = true


func _start_lunge() -> void:
	_is_telegraphing = false
	_is_lunging = true
	_lunge_timer = lunge_duration
	if is_instance_valid(telegraph_line):
		telegraph_line.visible = false


func _end_lunge() -> void:
	_is_lunging = false
	_lunge_timer = 0.0
	_dash_cooldown = lunge_cooldown
	_move_velocity = Vector2.ZERO


func on_parried(source_pos: Vector2, stun_duration: float = 1.0) -> void:
	if _is_dead:
		return

	var was_lunging: bool = _is_lunging
	_is_lunging = false
	_is_telegraphing = false
	_lunge_timer = 0.0
	_telegraph_timer = 0.0
	_dash_cooldown = lunge_cooldown
	if is_instance_valid(telegraph_line):
		telegraph_line.visible = false

	if was_lunging:
		super.on_parried(source_pos, parry_lunge_stun)
		print("[RiftHound] Lunge parried! %.0f stagger dmg + %.1fs stun!" % [parry_stagger_damage, parry_lunge_stun])
		take_damage(parry_stagger_damage, (global_position - source_pos).normalized(), 0.0, true)
	else:
		super.on_parried(source_pos, stun_duration)


func _on_stunned() -> void:
	_is_lunging = false
	_is_telegraphing = false
	_lunge_timer = 0.0
	_telegraph_timer = 0.0
	if is_instance_valid(telegraph_line):
		telegraph_line.visible = false
