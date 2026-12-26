class_name MapView
extends Control
## The Journey path. It can be endlessly long: only what is on screen is drawn,
## so level 5000 costs the same as level 5.

signal level_tapped(level: int)

const STEP := 132.0
const WORLD_GAP := 220.0
const WORLD_HEIGHT := STEP * Journey.WORLD_SIZE + WORLD_GAP
## Level 1 sits this far above the bottom of the screen.
const BOTTOM := 280.0
const TOP := 260.0
const SWING := 0.9
const NODE := 46.0
const TAP_SLOP := 18.0
const FRICTION := 4.0
const LOCKED := Color(0.55, 0.52, 0.48)

var _scroll: float = 0.0
var _speed: float = 0.0
var _pressed: bool = false
var _moved: float = 0.0
var _last_move_ms: int = 0
var _font: Font


func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)


## Levels up to the end of the next world are on the map.
func last_level() -> int:
	return (Journey.world_of(Save.journey.highest) + 1) * Journey.WORLD_SIZE


func center_on(level: int) -> void:
	_set_scroll(_height(level) + BOTTOM - size.y * 0.45)


## First and last level near the screen.
func visible_levels() -> Vector2i:
	return Vector2i(_level_at(_scroll - BOTTOM - STEP), mini(last_level(), _level_at(_scroll - BOTTOM + size.y + STEP)))


func node_position(level: int) -> Vector2:
	var swing := minf(size.x * 0.3, 260.0)
	return Vector2(size.x / 2.0 + sin((level - 1) * SWING) * swing, _y(_height(level)))


func _height(level: int) -> float:
	return (level - 1) * STEP + (Journey.world_of(level) - 1) * WORLD_GAP


func _y(height: float) -> float:
	return size.y - BOTTOM + _scroll - height


func _level_at(height: float) -> int:
	var world := maxi(0, floori(height / WORLD_HEIGHT))
	var inside := clampi(floori((height - world * WORLD_HEIGHT) / STEP), 0, Journey.WORLD_SIZE - 1)
	return world * Journey.WORLD_SIZE + inside + 1


func _set_scroll(value: float) -> void:
	var highest := _height(last_level()) + BOTTOM + TOP - size.y
	_scroll = clampf(value, 0.0, maxf(0.0, highest))
	if _scroll != value:
		_speed = 0.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# Touches arrive as mouse events too, so this works for both.
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_pressed = button.pressed
		if button.pressed:
			_moved = 0.0
			_speed = 0.0
			_last_move_ms = Time.get_ticks_msec()
			return
		if _moved < TAP_SLOP:
			_tap(button.position)
		elif Time.get_ticks_msec() - _last_move_ms < 80:
			set_process(true)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _pressed:
		var now := Time.get_ticks_msec()
		_moved += absf(motion.relative.y) + absf(motion.relative.x)
		_speed = lerpf(_speed, motion.relative.y * 1000.0 / maxf(1.0, now - _last_move_ms), 0.4)
		_last_move_ms = now
		_set_scroll(_scroll + motion.relative.y)


func _process(delta: float) -> void:
	if _pressed or absf(_speed) < 20.0:
		set_process(false)
		return
	_speed *= exp(-FRICTION * delta)
	_set_scroll(_scroll + _speed * delta)


func _tap(at: Vector2) -> void:
	var range_shown := visible_levels()
	for level in range(range_shown.x, range_shown.y + 1):
		if level <= Save.journey.highest and node_position(level).distance_to(at) < NODE * 1.4:
			Feedback.pickup()
			level_tapped.emit(level)
			return


# --- Drawing ---------------------------------------------------------------

func _draw() -> void:
	_font = get_theme_default_font()
	var shown := visible_levels()
	for world in range(Journey.world_of(shown.x), Journey.world_of(shown.y) + 1):
		_draw_world(world)
	# Fold marks between the levels.
	for level in range(shown.x, shown.y + 1):
		if level < last_level() and level % Journey.WORLD_SIZE != 0:
			var from := node_position(level)
			var to := node_position(level + 1)
			var color := Color(1, 1, 1, 0.75) if level < Save.journey.highest else Color(1, 1, 1, 0.35)
			draw_dashed_line(from, to, color, 9.0, 22.0)
	for level in range(shown.x, shown.y + 1):
		_draw_node(level)


