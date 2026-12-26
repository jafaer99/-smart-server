class_name Piece
extends RefCounted
## A piece shape: cell offsets from its top-left corner, plus a color index.

## Entry id in PieceLibrary, e.g. "l4_2". Empty for hand-made pieces in tests.
var id: String = ""
var cells: Array[Vector2i] = []
var color: int = 0
## Bounding box, in cells.
var size: Vector2i = Vector2i.ZERO


## The same shape in another color.
func with_color(color_index: int) -> Piece:
	var copy := Piece.new()
	copy.id = id
	copy.cells = cells
	copy.size = size
	copy.color = color_index
	return copy


## Builds a piece from text rows, e.g. ["X.", "XX"]. "X" is a filled cell.
static func from_rows(rows: Array[String], color_index: int) -> Piece:
	var piece := Piece.new()
	piece.color = color_index
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "X":
				piece.cells.append(Vector2i(x, y))
				piece.size = piece.size.max(Vector2i(x + 1, y + 1))
	return piece
