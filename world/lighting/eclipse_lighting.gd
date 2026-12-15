class_name EclipseLighting
extends Node2D

const FogTextures = preload("res://world/lighting/fog_textures.gd")

const COLOR_SLATE_TEAL_START: Color = Color("#131d26")
const COLOR_SLATE_TEAL_END: Color = Color("#19222c")
const COLOR_VIOLET_DUSK_MID: Color = Color("#2a1b2b")
const COLOR_AMBER_DUSK_END: Color = Color("#301e22")
const COLOR_CRIMSON_CHARCOAL_MID: Color = Color("#241116")
const COLOR_CRIMSON_CHARCOAL_END: Color = Color("#1f0c11")
const COLOR_ECLIPSE_CRIMSON: Color = Color("#33080e")
const COLOR_DAWN_GOLD: Color = Color("#d4b483")

const ENEMY_PROJECTILE_LAYER_BIT: int = 8  # Layer 4 (1 << 3)
const ENEMY_BODY_LAYER_BIT: int = 4        # Layer 3 (1 << 2)

@export var base_vision_scale: float = 2.75
@export var vision_color: Color = Color("#f5ede0")
@export var debug_time_override: float = -1.0

var _modulate: CanvasModulate = null
var _player_ref: Node2D = null
var _vision_ring: PointLight2D = null
var _wave_spawner: Node = null

var _fallback_elapsed: float = 0.0
var _pulse_clock: float = 0.0
var _victory_dawn_active: bool = false
var _dawn_tween: Tween = null

var _persistent_vision_mult: float = 1.0
var _temp_vision_mult: float = 1.0
var _temp_vision_timer: float = 0.0
var _seraphim_vision_bonus: float = 0.0


func _ready() -> void:
	add_to_group("eclipse_lighting")
	_ensure_modulate()
	_connect_event_bus()

	var tree := get_tree()
	if tree != null:
		if not tree.node_added.is_connected(_on_tree_node_added):
			tree.node_added.connect(_on_tree_node_added)
		_attach_to_player(tree.get_first_node_in_group("player") as Node2D)
		_scan_existing_tree(tree.root)

	_update_ambient_color(_get_current_run_time(), 0.0)


func _exit_tree() -> void:
	var tree := get_tree()
	if tree != null and tree.node_added.is_connected(_on_tree_node_added):
		tree.node_added.disconnect(_on_tree_node_added)
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("run_ended") and bus.run_ended.is_connected(on_run_ended):
		bus.run_ended.disconnect(on_run_ended)


func _process(delta: float) -> void:
	_pulse_clock += delta
	_fallback_elapsed += delta

	if not is_instance_valid(_player_ref) and get_tree() != null:
		_attach_to_player(get_tree().get_first_node_in_group("player") as Node2D)

	if _temp_vision_timer > 0.0:
		_temp_vision_timer = maxf(0.0, _temp_vision_timer - delta)
		if _temp_vision_timer <= 0.0:
			_temp_vision_mult = 1.0

	_update_vision_ring(delta)

	if not _victory_dawn_active:
		_update_ambient_color(_get_current_run_time(), delta)


func set_vision_radius_multiplier(mult: float, duration: float = 0.0) -> void:
	var clamped_mult: float = maxf(0.25, mult)
	if duration > 0.0:
		_temp_vision_mult = clamped_mult
		_temp_vision_timer = duration
	else:
		_persistent_vision_mult = clamped_mult


func add_seraphim_vision_bonus(bonus: float = 0.14) -> void:
	_seraphim_vision_bonus = clampf(_seraphim_vision_bonus + maxf(0.0, bonus), 0.0, 0.85)


func get_current_vision_scale() -> float:
	var target: float = base_vision_scale * _persistent_vision_mult * _temp_vision_mult * (1.0 + _seraphim_vision_bonus)
	if _victory_dawn_active:
		target *= 1.45
	return target


