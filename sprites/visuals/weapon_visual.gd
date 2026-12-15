extends Node2D
## Sword / bow socket. These characters have their weapons drawn into their body sprites,
## so on them the sprite stays hidden and the weapon never shows twice.

@export var drawn_in: PackedStringArray = ["frey", "kyle", "shirou"]


func _ready() -> void:
	# Added under the player's WeaponPivot, so the player is two levels up.
	var player: Node = get_parent().get_parent() if get_parent() else null
	if player != null and str(player.get("character_id")) in drawn_in:
		$Sprite.visible = false
