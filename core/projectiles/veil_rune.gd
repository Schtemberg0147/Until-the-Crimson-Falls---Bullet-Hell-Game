class_name VeilRune
extends Area2D

@export var fuse_duration: float = 0.4
@export var damage: float = 28.8
@export var knockback_force: float = 220.0

var owner_player: Node2D = null

@onready var rune_core: Polygon2D = $RuneCore
@onready var blast_ring: Polygon2D = $BlastRing

var _timer: float = 0.4
var _detonated: bool = false


func _ready() -> void:
	_timer = fuse_duration
	blast_ring.visible = false


func _physics_process(delta: float) -> void:
	if _detonated:
		return

	_timer -= delta
	var t: float = clampf(1.0 - (_timer / maxf(fuse_duration, 0.01)), 0.0, 1.0)
	rune_core.rotation += delta * 6.0
	rune_core.scale = Vector2.ONE * (1.0 + 0.35 * t)

	if _timer <= 0.0:
		_detonate()


func _detonate() -> void:
	_detonated = true
	rune_core.visible = false
	blast_ring.visible = true
	blast_ring.scale = Vector2(0.25, 0.25)

	for body in get_overlapping_bodies():
		if not is_instance_valid(body):
			continue
		var push: Vector2 = (body.global_position - global_position).normalized()
		if body is EnemyBase:
			body.take_damage(damage, push, knockback_force)
		elif body.has_method("take_damage"):
			body.take_damage(damage)

		if is_instance_valid(owner_player):
			if owner_player.has_method("apply_on_hit_buffs"):
				owner_player.apply_on_hit_buffs(body, false)
			if owner_player.has_method("add_ult_energy"):
				owner_player.add_ult_energy(2.0)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(blast_ring, "scale", Vector2.ONE, 0.16)
	tw.tween_property(blast_ring, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(queue_free)
