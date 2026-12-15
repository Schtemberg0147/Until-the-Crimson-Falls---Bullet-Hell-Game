extends CanvasLayer

@onready var title_label: Label = $Backdrop/Panel/VBox/TitleLabel
@onready var card_container: HBoxContainer = $Backdrop/Panel/VBox/CardContainer
var card_buttons: Array[Button] = []

var _player: Node = null
var _current_choices: Array = []
var _pending_opens: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for child in card_container.get_children():
		if child is Button:
			card_buttons.append(child as Button)
	# Ensure 4 card buttons exist for 4-card BlessingManager rolls
	while card_buttons.size() < 4:
		var extra := Button.new()
		extra.name = "Card%d" % (card_buttons.size() + 1)
		extra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		extra.size_flags_vertical = Control.SIZE_EXPAND_FILL
		extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card_container.add_child(extra)
		card_buttons.append(extra)
	for i in range(card_buttons.size()):
		var btn: Button = card_buttons[i]
		btn.pressed.connect(_on_card_pressed.bind(i))


func open_for_player(player_node: Node) -> void:
	if player_node == null:
		return
	if visible:
		_pending_opens += 1
		return

	var choices: Array = player_node.get_level_up_choices(4) if player_node.has_method("get_level_up_choices") else UpgradeDatabase.get_random_choices(player_node.upgrade_ranks, 4)
	if choices.is_empty():
		_pending_opens = 0
		return

	_player = player_node
	_current_choices = choices
	title_label.text = "LEVEL UP! (LV %d) — Choose a Blessing" % int(player_node.level)

	for i in range(card_buttons.size()):
		var btn: Button = card_buttons[i]
		if i < choices.size():
			var data: Dictionary = choices[i]
			var current_rank: int = int(player_node.upgrade_ranks.get(data["id"], 0))
			var next_rank: int = current_rank + 1
			var max_rank: int = int(data.get("max_rank", 1))
			var is_inf: bool = bool(data.get("is_infinite", false)) or max_rank < 0
			var slot_str: String = String(data.get("node_slot", ""))
			var rank_line: String = ("Rank %d -> %d (∞)" % [current_rank, next_rank]) if is_inf else (slot_str if not slot_str.is_empty() else ("Lv %d -> %d" % [current_rank, next_rank]))
			var delta_str: String = String(data.get("stat_delta_text", ""))
			var icon_tex: Texture2D = data.get("icon") as Texture2D
			btn.icon = icon_tex
			btn.text = "[%s] %s\n%s\n\n%s%s" % [
				String(data.get("tree_name", data.get("category", "BLESSING"))),
				rank_line,
				String(data.get("title", data.get("name", ""))),
				String(data.get("short_desc", data.get("description", ""))),
				("\n\n" + delta_str) if not delta_str.is_empty() else "",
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
