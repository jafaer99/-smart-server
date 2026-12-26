class_name SettingsPanel
extends Control
## Settings over the game: sounds, vibration, language, new game.

signal new_game_requested

const ROW_WIDTH := 540.0

var _layer: ColorRect
var _sound: Button
var _vibration: Button
var _languages: Dictionary = {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2
	hide()


func _ready() -> void:
	var made := UiKit.overlay(true)
	_layer = made[0]
	_layer.show()
	add_child(_layer)
	var column: VBoxContainer = made[1]

	var title := UiKit.label("SETTINGS", 52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	_sound = _add_switch(column, "SOUND")
	_sound.pressed.connect(func() -> void:
		Save.sound_on = not Save.sound_on
		_changed())
	_vibration = _add_switch(column, "VIBRATION")
	_vibration.pressed.connect(func() -> void:
		Save.vibration_on = not Save.vibration_on
		_changed())

	var row := _add_row(column, "LANGUAGE")
	for code: String in ["ar", "en"]:
		var choice := UiKit.button("العربية" if code == "ar" else "English", UiKit.CARD, 32)
		choice.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		choice.pressed.connect(func() -> void:
			Save.set_language(code)
			_refresh())
		row.add_child(choice)
		_languages[code] = choice

	var new_game := UiKit.button("NEW_GAME", Paper.PIECES[0])
	new_game.pressed.connect(func() -> void:
		hide()
		new_game_requested.emit())
	column.add_child(new_game)
	var close := UiKit.button("CONTINUE", Paper.PIECES[2])
	close.pressed.connect(hide)
	column.add_child(close)

	var version := UiKit.label("v" + str(ProjectSettings.get_setting("application/config/version")), 24, Color(Paper.TEXT, 0.5))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(version)
	_refresh()


func open() -> void:
	_refresh()
	show()


func _changed() -> void:
	Save.write()
	_refresh()


func _refresh() -> void:
	_layer.layout_direction = Control.LAYOUT_DIRECTION_RTL if Save.is_rtl() else Control.LAYOUT_DIRECTION_LTR
	_paint_switch(_sound, Save.sound_on)
	_paint_switch(_vibration, Save.vibration_on)
	for code: String in _languages:
		var chosen := TranslationServer.get_locale().begins_with(code)
		UiKit.paint(_languages[code], Paper.PIECES[3] if chosen else Paper.BOARD)


func _paint_switch(target: Button, is_on: bool) -> void:
	target.text = "ON" if is_on else "OFF"
	UiKit.paint(target, Paper.PIECES[2] if is_on else Paper.BOARD)


func _add_switch(column: VBoxContainer, text: String) -> Button:
	var result := UiKit.button("ON", Paper.PIECES[2], 32)
	result.custom_minimum_size.x = 190
	_add_row(column, text).add_child(result)
	return result


func _add_row(column: VBoxContainer, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = ROW_WIDTH
	row.add_theme_constant_override("separation", 14)
	var caption := UiKit.label(text, 38)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	column.add_child(row)
	return row
