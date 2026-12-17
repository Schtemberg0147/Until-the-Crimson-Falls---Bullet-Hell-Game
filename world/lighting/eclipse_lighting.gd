class_name EclipseLighting
extends Node2D

const FogTextures = preload("res://world/lighting/fog_textures.gd")
const PREFS = preload("res://screens/screen_preferences.gd")
const SHROUD_SHADER_PATH: String = "res://world/shaders/fog_of_war_shroud.gdshader"

# Calibrated lit-interior CanvasModulate colors (FogShroudRect delivers deep peripheral darkness)
const COLOR_SLATE_TEAL_START: Color = Color("#3b4a5a")
const COLOR_SLATE_TEAL_END: Color = Color("#424e5e")
const COLOR_VIOLET_DUSK_MID: Color = Color("#4c354d")
const COLOR_AMBER_DUSK_END: Color = Color("#54383d")
const COLOR_CRIMSON_CHARCOAL_MID: Color = Color("#46232c")
const COLOR_CRIMSON_CHARCOAL_END: Color = Color("#3d1b22")
const COLOR_ECLIPSE_CRIMSON: Color = Color("#50141e")
const COLOR_DAWN_GOLD: Color = Color("#d4b483")

const FOG_COLOR_NIGHT: Color = Color(0.015, 0.018, 0.028, 0.90)
const FOG_COLOR_DUSK: Color = Color(0.032, 0.015, 0.024, 0.91)
const FOG_COLOR_ECLIPSE: Color = Color(0.052, 0.008, 0.014, 0.93)

const ENEMY_PROJECTILE_LAYER_BIT: int = 8  # Layer 4 (1 << 3)
const ENEMY_BODY_LAYER_BIT: int = 4        # Layer 3 (1 << 2)
const MAX_SHADER_POCKETS: int = 16
const MAX_SHADER_POCKETS_FAST: int = 4
const BASE_SHROUD_RADIUS_PER_SCALE: float = 125.0


static func _is_low_power_platform() -> bool:
	return OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

@export var base_vision_scale: float = 3.15
@export var vision_color: Color = Color("#f5ede0")
@export var debug_time_override: float = -1.0

var _modulate: CanvasModulate = null
var _player_ref: Node2D = null
var _vision_ring: PointLight2D = null
var _wave_spawner: Node = null
var _fog_shroud: ColorRect = null
var _fog_mat: ShaderMaterial = null
var _fog_sprite: Sprite2D = null
var _use_sprite_fog: bool = false
static var _cached_fog_vignette_tex: ImageTexture = null

var _fallback_elapsed: float = 0.0
var _pulse_clock: float = 0.0
var _victory_dawn_active: bool = false
var _dawn_tween: Tween = null
var _fog_opacity: float = 1.0
var _smooth_shroud_radius: float = 325.0

var _persistent_vision_mult: float = 1.0
var _temp_vision_mult: float = 1.0
var _temp_vision_timer: float = 0.0
var _seraphim_vision_bonus: float = 0.0
var _pocket_refresh_timer: float = 0.0
var _pocket_buffer: Array[Vector4] = []
var _pocket_candidates: Array[Dictionary] = []
var _last_pocket_count: int = -1


func _ready() -> void:
	add_to_group("eclipse_lighting")
	_ensure_modulate()
	_ensure_fog_shroud()
	_connect_event_bus()

	var tree := get_tree()
	if tree != null:
		if not tree.node_added.is_connected(_on_tree_node_added):
			tree.node_added.connect(_on_tree_node_added)
		_attach_to_player(tree.get_first_node_in_group("player") as Node2D)
		_scan_existing_tree(tree.root)

	_update_ambient_color(_get_current_run_time(), 0.0)
	_update_fog_shroud(0.0)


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

	if not _victory_dawn_active and (Engine.get_process_frames() & 3) == 0:
		_update_ambient_color(_get_current_run_time(), delta * 4.0)

	_update_fog_shroud(delta)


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
	if is_instance_valid(_player_ref):
		var v_boost: Variant = _player_ref.get("_vision_boost_timer")
		var k_boost: Variant = _player_ref.get("_kyle_light_timer")
		if (v_boost is float or v_boost is int) and float(v_boost) > 0.0:
			target *= 1.38
		elif (k_boost is float or k_boost is int) and float(k_boost) > 0.0:
			target *= 1.26
	if _victory_dawn_active:
		target *= 1.65
	return target


