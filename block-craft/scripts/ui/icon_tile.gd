class_name IconTile
extends Button
## A square on/off button with a picture. Off is gray with a red line across.

const SIDE := Vector2(132, 122)
const OFF := Color("#9B9184")
const LINE := Color("#E03A2F")

var is_on: bool = false

var _icon: Texture2D


func _init(icon_name: String) -> void:
	_icon = UiKit.icon(icon_name)
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIDE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pressed.connect(func() -> void: Feedback.pickup())
	set_on(false)


func set_on(value: bool) -> void:
	is_on = value
	UiKit.paint(self, Paper.theme.pieces[3] if value else OFF)
	queue_redraw()


func _draw() -> void:
	var middle := size / 2.0 - Vector2(0, 3)
	draw_texture_rect(_icon, Rect2(middle - Vector2(41, 41), Vector2(82, 82)), false)
	if not is_on:
		draw_line(middle - Vector2(42, 38), middle + Vector2(42, 38), LINE, 9.0, true)