func get_eclipse_color_for_time(time_sec: float) -> Color:
	var t: float = maxf(0.0, time_sec)
	if t < 360.0:
		# 00:00 - 05:59: Deep slate-teal night
		var w: float = clampf(t / 360.0, 0.0, 1.0)
		return COLOR_SLATE_TEAL_START.lerp(COLOR_SLATE_TEAL_END, w)
	elif t < 540.0:
		# 06:00 - 08:59: Bruised violet-amber dusk
		var w: float = clampf((t - 360.0) / 180.0, 0.0, 1.0)
		if w < 0.5:
			return COLOR_SLATE_TEAL_END.lerp(COLOR_VIOLET_DUSK_MID, w * 2.0)
		return COLOR_VIOLET_DUSK_MID.lerp(COLOR_AMBER_DUSK_END, (w - 0.5) * 2.0)
	elif t < 720.0:
		# 09:00 - 11:59: Darkening crimson-charcoal
		var w: float = clampf((t - 540.0) / 180.0, 0.0, 1.0)
		if w < 0.5:
			return COLOR_AMBER_DUSK_END.lerp(COLOR_CRIMSON_CHARCOAL_MID, w * 2.0)
		return COLOR_CRIMSON_CHARCOAL_MID.lerp(COLOR_CRIMSON_CHARCOAL_END, (w - 0.5) * 2.0)
	else:
		# 12:00 - 15:00+: Blood-Crimson Eclipse
		var w: float = clampf((t - 720.0) / 180.0, 0.0, 1.0)
		return COLOR_CRIMSON_CHARCOAL_END.lerp(COLOR_ECLIPSE_CRIMSON, w)


