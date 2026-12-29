class_name LevelCard
extends Control
## Opens over the map: goals and best stars of a level, with a Play button.

signal play_pressed(level: int)

var _window: PaperWindow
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
	if _window != null:
		_window.queue_free()
	_window = PaperWindow.new(tr("LEVEL") % id)
	_window.closed.connect(hide)
	add_child(_window)
	var column := _window.card
	column.custom_minimum_size.x = 500
	var tag := Journey.tag_of(id)
	if tag != "normal":
		_window.add_text("TAG_" + tag, 34, Paper.theme.pieces[0 if tag == "hard" else 4])
	var level := LevelSource.load_level(id)
	_waiting_for = 0
	if level == null:
		# An endless level that is still being made. Opens again when ready.
		_window.add_text("LEVEL_SOON", 34, Paper.theme.card_text)
		_waiting_for = id
		Endless.prepare(id)
	else:
		column.add_child(StarRow.new(Save.journey.stars_of(id), 64))
		for goal: Dictionary in level.goals:
			column.add_child(GoalRow.new(goal, level))
		if level.piece_limit > 0:
			_window.add_text(tr("PIECE_LIMIT") % level.piece_limit, 34, Paper.theme.pieces[0].darkened(0.15))
		for hint: Array in [[Board.Kind.KEY, "HINT_key"], [Board.Kind.WEIGHT, "HINT_weight"],
				[Board.Kind.BOX, "HINT_box"], [Board.Kind.TAPE, "HINT_tape"], [Board.Kind.PIN, "HINT_pin"], [Board.Kind.STAR, "HINT_star"]]:
			if level.kinds.has(hint[0]):
				var text := _window.add_text(hint[1], 26, Color(Paper.theme.card_text, 0.7))
				text.custom_minimum_size.x = 480
				text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_window.add_button("CONTINUE" if has_run else "PLAY", Paper.theme.pieces[2], func() -> void: play_pressed.emit(id))
	show()

