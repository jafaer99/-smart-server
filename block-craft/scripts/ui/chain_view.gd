class_name ChainView
extends Control
## The chain counter: "x3" and 3 dots. A dot fades with each non-clearing move.

const DOT_RADIUS := 8.0

var _label: Label
var _misses: int = 0
var _tween: Tween


func _init() -> void:
	size = Vector2(150, 110)
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.size = Vector2(150, 70)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 52)
	_label.add_theme_color_override("font_color", Paper.theme.pieces[0])
	add_child(_label)
	hide()


func show_chain(chain: int, misses: int) -> void:
	visible = chain > 0
	_misses = misses
	_label.text = "x%d" % chain
	queue_redraw()


func pop() -> void:
	if _tween != null:
		_tween.kill()
	scale = Vector2.ONE * 1.35
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.3)


func _draw() -> void:
	for i in Scoring.CHAIN_MISSES:
		var alive := i < Scoring.CHAIN_MISSES - _misses
		var center := Vector2(size.x / 2.0 + (i - 1) * 30.0, 90.0)
		draw_circle(center, DOT_RADIUS, Color(Paper.theme.pieces[0], 1.0 if alive else 0.2))
