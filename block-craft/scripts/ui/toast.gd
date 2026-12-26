class_name Toast
extends CanvasLayer
## A short message near the bottom of any screen, for example "No ad right now".

const STAY := 2.2

static var _open: Toast = null


static func show_text(text: String) -> void:
	if is_instance_valid(_open):
		_open.queue_free()
	_open = Toast.new()
	_open.layer = 15
	var label := UiKit.label(text, 32, Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_stylebox_override("normal", UiKit.box(Color("#2E2A26EE"), 22, 22))
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.offset_left = -290
	label.offset_right = 290
	label.offset_top = -330
	label.offset_bottom = -240
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_open.add_child(label)
	(Engine.get_main_loop() as SceneTree).root.add_child(_open)
	var tween := _open.create_tween()
	tween.tween_interval(STAY)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(_open.queue_free)
