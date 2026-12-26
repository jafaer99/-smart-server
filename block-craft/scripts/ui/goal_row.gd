class_name GoalRow
extends Control
## One goal as a picture and a sentence, for the level card.

var _goal: Dictionary
var _level: Level


func _init(goal: Dictionary, level: Level) -> void:
	_goal = goal
	_level = level
	custom_minimum_size = Vector2(480, 104)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var font := get_theme_default_font()
	var ink := Paper.theme.card_text
	var text_y := 90.0
	if _goal["type"] in ["score", "chain"]:
		text_y = 66.0
	else:
		GoalsView.draw_icon(self, font, _goal["type"], Vector2(size.x / 2.0, 28), _level, ink)
	draw_string(font, Vector2(0, text_y), tr("GOAL_" + _goal["type"]) % _goal["target"],
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, ink)
