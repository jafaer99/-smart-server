class_name SlideSwitch
extends BaseButton
## An on/off switch with a paper knob that slides. Flips itself when tapped.

const TRACK := Vector2(124, 64)
const KNOB_MARGIN := 7.0
const SLIDE_TIME := 0.16

var is_on: bool = false

## 0 = off side, 1 = on side.
var _slide: float = 0.0
var _tween: Tween


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = TRACK
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Sets the state. Slides only when it changes while visible.
func set_on(value: bool) -> void:
	var target := 1.0 if value else 0.0
	if _tween != null:
		_tween.kill()
	if value != is_on and is_visible_in_tree():
		_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_set_slide, _slide, target, SLIDE_TIME)
	else:
		_set_slide(target)
	is_on = value


func _pressed() -> void:
	Feedback.pickup()


func _set_slide(value: float) -> void:
	_slide = value
	queue_redraw()


func _draw() -> void:
	var top := (size - TRACK) / 2.0
	var off_color := Paper.theme.board.darkened(0.08)
	var track := UiKit.box(off_color.lerp(Paper.theme.pieces[2], _slide), int(TRACK.y / 2.0), 0)
	draw_style_box(track, Rect2(top, TRACK))
	# "On" is the end of the reading direction: right in English, left in Arabic.
	var side := 1.0 - _slide if is_layout_rtl() else _slide
	var radius := TRACK.y / 2.0 - KNOB_MARGIN
	var center := top + Vector2(lerpf(TRACK.y / 2.0, TRACK.x - TRACK.y / 2.0, side), TRACK.y / 2.0)
	draw_circle(center + Vector2(0, 3), radius, Color(0, 0, 0, 0.22), true, -1.0, true)
	draw_circle(center, radius, Paper.theme.card, true, -1.0, true)
