class_name Board
extends RefCounted
## The 8x8 grid. Pure game logic: no nodes, no drawing, testable headless.

const SIZE := 8
const EMPTY := -1

## One int per cell, row by row: EMPTY or a color index.
var _cells: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_cells.resize(SIZE * SIZE)
	clear()


func clear() -> void:
	_cells.fill(EMPTY)


static func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE


func get_cell(cell: Vector2i) -> int:
	return _cells[cell.y * SIZE + cell.x]


func is_empty_at(cell: Vector2i) -> bool:
	return is_inside(cell) and get_cell(cell) == EMPTY


## True if every cell of the piece lands on an empty board cell.
func can_place(piece: Piece, origin: Vector2i) -> bool:
	for offset: Vector2i in piece.cells:
		if not is_empty_at(origin + offset):
			return false
	return true


## Places the piece. Returns false and changes nothing if it does not fit.
func place(piece: Piece, origin: Vector2i) -> bool:
	if not can_place(piece, origin):
		return false
	for offset: Vector2i in piece.cells:
		var cell := origin + offset
		_cells[cell.y * SIZE + cell.x] = piece.color
	return true


func fits_anywhere(piece: Piece) -> bool:
	for y in SIZE - piece.size.y + 1:
		for x in SIZE - piece.size.x + 1:
			if can_place(piece, Vector2i(x, y)):
				return true
	return false
