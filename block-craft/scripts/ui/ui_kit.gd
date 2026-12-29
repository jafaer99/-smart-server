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


static func button(text: String, color: Color, font_size: int = 40, icon_name: String = "") -> Button:
	var result := Button.new()
	result.text = text
	result.focus_mode = Control.FOCUS_NONE
	result.add_theme_font_size_override("font_size", font_size)
	paint(result, color)
	if not icon_name.is_empty():
		set_icon(result, icon_name)
	result.pressed.connect(func() -> void: Feedback.pickup())
	return result


## A small picture before the text, in the color of the text. "" takes it away.
static func set_icon(target: Button, icon_name: String) -> void:
	target.icon = null if icon_name.is_empty() else icon(icon_name)
	target.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	target.add_theme_constant_override("icon_max_width", int(target.get_theme_font_size("font_size") * 1.35))
	target.add_theme_constant_override("h_separation", 10)


## Dark or white, whichever is easier to read on a color.
static func ink_on(color: Color) -> Color:
	return Paper.theme.card_text if color.get_luminance() > 0.6 else Color.WHITE


## Gives a button a background color, with white or dark text to match.
static func paint(target: Button, color: Color) -> void:
	var ink := ink_on(color)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := box(color.darkened(0.12) if state == "pressed" else color, 24, 16)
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
		target.add_theme_color_override(name.replace("font", "icon").replace("icon_color", "icon_normal_color"), ink)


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


## The part of a full-screen control not covered by a notch or system bars.
static func safe_rect(screen: Control) -> Rect2:
	var full := Rect2(Vector2.ZERO, screen.size)
	if not OS.has_feature("mobile"):
		return full
	var to_game := screen.get_viewport().get_screen_transform().affine_inverse()
	var safe := to_game * Rect2(DisplayServer.get_display_safe_area())
	var inside := full.intersection(safe)
	return inside if inside.has_area() else full
