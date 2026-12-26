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


func is_empty() -> bool:
	return _cells.count(EMPTY) == _cells.size()


func fill_ratio() -> float:
	return 1.0 - float(_cells.count(EMPTY)) / _cells.size()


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


## Rows and columns that are full right now.
func full_lines() -> Lines:
	return _find_lines({})


## Rows and columns that would be full if the piece were placed at origin.
func lines_after(piece: Piece, origin: Vector2i) -> Lines:
	var extra := {}
	for offset: Vector2i in piece.cells:
		extra[origin + offset] = true
	return _find_lines(extra)


## Empties the given lines together and returns every cell that was removed.
func clear_lines(lines: Lines) -> Array[Vector2i]:
	var removed := lines.cells()
	for cell: Vector2i in removed:
		_cells[cell.y * SIZE + cell.x] = EMPTY
	return removed


func _find_lines(extra: Dictionary) -> Lines:
	var lines := Lines.new()
	for i in SIZE:
		var row_full := true
		var col_full := true
		for j in SIZE:
			var in_row := Vector2i(j, i)
			var in_col := Vector2i(i, j)
			row_full = row_full and (get_cell(in_row) != EMPTY or extra.has(in_row))
			col_full = col_full and (get_cell(in_col) != EMPTY or extra.has(in_col))
		if row_full:
			lines.rows.append(i)
		if col_full:
			lines.cols.append(i)
	return lines


func to_array() -> PackedInt32Array:
	return _cells.duplicate()


## Loads saved cells. Returns false and changes nothing if they are not valid.
func load_array(values: Array, color_count: int) -> bool:
	if values.size() != _cells.size():
		return false
	var loaded := PackedInt32Array()
	for value: Variant in values:
		if not (value is float or value is int) or value < EMPTY or value >= color_count:
			return false
		loaded.append(int(value))
	_cells = loaded
	return true
