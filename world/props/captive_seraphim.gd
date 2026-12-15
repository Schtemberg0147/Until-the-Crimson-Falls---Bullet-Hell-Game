class_name CaptiveSeraphim
extends Node2D

const FogTextures = preload("res://world/lighting/fog_textures.gd")
const WISP_VISUAL_PATH: String = "res://sprites/visuals/seraphim_wisp_visual.tscn"
const HOMING_BOLT_PATH: String = "res://core/projectiles/homing_bolt.tscn"

@export var fire_interval: float = 1.0
@export var detection_radius: float = 460.0
@export var damage_multiplier: float = 0.85
@export var follow_radius: float = 62.0
@export var follow_lerp_speed: float = 7.5
@export var orbit_speed: float = 0.95

var owner_player: Node2D = null

var _time: float = 0.0
var _fire_timer: float = 0.35
var _visual_root: Node2D = null
var _bolt_scene: PackedScene = null


func _ready() -> void:
	z_index = 4
	add_to_group("captive_seraphim")

	if not is_instance_valid(owner_player) and get_tree() != null:
		owner_player = get_tree().get_first_node_in_group("player") as Node2D

	_build_visual()
	if ResourceLoader.exists(HOMING_BOLT_PATH):
		_bolt_scene = load(HOMING_BOLT_PATH) as PackedScene


func _physics_process(delta: float) -> void:
	if not is_instance_valid(owner_player) and get_tree() != null:
		owner_player = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(owner_player) or owner_player.get("is_dead") == true:
		return

	_time += delta

	var companions: Array[Node] = get_tree().get_nodes_in_group("captive_seraphim")
	var total_count: int = maxi(1, companions.size())
	var slot_idx: int = maxi(0, companions.find(self))

	var angle: float = _time * orbit_speed + TAU * float(slot_idx) / float(total_count)
	var bob_y: float = sin(_time * 4.4 + float(slot_idx) * 1.7) * 6.0
	var desired_pos: Vector2 = owner_player.global_position + Vector2.from_angle(angle) * follow_radius + Vector2(0.0, bob_y)
	var weight: float = 1.0 - exp(-follow_lerp_speed * delta)
	global_position = global_position.lerp(desired_pos, weight)

	_fire_timer -= delta
	if _fire_timer <= 0.0:
		var target: Node2D = _find_nearest_enemy()
		if target != null:
			_fire_bolt(target)
			_fire_timer = fire_interval
		else:
			_fire_timer = 0.16


func _find_nearest_enemy() -> Node2D:
	if get_tree() == null:
		return null
	var best: Node2D = null
	var best_dist_sq: float = detection_radius * detection_radius
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and not node.is_queued_for_deletion() and node.get("_is_dead") != true:
			var d_sq: float = global_position.distance_squared_to(node.global_position)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best = node
	return best


func _fire_bolt(target: Node2D) -> void:
	if _bolt_scene == null:
		return
	var proj_parent: Node = get_tree().get_first_node_in_group("projectiles_container")
	if proj_parent == null:
		proj_parent = get_parent()
	if proj_parent == null:
		return

	var bolt := _bolt_scene.instantiate() as Node2D
	if bolt == null:
		return

	var base_dmg: float = 16.0
	if is_instance_valid(owner_player):
		var atk: Variant = owner_player.get("attack_damage")
		if atk is float or atk is int:
			base_dmg = float(atk)

	bolt.set("style", "wisp")
	bolt.global_position = global_position
	bolt.set("direction", (target.global_position - global_position).normalized())
	bolt.set("target_enemy", target)
	bolt.set("speed", 460.0)
	bolt.set("damage", base_dmg * damage_multiplier)
	bolt.set("owner_player", owner_player)
	proj_parent.add_child(bolt)

	if is_instance_valid(_visual_root):
		_visual_root.scale = Vector2(1.28, 1.28)
		var tw := create_tween()
		tw.tween_property(_visual_root, "scale", Vector2.ONE, 0.14)


func _build_visual() -> void:
	_visual_root = Node2D.new()
	_visual_root.name = "SeraphimVisualRoot"
	add_child(_visual_root)

	var light := PointLight2D.new()
	light.name = "SeraphimLight"
	light.texture = FogTextures.get_soft_radial_texture(256)
	light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	light.color = Color("#ffe7a6")
	light.energy = 0.58
	light.texture_scale = 1.25
	light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(light)

	var halo := Sprite2D.new()
	halo.texture = FogTextures.get_soft_radial_texture(128)
	halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	halo.material = FogTextures.get_unshaded_add_material()
	halo.scale = Vector2(0.55, 0.55)
	halo.modulate = Color(1.0, 0.90, 0.62, 0.34)
	_visual_root.add_child(halo)

	if ResourceLoader.exists(WISP_VISUAL_PATH):
		var packed := load(WISP_VISUAL_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst != null:
				inst.scale = Vector2(0.78, 0.78)
				var spr := inst.get_node_or_null("Sprite") as CanvasItem
				if spr != null:
					spr.material = FogTextures.get_unshaded_mix_material()
					spr.modulate = Color(1.0, 0.94, 0.72, 1.0)
				_visual_root.add_child(inst)
				return

	# Fallback golden seraphim geometry
	var core := Polygon2D.new()
	core.color = Color("#ffe89e")
	core.material = FogTextures.get_unshaded_mix_material()
	core.polygon = PackedVector2Array([Vector2(0, -10), Vector2(7, 0), Vector2(0, 10), Vector2(-7, 0)])
	_visual_root.add_child(core)