## A sheet of the world's paper with its name at the bottom edge.
func _draw_world(world: int) -> void:
	var colors := Paper.world_colors(world)
	var floor_y := _y((world - 1) * WORLD_HEIGHT - WORLD_GAP + STEP / 2.0)
	var top_y := floor_y - WORLD_HEIGHT
	if world == 1:
		floor_y = size.y
	var from := maxf(top_y, 0.0)
	var to := minf(floor_y, size.y)
	if to <= from:
		return
	# Starts on a whole tile, so the paper grain moves with the path.
	var tile := Paper.theme.grain.get_size().y
	var start := top_y + floorf((from - top_y) / tile) * tile
	draw_texture_rect(Paper.theme.grain, Rect2(0, start, size.x, to - start), true, colors["background"])
	if world > 1:
		draw_rect(Rect2(0, floor_y - 5.0, size.x, 5.0), Color(1, 1, 1, 0.5))
		draw_rect(Rect2(0, floor_y, size.x, 8.0), Color(0, 0, 0, 0.12))

	var language := "ar" if Save.is_rtl() else "en"
	var named := Journey.world_name(world, language)
	var title: String = named["name"]
	if named["season"] > 1:
		title += " – " + tr("SEASON") % named["season"]
	var middle_y := _y((world - 1) * WORLD_HEIGHT) + 112.0
	var plate := Rect2(size.x / 2.0 - 250.0, middle_y - 44.0, 500.0, 88.0)
	var style := UiKit.box(colors["accent"], 16, 0)
	style.shadow_color = Color(0, 0, 0, 0.2)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 4)
	draw_style_box(style, plate)
	_text(tr("WORLD") % world, Vector2(size.x / 2.0, middle_y - 20.0), 24, Color(1, 1, 1, 0.85), 480.0)
	_text(title, Vector2(size.x / 2.0, middle_y + 14.0), 38, Color.WHITE, 480.0)


func _draw_node(level: int) -> void:
	var at := node_position(level)
	var highest: int = Save.journey.highest
	var tag := Journey.tag_of(level)
	var radius := NODE * (1.25 if tag == "super_hard" else 1.0)
	var color: Color = Paper.world_colors(Journey.world_of(level))["accent"]
	if tag == "hard":
		color = Paper.theme.pieces[0]
	elif tag == "super_hard":
		color = Paper.theme.pieces[4]
	if level > highest:
		color = color.lerp(LOCKED, 0.75)
	draw_circle(at + Vector2(0, 7), radius, Color(0, 0, 0, 0.16), true, -1.0, true)
	if level == highest:
		draw_circle(at, radius + 13.0, StarRow.GOLD, true, -1.0, true)
	draw_circle(at, radius, Paper.theme.card, true, -1.0, true)
	draw_circle(at, radius - 6.0, color, true, -1.0, true)
	_text(str(level), at, 34 if level < 1000 else 28, Color(1, 1, 1, 0.6 if level > highest else 1.0), radius * 2.0)
	if level < highest:
		for i in 3:
			var spot := at + Vector2((i - 1) * 31.0, radius + (8.0 if i == 1 else 2.0))
			StarRow.draw_star(self, spot + Vector2(0, 2), 36.0, Color(0, 0, 0, 0.35))
			StarRow.draw_star(self, spot, 32.0, StarRow.GOLD if i < Save.journey.stars_of(level) else Color(0.8, 0.77, 0.72))
	elif level == highest:
		draw_texture_rect(Paper.theme.plane, Rect2(at + Vector2((radius + 48.0) * (1.0 if at.x > size.x / 2.0 else -1.0) - 32.0, -32.0), Vector2(64, 64)), false, Paper.theme.pieces[0])
	if tag != "normal":
		var side := -1.0 if at.x > size.x / 2.0 else 1.0
		_text(tr("TAG_" + tag), at + Vector2(side * (radius + 100.0), 0), 28, Paper.ink(color), 180.0)


func _text(text: String, middle: Vector2, font_size: int, color: Color, width: float) -> void:
	var height := _font.get_ascent(font_size) - _font.get_descent(font_size)
	draw_string(_font, Vector2(middle.x - width / 2.0, middle.y + height / 2.0), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)
