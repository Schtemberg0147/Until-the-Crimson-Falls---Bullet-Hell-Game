class_name StarfallZone
extends Area2D

@export var radius: float = 110.0
@export var tick_damage: float = 12.0
@export var total_ticks: int = 6
@export var total_duration: float = 1.5

var owner_player: Node2D = null

@onready var ring_line: Line2D = $RingLine
@onready var zone_fill: Polygon2D = $ZoneFill

var _ticks_done: int = 0
var _tick_interval: float = 0.25
var _tick_timer: float = 0.05


func _ready() -> void:
	_tick_interval = total_duration / maxf(float(total_ticks), 1.0)
	_tick_timer = 0.08


func _physics_process(delta: float) -> void:
	_tick_timer -= delta
	if _tick_timer <= 0.0 and _ticks_done < total_ticks:
		_do_volley_tick()
		_ticks_done += 1
		_tick_timer = _tick_interval

	if _ticks_done >= total_ticks:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.2)
		tw.tween_callback(queue_free)
		set_physics_process(false)


func _do_volley_tick() -> void:
	_spawn_falling_streaks()

	for body in get_overlapping_bodies():
		if not is_instance_valid(body):
			continue
		if body is EnemyBase:
			var push: Vector2 = (body.global_position - global_position).normalized()
			body.take_damage(tick_damage, push, 45.0)
		elif body.has_method("take_damage"):
			body.take_damage(tick_damage)

		if is_instance_valid(owner_player):
			if owner_player.has_method("apply_on_hit_buffs"):
				owner_player.apply_on_hit_buffs(body, false)
			if owner_player.has_method("add_ult_energy"):
				owner_player.add_ult_energy(2.0)


func _spawn_falling_streaks() -> void:
	for _i in range(4):
		var angle: float = randf() * TAU
		var dist: float = sqrt(randf()) * (radius - 10.0)
		var impact: Vector2 = Vector2.from_angle(angle) * dist
		var start: Vector2 = impact + Vector2(randf_range(-18.0, 18.0), -95.0)

		var streak := Line2D.new()
		streak.width = 2.8
		streak.default_color = Color(1.0, 0.85, 0.45, 0.95)
		streak.points = PackedVector2Array([start, impact])
		add_child(streak)

		var tw := streak.create_tween()
		tw.tween_property(streak, "modulate:a", 0.0, 0.18)
		tw.tween_callback(streak.queue_free)
