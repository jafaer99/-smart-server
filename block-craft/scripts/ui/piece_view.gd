class_name PieceView
extends Node2D
## Draws one piece. Its position is the top-left corner; cell_size sets how big it is.

var piece: Piece:
	set(value):
		piece = value
		queue_redraw()

var cell_size: float = 48.0:
	set(value):
		cell_size = value
		queue_redraw()

## True while held: a deeper shadow makes the piece look lifted.
var lifted: bool = false:
	set(value):
		lifted = value
		queue_redraw()


func pixel_size() -> Vector2:
	return Vector2(piece.size) * cell_size


func _draw() -> void:
	if piece == null:
		return
	var offset_down := Vector2(cell_size * 0.08, cell_size * 0.22) if lifted else Vector2(0, cell_size * 0.05)
	for offset: Vector2i in piece.cells:
		Paper.draw_shadow(self, Vector2(offset) * cell_size, cell_size, 0.32, offset_down)
	for offset: Vector2i in piece.cells:
		Paper.draw_square(self, Vector2(offset) * cell_size, cell_size, piece.color)
	for offset: Vector2i in piece.cells:
		Paper.draw_pattern(self, Vector2(offset) * cell_size, cell_size, piece.color)