func on_run_ended(is_victory: bool) -> void:
	if not is_victory:
		return
	_victory_dawn_active = true
	if is_instance_valid(_modulate):
		if _dawn_tween != null and _dawn_tween.is_valid():
			_dawn_tween.kill()
		_dawn_tween = create_tween()
		_dawn_tween.tween_property(_modulate, "color", COLOR_DAWN_GOLD, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _ensure_modulate() -> void:
	_modulate = get_node_or_null("FogOfWarModulate") as CanvasModulate
	if _modulate == null:
		for child in get_children():
			if child is CanvasModulate:
				_modulate = child as CanvasModulate
				break
	if _modulate == null:
		_modulate = CanvasModulate.new()
		_modulate.name = "FogOfWarModulate"
		add_child(_modulate)
	_modulate.color = COLOR_SLATE_TEAL_START


func _connect_event_bus() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("run_ended"):
		if not bus.run_ended.is_connected(on_run_ended):
			bus.run_ended.connect(on_run_ended)


func _get_current_run_time() -> float:
	if debug_time_override >= 0.0:
		return debug_time_override

	if not is_instance_valid(_wave_spawner) and get_tree() != null and get_tree().current_scene != null:
		_wave_spawner = get_tree().current_scene.find_child("WaveSpawner", true, false)

	if is_instance_valid(_wave_spawner):
		var ws_time: Variant = _wave_spawner.get("elapsed_time")
		if ws_time is float or ws_time is int:
			return float(ws_time)

	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var gs_time: Variant = gs.get("run_time_sec")
		if (gs_time is float or gs_time is int) and float(gs_time) > 0.0:
			return float(gs_time)

	return _fallback_elapsed


func _update_ambient_color(run_time: float, delta: float) -> void:
	if not is_instance_valid(_modulate):
		return
	var target_col: Color = get_eclipse_color_for_time(run_time)
	if run_time >= 720.0:
		var eclipse_pulse: float = 0.5 + 0.5 * sin(_pulse_clock * 1.4)
		target_col = target_col.lerp(Color("#470812"), eclipse_pulse * 0.25)

	if delta <= 0.0:
		_modulate.color = target_col
	else:
		var weight: float = 1.0 - exp(-3.5 * delta)
		_modulate.color = _modulate.color.lerp(target_col, weight)


func _attach_to_player(player_node: Node2D) -> void:
	if not is_instance_valid(player_node):
		return
	_player_ref = player_node
	var existing := _player_ref.get_node_or_null("EclipseVisionRing") as PointLight2D
	if existing != null:
		_vision_ring = existing
		return

	var has_builtin_vision: bool = _player_ref.get_node_or_null("VisionLight") != null
	_vision_ring = PointLight2D.new()
	_vision_ring.name = "EclipseVisionRing"
	_vision_ring.texture = FogTextures.get_vision_ring_texture(512)
	_vision_ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_vision_ring.color = vision_color
	_vision_ring.energy = 0.92 if has_builtin_vision else 1.22
	_vision_ring.blend_mode = Light2D.BLEND_MODE_ADD
	_vision_ring.texture_scale = get_current_vision_scale()
	_player_ref.add_child(_vision_ring)


func _update_vision_ring(delta: float) -> void:
	if not is_instance_valid(_vision_ring):
		return
	var target_scale: float = get_current_vision_scale()
	var w: float = 1.0 - exp(-7.0 * delta)
	_vision_ring.texture_scale = lerpf(_vision_ring.texture_scale, target_scale, w)


func _scan_existing_tree(root_node: Node) -> void:
	if root_node == null:
		return
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		_enforce_unshaded_on_node(cur)
		for child in cur.get_children():
			stack.append(child)


func _on_tree_node_added(node: Node) -> void:
	if node.is_in_group("player") and node is Node2D and not is_instance_valid(_player_ref):
		call_deferred("_attach_to_player", node as Node2D)
	call_deferred("_enforce_unshaded_on_node", node)


func _enforce_unshaded_on_node(node: Node) -> void:
	if not is_instance_valid(node):
		return

	# 1. Enemy projectiles (Layer 4 = bit mask 8): ensure visuals stay readable at fog edge
	if node is CollisionObject2D and (int((node as CollisionObject2D).collision_layer) & ENEMY_PROJECTILE_LAYER_BIT) != 0:
		_apply_unshaded_to_visual_children(node)
		return

	# 2. Boss / Enemy eye glints (LeftEye, RightEye, ThirdEye, or *Eye* nodes)
	if node is Node2D and (node.is_in_group("enemies") or node.get("is_boss") == true or (node is CollisionObject2D and (int((node as CollisionObject2D).collision_layer) & ENEMY_BODY_LAYER_BIT) != 0)):
		_apply_unshaded_to_eye_nodes(node)
		return

	# 3. Direct eye glint node added later onto a boss/enemy
	if node is CanvasItem and _is_eye_glint_name(node.name):
		var parent := node.get_parent()
		if is_instance_valid(parent) and (parent.is_in_group("enemies") or parent.get("is_boss") == true or (parent is CollisionObject2D and (int((parent as CollisionObject2D).collision_layer) & ENEMY_BODY_LAYER_BIT) != 0)):
			_set_unshaded(node as CanvasItem)


func _apply_unshaded_to_visual_children(parent: Node) -> void:
	if parent is CanvasItem:
		_set_unshaded(parent as CanvasItem)
	for child in parent.get_children():
		if child is Polygon2D or child is Line2D or child is Sprite2D or child is AnimatedSprite2D:
			_set_unshaded(child as CanvasItem)


func _apply_unshaded_to_eye_nodes(enemy_node: Node) -> void:
	for child in enemy_node.find_children("*", "CanvasItem", true, false):
		if child is CanvasItem and (_is_eye_glint_name(child.name) or _is_boss_telegraph_name(child.name)):
			_set_unshaded(child as CanvasItem)


func _is_eye_glint_name(node_name: String) -> bool:
	var lower: String = node_name.to_lower()
	return lower == "lefteye" or lower == "righteye" or lower == "thirdeye" or lower.contains("eye")


func _is_boss_telegraph_name(node_name: String) -> bool:
	var lower: String = node_name.to_lower()
	return lower == "laserbeamline" or lower == "laserwarningline" or lower == "dashtelegraph"


func _set_unshaded(item: CanvasItem) -> void:
	if item.material == null:
		item.material = FogTextures.get_unshaded_mix_material()
