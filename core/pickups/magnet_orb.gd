class_name MagnetOrb
extends Area2D

signal vacuum_triggered(shards_swept: int)

@export var pull_speed: float = 420.0

@onready var halo_ring: Polygon2D = $HaloRing
@onready var orb_core: Polygon2D = $OrbCore
@onready var orb_light: PointLight2D = $OrbLight

var _elapsed: float = 0.0
var _collected: bool = false
var _magnet_target: Node2D = null


func _ready() -> void:
	add_to_group("magnet_orbs")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_setup_light()
	scale = Vector2(0.3, 0.3)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _setup_light() -> void:
	if not is_instance_valid(orb_light) or orb_light.texture != null:
		return
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.92, 0.84, 1.0, 1.0),
		Color(0.98, 0.82, 0.38, 0.45),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 96
	tex.height = 96
	orb_light.texture = tex


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 6.0)
	if is_instance_valid(halo_ring):
		halo_ring.rotation += delta * 2.2
		halo_ring.scale = Vector2.ONE * (0.92 + 0.2 * pulse)
	if is_instance_valid(orb_core):
		orb_core.scale = Vector2.ONE * (0.94 + 0.12 * pulse)

	if is_instance_valid(_magnet_target):
		var to_p: Vector2 = _magnet_target.global_position - global_position
		var d: float = to_p.length()
		if d <= 22.0:
			_collect(_magnet_target)
			return
		global_position += (to_p / d) * pull_speed * delta


func start_magnet(target_player: Node2D) -> void:
	if _collected:
		return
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

	var swept: int = PickupManager.trigger_global_vacuum(player_node as Node2D)
	vacuum_triggered.emit(swept)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play"):
		audio.play("sfx_pickup_magnet", 1.0, 1.0)

	_spawn_vacuum_wave(player_node as Node2D)
	print("[MagnetOrb] Veil Magnet activated! Sweeping %d XP shards across the arena." % swept)
	queue_free()


func _spawn_vacuum_wave(target: Node2D) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var ring := Line2D.new()
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	ring.material = mat
	ring.z_index = 9
	ring.closed = true
	ring.width = 4.0
	ring.default_color = Color(0.88, 0.78, 1.0, 0.92)
	var pts := PackedVector2Array()
	for i in range(24):
		pts.append(Vector2.from_angle(TAU * float(i) / 24.0) * 26.0)
	ring.points = pts
	ring.global_position = target.global_position if is_instance_valid(target) else global_position
	host.add_child(ring)

	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(12.0, 12.0), 0.36).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.36)
	tw.chain().tween_callback(ring.queue_free)
