class_name GearButton
extends Button
## Settings button with a gear drawn in code.

const TEETH := 8


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	flat = true


func _draw() -> void:
	var center := size / 2.0
	var radius := minf(size.x, size.y) * 0.36
	var color := Color(Paper.theme.text, 0.95 if button_pressed else 0.75)
	for i in TEETH:
		draw_set_transform(center, TAU * i / TEETH)
		draw_rect(Rect2(radius * 0.7, -radius * 0.2, radius * 0.5, radius * 0.4), color)
	draw_set_transform(Vector2.ZERO)
	draw_arc(center, radius * 0.65, 0.0, TAU, 40, color, radius * 0.45, true)
