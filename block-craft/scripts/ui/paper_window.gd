class_name PaperWindow
extends ColorRect
## The shared pop-up: a dark layer, a frame with a title plate, a red X, a paper
## card for the content and, below it, a place for the big buttons.

signal closed

const PLATE_HEIGHT := 96.0
const PLATE_ABOVE := 46.0
const PLATE_SIDE := 34.0
const TITLE_SIZE := 46
const CLOSE_SIDE := 74.0
const LIP := 8

var card: VBoxContainer
## Buttons on the frame. Made when the first one is added.
var _footer: VBoxContainer
var _column: VBoxContainer
var _title: Label
var _plate: Panel


func _init(title: String) -> void:
	color = Color(Paper.theme.card_text, 0.65)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 2
	update_direction()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = PLATE_ABOVE
	add_child(center)
	var frame := PanelContainer.new()
	var wood := UiKit.box(Paper.theme.board, 42, 18)
	wood.content_margin_top = PLATE_HEIGHT - PLATE_ABOVE + LIP + 16.0
	_add_lip(wood)
	frame.add_theme_stylebox_override("panel", wood)
	center.add_child(frame)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 18)
	frame.add_child(_column)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiKit.box(Paper.theme.card, 30, 24))
	_column.add_child(sheet)
	card = VBoxContainer.new()
	card.add_theme_constant_override("separation", 18)
	sheet.add_child(card)

	# The plate and the X reach over the edge of the frame.
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(over)
	_plate = Panel.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate_color := Paper.theme.pieces[2]
	var style := UiKit.box(plate_color, 40, 0)
	style.corner_radius_bottom_left = 22
	style.corner_radius_bottom_right = 22
	_add_lip(style)
	_plate.add_theme_stylebox_override("panel", style)
	_plate.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_plate.offset_left = PLATE_SIDE
	_plate.offset_right = -PLATE_SIDE
	_plate.offset_top = -wood.content_margin_top - PLATE_ABOVE
	_plate.offset_bottom = _plate.offset_top + PLATE_HEIGHT
	over.add_child(_plate)
	_title = UiKit.label(title, TITLE_SIZE, UiKit.ink_on(plate_color))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.offset_bottom = -LIP
	_plate.add_child(_title)
	_plate.resized.connect(_fit_title)

	var close := UiKit.button("", Paper.theme.pieces[0], 20)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		(close.get_theme_stylebox(state) as StyleBoxFlat).set_corner_radius_all(int(CLOSE_SIDE / 2.0))
	close.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Kept here, or it is freed before the frame is drawn.
	var cross := UiKit.icon("close")
	close.draw.connect(func() -> void:
		close.draw_texture_rect(cross, Rect2(17, 14, CLOSE_SIDE - 34, CLOSE_SIDE - 34), false, UiKit.ink_on(Paper.theme.pieces[0])))
	close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close.offset_left = -CLOSE_SIDE + 26.0
	close.offset_right = 26.0
	close.offset_top = _plate.offset_top + 14.0
	close.offset_bottom = close.offset_top + CLOSE_SIDE
	close.pressed.connect(func() -> void: closed.emit())
	over.add_child(close)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		update_direction()
		_fit_title()


func update_direction() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL if Save.is_rtl() else Control.LAYOUT_DIRECTION_LTR


## A line of centered text on the card.
func add_text(text: String, font_size: int, ink: Color = Paper.theme.card_text) -> Label:
	var result := UiKit.label(text, font_size, ink)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(result)
	return result


## A big button on the frame. Pass a row from add_row to put several side by side.
func add_button(text: String, tint: Color, action: Callable, icon: String = "", row: Container = null) -> Button:
	var result := UiKit.button(text, tint, 38 if row == null else 32, icon)
	result.custom_minimum_size = Vector2(500 if row == null else 0, 100 if row == null else 92)
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.pressed.connect(action)
	(_get_footer() if row == null else row).add_child(result)
	return result


## A small button on the card that sends the result to friends.
## Pass a row to put it beside something else.
func add_share(make_text: Callable, row: Container = null) -> Button:
	var result := UiKit.button("SHARE", Paper.theme.pieces[3], 28, "share")
	result.custom_minimum_size = Vector2(300, 76)
	result.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	result.pressed.connect(func() -> void: Sharing.share(make_text.call()))
	(card if row == null else row).add_child(result)
	return result


func add_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_get_footer().add_child(row)
	return row


func add_footnote(text: String) -> void:
	var result := UiKit.label(text, 22, Color(Paper.theme.text, 0.6))
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_get_footer().add_child(result)


func _get_footer() -> VBoxContainer:
	if _footer == null:
		_footer = VBoxContainer.new()
		_footer.add_theme_constant_override("separation", 16)
		_column.add_child(_footer)
	return _footer


## Long titles get smaller letters.
func _fit_title() -> void:
	var font := _title.get_theme_font("font")
	var room := _plate.size.x - 90.0
	var wide := font.get_string_size(tr(_title.text), HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
	_title.add_theme_font_size_override("font_size", mini(TITLE_SIZE, int(TITLE_SIZE * room / maxf(wide, 1.0))))


static func _add_lip(style: StyleBoxFlat) -> void:
	style.border_width_bottom = LIP
	style.border_color = style.bg_color.darkened(0.22)
	style.shadow_color = Color(0, 0, 0, 0.25)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 6)
