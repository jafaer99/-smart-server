class_name Paper
extends RefCounted
## The current theme and the shared paper drawing. Squares are one small tinted
## texture, so a full board costs very few draw calls on cheap phones.

const THEME_PATH := "res://data/themes/%s.tres"
## The shadow texture is 176 px for a 128 px square.
const SHADOW_SIZE := 176.0 / 128.0
const PATTERN_PX := 64.0

## In the order of the shop.
const THEMES: Array[String] = ["kraft", "night", "news", "pastel", "neon", "stamp"]

static var theme: PaperTheme = load(THEME_PATH % "kraft")
## Color-blind help: a different mark on each piece color.
static var show_patterns: bool = false


static func load_theme(id: String) -> PaperTheme:
	return load(THEME_PATH % id)


## The paper colors of a Journey world, mixed with the current theme.
static func world_colors(world: int) -> Dictionary:
	var colors := Journey.palette(world)
	colors["background"] = theme.background.lerp(colors["background"], theme.world_tint)
	colors["board"] = theme.board.lerp(colors["board"], theme.world_tint)
	return colors


## A piece color that can be read as text on the background.
static func ink(color: Color) -> Color:
	return color.lightened(0.25) if theme.text.get_luminance() > 0.6 else color.darkened(0.25)


static func draw_square(canvas: CanvasItem, pos: Vector2, cell: float, color_index: int, alpha: float = 1.0) -> void:
	canvas.draw_texture_rect(theme.square, Rect2(pos, Vector2(cell, cell)), false,
		Color(theme.pieces[color_index], alpha))


static func draw_shadow(canvas: CanvasItem, pos: Vector2, cell: float, strength: float, offset: Vector2) -> void:
	var side := cell * SHADOW_SIZE
	var corner := pos - Vector2.ONE * (side - cell) / 2.0 + offset
	canvas.draw_texture_rect(theme.shadow, Rect2(corner, Vector2(side, side)), false, Color(1, 1, 1, strength))


## Draw after all squares, so the squares stay in one batch.
static func draw_pattern(canvas: CanvasItem, pos: Vector2, cell: float, color_index: int, alpha: float = 1.0) -> void:
	if show_patterns:
		canvas.draw_texture_rect_region(theme.patterns, Rect2(pos, Vector2(cell, cell)),
			Rect2(color_index * PATTERN_PX, 0, PATTERN_PX, PATTERN_PX), Color(1, 1, 1, 0.75 * alpha))


## A full-screen sheet of paper for behind everything.
static func background() -> TextureRect:
	var sheet := TextureRect.new()
	sheet.texture = theme.grain
	sheet.stretch_mode = TextureRect.STRETCH_TILE
	sheet.self_modulate = theme.background
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sheet
