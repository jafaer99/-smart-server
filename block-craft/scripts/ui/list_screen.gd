class_name ListScreen
extends Control
## A screen with a back button, the player's Buttons and a scrolling list of
## cards. The shop and the achievements are built on it.

const MENU_SCENE := "res://scenes/menu.tscn"
const HEADER := 200.0
const CARD_WIDTH := 640.0

var _back: Button
var _chip: CoinChip
var _title: Label
var _scroll: ScrollContainer
var _list: VBoxContainer


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	Ads.hide_banner()
	add_child(Paper.background())
	_back = UiKit.button("MAIN_MENU", Paper.theme.pieces[3], 30)
	_back.pressed.connect(_go_back)
	add_child(_back)
	_chip = CoinChip.new()
	add_child(_chip)
	_title = UiKit.label(_title_text(), 52)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = 16
	add_child(_scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(center)
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_theme_constant_override("separation", 16)
	center.add_child(_list)
	rebuild()
	resized.connect(_layout)
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not Ads.is_open():
		_go_back.call_deferred()


func _title_text() -> String:
	return ""


## Fills _list.
func _build() -> void:
	pass


func rebuild() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_list.layout_direction = Control.LAYOUT_DIRECTION_RTL if Save.is_rtl() else Control.LAYOUT_DIRECTION_LTR
	_build()
	var end := Control.new()
	end.custom_minimum_size.y = 40
	_list.add_child(end)
	_let_drags_through(_list)


## A finger that starts on a card or button must still scroll the list.
func _let_drags_through(node: Control) -> void:
	for child: Node in node.get_children():
		var control := child as Control
		if control != null:
			if control.mouse_filter == Control.MOUSE_FILTER_STOP:
				control.mouse_filter = Control.MOUSE_FILTER_PASS
			_let_drags_through(control)


func _layout() -> void:
	var safe := UiKit.safe_rect(self)
	var left := safe.position.x + 24.0
	var right := safe.end.x - 24.0
	var top := safe.position.y + 20.0
	_back.size = Vector2(260, 72)
	_chip.size = CoinChip.SIZE
	_back.position = Vector2(right - _back.size.x if Save.is_rtl() else left, top)
	_chip.position = Vector2(left if Save.is_rtl() else right - _chip.size.x, top + 4.0)
	_title.position = Vector2(safe.position.x, top + 88.0)
	_title.size = Vector2(safe.size.x, 80)
	_scroll.position = Vector2(safe.position.x, safe.position.y + HEADER)
	_scroll.size = Vector2(safe.size.x, safe.size.y - HEADER)


func _go_back() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


# --- Cards -----------------------------------------------------------------

func _add_heading(text: String) -> void:
	_list.add_child(UiKit.label(text, 36))


## A paper card with a picture, two lines of text and something on the right.
func _add_card(picture: Control, title: String, about: String, action: Control) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(Paper.theme.card, 22, 18))
	card.custom_minimum_size.x = CARD_WIDTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	for i in 2:
		var text: String = [title, about][i]
		if text.is_empty():
			continue
		var label := UiKit.label(text, [32, 24][i], Color(Paper.theme.card_text, [1.0, 0.7][i]))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(label)
	row.add_child(texts)
	if action != null:
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(action)
	_list.add_child(card)


## A white picture on a colored square.
func _badge(icon: Texture2D, color: Color) -> Control:
	var result := Panel.new()
	result.custom_minimum_size = Vector2(92, 92)
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.add_theme_stylebox_override("panel", UiKit.box(color, 16, 0))
	result.draw.connect(func() -> void: result.draw_texture_rect(icon, Rect2(14, 14, 64, 64), false))
	return result


func _small_button(text: String, color: Color, action: Callable, icon: String = "") -> Button:
	var result := UiKit.button(text, color, 28, icon)
	result.custom_minimum_size = Vector2(170, 84)
	result.pressed.connect(action)
	return result


## A button with a price in Buttons. Pale when the player has too few.
func _price_button(price: int, action: Callable) -> Button:
	var result := _small_button("", Paper.theme.pieces[2], action)
	var tag := UiKit.coins(str(price), 32, Color.WHITE)
	tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tag.offset_bottom = -7
	result.add_child(tag)
	if Save.economy.buttons < price:
		result.modulate.a = 0.5
	return result
