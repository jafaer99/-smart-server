class_name LevelCard
extends Control
## Opens over the map: goals and best stars of a level, with a Play button.

signal play_pressed(level: int)

var _shade: Control
## The endless level this card waits for, or 0.
var _waiting_for: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	Endless.level_ready.connect(func(id: int) -> void:
		if visible and id == _waiting_for:
			open(id, false))


func open(id: int, has_run: bool) -> void:
	if _shade != null:
		_shade.queue_free()
	var made := UiKit.overlay(true)
	_shade = made[0]
	var column: VBoxContainer = made[1]
	add_child(_shade)
	_shade.show()
	_add_label(column, tr("LEVEL") % id, 56, Paper.theme.card_text)
	var tag := Journey.tag_of(id)
	if tag != "normal":
		_add_label(column, "TAG_" + tag, 34, Paper.theme.pieces[0 if tag == "hard" else 4])
	var level := LevelSource.load_level(id)
	_waiting_for = 0
	if level == null:
		# An endless level that is still being made. Opens again when ready.
		_add_label(column, "LEVEL_SOON", 34, Paper.theme.card_text)
		_waiting_for = id
		Endless.prepare(id)
	else:
		column.add_child(StarRow.new(Save.journey.stars_of(id), 64))
		for goal: Dictionary in level.goals:
			column.add_child(GoalRow.new(goal, level))
		if level.piece_limit > 0:
			_add_label(column, tr("PIECE_LIMIT") % level.piece_limit, 34, Paper.theme.pieces[0].darkened(0.15))
		for hint: Array in [[Board.Kind.KEY, "HINT_key"], [Board.Kind.WEIGHT, "HINT_weight"],
				[Board.Kind.BOX, "HINT_box"], [Board.Kind.TAPE, "HINT_tape"], [Board.Kind.PIN, "HINT_pin"], [Board.Kind.STAR, "HINT_star"]]:
			if level.kinds.has(hint[0]):
				var text := _add_label(column, hint[1], 26, Color(Paper.theme.card_text, 0.7))
				text.custom_minimum_size.x = 480
				text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var play := UiKit.button("CONTINUE" if has_run else "PLAY", Paper.theme.pieces[2], 44)
		play.custom_minimum_size = Vector2(480, 108)
		play.pressed.connect(func() -> void: play_pressed.emit(id))
		column.add_child(play)
	var close := UiKit.button("CLOSE", Paper.theme.pieces[3], 34)
	close.custom_minimum_size = Vector2(480, 84)
	close.pressed.connect(hide)
	column.add_child(close)
	show()


func _add_label(column: VBoxContainer, text: String, font_size: int, color: Color) -> Label:
	var result := UiKit.label(text, font_size, color)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(result)
	return result
