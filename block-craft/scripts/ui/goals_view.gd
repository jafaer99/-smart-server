class_name GoalsView
extends Control
## The goals of a Journey level in the header: a small picture and a count.

const ICON := 40.0

var state: GameState

var _font: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Middle of a goal's picture, inside this control.
func icon_center(index: int) -> Vector2:
	var width := size.x / state.level.goals.size()
	return Vector2(width * (index + 0.5), ICON / 2.0)


func _draw() -> void:
	if state == null or state.level == null:
		return
	_font = get_theme_default_font()
	var width := size.x / state.level.goals.size()
	for i in state.level.goals.size():
		var goal := state.level.goals[i]
		var done := state.goal_progress(i)
		var finished: bool = done >= goal["target"]
		draw_icon(self, _font, goal["type"], icon_center(i), state.level, Paper.theme.text)
		var color := Paper.theme.pieces[2].darkened(0.35) if finished else Paper.theme.text
		draw_string(_font, Vector2(width * i, ICON + 31.0), "%d/%d" % [done, goal["target"]],
			HORIZONTAL_ALIGNMENT_CENTER, width, 32, color)


static func draw_icon(canvas: CanvasItem, font: Font, type: String, middle: Vector2, level: Level, ink: Color) -> void:
	var area := Rect2(middle - Vector2.ONE * ICON / 2.0, Vector2.ONE * ICON)
	match type:
		"stars":
			StarRow.draw_star(canvas, middle, ICON, StarRow.GOLD)
		"obstacles":
			var has_pins := level.kinds.has(Board.Kind.PIN)
			canvas.draw_texture_rect(Paper.theme.pin if has_pins else Paper.theme.tape_2, area, false)
		"lines":
			for i in 4:
				Paper.draw_square(canvas, middle + Vector2((i - 2) * 22.0, -11.0), 22.0, 2)
		_:
			canvas.draw_string(font, Vector2(middle.x - 90.0, middle.y + 11.0),
				canvas.tr("GOAL_WORD_" + type), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 30, ink)
