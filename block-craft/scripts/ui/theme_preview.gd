class_name ThemePreview
extends Control
## A tiny board in the colors of a theme.

const SIDE := 116.0
const CELL := 28.0
const PIECES := {Vector2i(0, 0): 0, Vector2i(1, 0): 0, Vector2i(2, 1): 1, Vector2i(2, 2): 2, Vector2i(1, 2): 3, Vector2i(0, 2): 4}

var _shown: PaperTheme


func _init(shown: PaperTheme) -> void:
	_shown = shown
	custom_minimum_size = Vector2.ONE * SIDE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	draw_style_box(UiKit.box(_shown.background, 14, 0), Rect2(0, 0, SIDE, SIDE))
	var corner := Vector2.ONE * (SIDE - CELL * 3.0) / 2.0
	draw_rect(Rect2(corner, Vector2.ONE * CELL * 3.0).grow(4), _shown.board)
	for cell: Vector2i in PIECES:
		draw_texture_rect(_shown.square, Rect2(corner + Vector2(cell) * CELL, Vector2.ONE * CELL), false, _shown.pieces[PIECES[cell]])
