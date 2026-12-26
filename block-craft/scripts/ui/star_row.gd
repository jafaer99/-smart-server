class_name StarRow
extends Control
## Three paper stars. Earned ones are gold and can pop in one by one.

const GOLD := Color("#F2B33D")
const EMPTY := Color(0.55, 0.5, 0.44, 0.35)
const POP_TIME := 0.35

var _earned: int
var _side: float
## 0 to 3 while the stars pop in.
var _shown: float = 3.0


func _init(earned: int, side: float) -> void:
	_earned = earned
	_side = side
	custom_minimum_size = Vector2(side * 3.2, side * 1.1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func pop_in(earned: int) -> void:
	_earned = earned
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void:
		_shown = value
		queue_redraw(), 0.0, 3.0, POP_TIME * 3.0)


func _draw() -> void:
	var left := size.x / 2.0 - _side * 1.05
	for i in 3:
		var middle := Vector2(left + i * _side * 1.05, size.y / 2.0)
		draw_star(self, middle, _side, EMPTY)
		var grown := clampf(_shown - i, 0.0, 1.0)
		if i < _earned and grown > 0.0:
			# Overshoots a little and settles.
			draw_star(self, middle, _side * (grown + 0.3 * sin(grown * PI)), GOLD)


static func draw_star(canvas: CanvasItem, middle: Vector2, side: float, color: Color) -> void:
	canvas.draw_texture_rect(Paper.theme.star, Rect2(middle - Vector2.ONE * side / 2.0, Vector2.ONE * side), false, color)
