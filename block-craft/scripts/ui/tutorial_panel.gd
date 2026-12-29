class_name TutorialPanel
extends Control
## One card for each new thing, the first time the player meets it.

## Order matters: a level with several new things shows them in this order.
const KINDS := {
	"pin": Board.Kind.PIN, "star": Board.Kind.STAR, "tape": Board.Kind.TAPE,
	"box": Board.Kind.BOX, "weight": Board.Kind.WEIGHT, "key": Board.Kind.KEY,
}

var _waiting: Array[String] = []
var _window: PaperWindow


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
	if _window != null:
		_window.queue_free()
		_window = null
	visible = not _waiting.is_empty()
	if not visible:
		return
	var topic: String = _waiting.pop_front()
	Save.seen.append(topic)
	Save.write()
	_window = PaperWindow.new("LEARN_" + topic)
	_window.closed.connect(_show_next)
	add_child(_window)
	_window.card.add_child(DemoView.new(topic))
	var text := _window.add_text("HINT_" + topic, 32)
	text.custom_minimum_size.x = 520
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_window.add_button("GOT_IT", Paper.theme.pieces[2], _show_next)
