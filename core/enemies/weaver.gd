extends EnemyBase

const COLOR_CORE_IDLE: Color = Color(0.95, 0.14, 0.28, 1.0)
const COLOR_CORE_PULSE: Color = Color(1.0, 0.52, 0.56, 1.0)

@export var ring_interval: float = 3.2
@export var telegraph_duration: float = 0.5
@export var ring_projectile_count: int = 8
@export var ring_projectile_speed: float = 175.0
@export var projectile_scene: PackedScene = preload("res://core/projectiles/projectile.tscn")

@onready var core_visual: Polygon2D = $CoreVisual

var _fire_timer: float = 1.6
var _is_telegraphing: bool = false
var _telegraph_timer: float = 0.0
var _pulse_time: float = 0.0
var _phase_offset: float = 0.0


func _ready() -> void:
	super._ready()


func _update_ai(delta: float) -> void:
	_pulse_time += delta
	if not is_instance_valid(target_player):
		_move_velocity = Vector2.ZERO
		return

	if _is_telegraphing:
		_move_velocity = Vector2.ZERO
		_telegraph_timer -= delta * get_cooldown_rate()
		if is_instance_valid(core_visual):
			var p: float = 0.5 + 0.5 * sin(_telegraph_timer * 34.0)
			core_visual.scale = Vector2.ONE * (1.15 + 0.35 * p)
			core_visual.color = COLOR_CORE_IDLE.lerp(COLOR_CORE_PULSE, p)
		if _telegraph_timer <= 0.0:
			_fire_radial_ring()
		return

	# Subtle idle core pulse
	if is_instance_valid(core_visual):
		var idle_p: float = 0.5 + 0.5 * sin(_pulse_time * 4.5)
		core_visual.scale = Vector2.ONE * (0.95 + 0.12 * idle_p)
		core_visual.color = COLOR_CORE_IDLE

	var dir: Vector2 = (target_player.global_position - global_position).normalized()
	_move_velocity = dir * move_speed

	_fire_timer -= delta * get_cooldown_rate()
	if _fire_timer <= 0.0:
		_is_telegraphing = true
		_telegraph_timer = telegraph_duration


func _fire_radial_ring() -> void:
	_is_telegraphing = false
	_fire_timer = ring_interval
	if is_instance_valid(core_visual):
		core_visual.scale = Vector2.ONE
		core_visual.color = COLOR_CORE_IDLE

	if projectile_scene == null:
		return

	var projectiles_parent: Node = get_tree().get_first_node_in_group("projectiles_container")
	if projectiles_parent == null:
		projectiles_parent = get_parent()
	if projectiles_parent == null:
		return

	var step: float = TAU / float(ring_projectile_count)
	for i in range(ring_projectile_count):
		var angle: float = _phase_offset + step * float(i)
		var shot_dir: Vector2 = Vector2.from_angle(angle)
		var proj := projectile_scene.instantiate() as Projectile
		if proj == null:
			continue
		proj.global_position = global_position + shot_dir * 26.0
		proj.direction = shot_dir
		proj.speed = ring_projectile_speed
		projectiles_parent.add_child(proj)

	_phase_offset += step * 0.5


func _on_stunned() -> void:
	_is_telegraphing = false
	_telegraph_timer = 0.0
	_fire_timer = maxf(_fire_timer, 1.0)
	if is_instance_valid(core_visual):
		core_visual.scale = Vector2.ONE
		core_visual.color = COLOR_CORE_IDLE
