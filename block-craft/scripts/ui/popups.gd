class_name Popups
extends Control
## Short floating texts over the board: praise words and points.

func show_praise(level: int, center: Vector2) -> void:
	if level > 0:
		_float_text(tr("PRAISE_%d" % level), center, 84 + level * 6, Paper.theme.pieces[(level + 1) % Paper.theme.pieces.size()], 1.0)


func show_new_best(center: Vector2) -> void:
	_float_text(tr("NEW_BEST"), center, 76, Paper.theme.pieces[4], 1.4)


func show_stamped(center: Vector2) -> void:
	_float_text(tr("DAILY_STAMPED"), center, 76, Paper.theme.pieces[0], 2.0)


func show_points(points: int, center: Vector2) -> void:
	_float_text("+%d" % points, center, 60, Paper.theme.pieces[0], 0.7)


func clear_all() -> void:
	for child: Node in get_children():
		child.queue_free()


func _float_text(text: String, center: Vector2, font_size: int, color: Color, hold: float) -> void:
	var label := Label.new()
	label.text = text
	if text.begins_with("+"):
		# Keep "+120" in this order in Arabic too.
		label.text_direction = Control.TEXT_DIRECTION_LTR
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#FFF8EC"))
	label.add_theme_constant_override("outline_size", 18)
	add_child(label)
	label.size = label.get_minimum_size()
	label.position = center - label.size / 2.0
	label.position.x = clampf(label.position.x, 8.0, maxf(8.0, size.x - label.size.x - 8.0))
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2.ONE * 0.4
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(hold * 0.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.parallel().tween_property(label, "position:y", label.position.y - 60.0, 0.3)
	tween.tween_callback(label.queue_free)