func get_active_pocket_count() -> int:
	if _fog_mat == null:
		return 0
	return int(_fog_mat.get_shader_parameter("u_pocket_count"))


func get_eclipse_color_for_time(time_sec: float) -> Color:
	var t: float = maxf(0.0, time_sec)
	if t < 360.0:
		var w: float = clampf(t / 360.0, 0.0, 1.0)
		return COLOR_SLATE_TEAL_START.lerp(COLOR_SLATE_TEAL_END, w)
	elif t < 540.0:
		var w: float = clampf((t - 360.0) / 180.0, 0.0, 1.0)
		if w < 0.5:
			return COLOR_SLATE_TEAL_END.lerp(COLOR_VIOLET_DUSK_MID, w * 2.0)
		return COLOR_VIOLET_DUSK_MID.lerp(COLOR_AMBER_DUSK_END, (w - 0.5) * 2.0)
	elif t < 720.0:
		var w: float = clampf((t - 540.0) / 180.0, 0.0, 1.0)
		if w < 0.5:
			return COLOR_AMBER_DUSK_END.lerp(COLOR_CRIMSON_CHARCOAL_MID, w * 2.0)
		return COLOR_CRIMSON_CHARCOAL_MID.lerp(COLOR_CRIMSON_CHARCOAL_END, (w - 0.5) * 2.0)
	else:
		var w: float = clampf((t - 720.0) / 180.0, 0.0, 1.0)
		return COLOR_CRIMSON_CHARCOAL_END.lerp(COLOR_ECLIPSE_CRIMSON, w)


func _get_fog_color_for_time(time_sec: float) -> Color:
	var t: float = maxf(0.0, time_sec)
	if t < 360.0:
		return FOG_COLOR_NIGHT
	elif t < 720.0:
		return FOG_COLOR_NIGHT.lerp(FOG_COLOR_DUSK, clampf((t - 360.0) / 360.0, 0.0, 1.0))
	else:
		return FOG_COLOR_DUSK.lerp(FOG_COLOR_ECLIPSE, clampf((t - 720.0) / 180.0, 0.0, 1.0))


