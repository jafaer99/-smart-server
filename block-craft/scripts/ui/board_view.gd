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
var mat_color: Color = Paper.theme.board

var _ghost_piece: Piece = null
var _ghost_origin: Vector2i = Vector2i.ZERO
var _highlight: Array[Vector2i] = []
var _hint_piece: Piece = null
var _hint_origin: Vector2i


func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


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


## Lights up some cells, like the area that the scissors would cut.
func set_highlight(cells: Array[Vector2i]) -> void:
	_highlight = cells
	queue_redraw()


## A suggested place for a piece. Stays until it is taken away with null.
func set_hint(piece: Piece, origin: Vector2i = Vector2i.ZERO) -> void:
	_hint_piece = piece
	_hint_origin = origin
	queue_redraw()


func _draw() -> void:
	_draw_mat()
	var filled: Array[Vector2i] = []
	var obstacles: Array[Vector2i] = []
	var locks: Array[Vector2i] = []
	var stars: Array[Vector2i] = []
	var keys: Array[Vector2i] = []
	for y in Board.SIZE:
		for x in Board.SIZE:
			var cell := Vector2i(x, y)
			if board.get_cell(cell) == Board.BLOCKED:
				obstacles.append(cell)
			elif board.get_cell(cell) == Board.LOCKED:
				locks.append(cell)
			elif board.get_cell(cell) != Board.EMPTY:
				filled.append(cell)
			if board.kind_at(cell) == Board.Kind.STAR:
				stars.append(cell)
			elif board.kind_at(cell) == Board.Kind.KEY:
				keys.append(cell)
	for cell: Vector2i in filled + obstacles:
		Paper.draw_shadow(self, Vector2(cell) * cell_size, cell_size, SHADOW_STRENGTH, Vector2(0, cell_size * 0.05))
	for cell: Vector2i in filled:
		Paper.draw_square(self, Vector2(cell) * cell_size, cell_size, board.get_cell(cell))
	for cell: Vector2i in filled:
		Paper.draw_pattern(self, Vector2(cell) * cell_size, cell_size, board.get_cell(cell))
	for cell: Vector2i in obstacles + locks:
		draw_texture_rect(_obstacle_texture(cell), Rect2(Vector2(cell) * cell_size, Vector2.ONE * cell_size), false)
	# A star or key stays visible, smaller, on top of the square that covers it.
	for cell: Vector2i in stars:
		var middle := (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size
		var side := cell_size * (0.8 if board.is_empty_at(cell) else 0.55)
		StarRow.draw_star(self, middle + Vector2(0, 3), side, Color(0, 0, 0, 0.3))
		StarRow.draw_star(self, middle, side, StarRow.GOLD)
	for cell: Vector2i in keys:
		var side := cell_size * (0.85 if board.is_empty_at(cell) else 0.65)
		var corner := (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size - Vector2.ONE * side / 2.0
		draw_texture_rect(Paper.theme.key, Rect2(corner, Vector2.ONE * side), false)
	if _hint_piece != null:
		for offset: Vector2i in _hint_piece.cells:
			var spot := Rect2(Vector2(_hint_origin + offset) * cell_size, Vector2.ONE * cell_size)
			Paper.draw_square(self, spot.position, cell_size, _hint_piece.color, 0.35)
			draw_rect(spot.grow(-3.0), Color.WHITE, false, 5.0)
	if _ghost_piece != null:
		for offset: Vector2i in _ghost_piece.cells:
			Paper.draw_square(self, Vector2(_ghost_origin + offset) * cell_size,
				cell_size, _ghost_piece.color, GHOST_ALPHA)
	for cell: Vector2i in _highlight:
		draw_rect(Rect2(Vector2(cell) * cell_size, Vector2.ONE * cell_size), HIGHLIGHT)


func _obstacle_texture(cell: Vector2i) -> Texture2D:
	match board.kind_at(cell):
		Board.Kind.TAPE:
			return Paper.theme.tape[board.hits_left(cell) - 1]
		Board.Kind.BOX:
			return Paper.theme.boxes[board.hits_left(cell) - 1]
		Board.Kind.WEIGHT:
			return Paper.theme.weight
		Board.Kind.LOCK:
			return Paper.theme.lock
	return Paper.theme.pin


## A kraft sheet with cutting-mat lines: a full grid and small half-cell ticks.
func _draw_mat() -> void:
	var side := cell_size * Board.SIZE
	var sheet := Rect2(Vector2.ONE * -BORDER, Vector2.ONE * (side + BORDER * 2.0))
	for i in 4:
		draw_rect(Rect2(sheet.position + Vector2(-i, i * 2.0), sheet.size + Vector2(i * 2.0, i)), Color(0, 0, 0, 0.05))
	draw_texture_rect(Paper.theme.grain, sheet, true, mat_color)
	var line := Paper.theme.grid
	for i in Board.SIZE + 1:
		var p := i * cell_size
		draw_line(Vector2(p, 0), Vector2(p, side), line, 2.0)
		draw_line(Vector2(0, p), Vector2(side, p), line, 2.0)
	for i in Board.SIZE:
		var p := (i + 0.5) * cell_size
		draw_line(Vector2(p, -BORDER), Vector2(p, -2), line, 2.0)
		draw_line(Vector2(-BORDER, p), Vector2(-2, p), line, 2.0)
