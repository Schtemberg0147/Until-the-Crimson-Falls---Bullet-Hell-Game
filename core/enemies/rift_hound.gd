extends EnemyBase

const PROJECTILE_SCENE: PackedScene = preload("res://core/projectiles/projectile.tscn")

@export var lunge_trigger_range: float = 320.0
@export var telegraph_duration: float = 0.6
@export var lunge_speed: float = 480.0
@export var lunge_duration: float = 0.55
@export var lunge_cooldown: float = 1.4
@export var parry_stagger_damage: float = 40.0
@export var parry_lunge_stun: float = 1.5

# Briar Stalker Mini-Boss extensions (active when is_boss == true)
@export var pounce_chain_max: int = 3
@export var bramble_drop_interval: float = 0.14
@export var radial_thorn_count: int = 8

@onready var telegraph_line: Line2D = $TelegraphLine
@onready var dorsal_dots: Node2D = $DorsalDots

var _is_telegraphing: bool = false
var _is_lunging: bool = false
var _telegraph_timer: float = 0.0
var _lunge_timer: float = 0.0
var _dash_cooldown: float = 0.5
var _lunge_dir: Vector2 = Vector2.RIGHT

var _chain_remaining: int = 0
var _bramble_timer: float = 0.0

static var _shared_telegraph_mat: CanvasItemMaterial = null


func _ready() -> void:
	super._ready()
	if is_instance_valid(telegraph_line):
		telegraph_line.visible = false
		if _shared_telegraph_mat == null:
			_shared_telegraph_mat = CanvasItemMaterial.new()
			_shared_telegraph_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		telegraph_line.material = _shared_telegraph_mat
		telegraph_line.width = 4.0 if is_boss else 2.5


func _needs_full_rate_ai() -> bool:
	return is_boss or _is_lunging or _is_telegraphing


func _update_ai(delta: float) -> void:
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	if _dash_cooldown > 0.0:
		_dash_cooldown = maxf(0.0, _dash_cooldown - delta * get_cooldown_rate())

	if _is_lunging:
		_move_velocity = _lunge_dir * lunge_speed
		_orient_visuals(_lunge_dir)
		if is_boss:
			_bramble_timer -= delta
			if _bramble_timer <= 0.0:
				_bramble_timer = bramble_drop_interval
				BossHazards.spawn_bramble_spike_zone(_get_hazards_parent(), global_position, 42.0, 3.2, 10.0)
		_lunge_timer -= delta
		# Pull up beside the player rather than landing on top of them (the Briar Stalker still bowls through)
		var lunge_reached: bool = not is_boss and global_position.distance_squared_to(target_player.global_position) <= engage_range * engage_range
		if _lunge_timer <= 0.0 or lunge_reached:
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
			if is_boss:
				_chain_remaining = randi_range(2, maxi(2, pounce_chain_max)) - 1
			else:
				_chain_remaining = 0
			_start_telegraph(dir, telegraph_duration)
		else:
			_move_velocity = _melee_approach_velocity(to_player)


func _orient_visuals(dir: Vector2) -> void:
	var angle: float = dir.angle()
	if is_instance_valid(body_visual):
		body_visual.rotation = angle
	if is_instance_valid(dorsal_dots):
		dorsal_dots.rotation = angle


func _start_telegraph(dir: Vector2, custom_duration: float = -1.0) -> void:
	_is_telegraphing = true
	_telegraph_timer = custom_duration if custom_duration > 0.0 else telegraph_duration
	_lunge_dir = dir.normalized()
	_move_velocity = Vector2.ZERO
	if is_instance_valid(telegraph_line):
		telegraph_line.points = PackedVector2Array([Vector2.ZERO, _lunge_dir * (lunge_speed * lunge_duration)])
		telegraph_line.visible = true


func _start_lunge() -> void:
	_is_telegraphing = false
	_is_lunging = true
	_lunge_timer = lunge_duration
	_bramble_timer = 0.04
	if is_instance_valid(telegraph_line):
		telegraph_line.visible = false


func _end_lunge() -> void:
	_is_lunging = false
	_lunge_timer = 0.0
	_move_velocity = Vector2.ZERO

	if is_boss:
		_fire_radial_thorn_burst()
		if _chain_remaining > 0 and is_instance_valid(target_player):
			_chain_remaining -= 1
			var next_dir: Vector2 = (target_player.global_position - global_position).normalized()
			if next_dir.length_squared() < 0.001:
				next_dir = _lunge_dir
			_start_telegraph(next_dir, minf(0.36, telegraph_duration))
			return

	_dash_cooldown = lunge_cooldown


func _fire_radial_thorn_burst() -> void:
	var tree := get_tree()
	var count: int = maxi(4, radial_thorn_count)
	var offset_rad: float = randf() * 0.25
	for i in range(count):
		var dir: Vector2 = Vector2.from_angle(offset_rad + TAU * float(i) / float(count))
		Projectile.spawn_pooled(tree, global_position + dir * 24.0, dir, 235.0, 13.0 * damage_mult, 3.2)


func _get_hazards_parent() -> Node:
	var container: Node = get_tree().get_first_node_in_group("projectiles_container")
	if container != null:
		return container
	return get_parent()


func on_parried(source_pos: Vector2, stun_duration: float = 1.0) -> void:
	if _is_dead:
		return

	var was_lunging: bool = _is_lunging
	_is_lunging = false
	_is_telegraphing = false
	_lunge_timer = 0.0
	_telegraph_timer = 0.0
	_chain_remaining = 0 # Perfect Parry cancels entire Thorny Pounce Chain!
	_dash_cooldown = lunge_cooldown
	if is_instance_valid(telegraph_line):
		telegraph_line.visible = false

	if was_lunging:
		super.on_parried(source_pos, parry_lunge_stun)
		print("[%s] Lunge parried! %.0f stagger dmg + %.1fs stun!" % [boss_name if is_boss else "RiftHound", parry_stagger_damage, parry_lunge_stun])
		take_damage(parry_stagger_damage, (global_position - source_pos).normalized(), 0.0, true)
	else:
		super.on_parried(source_pos, stun_duration)


func _on_stunned() -> void:
	_is_lunging = false
	_is_telegraphing = false
	_lunge_timer = 0.0
	_telegraph_timer = 0.0
	_chain_remaining = 0
	if is_instance_valid(telegraph_line):
		telegraph_line.visible = false


func _reset_subclass_state(_density_bonus: int = 0) -> void:
	_is_telegraphing = false
	_is_lunging = false
	_telegraph_timer = 0.0
	_lunge_timer = 0.0
	_dash_cooldown = 0.5
	_chain_remaining = 0
	_bramble_timer = 0.0
	if is_instance_valid(telegraph_line):
		telegraph_line.visible = false
