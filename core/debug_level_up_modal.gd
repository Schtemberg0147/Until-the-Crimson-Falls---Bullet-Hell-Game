extends CanvasLayer

@onready var title_label: Label = $Backdrop/Panel/VBox/TitleLabel
@onready var card_buttons: Array[Button] = [
	$Backdrop/Panel/VBox/CardContainer/Card1,
	$Backdrop/Panel/VBox/CardContainer/Card2,
	$Backdrop/Panel/VBox/CardContainer/Card3,
]

var _player: Node = null
var _current_choices: Array = []
var _pending_opens: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for i in range(card_buttons.size()):
		var btn: Button = card_buttons[i]
		btn.pressed.connect(_on_card_pressed.bind(i))


func open_for_player(player_node: Node) -> void:
	if player_node == null:
		return
	if visible:
		_pending_opens += 1
		return

	var choices: Array = UpgradeDatabase.get_random_choices(player_node.upgrade_ranks, 3)
	if choices.is_empty():
		_pending_opens = 0
		print("[LevelUpModal] All upgrades are already at max rank!")
		return

	_player = player_node
	_current_choices = choices
	title_label.text = "LEVEL UP! (Lv %d) — Choose an Upgrade" % int(player_node.level)

	for i in range(card_buttons.size()):
		var btn: Button = card_buttons[i]
		if i < choices.size():
			var data: Dictionary = choices[i]
			var current_rank: int = int(player_node.upgrade_ranks.get(data["id"], 0))
			var next_rank: int = current_rank + 1
			var max_rank: int = int(data["max_rank"])
			btn.text = "[%s]\n%s\nLv %d -> %d (Max %d)\n\n%s" % [
				data["category"],
				data["name"],
				current_rank,
				next_rank,
				max_rank,
				data["description"],
			]
			btn.visible = true
		else:
			btn.visible = false

	visible = true
	get_tree().paused = true


func _on_card_pressed(index: int) -> void:
	if index < 0 or index >= _current_choices.size():
		return

	var chosen: Dictionary = _current_choices[index]
	if is_instance_valid(_player) and _player.has_method("apply_upgrade"):
		_player.apply_upgrade(String(chosen["id"]))

	visible = false
	_current_choices.clear()
	if _pending_opens > 0 and is_instance_valid(_player):
		_pending_opens -= 1
		open_for_player(_player)
	else:
		get_tree().paused = false
