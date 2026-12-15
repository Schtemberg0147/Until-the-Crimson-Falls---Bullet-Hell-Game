extends SceneTree
## Checks Frey's derived strips registered and line up with the attacks they stand in for.
## Run: godot --headless --script sprites/visuals/check_frey_motion.gd

var _visual: Node


func _initialize() -> void:
	_visual = load("res://sprites/visuals/adult_mc_visual.tscn").instantiate()
	root.add_child(_visual)


## _ready and @onready only run once the tree ticks, so check on the first frame, not in _initialize.
func _process(_delta: float) -> bool:
	var frames: SpriteFrames = _visual.get_node("Sprite").sprite_frames
	var missing: Array = []
	var sync: GDScript = load("res://sprites/visuals/directional_sprite_sync.gd")
	for dir in ["n", "ne", "e", "se", "s", "sw", "w", "nw"]:
		if not frames.has_animation("dash_" + dir):
			missing.append("dash_" + dir)
		# A charge sheet must hold every wind-up pose the controller can ask for, times the
		# stride phases; if gen_motion.py and STRIKE_FRAME disagree, it is short and clips.
		for pose in sync.CHARGE_POSES:
			var sheet: String = "%s_charge_%s" % [pose, dir]
			var want: int = sync.STRIKE_FRAME[pose] * sync.CHARGE_PHASES
			if not frames.has_animation(sheet):
				missing.append(sheet)
			elif frames.get_frame_count(sheet) != want:
				missing.append("%s has %d frames, want %d" % [sheet, frames.get_frame_count(sheet), want])
		for attack in ["sword1", "sword2", "sword3", "bow1", "bow2", "bow3"]:
			var strip: String = "%s_move_%s" % [attack, dir]
			if not frames.has_animation(strip):
				missing.append(strip)
			elif frames.get_frame_count(strip) != frames.get_frame_count("%s_%s" % [attack, dir]):
				missing.append(strip + " frame-count mismatch")
	if missing.is_empty():
		print("OK: %d animations, dash is %d frames" % [frames.get_animation_names().size(), frames.get_frame_count("dash_e")])
	else:
		printerr("%d problems: %s" % [missing.size(), missing])
	return true
