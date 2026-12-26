class_name BoardView
extends Control
## Draws the board, the ghost that shows where a piece will land, and the
## lines that would clear.

const BORDER := 12.0
const GHOST_ALPHA := 0.5
const HIGHLIGHT := Color(1, 1, 1, 0.4)
const SHADOW_STRENGTH := 0.32

var board: Board
var cell_size: float = 80.0

var _ghost_piece: Piece = null
var _ghost_origin: Vector2i = Vector2i.ZERO
var _highlight: Array[Vector2i] = []


func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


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


func _draw() -> void:
	_draw_mat()
	var filled: Array[Vector2i] = []
	for y in Board.SIZE:
		for x in Board.SIZE:
			if board.get_cell(Vector2i(x, y)) != Board.EMPTY:
				filled.append(Vector2i(x, y))
	for cell: Vector2i in filled:
		Paper.draw_shadow(self, Vector2(cell) * cell_size, cell_size, SHADOW_STRENGTH, Vector2(0, cell_size * 0.05))
	for cell: Vector2i in filled:
		Paper.draw_square(self, Vector2(cell) * cell_size, cell_size, board.get_cell(cell))
	for cell: Vector2i in filled:
		Paper.draw_pattern(self, Vector2(cell) * cell_size, cell_size, board.get_cell(cell))
	if _ghost_piece != null:
		for offset: Vector2i in _ghost_piece.cells:
			Paper.draw_square(self, Vector2(_ghost_origin + offset) * cell_size,
				cell_size, _ghost_piece.color, GHOST_ALPHA)
	for cell: Vector2i in _highlight:
		draw_rect(Rect2(Vector2(cell) * cell_size, Vector2.ONE * cell_size), HIGHLIGHT)


## A kraft sheet with cutting-mat lines: a full grid and small half-cell ticks.
func _draw_mat() -> void:
	var side := cell_size * Board.SIZE
	var sheet := Rect2(Vector2.ONE * -BORDER, Vector2.ONE * (side + BORDER * 2.0))
	for i in 4:
		draw_rect(Rect2(sheet.position + Vector2(-i, i * 2.0), sheet.size + Vector2(i * 2.0, i)), Color(0, 0, 0, 0.05))
	draw_texture_rect(Paper.theme.grain, sheet, true, Paper.theme.board)
	var line := Paper.theme.grid
	for i in Board.SIZE + 1:
		var p := i * cell_size
		draw_line(Vector2(p, 0), Vector2(p, side), line, 2.0)
		draw_line(Vector2(0, p), Vector2(side, p), line, 2.0)
	for i in Board.SIZE:
		var p := (i + 0.5) * cell_size
		draw_line(Vector2(p, -BORDER), Vector2(p, -2), line, 2.0)
		draw_line(Vector2(-BORDER, p), Vector2(-2, p), line, 2.0)
