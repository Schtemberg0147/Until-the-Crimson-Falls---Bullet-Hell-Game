extends AnimatableBody2D


func get_prop_root() -> Node2D:
	return get_parent() as Node2D


func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 0.0) -> void:
	var crystal := get_parent()
	if is_instance_valid(crystal) and crystal.has_method("_receive_damage_from"):
		crystal._receive_damage_from(amount, knockback_dir, knockback_force, "hitbox")
