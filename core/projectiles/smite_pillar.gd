class_name SmitePillar
extends Area2D

@export var telegraph_duration: float = 0.25
@export var damage: float = 28.8
@export var knockback_force: float = 110.0

var owner_player: Node2D = null

@onready var telegraph_ring: Line2D = $TelegraphRing
@onready var telegraph_fill: Polygon2D = $TelegraphFill
@onready var beam_visual: Polygon2D = $BeamVisual
@onready var beam_core: Polygon2D = $BeamCore

var _timer: float = 0.25
var _struck: bool = false


func _ready() -> void:
	_timer = telegraph_duration
	beam_visual.visible = false
	beam_core.visible = false


func _physics_process(delta: float) -> void:
	if _struck:
		return

	_timer -= delta
	var t: float = clampf(1.0 - (_timer / maxf(telegraph_duration, 0.01)), 0.0, 1.0)
	telegraph_ring.scale = Vector2.ONE * (0.75 + 0.25 * t)
	telegraph_fill.modulate.a = 0.2 + 0.45 * t

	if _timer <= 0.0:
		_strike()


func _strike() -> void:
	_struck = true
	telegraph_ring.scale = Vector2.ONE
	beam_visual.visible = true
	beam_core.visible = true
	beam_visual.scale = Vector2(1.25, 1.0)
	beam_core.scale = Vector2(1.25, 1.0)

	for body in get_overlapping_bodies():
		if not is_instance_valid(body):
			continue
		body.set_meta("last_hit_by", "companion")
		var push: Vector2 = (body.global_position - global_position).normalized()
		if body is EnemyBase:
			body.take_damage(damage, push, knockback_force)
		elif body.has_method("take_damage"):
			body.take_damage(damage)

		if is_instance_valid(owner_player) and owner_player.has_method("apply_on_hit_buffs"):
			owner_player.apply_on_hit_buffs(body, false)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(beam_visual, "scale:x", 0.15, 0.28)
	tw.tween_property(beam_core, "scale:x", 0.05, 0.24)
	tw.tween_property(self, "modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(queue_free)
