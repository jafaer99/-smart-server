class_name BoardView
extends Control
## Draws the board, the ghost that shows where a piece will land, the lines
## that would clear, and a short shrink effect for cleared cells.

const GHOST_ALPHA := 0.45
const HIGHLIGHT := Color(1, 1, 1, 0.42)
const CLEAR_TIME := 0.28

var board: Board
var cell_size: float = 80.0

var _ghost_piece: Piece = null
var _ghost_origin: Vector2i = Vector2i.ZERO
var _highlight: Array[Vector2i] = []
var _clearing: Dictionary = {}
var _clear_progress: float = 1.0
var _tween: Tween


## Pass null to hide the ghost.
func set_ghost(piece: Piece, origin: Vector2i = Vector2i.ZERO) -> void:
	if piece == _ghost_piece and origin == _ghost_origin:
		return
	_ghost_piece = piece
	_ghost_origin = origin
	_highlight.clear()
	if piece != null:
		_highlight = board.lines_after(piece, origin).cells()
	queue_redraw()


## cleared: cell -> color index, as in MoveResult.
func play_clear(cleared: Dictionary) -> void:
	stop_clear()
	_clearing = cleared
	_tween = create_tween()
	_tween.tween_method(_set_clear_progress, 0.0, 1.0, CLEAR_TIME)
	_tween.tween_callback(stop_clear)


func stop_clear() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_clearing = {}
	queue_redraw()


func _set_clear_progress(value: float) -> void:
	_clear_progress = value
	queue_redraw()


func _draw() -> void:
	var side := cell_size * Board.SIZE
	draw_rect(Rect2(Vector2(-10, -10), Vector2(side + 20, side + 20)), Paper.BOARD)
	for i in Board.SIZE + 1:
		var p := i * cell_size
		draw_line(Vector2(p, 0), Vector2(p, side), Paper.GRID, 2.0)
		draw_line(Vector2(0, p), Vector2(side, p), Paper.GRID, 2.0)
	for y in Board.SIZE:
		for x in Board.SIZE:
			var color := board.get_cell(Vector2i(x, y))
			if color != Board.EMPTY:
				Paper.draw_square(self, Vector2(x, y) * cell_size, cell_size, color)
	if _ghost_piece != null:
		for offset: Vector2i in _ghost_piece.cells:
			Paper.draw_square(self, Vector2(_ghost_origin + offset) * cell_size,
				cell_size, _ghost_piece.color, GHOST_ALPHA)
	for cell: Vector2i in _highlight:
		draw_rect(Rect2(Vector2(cell) * cell_size, Vector2.ONE * cell_size), HIGHLIGHT)
	for cell: Vector2i in _clearing:
		var small := cell_size * maxf(1.0 - _clear_progress, 0.02)
		var middle := (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size
		Paper.draw_square(self, middle - Vector2(small, small) / 2.0, small,
			_clearing[cell], 1.0 - _clear_progress * 0.5)
