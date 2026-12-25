extends Control
## Milestone 1 screen: an 8x8 board and one draggable piece.
## A new sample piece appears after each drop. Line clearing comes in Milestone 2.

const MARGIN := 28.0
const TOP_SPACE := 190.0
const TRAY_CELL_RATIO := 0.62
## The held piece floats this many cells above the finger.
const LIFT_CELLS := 1.5
const PICK_UP_TIME := 0.09
const RETURN_TIME := 0.2
const NO_FINGER := -1

## Temporary sample shapes. The full data-driven list comes in Milestone 4.
const SAMPLES: Array = [
	["X.", "X.", "XX"], ["XX", "XX"], ["XXX"], ["XXX", ".X."],
	["XX", "X."], ["XXX", "XXX", "XXX"], ["X"], [".XX", "XX."],
]

var board := Board.new()

var _board_view: BoardView
var _piece_view: PieceView
var _reset_button: Button
var _tray_rect: Rect2
var _sample_index: int = 0

var _finger: int = NO_FINGER
var _finger_pos: Vector2
var _pick_up_pos: Vector2
## 0 = still in the tray, 1 = fully lifted above the finger.
var _lift: float = 0.0
var _tween: Tween


func _ready() -> void:
	_board_view = BoardView.new()
	_board_view.board = board
	_board_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board_view)

	_reset_button = Button.new()
	_reset_button.text = "Reset"
	_reset_button.add_theme_font_size_override("font_size", 34)
	_reset_button.pressed.connect(_on_reset_pressed)
	add_child(_reset_button)

	_piece_view = PieceView.new()
	add_child(_piece_view)

	_deal_sample()
	resized.connect(_layout)
	_layout()


func _notification(what: int) -> void:
	# A call or the home button can swallow the "finger up" event.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _finger != NO_FINGER:
			_cancel_drag()


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			if _finger == NO_FINGER and _tray_rect.has_point(touch.position):
				_start_drag(touch.index, touch.position)
		elif touch.index == _finger:
			_finger_pos = touch.position
			if touch.canceled:
				_cancel_drag()
			else:
				_drop()
		return
	var drag := event as InputEventScreenDrag
	if drag != null and drag.index == _finger:
		_finger_pos = drag.position
		_update_drag()


func _layout() -> void:
	if _finger != NO_FINGER:
		_cancel_drag()
	var safe := _safe_rect()
	var tray_min := 300.0
	var cell := floorf(minf(
		(safe.size.x - MARGIN * 2.0) / Board.SIZE,
		(safe.size.y - TOP_SPACE - tray_min) / Board.SIZE))
	var side := cell * Board.SIZE
	_board_view.cell_size = cell
	_board_view.size = Vector2(side, side)
	_board_view.position = Vector2(
		safe.position.x + (safe.size.x - side) / 2.0, safe.position.y + TOP_SPACE)
	_board_view.queue_redraw()

	var tray_top := _board_view.position.y + side + 20.0
	_tray_rect = Rect2(safe.position.x, tray_top, safe.size.x, safe.end.y - tray_top)
	_reset_button.size = Vector2(170, 76)
	_reset_button.position = Vector2(safe.end.x - MARGIN - 170.0, safe.position.y + 40.0)
	_put_in_tray()


## The area not covered by a notch or the system bars, in game coordinates.
func _safe_rect() -> Rect2:
	var full := Rect2(Vector2.ZERO, size)
	if not OS.has_feature("mobile"):
		return full
	var to_game := get_viewport().get_screen_transform().affine_inverse()
	var safe := to_game * Rect2(DisplayServer.get_display_safe_area())
	var inside := full.intersection(safe)
	return inside if inside.has_area() else full


func _deal_sample() -> void:
	var rows: Array[String] = []
	rows.assign(SAMPLES[_sample_index % SAMPLES.size()])
	_piece_view.piece = Piece.from_rows(rows, _sample_index % Paper.PIECES.size())
	_sample_index += 1


func _tray_cell() -> float:
	return _board_view.cell_size * TRAY_CELL_RATIO


func _tray_piece_pos() -> Vector2:
	return _tray_rect.get_center() - Vector2(_piece_view.piece.size) * _tray_cell() / 2.0


func _put_in_tray() -> void:
	_kill_tween()
	_piece_view.lifted = false
	_piece_view.cell_size = _tray_cell()
	_piece_view.position = _tray_piece_pos()


func _start_drag(finger: int, pos: Vector2) -> void:
	_kill_tween()
	_finger = finger
	_finger_pos = pos
	_pick_up_pos = _piece_view.position
	_piece_view.lifted = true
	_tween = create_tween()
	_tween.tween_method(_set_lift, 0.0, 1.0, PICK_UP_TIME)


func _set_lift(value: float) -> void:
	_lift = value
	_update_drag()


## Where the piece's top-left corner goes once fully lifted.
func _held_pos() -> Vector2:
	var cell := _board_view.cell_size
	var piece_px := Vector2(_piece_view.piece.size) * cell
	return _finger_pos - Vector2(piece_px.x / 2.0, piece_px.y + LIFT_CELLS * cell)


## The board cell nearest to the held piece's top-left cell.
func _target_origin() -> Vector2i:
	return Vector2i(((_held_pos() - _board_view.position) / _board_view.cell_size).round())


func _update_drag() -> void:
	_piece_view.cell_size = lerpf(_tray_cell(), _board_view.cell_size, _lift)
	_piece_view.position = _pick_up_pos.lerp(_held_pos(), _lift)
	var origin := _target_origin()
	if board.can_place(_piece_view.piece, origin):
		_board_view.set_ghost(_piece_view.piece, origin)
	else:
		_board_view.set_ghost(null)


func _drop() -> void:
	if not board.place(_piece_view.piece, _target_origin()):
		_cancel_drag()
		return
	_finger = NO_FINGER
	_board_view.set_ghost(null)
	_board_view.queue_redraw()
	_deal_sample()
	_put_in_tray()


## Sends the piece smoothly back to the tray.
func _cancel_drag() -> void:
	_finger = NO_FINGER
	_board_view.set_ghost(null)
	_kill_tween()
	_piece_view.lifted = false
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_piece_view, "position", _tray_piece_pos(), RETURN_TIME)
	_tween.tween_property(_piece_view, "cell_size", _tray_cell(), RETURN_TIME)


func _kill_tween() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null


func _on_reset_pressed() -> void:
	board.clear()
	_board_view.queue_redraw()
