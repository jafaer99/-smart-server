class_name DriftingPlanes
extends Control
## A few pale paper planes that slowly cross the menu background.

const COUNT := 4
const SIZE := 90.0

var _time: float = 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var width := size.x + SIZE * 2.0
	for i in COUNT:
		var speed := 38.0 + i * 13.0
		var x := fposmod(_time * speed + i * width * 0.31, width) - SIZE
		var wave := _time * 0.5 + i * 2.0
		var y := size.y * (0.12 + 0.24 * i) + sin(wave) * 40.0
		draw_set_transform(Vector2(x, y), cos(wave) * 0.25)
		draw_texture_rect(Paper.theme.plane, Rect2(-SIZE / 2.0, -SIZE / 2.0, SIZE, SIZE), false, Color(Paper.theme.card, 0.45))
	draw_set_transform(Vector2.ZERO)
