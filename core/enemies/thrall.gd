extends EnemyBase

@onready var eyes_pivot: Node2D = $EyesPivot


func _ready() -> void:
	max_hp = 30.0
	move_speed = 115.0
	xp_drop = 10
	super._ready()


func _update_ai(delta: float) -> void:
	super._update_ai(delta)
	if is_instance_valid(target_player) and is_instance_valid(eyes_pivot):
		var dx: float = target_player.global_position.x - global_position.x
		if absf(dx) > 4.0:
			eyes_pivot.scale.x = -1.0 if dx < 0.0 else 1.0
