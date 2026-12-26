class_name TutorialPanel
extends Control
## One card for each new thing, the first time the player meets it.

## Order matters: a level with several new things shows them in this order.
const KINDS := {
	"pin": Board.Kind.PIN, "star": Board.Kind.STAR, "tape": Board.Kind.TAPE,
	"box": Board.Kind.BOX, "weight": Board.Kind.WEIGHT, "key": Board.Kind.KEY,
}

var _waiting: Array[String] = []
var _shade: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2
	hide()


## Everything in this level that the player has not seen yet. Pass null for
## Classic.
static func topics_for(level: Level) -> Array[String]:
	var result: Array[String] = ["helpers"]
	if level == null:
		return result
	for topic: String in KINDS:
		if level.kinds.has(KINDS[topic]):
			result.append(topic)
	if level.piece_limit > 0:
		result.append("limit")
	for goal: Dictionary in level.goals:
		if goal["type"] == "chain":
			result.append("chain")
	return result


func show_new(level: Level) -> void:
	_waiting.clear()
	for topic: String in topics_for(level):
		if not Save.seen.has(topic):
			_waiting.append(topic)
	_show_next()


func _show_next() -> void:
	if _shade != null:
		_shade.queue_free()
		_shade = null
	visible = not _waiting.is_empty()
	if not visible:
		return
	var topic: String = _waiting.pop_front()
	Save.seen.append(topic)
	Save.write()
	var made := UiKit.overlay(true)
	_shade = made[0]
	add_child(_shade)
	_shade.show()
	var column: VBoxContainer = made[1]
	_add_label(column, "LEARN_" + topic, 48, Paper.theme.card_text)
	column.add_child(DemoView.new(topic))
	var text := _add_label(column, "HINT_" + topic, 32, Paper.theme.card_text)
	text.custom_minimum_size.x = 520
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ok := UiKit.button("GOT_IT", Paper.theme.pieces[2], 42)
	ok.custom_minimum_size = Vector2(520, 104)
	ok.pressed.connect(_show_next)
	column.add_child(ok)


func _add_label(column: VBoxContainer, text: String, font_size: int, color: Color) -> Label:
	var result := UiKit.label(text, font_size, color)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(result)
	return result
