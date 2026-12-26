class_name CoinChip
extends PanelContainer
## The player's Buttons on a small paper plate. Keeps itself up to date.

const SIZE := Vector2(180, 64)

var _number: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	add_theme_stylebox_override("panel", UiKit.box(Paper.theme.card, 16, 6))
	var row := UiKit.coins("", 34)
	_number = row.get_child(1)
	add_child(row)


func _ready() -> void:
	Save.buttons_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_number.text = str(Save.economy.buttons)
