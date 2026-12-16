extends RefCounted

const THEME = preload("res://screens/theme/gothic_theme.tres")
const DISPLAY = preload("res://screens/assets/fonts/display_serif.ttf")
const GOLD := Color("#c8ab72")
const INK := Color("#eee9df")
const MUTED := Color("#b5ada0")
static var select_endless := false
static var return_to_endless := false
static var open_loadout_on_menu := false

static func label(value: String, size: int = 18, title: bool = false) -> Label:
	var node := Label.new()
	node.text = value
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", GOLD if title else INK)
	if title:
		node.add_theme_font_override("font", DISPLAY)
	return node


static func button(value: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = value
	node.pressed.connect(func() -> void:
		var audio := node.get_tree().get_first_node_in_group("screen_audio")
		if audio:
			audio.cue()
	)
	node.pressed.connect(action)
	bind_hover(node)
	return node


static func bind_hover(button_node: BaseButton) -> void:
	button_node.mouse_entered.connect(func() -> void:
		if not button_node.disabled and button_node.focus_mode != Control.FOCUS_NONE:
			button_node.grab_focus()
	)
	button_node.mouse_exited.connect(func() -> void:
		if button_node.has_focus():
			button_node.release_focus()
	)


static func frame(parent: Node, bounds: Rect2, dim: bool = true) -> VBoxContainer:
	var root := ColorRect.new()
	root.name = "backdrop"
	root.color = Color(0.025, 0.026, 0.031, 0.82 if dim else 1.0)
	root.theme = THEME
	parent.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	root.add_child(panel)
	panel.anchor_left = bounds.position.x
	panel.anchor_top = bounds.position.y
	panel.anchor_right = bounds.end.x
	panel.anchor_bottom = bounds.end.y
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	panel.add_child(content)
	return content


static func row(parent: Container) -> HBoxContainer:
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation", 12)
	parent.add_child(container)
	return container


static func expand(node: Control) -> void:
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL


static func switch_scene(tree: SceneTree, path: String) -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	tree.change_scene_to_file(path)