func on_run_ended(is_victory: bool) -> void:
	if not is_victory:
		return
	_victory_dawn_active = true
	if _dawn_tween != null and _dawn_tween.is_valid():
		_dawn_tween.kill()
	_dawn_tween = create_tween().set_parallel(true)
	if is_instance_valid(_modulate):
		_dawn_tween.tween_property(_modulate, "color", COLOR_DAWN_GOLD, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_dawn_tween.tween_method(func(val: float) -> void:
		_fog_opacity = val
	, _fog_opacity, 0.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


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


func _ensure_fog_shroud() -> void:
	_use_sprite_fog = OS.has_feature("web") and PREFS.is_touch_device()
	if _use_sprite_fog:
		# Mobile browser fast path: replace full-screen procedural noise+loop shader with a single
		# cached 256x256 radial vignette Sprite2D (1 texture fetch per pixel, zero shader loops).
		_fog_sprite = get_node_or_null("FogShroudSprite") as Sprite2D
		if _fog_sprite == null:
			_fog_sprite = Sprite2D.new()
			_fog_sprite.name = "FogShroudSprite"
			_fog_sprite.z_index = 16
			_fog_sprite.z_as_relative = false
			_fog_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_fog_sprite.material = FogTextures.get_unshaded_mix_material()
			_fog_sprite.texture = _get_fog_vignette_texture()
			add_child(_fog_sprite)
		_smooth_shroud_radius = get_current_vision_scale() * BASE_SHROUD_RADIUS_PER_SCALE
		return

	_fog_shroud = get_node_or_null("FogShroudRect") as ColorRect
	if _fog_shroud == null:
		_fog_shroud = ColorRect.new()
		_fog_shroud.name = "FogShroudRect"
		_fog_shroud.z_index = 16
		_fog_shroud.z_as_relative = false
		_fog_shroud.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fog_shroud.color = Color.WHITE
		add_child(_fog_shroud)

	if ResourceLoader.exists(SHROUD_SHADER_PATH):
		var sh := load(SHROUD_SHADER_PATH) as Shader
		if sh != null:
			_fog_mat = ShaderMaterial.new()
			_fog_mat.shader = sh
			_fog_mat.set_shader_parameter("u_fast_mode", _is_low_power_platform())
			_fog_shroud.material = _fog_mat
			_smooth_shroud_radius = get_current_vision_scale() * BASE_SHROUD_RADIUS_PER_SCALE


static func _get_fog_vignette_texture() -> ImageTexture:
	if _cached_fog_vignette_tex != null:
		return _cached_fog_vignette_tex
	var sz: int = 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			# Clear spotlight in center (r < 0.24), smooth mist transition to opaque outer shroud (r >= 0.58)
			var t1: float = clampf((r - 0.22) / 0.18, 0.0, 1.0)
			var near_mist: float = t1 * t1 * (3.0 - 2.0 * t1) * 0.42
			var t2: float = clampf((r - 0.36) / 0.24, 0.0, 1.0)
			var far_shroud: float = t2 * t2 * (3.0 - 2.0 * t2) * 0.58
			var alpha: float = clampf(near_mist + far_shroud, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_cached_fog_vignette_tex = ImageTexture.create_from_image(img)
	return _cached_fog_vignette_tex


func _update_fog_shroud(delta: float) -> void:
	if _use_sprite_fog:
		if not is_instance_valid(_fog_sprite):
			return
		var player_pos := _player_ref.global_position if is_instance_valid(_player_ref) else Vector2.ZERO
		var target_radius := get_current_vision_scale() * BASE_SHROUD_RADIUS_PER_SCALE
		if delta > 0.0:
			var w := 1.0 - exp(-7.0 * delta)
			_smooth_shroud_radius = lerpf(_smooth_shroud_radius, target_radius, w)
		else:
			_smooth_shroud_radius = target_radius
		_fog_sprite.global_position = player_pos
		# Texture inner radius 0.28 maps to _smooth_shroud_radius -> scale sprite to cover full viewport + outer shroud
		var sprite_span: float = maxf(_smooth_shroud_radius * 7.2, 2600.0)
		var sc: float = sprite_span / 256.0
		_fog_sprite.scale = Vector2(sc, sc)
		var fc := _get_fog_color_for_time(_get_current_run_time())
		_fog_sprite.modulate = Color(fc.r, fc.g, fc.b, fc.a * clampf(_fog_opacity, 0.0, 1.0))
		return

	if not is_instance_valid(_fog_shroud) or _fog_mat == null:
		return

	var center := Vector2.ZERO
	var world_size := Vector2(1600.0, 1000.0)
	var vp := get_viewport()
	if vp != null:
		var vis_size := vp.get_visible_rect().size
		if vis_size.x > 0.0 and vis_size.y > 0.0:
			world_size = vis_size + Vector2(360.0, 360.0)
		var cam := vp.get_camera_2d()
		if is_instance_valid(cam):
			var z := cam.zoom
			if z.x > 0.01 and z.y > 0.01:
				world_size = vis_size / z + Vector2(360.0, 360.0)
			center = cam.get_screen_center_position()
		elif is_instance_valid(_player_ref):
			center = _player_ref.global_position
	elif is_instance_valid(_player_ref):
		center = _player_ref.global_position

	var origin := center - world_size * 0.5
	_fog_shroud.global_position = origin
	_fog_shroud.size = world_size

	var player_pos := _player_ref.global_position if is_instance_valid(_player_ref) else center
	var target_radius := get_current_vision_scale() * BASE_SHROUD_RADIUS_PER_SCALE
	if delta > 0.0:
		var w := 1.0 - exp(-7.0 * delta)
		_smooth_shroud_radius = lerpf(_smooth_shroud_radius, target_radius, w)
	else:
		_smooth_shroud_radius = target_radius

	_fog_mat.set_shader_parameter("u_rect_origin", origin)
	_fog_mat.set_shader_parameter("u_rect_size", world_size)
	_fog_mat.set_shader_parameter("u_player_pos", player_pos)
	_fog_mat.set_shader_parameter("u_vision_radius", _smooth_shroud_radius)
	_fog_mat.set_shader_parameter("u_time", _pulse_clock)
	_fog_mat.set_shader_parameter("u_fog_color", _get_fog_color_for_time(_get_current_run_time()))
	_fog_mat.set_shader_parameter("u_fog_opacity", _fog_opacity)

	_pocket_refresh_timer -= delta
	if _pocket_refresh_timer <= 0.0 or _last_pocket_count < 0:
		_pocket_refresh_timer = 0.20
		var pocket_count: int = _collect_light_pockets_into_buffer(player_pos)
		_fog_mat.set_shader_parameter("u_pocket_count", pocket_count)
		if pocket_count > 0:
			_fog_mat.set_shader_parameter("u_pockets", _pocket_buffer)
		_last_pocket_count = pocket_count


func _collect_light_pockets_into_buffer(ref_pos: Vector2) -> int:
	var tree := get_tree()
	if tree == null:
		return 0

	_pocket_candidates.clear()

	for node in tree.get_nodes_in_group("sanctum_crystals"):
		if node is Node2D and is_instance_valid(node) and node.get("is_shattered") != true:
			var p: Vector2 = (node as Node2D).global_position + Vector2(0.0, -18.0)
			_pocket_candidates.append({"dist_sq": ref_pos.distance_squared_to(p), "vec": Vector4(p.x, p.y, 175.0, 0.92)})

	for node in tree.get_nodes_in_group("seraphim_pods"):
		if node is Node2D and is_instance_valid(node) and node.get("is_freed") != true:
			var p: Vector2 = (node as Node2D).global_position + Vector2(0.0, -22.0)
			_pocket_candidates.append({"dist_sq": ref_pos.distance_squared_to(p), "vec": Vector4(p.x, p.y, 180.0, 0.94)})

	for node in tree.get_nodes_in_group("healing_crystals"):
		if node is Node2D and is_instance_valid(node) and node.get("is_shattered") != true:
			var p: Vector2 = (node as Node2D).global_position + Vector2(0.0, -20.0)
			_pocket_candidates.append({"dist_sq": ref_pos.distance_squared_to(p), "vec": Vector4(p.x, p.y, 145.0, 0.86)})

	for node in tree.get_nodes_in_group("captive_seraphim"):
		if node is Node2D and is_instance_valid(node):
			var p: Vector2 = (node as Node2D).global_position
			_pocket_candidates.append({"dist_sq": ref_pos.distance_squared_to(p), "vec": Vector4(p.x, p.y, 120.0, 0.75)})

	var max_pockets: int = MAX_SHADER_POCKETS_FAST if _is_low_power_platform() else MAX_SHADER_POCKETS
	if _pocket_candidates.size() > max_pockets:
		_pocket_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["dist_sq"]) < float(b["dist_sq"])
		)

	if _pocket_buffer.size() < MAX_SHADER_POCKETS:
		_pocket_buffer.resize(MAX_SHADER_POCKETS)
	var count: int = mini(max_pockets, _pocket_candidates.size())
	for i in range(count):
		_pocket_buffer[i] = _pocket_candidates[i]["vec"] as Vector4
	for i in range(count, MAX_SHADER_POCKETS):
		_pocket_buffer[i] = Vector4.ZERO
	return count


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
		target_col = target_col.lerp(Color("#52121d"), eclipse_pulse * 0.25)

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

	var builtin_vision := _player_ref.get_node_or_null("VisionLight") as PointLight2D
	if _is_low_power_platform() and builtin_vision != null:
		# Reuse the player's built-in VisionLight on Web/mobile to avoid a redundant full-screen light pass.
		_vision_ring = builtin_vision
		_vision_ring.energy = maxf(_vision_ring.energy, 1.05)
		_vision_ring.texture_scale = get_current_vision_scale()
		return

	var has_builtin_vision: bool = builtin_vision != null
	_vision_ring = PointLight2D.new()
	_vision_ring.name = "EclipseVisionRing"
	_vision_ring.texture = FogTextures.get_vision_ring_texture(512)
	_vision_ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_vision_ring.color = vision_color
	_vision_ring.energy = 0.72 if has_builtin_vision else 1.08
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
	if node is Projectile or node is EnemyBase:
		call_deferred("_enforce_unshaded_on_node", node)
		return
	if node is CanvasItem and (_is_eye_glint_name(node.name) or _is_boss_telegraph_name(node.name)):
		call_deferred("_enforce_unshaded_on_node", node)
		return
	if node.is_in_group("player") and node is Node2D and not is_instance_valid(_player_ref):
		call_deferred("_attach_to_player", node as Node2D)


func _enforce_unshaded_on_node(node: Node) -> void:
	if not is_instance_valid(node):
		return

	# 1. Enemy projectiles (Layer 4 = bit mask 8): pierce fog cleanly above shroud (z=20)
	if node is CollisionObject2D and (int((node as CollisionObject2D).collision_layer) & ENEMY_PROJECTILE_LAYER_BIT) != 0:
		_apply_unshaded_to_visual_children(node, 20)
		return

	# 2. Boss / Enemy eye glints & telegraphs
	if node is Node2D and (node.is_in_group("enemies") or node.get("is_boss") == true or (node is CollisionObject2D and (int((node as CollisionObject2D).collision_layer) & ENEMY_BODY_LAYER_BIT) != 0)):
		_apply_unshaded_to_eye_nodes(node)
		return

	# 3. Direct eye glint node added later onto a boss/enemy
	if node is CanvasItem and _is_eye_glint_name(node.name):
		var parent := node.get_parent()
		if is_instance_valid(parent) and (parent.is_in_group("enemies") or parent.get("is_boss") == true or (parent is CollisionObject2D and (int((parent as CollisionObject2D).collision_layer) & ENEMY_BODY_LAYER_BIT) != 0)):
			_set_unshaded(node as CanvasItem, 20)


func _apply_unshaded_to_visual_children(parent: Node, target_z: int = 20) -> void:
	if parent is CanvasItem:
		_set_unshaded(parent as CanvasItem, target_z)
	for child in parent.get_children():
		if child is Polygon2D or child is Line2D or child is Sprite2D or child is AnimatedSprite2D:
			_set_unshaded(child as CanvasItem, target_z)


func _apply_unshaded_to_eye_nodes(enemy_node: Node) -> void:
	for child in enemy_node.get_children():
		if child is CanvasItem and (_is_eye_glint_name(child.name) or _is_boss_telegraph_name(child.name)):
			_set_unshaded(child as CanvasItem, 20)
		elif child.name == "EyesPivot":
			for eye_child in child.get_children():
				if eye_child is CanvasItem and (_is_eye_glint_name(eye_child.name) or _is_boss_telegraph_name(eye_child.name)):
					_set_unshaded(eye_child as CanvasItem, 20)


func _is_eye_glint_name(node_name: String) -> bool:
	var lower: String = node_name.to_lower()
	return lower == "lefteye" or lower == "righteye" or lower == "thirdeye" or lower.contains("eye")


func _is_boss_telegraph_name(node_name: String) -> bool:
	var lower: String = node_name.to_lower()
	return lower == "laserbeamline" or lower == "laserwarningline" or lower == "dashtelegraph"


func _set_unshaded(item: CanvasItem, target_z: int = -1) -> void:
	if item.material == null:
		item.material = FogTextures.get_unshaded_mix_material()
	if target_z >= 0:
		item.z_as_relative = false
		item.z_index = target_z
