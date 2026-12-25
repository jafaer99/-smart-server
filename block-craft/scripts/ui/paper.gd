class_name Paper
extends RefCounted
## Shared colors and the paper-square drawing. Moves to a theme resource in Milestone 6.

const TEXT := Color("#2E2A26")
const BOARD := Color("#CDA978")
const GRID := Color(0.18, 0.165, 0.15, 0.16)
const PIECES: Array[Color] = [
	Color("#E85D4A"), Color("#F2B33D"), Color("#2F9C95"),
	Color("#4A90D9"), Color("#8E5BA8"), Color("#6DBE4B"),
]


## Draws one folded paper square with its top-left corner at pos.
static func draw_square(canvas: CanvasItem, pos: Vector2, cell: float, color_index: int, alpha: float = 1.0) -> void:
	var gap := cell * 0.03
	var a := pos + Vector2(gap, gap)
	var s := cell - gap * 2.0
	var base := PIECES[color_index]
	var dark := base.darkened(0.14)
	base.a = alpha
	dark.a = alpha
	canvas.draw_rect(Rect2(a, Vector2(s, s)), base)
	canvas.draw_colored_polygon(
		PackedVector2Array([a + Vector2(s, 0), a + Vector2(s, s), a + Vector2(0, s)]), dark)
