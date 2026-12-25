class_name PieceView
extends Node2D
## Draws one piece. Its position is the top-left corner; cell_size sets how big it is.

const SHADOW := Color(0.18, 0.165, 0.15, 0.2)

var piece: Piece:
	set(value):
		piece = value
		queue_redraw()

var cell_size: float = 48.0:
	set(value):
		cell_size = value
		queue_redraw()

## True while held: draws a shadow so the piece looks lifted.
var lifted: bool = false:
	set(value):
		lifted = value
		queue_redraw()


func pixel_size() -> Vector2:
	return Vector2(piece.size) * cell_size


func _draw() -> void:
	if piece == null:
		return
	if lifted:
		var shift := Vector2(0.08, 0.14) * cell_size
		for offset: Vector2i in piece.cells:
			draw_rect(Rect2(Vector2(offset) * cell_size + shift, Vector2.ONE * cell_size), SHADOW)
	for offset: Vector2i in piece.cells:
		Paper.draw_square(self, Vector2(offset) * cell_size, cell_size, piece.color)
