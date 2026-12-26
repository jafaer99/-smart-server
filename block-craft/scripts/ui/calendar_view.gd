class_name CalendarView
extends Control
## One month of the Daily Challenge. Stamped days show a red paper-plane stamp.

const COLUMNS := 7
const CELL := Vector2(82, 82)
const HEADER := 50.0

var day: int = 0
var daily: Daily

var _font: Font


func _init(shown_day: int, progress: Daily) -> void:
	day = shown_day
	daily = progress
	var weeks := ceili((Daily.weekday(_first()) + Daily.days_in_month(day)) / float(COLUMNS))
	custom_minimum_size = Vector2(CELL.x * COLUMNS, HEADER + CELL.y * weeks)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _first() -> int:
	return day / 100 * 100 + 1


func _draw() -> void:
	_font = get_theme_default_font()
	var ink := Paper.theme.card_text
	for i in COLUMNS:
		_text(tr("WEEKDAY_%d" % i), Rect2(_column_x(i), 0, CELL.x, HEADER), 26, Color(ink, 0.55))
	var offset := Daily.weekday(_first())
	for i in Daily.days_in_month(day):
		var date := _first() + i
		var spot := Rect2(_column_x((offset + i) % COLUMNS), HEADER + (offset + i) / COLUMNS * CELL.y, CELL.x, CELL.y)
		var middle := spot.get_center()
		if date == day:
			draw_style_box(UiKit.box(Color(Paper.theme.pieces[1], 0.55), 14, 0), spot.grow(-4))
		if daily.stamps.has(date):
			_draw_stamp(middle, date)
		elif daily.shielded.has(date):
			draw_arc(middle, 30, 0, TAU, 40, Color(Paper.theme.pieces[3], 0.8), 4.0, true)
			_text(str(i + 1), spot, 28, Color(ink, 0.6))
		else:
			_text(str(i + 1), spot, 30, Color(ink, 0.35 if date < day else 0.9))


## Each stamp is turned a little differently, like a real one.
func _draw_stamp(middle: Vector2, date: int) -> void:
	var red := Paper.theme.pieces[0]
	draw_circle(middle, 33, Color(red, 0.14), true, -1.0, true)
	draw_arc(middle, 33, 0, TAU, 48, red, 4.0, true)
	draw_set_transform(middle, -0.5 + (date * 7 % 10) * 0.05)
	draw_texture_rect(Paper.theme.plane, Rect2(-25, -25, 50, 50), false, red)
	draw_set_transform(Vector2.ZERO)


func _column_x(column: int) -> float:
	return ((COLUMNS - 1 - column) if Save.is_rtl() else column) * CELL.x


func _text(text: String, area: Rect2, font_size: int, color: Color) -> void:
	var height := _font.get_ascent(font_size) - _font.get_descent(font_size)
	draw_string(_font, Vector2(area.position.x, area.get_center().y + height / 2.0), text,
		HORIZONTAL_ALIGNMENT_CENTER, area.size.x, font_size, color)
