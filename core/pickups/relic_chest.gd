class_name RelicChest
extends Area2D

signal collected(reward_type: String, detail: Dictionary)

@export var magnet_delay: float = 0.45
@export var auto_magnet_range: float = 165.0
@export var magnet_speed: float = 340.0
@export var source_boss_id: String = ""

@onready var aura_ring: Polygon2D = $AuraRing
@onready var chest_body: Polygon2D = $ChestBody
@onready var chest_clasp: Polygon2D = $ChestClasp
@onready var relic_light: PointLight2D = $RelicLight

var _elapsed: float = 0.0
var _collected: bool = false
var _magnet_active: bool = false
var _target_player: Node2D = null
var _base_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	add_to_group("relic_chests")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_target_player = get_tree().get_first_node_in_group("player") as Node2D
	_setup_light_texture()
	_play_spawn_pop()


func _setup_light_texture() -> void:
	if not is_instance_valid(relic_light) or relic_light.texture != null:
		return
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 0.92, 0.65, 1.0),
		Color(0.75, 0.42, 1.0, 0.45),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	relic_light.texture = tex


func _play_spawn_pop() -> void:
	scale = Vector2(0.35, 0.35)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.18, 1.18), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", _base_scale, 0.12)


func _physics_process(delta: float) -> void:
	if _collected:
		return

	_elapsed += delta
	_animate_idle()

	if not is_instance_valid(_target_player):
		_target_player = get_tree().get_first_node_in_group("player") as Node2D
		return

	if _elapsed < magnet_delay:
		return

	var to_player: Vector2 = _target_player.global_position - global_position
	var dist: float = to_player.length()
	if dist <= 24.0:
		_collect(_target_player)
		return

	if _magnet_active or dist <= auto_magnet_range:
		_magnet_active = true
		global_position += (to_player / dist) * magnet_speed * delta


func _animate_idle() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 5.2)
	if is_instance_valid(aura_ring):
		aura_ring.scale = Vector2.ONE * (0.94 + 0.18 * pulse)
		aura_ring.rotation += 0.015
		aura_ring.color = Color(1.0, 0.84, 0.36, 0.24 + 0.18 * pulse)
	if is_instance_valid(chest_clasp):
		chest_clasp.scale = Vector2.ONE * (0.95 + 0.14 * pulse)
	if is_instance_valid(relic_light):
		relic_light.energy = 1.05 + 0.35 * pulse


func start_magnet(target_player: Node2D) -> void:
	if _collected:
		return
	_target_player = target_player
	_magnet_active = true
	_elapsed = maxf(_elapsed, magnet_delay)


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if body.is_in_group("player"):
		_collect(body)


func _on_area_entered(area: Area2D) -> void:
	if _collected:
		return
	if area.name == "Hurtbox" and area.get_parent() and area.get_parent().is_in_group("player"):
		_collect(area.get_parent())


func _collect(player_node: Node) -> void:
	if _collected:
		return
	_collected = true

	var granted_piece: Dictionary = {}
	if player_node.has_method("grant_relic_chest_blessing"):
		granted_piece = player_node.grant_relic_chest_blessing()

	if not granted_piece.is_empty():
		print("[RelicChest] Granted Signature Blessing '%s' (Awakening: %s)" % [
			String(granted_piece.get("name", granted_piece.get("id", "unknown"))),
			GameState.awakening_progress
		])
		collected.emit("signature_piece", granted_piece)
	else:
		# Signature Set is already 3/3: full Guard restore + standard Blessing upgrade
		_restore_full_guard(player_node)
		if player_node.has_method("grant_free_level_ups"):
			player_node.grant_free_level_ups(1)
		print("[RelicChest] Signature Set 3/3 complete! Full Guard restored + Blessing Upgrade triggered.")
		collected.emit("blessing_and_guard", {"guard_restored": true, "free_levels": 1})

	_spawn_collect_burst()
	queue_free()


func _restore_full_guard(player_node: Node) -> void:
	if "max_guard" in player_node and "current_guard" in player_node:
		player_node.current_guard = float(player_node.max_guard)
		if "is_guard_broken" in player_node:
			player_node.is_guard_broken = false
		if "_guard_break_timer" in player_node:
			player_node.set("_guard_break_timer", 0.0)
		if player_node.has_signal("guard_changed"):
			player_node.guard_changed.emit(player_node.current_guard, player_node.max_guard, false)


func _spawn_collect_burst() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var ring := Line2D.new()
	ring.width = 4.0
	ring.default_color = Color(1.0, 0.88, 0.42, 0.95)
	ring.closed = true
	var pts := PackedVector2Array()
	for i in range(20):
		var a: float = TAU * float(i) / 20.0
		pts.append(Vector2.from_angle(a) * 18.0)
	ring.points = pts
	ring.global_position = global_position
	host.add_child(ring)

	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(3.6, 3.6), 0.32).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.32)
	tw.chain().tween_callback(ring.queue_free)
