class_name HelperBar
extends Control
## The row under the tray: hint, rotate, swap, scissors, and "+" to get more.

signal helper_pressed(name: String)
signal more_pressed

const BUTTON := 100.0
const GAP := 18.0
const COLORS := {"hint": 1, "rotate": 3, "swap": 2, "scissors": 0}


class HelperButton:
	extends Button
	var helper: String
	var stock: int = 0
	## Chosen, and waiting for a tap on a piece or on the board.
	var active: bool = false

	func _init(name: String, color: Color) -> void:
		helper = name
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		size = Vector2.ONE * BUTTON
		UiKit.paint(self, color)

	func _draw() -> void:
		if active:
			draw_rect(Rect2(Vector2.ONE * -5.0, size + Vector2.ONE * 10.0), Color.WHITE, false, 6.0)
		HelperBar.draw_helper_icon(self, helper, Rect2(size / 2.0 - Vector2(34, 38), Vector2(68, 68)))
		var spot := Vector2(size.x - 14.0, 14.0)
		draw_circle(spot, 21.0, Paper.theme.card, true, -1.0, true)
		var font := get_theme_default_font()
		draw_string(font, spot + Vector2(-21, 10), str(stock) if stock > 0 else "+",
			HORIZONTAL_ALIGNMENT_CENTER, 42.0, 28 if stock < 100 else 20, Paper.theme.card_text)


var _buttons: Array[HelperButton] = []
var _more: Button


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for name: String in Helpers.NAMES:
		var button := HelperButton.new(name, Paper.theme.pieces[COLORS[name]])
		button.pressed.connect(func() -> void: helper_pressed.emit(name))
		_buttons.append(button)
		add_child(button)
	# The plus is drawn, because text would make the button taller.
	_more = UiKit.button("", Paper.theme.pieces[4], 20)
	_more.draw.connect(func() -> void:
		var middle := _more.size / 2.0 - Vector2(0, 4)
		_more.draw_rect(Rect2(middle - Vector2(24, 5), Vector2(48, 10)), Color.WHITE)
		_more.draw_rect(Rect2(middle - Vector2(5, 24), Vector2(10, 48)), Color.WHITE))
	_more.size = Vector2.ONE * BUTTON
	_more.pressed.connect(func() -> void: more_pressed.emit())
	add_child(_more)


func arrange() -> void:
	var count := _buttons.size() + 1
	var left := (size.x - count * BUTTON - (count - 1) * GAP) / 2.0
	for i in count:
		var button: Button = _more if i == count - 1 else _buttons[i]
		button.position = Vector2(left + i * (BUTTON + GAP), 0)
		button.size = Vector2.ONE * BUTTON


func refresh(helpers: Helpers, active: String) -> void:
	for button: HelperButton in _buttons:
		button.stock = helpers.count(button.helper)
		button.active = button.helper == active
		button.queue_redraw()


static func draw_helper_icon(canvas: CanvasItem, name: String, area: Rect2) -> void:
	canvas.draw_texture_rect(Paper.theme.helper_icons[Helpers.NAMES.find(name)], area, false)
