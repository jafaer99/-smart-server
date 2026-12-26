class_name LevelEndPanel
extends Control
## Shown when a Journey level ends: stars after a win, help after a fail.

signal next_pressed
signal retry_pressed
signal help_pressed
signal map_pressed

var _shade: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func open_won(level: int, stars: int, pieces_used: int) -> void:
	var column := _start("LEVEL_DONE", level)
	var row := StarRow.new(0, 130)
	column.add_child(row)
	_add_label(column, tr("PIECES_USED") % pieces_used, 32)
	_add_button(column, "NEXT_LEVEL", 2, next_pressed)
	if stars < 3:
		_add_button(column, "RETRY", 1, retry_pressed)
	_add_button(column, "MAP", 3, map_pressed)
	row.pop_in(stars)


func open_failed(level: int, can_help: bool, out_of_pieces: bool) -> void:
	var column := _start("OUT_OF_PIECES" if out_of_pieces else "NO_MORE_MOVES", level)
	if can_help:
		_add_button(column, "HELP_PIECES", 1, help_pressed)
	_add_button(column, "RETRY", 2, retry_pressed)
	_add_button(column, "MAP", 3, map_pressed)


func _start(title: String, level: int) -> VBoxContainer:
	if _shade != null:
		_shade.queue_free()
	var made := UiKit.overlay(true)
	_shade = made[0]
	add_child(_shade)
	_shade.show()
	_add_label(made[1], tr("LEVEL") % level, 32)
	_add_label(made[1], title, 54)
	show()
	return made[1]


func _add_label(column: VBoxContainer, text: String, font_size: int) -> void:
	var result := UiKit.label(text, font_size, Paper.theme.card_text)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(result)


func _add_button(column: VBoxContainer, text: String, color: int, pressed: Signal) -> void:
	var result := UiKit.button(text, Paper.theme.pieces[color], 38)
	result.custom_minimum_size = Vector2(500, 100)
	result.pressed.connect(func() -> void: pressed.emit())
	column.add_child(result)
