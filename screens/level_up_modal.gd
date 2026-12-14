extends CanvasLayer

## Flip this to true in the Inspector once your custom Level-Up Modal is ready.
## While false, GameArena uses DebugLevelUpModal.
@export var use_custom_modal: bool = false

@onready var title_label: Label = $Backdrop/Panel/VBox/TitleLabel
@onready var card_buttons: Array[Button] = [
	$Backdrop/Panel/VBox/CardContainer/Card1,
	$Backdrop/Panel/VBox/CardContainer/Card2,
	$Backdrop/Panel/VBox/CardContainer/Card3,
]

var _choices: Array = []
var _on_selected: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for i in range(card_buttons.size()):
		card_buttons[i].pressed.connect(_on_card_pressed.bind(i))


func show_choices(choices: Array, on_selected: Callable) -> void:
	if choices.is_empty():
		return

	_choices = choices
	_on_selected = on_selected
	title_label.text = "LEVEL UP — Choose an Upgrade"

	for i in range(card_buttons.size()):
		var btn: Button = card_buttons[i]
		if i < choices.size():
			var data: Dictionary = choices[i]
			var cur_rank: int = int(data.get("current_rank", 0))
			var max_rank: int = int(data.get("max_rank", 1))
			btn.text = "[%s]\n%s\nLv %d -> %d (Max %d)\n\n%s" % [
				data.get("category", ""),
				data.get("name", ""),
				cur_rank,
				cur_rank + 1,
				max_rank,
				data.get("description", ""),
			]
			btn.visible = true
		else:
			btn.visible = false

	visible = true
	get_tree().paused = true


func _on_card_pressed(index: int) -> void:
	if index < 0 or index >= _choices.size():
		return
	var chosen_id: String = String(_choices[index].get("id", ""))
	var callback: Callable = _on_selected

	visible = false
	_choices.clear()
	_on_selected = Callable()
	get_tree().paused = false

	if callback.is_valid():
		callback.call(chosen_id)
