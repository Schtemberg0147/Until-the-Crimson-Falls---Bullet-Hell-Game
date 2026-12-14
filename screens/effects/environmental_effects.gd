extends Control


@export_range(0.0, 2.0, 0.05) var glow_strength := 1.65

@onready var distant_energy: ColorRect = $DistantEnergy
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	distant_energy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_random.randomize()
	var shader_material := distant_energy.material as ShaderMaterial
	if shader_material:
		shader_material = shader_material.duplicate() as ShaderMaterial
		distant_energy.material = shader_material
		shader_material.set_shader_parameter("effect_strength", glow_strength)
		shader_material.set_shader_parameter("phase_offset", _random.randf_range(0.0, TAU))
