class_name BoardView
extends Control
## Draws the board and the ghost that shows where a piece will land.

const GHOST_ALPHA := 0.45

var board: Board
var cell_size: float = 80.0

var _ghost_piece: Piece = null
var _ghost_origin: Vector2i = Vector2i.ZERO


## Pass null to hide the ghost.
func set_ghost(piece: Piece, origin: Vector2i = Vector2i.ZERO) -> void:
	if piece == _ghost_piece and origin == _ghost_origin:
		return
	_ghost_piece = piece
	_ghost_origin = origin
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
