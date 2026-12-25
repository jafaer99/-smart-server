extends Control
## Milestone 0 test screen: proves the app starts, draws and reads touches.
## It will be replaced by the real game in Milestone 1.

const TEXT_COLOR := Color("#2E2A26")

var _taps: int = 0
var _tap_label: Label


func _ready() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 32)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	box.add_child(_make_label("Block Craft", 72))
	_tap_label = _make_label("Tap the screen", 40)
	box.add_child(_tap_label)


func _gui_input(event: InputEvent) -> void:
	# Android touches also arrive as emulated mouse clicks (Godot default).
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_taps += 1
		_tap_label.text = "Taps: %d" % _taps


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	return label
