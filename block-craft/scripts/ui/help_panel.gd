class_name HelpPanel
extends Control
## What each helper does and how many the player has. A rewarded ad adds one of
## any of them, as often as the player likes.

signal stock_changed

const ROW := Vector2(600, 112)

var _shade: Control
var _counts: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2
	hide()


func open() -> void:
	if _shade != null:
		_shade.queue_free()
	var made := UiKit.overlay(true)
	_shade = made[0]
	_shade.layout_direction = Control.LAYOUT_DIRECTION_RTL if Save.is_rtl() else Control.LAYOUT_DIRECTION_LTR
	add_child(_shade)
	_shade.show()
	var column: VBoxContainer = made[1]
	var title := UiKit.label("HELPERS", 50, Paper.theme.card_text)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	for name: String in Helpers.NAMES:
		column.add_child(_make_row(name))
	var close := UiKit.button("CLOSE", Paper.theme.pieces[3], 36)
	close.custom_minimum_size = Vector2(ROW.x, 90)
	close.pressed.connect(hide)
	column.add_child(close)
	_refresh()
	show()


func _make_row(name: String) -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = ROW
	row.add_theme_constant_override("separation", 16)
	var icon := Panel.new()
	icon.custom_minimum_size = Vector2(84, 84)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.add_theme_stylebox_override("panel", UiKit.box(Paper.theme.pieces[HelperBar.COLORS[name]], 14, 0))
	icon.draw.connect(func() -> void: HelperBar.draw_helper_icon(icon, name, Rect2(12, 12, 60, 60)))
	row.add_child(icon)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	var caption := UiKit.label("", 34, Paper.theme.card_text)
	_counts[name] = caption
	texts.add_child(caption)
	var about := UiKit.label("ABOUT_" + name, 23, Color(Paper.theme.card_text, 0.7))
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(about)
	row.add_child(texts)

	var more := UiKit.button("ONE_MORE_AD", Paper.theme.pieces[2], 26)
	more.custom_minimum_size = Vector2(150, 84)
	more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	more.pressed.connect(_watch_ad.bind(name))
	row.add_child(more)
	return row


func _watch_ad(name: String) -> void:
	var watched: bool = await Ads.show_rewarded()
	if watched:
		Save.helpers.add_from_ad(name)
		Save.write()
		_refresh()
		stock_changed.emit()


func _refresh() -> void:
	for name: String in _counts:
		_counts[name].text = "%s: %d" % [tr("HELPER_" + name), Save.helpers.count(name)]
