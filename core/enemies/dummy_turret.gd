extends CharacterBody2D

@export var max_hp: float = 100.0
@export var fire_interval: float = 1.2
@export var projectile_scene: PackedScene = preload("res://core/projectiles/projectile.tscn")
@export var target_path: NodePath

@onready var body_visual: Polygon2D = $BodyVisual
@onready var barrel_pivot: Node2D = $BarrelPivot
@onready var hp_label: Label = $HpLabel
@onready var fire_timer: Timer = $FireTimer

var current_hp: float = 100.0
var _target: Node2D
var _default_color: Color
var _flash_tween: Tween


func _ready() -> void:
	current_hp = max_hp
	_default_color = body_visual.color
	_update_hp_label()

	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node2D
	if _target == null:
		_target = get_parent().get_node_or_null("Player") as Node2D

	fire_timer.wait_time = fire_interval
	fire_timer.timeout.connect(_on_fire_timer_timeout)
	fire_timer.start()


func _physics_process(_delta: float) -> void:
	if is_instance_valid(_target):
		barrel_pivot.rotation = (_target.global_position - global_position).angle()


func _on_fire_timer_timeout() -> void:
	if not is_instance_valid(_target) or projectile_scene == null:
		return

	var aim_dir: Vector2 = (_target.global_position - global_position).normalized()
	var proj := projectile_scene.instantiate() as Projectile
	if proj == null:
		return

	proj.global_position = global_position + aim_dir * 28.0
	proj.direction = aim_dir
	get_parent().add_child(proj)


func take_damage(amount: float) -> void:
	current_hp = maxf(0.0, current_hp - amount)
	print("[DummyTurret] Took %.1f damage! HP: %.1f / %.1f" % [amount, current_hp, max_hp])
	_update_hp_label()
	_flash_damage()

	if current_hp <= 0.0:
		print("[DummyTurret] Destroyed!")
		queue_free()


func _update_hp_label() -> void:
	if is_instance_valid(hp_label):
		hp_label.text = "HP: %d/%d" % [ceili(current_hp), ceili(max_hp)]


func _flash_damage() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	body_visual.color = Color(1.0, 1.0, 1.0, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(body_visual, "color", _default_color, 0.12)
