class_name Lines
extends RefCounted
## A set of full rows and columns.

var rows: Array[int] = []
var cols: Array[int] = []


func count() -> int:
	return rows.size() + cols.size()


## Every cell covered by the lines. Crossing cells appear once.
func cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in rows:
		for x in Board.SIZE:
			result.append(Vector2i(x, y))
	for x: int in cols:
		for y in Board.SIZE:
			if not rows.has(y):
				result.append(Vector2i(x, y))
	return result
