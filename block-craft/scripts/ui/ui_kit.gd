class_name UiKit
extends RefCounted
## Shared look for buttons, labels and cards.


static func label(text: String, font_size: int, color: Color = Paper.theme.text) -> Label:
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
	result.pressed.connect(func() -> void: Feedback.pickup())
	return result


## Gives a button a background color, with white or dark text to match.
static func paint(target: Button, color: Color) -> void:
	var ink := Paper.theme.card_text if color.get_luminance() > 0.6 else Color.WHITE
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := box(color.darkened(0.12) if state == "pressed" else color, 14, 16)
		# A lower lip and a soft shadow make it look like thick cut paper.
		style.border_width_bottom = 2 if state == "pressed" else 7
		style.border_color = color.darkened(0.22)
		style.shadow_color = Color(0, 0, 0, 0.22)
		style.shadow_size = 2 if state == "pressed" else 6
		style.shadow_offset = Vector2(0, 1 if state == "pressed" else 5)
		if state == "disabled":
			style.bg_color.a = 0.45
			style.border_color.a = 0.3
			style.shadow_size = 0
		target.add_theme_stylebox_override(state, style)
	target.add_theme_color_override("font_disabled_color", Color(ink, 0.75))
	for name: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		target.add_theme_color_override(name, ink)


static func box(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style


## A Button coin and a number, like "+25". Always reads left to right.
static func coins(text: String, font_size: int, color: Color = Paper.theme.card_text) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	var number := label(text, font_size, color)
	number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	number.text_direction = Control.TEXT_DIRECTION_LTR
	row.add_child(picture("coin", font_size * 1.15))
	row.add_child(number)
	return row


## One of the icons in assets/art.
static func picture(name: String, side: float) -> TextureRect:
	var result := TextureRect.new()
	result.texture = icon(name)
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.custom_minimum_size = Vector2.ONE * side
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func icon(name: String) -> Texture2D:
	return load("res://assets/art/icon_%s.png" % name)


## A dark full-screen layer with a centered column. Returns [layer, column].
static func overlay(card: bool) -> Array:
	var shade := ColorRect.new()
	shade.color = Color(Paper.theme.card_text, 0.65)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.z_index = 2
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	if card:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", box(Paper.theme.card, 32, 40))
		center.add_child(panel)
		panel.add_child(column)
	else:
		center.add_child(column)
	shade.hide()
	return [shade, column]


## The part of a full-screen control not covered by a notch or system bars.
static func safe_rect(screen: Control) -> Rect2:
	var full := Rect2(Vector2.ZERO, screen.size)
	if not OS.has_feature("mobile"):
		return full
	var to_game := screen.get_viewport().get_screen_transform().affine_inverse()
	var safe := to_game * Rect2(DisplayServer.get_display_safe_area())
	var inside := full.intersection(safe)
	return inside if inside.has_area() else full
