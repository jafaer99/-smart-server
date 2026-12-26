class_name LogoView
extends Control
## The game's mark: three folded squares and a paper plane leaving the fourth.

const CELL := 112.0


func _init() -> void:
	custom_minimum_size = Vector2(CELL * 2.0, CELL * 2.0 + 20.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var left := size.x / 2.0 - CELL
	var spots := {Vector2(left, 0): 0, Vector2(left, CELL): 2, Vector2(left + CELL, CELL): 1}
	for spot: Vector2 in spots:
		Paper.draw_shadow(self, spot, CELL, 0.35, Vector2(0, 6))
	for spot: Vector2 in spots:
		Paper.draw_square(self, spot, CELL, spots[spot])
	draw_set_transform(Vector2(left + CELL * 1.6, CELL * 0.45), -0.6)
	draw_texture_rect(Paper.theme.plane, Rect2(-CELL / 2.0, -CELL / 2.0, CELL, CELL), false, Paper.theme.pieces[3])
	draw_set_transform(Vector2.ZERO)
