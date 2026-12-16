class_name SustainShard
extends Area2D

signal sustain_collected(kind: String, amount: float)

const HP_RESTORE: float = 20.0
const GUARD_RESTORE: float = 35.0

@export var shard_type: String = "auto" # "auto" | "hp" | "guard"
@export var pull_speed: float = 420.0

@onready var outer_visual: Polygon2D = $OuterVisual
@onready var inner_visual: Polygon2D = $InnerVisual

var _elapsed: float = 0.0
var _collected: bool = false
var _magnet_target: Node2D = null


func _ready() -> void:
	add_to_group("sustain_shards")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_apply_visual_tint()


func _apply_visual_tint() -> void:
	if shard_type == "guard":
		if is_instance_valid(outer_visual):
			outer_visual.color = Color(0.62, 0.42, 1.0, 1.0)
		if is_instance_valid(inner_visual):
			inner_visual.color = Color(1.0, 0.92, 0.65, 1.0)
	else:
		if is_instance_valid(outer_visual):
			outer_visual.color = Color(0.32, 0.94, 0.56, 1.0)
		if is_instance_valid(inner_visual):
			inner_visual.color = Color(0.92, 1.0, 0.95, 1.0)


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta
	var pulse: float = 1.0 + 0.08 * sin(_elapsed * 5.5)
	scale = Vector2.ONE * pulse

	if is_instance_valid(_magnet_target):
		var to_p: Vector2 = _magnet_target.global_position - global_position
		var d: float = to_p.length()
		if d <= 20.0:
			_collect(_magnet_target)
			return
		global_position += (to_p / d) * pull_speed * delta


func start_magnet(target_player: Node2D) -> void:
	if not _collected:
		_magnet_target = target_player


func _on_body_entered(body: Node2D) -> void:
	if not _collected and body.is_in_group("player"):
		_collect(body)


func _on_area_entered(area: Area2D) -> void:
	if not _collected and area.name == "Hurtbox" and area.get_parent() and area.get_parent().is_in_group("player"):
		_collect(area.get_parent())


func _collect(player_node: Node) -> void:
	if _collected:
		return
	_collected = true

	var chosen: String = shard_type
	if chosen == "auto":
		var cur_hp: float = float(player_node.get("current_hp"))
		var max_hp: float = maxf(1.0, float(player_node.get("max_hp")))
		chosen = "hp" if (cur_hp / max_hp) < 0.88 else "guard"

	if chosen == "hp":
		if "current_hp" in player_node and "max_hp" in player_node:
			player_node.current_hp = minf(float(player_node.max_hp), float(player_node.current_hp) + HP_RESTORE)
			if player_node.has_signal("hp_changed"):
				player_node.hp_changed.emit(player_node.current_hp, player_node.max_hp)
		sustain_collected.emit("hp", HP_RESTORE)
	else:
		if "current_guard" in player_node and "max_guard" in player_node:
			player_node.current_guard = minf(float(player_node.max_guard), float(player_node.current_guard) + GUARD_RESTORE)
			if "is_guard_broken" in player_node:
				player_node.is_guard_broken = false
			if player_node.has_signal("guard_changed"):
				player_node.guard_changed.emit(player_node.current_guard, player_node.max_guard, false)
		sustain_collected.emit("guard", GUARD_RESTORE)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_pickup_heal", 1.0, 1.0)

	queue_free()
