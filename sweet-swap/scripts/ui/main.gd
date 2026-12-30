extends Control
## Milestone 0 test screen: shows the name, the version and a tap counter,
## so we know that the export, the renderer and touch input work on the phone.

const PINK := Color("#B3264F")

var _taps: int = 0
var _label := Label.new()


func _ready() -> void:
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 56)
	_label.add_theme_color_override("font_color", PINK)
	add_child(_label)
	_refresh()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_taps += 1
		_refresh()


func _refresh() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	_label.text = "Sweet Swap\n%s\n\nTaps: %d" % [version, _taps]
