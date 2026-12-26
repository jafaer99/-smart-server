class_name DemoView
extends Control
## A tiny moving example for a tutorial card: a row fills up, clears, and shows
## what happens to the special cell.

const CELL := 58.0
const SPECIAL := 3
const LAST := 7
const CYCLE := 1.7
const DROP_END := 0.7
const CLEAR_AT := 1.0
## Clears until the special cell is gone, then one quiet cycle.
const CLEARS := {"pin": 1, "star": 1, "tape": 2, "box": 3, "weight": 2, "key": 1}

var _topic: String
var _time: float = 0.0


func _init(topic: String) -> void:
	_topic = topic
	custom_minimum_size = Vector2(CELL * 8, CELL * 2.4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _topic == "helpers":
		for i in Helpers.NAMES.size():
			var area := Rect2(size.x / 2.0 - 230.0 + i * 120.0, 20.0, 100.0, 100.0)
			draw_style_box(UiKit.box(Paper.theme.pieces[HelperBar.COLORS[Helpers.NAMES[i]]], 14, 0), area)
			HelperBar.draw_helper_icon(self, Helpers.NAMES[i], area.grow(-14.0))
		return
	if not CLEARS.has(_topic):
		_draw_number()
		return
	var clears: int = CLEARS[_topic]
	var cycle := int(_time / CYCLE) % (clears + 1)
	var now := fmod(_time, CYCLE)
	var resting := cycle == clears
	var is_clear := resting or now >= CLEAR_AT
	var hits := clears - cycle - (1 if now >= CLEAR_AT and not resting else 0)
	if _topic == "weight":
		hits = 1
	var left := (size.x - CELL * 8) / 2.0
	var y := CELL * 1.2
	for x in 8:
		var pos := Vector2(left + x * CELL, y)
		draw_rect(Rect2(pos, Vector2.ONE * CELL).grow(-1.0), Paper.theme.board)
		var covers := _topic in ["star", "key"]
		if not is_clear and (x != SPECIAL or covers):
			var drop := Vector2.ZERO
			if x == LAST:
				# The last square falls into place.
				drop.y = -CELL * 1.2 * (1.0 - minf(1.0, now / DROP_END))
			Paper.draw_square(self, pos + drop, CELL, 2)
		if x == SPECIAL and hits > 0:
			_draw_special(pos, hits)
	if not is_clear and now >= DROP_END:
		draw_rect(Rect2(left, y, CELL * 8, CELL), Color(1, 1, 1, 0.45))
	if _topic == "key":
		var lock := Vector2(left + 5 * CELL, 4.0)
		draw_rect(Rect2(lock, Vector2.ONE * CELL).grow(-1.0), Paper.theme.board)
		if hits > 0:
			draw_texture_rect(Paper.theme.lock, Rect2(lock, Vector2.ONE * CELL), false)


func _draw_special(pos: Vector2, hits: int) -> void:
	var picture := Paper.theme.pin
	match _topic:
		"star":
			StarRow.draw_star(self, pos + Vector2.ONE * CELL / 2.0, CELL * 0.75, StarRow.GOLD)
			return
		"tape":
			picture = Paper.theme.tape[hits - 1]
		"box":
			picture = Paper.theme.boxes[hits - 1]
		"weight":
			picture = Paper.theme.weight
		"key":
			picture = Paper.theme.key
	draw_texture_rect(picture, Rect2(pos, Vector2.ONE * CELL), false)


## Piece limit: a number counting down. Chain: x1, x2, x3.
func _draw_number() -> void:
	var step := int(_time / 0.7)
	var text := str(5 - step % 6) if _topic == "limit" else "x%d" % (1 + step % 4)
	var pop := 1.0 + 0.25 * maxf(0.0, 1.0 - fmod(_time, 0.7) / 0.2)
	draw_string(get_theme_default_font(), Vector2(0, 105), text, HORIZONTAL_ALIGNMENT_CENTER,
		size.x, roundi(90 * pop), Paper.theme.pieces[0])
