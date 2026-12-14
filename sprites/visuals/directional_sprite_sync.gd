extends Node2D
## Plays idle / walk / attack animations on the child "Sprite" to match the parent body.
## core/ calls play() and flip_h on the same sprite every tick, so this node keeps its own clock
## and has the last word each physics frame (children tick after their parent).

## Same order as the spritesheet rows, starting at north and going clockwise.
const DIRS: PackedStringArray = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
const MOVE_THRESHOLD: float = 10.0
## Frame where each attack lands. core/ deals damage on release, so attacks start here;
## the wind-up frames before it are shown while the player holds a charge.
const STRIKE_FRAME: Dictionary = {"sword1": 4, "sword2": 7, "sword3": 4, "bow1": 7, "bow2": 11, "bow3": 9}
const MIN_ATTACK_TIME: float = 0.4
## Fully drawn bow: frames 6-8 repeat so the orb and sparkles keep moving while the shot is held.
const BOW_HOLD_FIRST: int = 6
const BOW_HOLD_COUNT: int = 3
const BOW_HOLD_FPS: float = 12.0

var _time: float = 0.0
var _action: String = "idle"
var _dir: String = "s"
var _attack: String = ""
var _attack_time: float = 0.0
var _attack_length: float = 0.0
var _swings: int = 0
var _shots: int = 0
var _shot_cooldown: float = 0.0
var _charge_was_ready: bool = false
var _hold_time: float = 0.0
var _last_pos: Vector2 = Vector2.ZERO
var _pos: Vector2 = Vector2.ZERO

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _body: CharacterBody2D = get_parent() as CharacterBody2D
@onready var _rest_position: Vector2 = _sprite.position


static func direction_suffix(dir: Vector2) -> String:
	return DIRS[wrapi(roundi(rad_to_deg(dir.angle()) / 45.0) + 2, 0, 8)]


func _ready() -> void:
	_sprite.speed_scale = 0.0


## Bodies move in physics ticks but the camera moves every rendered frame, which makes the sprite shake.
## Draw it between the last two ticks instead.
func _process(_delta: float) -> void:
	var behind: float = 1.0 - Engine.get_physics_interpolation_fraction()
	_sprite.global_position = to_global(_rest_position) + (_last_pos - _pos) * behind


func _physics_process(delta: float) -> void:
	_last_pos = _pos
	_pos = global_position
	if _last_pos.distance_to(_pos) > 100.0: # spawned or teleported
		_last_pos = _pos

	# core/ stops the sprite on death: hold that frame.
	if _body == null or _sprite.sprite_frames == null or not _sprite.is_playing():
		return

	# Knockback pushes a body without turning it around.
	var knockback: Variant = _body.get("_knockback_velocity")
	var move: Vector2 = _body.velocity - (knockback if knockback is Vector2 else Vector2.ZERO)
	var moving: bool = move.length() > MOVE_THRESHOLD

	var armed: bool = _sprite.sprite_frames.has_animation("sword_idle_s")
	var charge: float = -1.0
	if armed:
		_body.weapon_visual.visible = false # the weapon is drawn in the sprites
		_body.bow_visual.visible = false
		_track_attacks(delta)
		if _body.charge_bar.visible:
			charge = _body.charge_bar.value

	var facing: Vector2 = move if moving and _attack.is_empty() and charge < 0.0 else _get_aim()
	if not facing.is_zero_approx():
		_dir = direction_suffix(facing)

	if charge >= 0.0:
		var pose: String = "bow3" if _body._charging_ranged else "sword3"
		if pose == "bow3" and _body._charge_ready_flashed:
			_hold_time += delta
			_show(pose, BOW_HOLD_FIRST + int(_hold_time * BOW_HOLD_FPS) % BOW_HOLD_COUNT)
		else:
			_hold_time = 0.0
			_show(pose, int(charge * (STRIKE_FRAME[pose] - 1)))
		return
	if not _attack.is_empty():
		var first: int = STRIKE_FRAME[_attack]
		var count: int = _sprite.sprite_frames.get_frame_count("%s_%s" % [_attack, _dir]) - first
		_show(_attack, first + mini(int(_attack_time / _attack_length * count), count - 1))
		return

	var action: String = "walk" if moving else "idle"
	if action != _action:
		_action = action
		_time = 0.0
	_time += delta
	var anim: String = action
	if armed:
		anim = ("bow_" if _body._active_weapon_mode == "ranged" else "sword_") + action
	var key: String = "%s_%s" % [anim, _dir]
	if _sprite.sprite_frames.has_animation(key): # otherwise leave core's walk/idle + flip_h in charge
		_show(anim, int(_time * _sprite.sprite_frames.get_animation_speed(key)) % _sprite.sprite_frames.get_frame_count(key))


## Taps alternate patterns 1 and 2; a full charge plays pattern 3.
func _track_attacks(delta: float) -> void:
	_attack_time += delta
	if _attack_time >= _attack_length:
		_attack = ""
	if _body.swing_counter != _swings:
		_swings = _body.swing_counter
		_start_attack("sword3" if _body._current_swing_is_heavy else ("sword1" if _swings % 2 == 1 else "sword2"), _body._attack_cooldown)
	if _body._ranged_cooldown > _shot_cooldown: # it only goes up when a shot is fired
		_shots += 1
		_start_attack("bow3" if _charge_was_ready else ("bow1" if _shots % 2 == 1 else "bow2"), _body._ranged_cooldown)
	_shot_cooldown = _body._ranged_cooldown
	_charge_was_ready = _body._charge_ready_flashed


func _start_attack(attack: String, length: float) -> void:
	_attack = attack
	_attack_time = 0.0
	_attack_length = maxf(length, MIN_ATTACK_TIME)


func _get_aim() -> Vector2:
	var aim_angle: Variant = _body.get("_aim_angle")
	if aim_angle is float:
		return Vector2.from_angle(aim_angle)
	var target: Variant = _body.get("target_player")
	if is_instance_valid(target) and target is Node2D:
		return (target as Node2D).global_position - _body.global_position
	return Vector2.ZERO


func _show(anim: String, frame: int) -> void:
	_sprite.flip_h = false
	_sprite.animation = "%s_%s" % [anim, _dir]
	_sprite.frame = frame
