class_name UiKit
extends RefCounted
## Shared look for buttons, labels and cards.

const CARD := Color("#FFF8EC")


static func label(text: String, font_size: int, color: Color = Paper.TEXT) -> Label:
	var result := Label.new()
	result.text = text
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	return result


static func button(text: String, color: Color, font_size: int = 40) -> Button:
	var result := Button.new()
	result.text = text
	result.focus_mode = Control.FOCUS_NONE
	result.add_theme_font_size_override("font_size", font_size)
	paint(result, color)
	return result


## Gives a button a background color, with white or dark text to match.
static func paint(target: Button, color: Color) -> void:
	var ink := Paper.TEXT if color.get_luminance() > 0.6 else Color.WHITE
	for state: String in ["normal", "hover", "pressed"]:
		target.add_theme_stylebox_override(state, box(color.darkened(0.12) if state == "pressed" else color, 18, 16))
	for name: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		target.add_theme_color_override(name, ink)


static func box(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style


## A dark full-screen layer with a centered column. Returns [layer, column].
static func overlay(card: bool) -> Array:
	var shade := ColorRect.new()
	shade.color = Color(Paper.TEXT, 0.65)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.z_index = 2
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 30)
	if card:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", box(CARD, 32, 44))
		center.add_child(panel)
		panel.add_child(column)
	else:
		center.add_child(column)
	shade.hide()
	return [shade, column]
