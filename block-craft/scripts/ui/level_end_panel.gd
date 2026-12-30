class_name LevelEndPanel
extends Control
## Shown when a Journey level ends: stars after a win, help after a fail.

signal next_pressed
signal retry_pressed
signal help_pressed
signal map_pressed
signal double_pressed

var _window: PaperWindow
var _double: Button
var _coins: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


## chest: the booster won at the end of a world, or "".
func open_won(level: int, stars: int, pieces_used: int, buttons: int = 0, chest: String = "") -> void:
	_start("LEVEL_DONE", level)
	var row := StarRow.new(0, 130)
	_window.card.add_child(row)
	_window.add_text(tr("PIECES_USED") % pieces_used, 32)
	if not chest.is_empty():
		_window.add_text(tr("WORLD_CHEST") % tr("HELPER_" + chest), 32)
	# One line for both, or the window gets too tall for short phones.
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 24)
	_window.card.add_child(line)
	if buttons > 0:
		var reward := UiKit.coins("+%d" % buttons, 48)
		_coins = reward.get_child(1)
		line.add_child(reward)
		_double = _add_button("DOUBLE_REWARD", 1, double_pressed, "ad")
	_window.add_share(func() -> String: return tr("SHARE_LEVEL") % [level, stars], line)
	_add_button("NEXT_LEVEL", 2, next_pressed)
	var pair := _window.add_row()
	if stars < 3:
		_add_button("RETRY", 5, retry_pressed, "rotate", pair)
	_add_button("MAP", 3, map_pressed, "home", pair)
	row.pop_in(stars)


func open_failed(level: int, can_help: bool, out_of_pieces: bool) -> void:
	_start("OUT_OF_PIECES" if out_of_pieces else "NO_MORE_MOVES", level)
	_window.card.add_child(StarRow.new(0, 110))
	if can_help:
		_add_button("HELP_PIECES", 1, help_pressed, "ad")
	var pair := _window.add_row()
	_add_button("RETRY", 2, retry_pressed, "rotate", pair)
	_add_button("MAP", 3, map_pressed, "home", pair)


## The reward was doubled: shows the new number and hides the button.
func show_doubled(buttons: int) -> void:
	_coins.text = "+%d" % buttons
	_double.hide()


func _start(title: String, level: int) -> void:
	if _window != null:
		_window.queue_free()
	_window = PaperWindow.new(title)
	_window.closed.connect(map_pressed.emit)
	add_child(_window)
	_window.add_text(tr("LEVEL") % level, 40)
	show()


func _add_button(text: String, color: int, pressed: Signal, icon: String = "", row: Container = null) -> Button:
	return _window.add_button(text, Paper.theme.pieces[color], func() -> void: pressed.emit(), icon, row)
