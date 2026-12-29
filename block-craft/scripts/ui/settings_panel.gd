class_name SettingsPanel
extends Control
## Settings card. Inside a run it also offers a new game and the main menu.

signal new_game_requested
signal menu_requested
## A setting that changes the look was switched.
signal look_changed

const ROW_WIDTH := 540.0

var _in_game: bool
## False in the Daily Challenge, where a restart would waste the attempt.
var _can_restart: bool
var _window: PaperWindow
var _music: IconTile
var _sound: IconTile
var _patterns: SlideSwitch
var _vibration: IconTile
var _reminder: SlideSwitch
var _privacy: Button
var _languages: Dictionary = {}


func _init(in_game: bool, can_restart: bool = true) -> void:
	_in_game = in_game
	_can_restart = can_restart
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2
	hide()


func _ready() -> void:
	_window = PaperWindow.new("SETTINGS")
	_window.closed.connect(hide)
	add_child(_window)
	var column := _window.card

	var tiles := HBoxContainer.new()
	column.add_child(tiles)
	_sound = _add_tile(tiles, "SOUND", "sound")
	_music = _add_tile(tiles, "MUSIC", "music")
	_vibration = _add_tile(tiles, "VIBRATION", "vibration")
	_music.pressed.connect(func() -> void:
		Save.music_on = not Save.music_on
		Feedback.refresh_music()
		_changed())
	_sound.pressed.connect(func() -> void:
		Save.sound_on = not Save.sound_on
		_changed())
	_vibration.pressed.connect(func() -> void:
		Save.vibration_on = not Save.vibration_on
		_changed())

	_patterns = _add_switch(column, "PATTERNS")
	_patterns.pressed.connect(func() -> void:
		Save.set_patterns(not Save.patterns_on)
		_refresh()
		look_changed.emit())

	if not _in_game:
		_reminder = _add_switch(column, "REMINDER")
		_reminder.pressed.connect(func() -> void: Reminder.set_on(not Save.reminder_on))
		Reminder.changed.connect(_refresh)

	var row := _add_row(column, "LANGUAGE")
	for code: String in ["ar", "en"]:
		var choice := UiKit.button("العربية" if code == "ar" else "English", Paper.theme.card, 32)
		choice.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		choice.pressed.connect(func() -> void:
			Save.set_language(code)
			Reminder.refresh()
			_refresh())
		row.add_child(choice)
		_languages[code] = choice

	if _in_game:
		var buttons := _window.add_row()
		var new_game := _window.add_button("NEW_GAME", Paper.theme.pieces[0], func() -> void:
			hide()
			new_game_requested.emit(), "rotate", buttons)
		new_game.visible = _can_restart
		_window.add_button("HOME", Paper.theme.pieces[3], func() -> void: menu_requested.emit(), "home", buttons)
	else:
		# Only where the law asks for it (Europe): change the ad consent.
		_privacy = UiKit.button("PRIVACY_OPTIONS", Paper.theme.board, 28)
		_privacy.pressed.connect(Ads.show_privacy_options)
		column.add_child(_privacy)
	_window.add_footnote("v" + str(ProjectSettings.get_setting("application/config/version")))
	_refresh()


func open() -> void:
	_refresh()
	show()


func _changed() -> void:
	Save.write()
	_refresh()


func _refresh() -> void:
	_window.update_direction()
	_music.set_on(Save.music_on)
	_patterns.set_on(Save.patterns_on)
	_sound.set_on(Save.sound_on)
	_vibration.set_on(Save.vibration_on)
	if _reminder != null:
		_reminder.set_on(Save.reminder_on)
		_privacy.visible = Ads.needs_privacy_button()
	for code: String in _languages:
		var chosen := TranslationServer.get_locale().begins_with(code)
		UiKit.paint(_languages[code], Paper.theme.pieces[3] if chosen else Paper.theme.board)


func _add_tile(row: HBoxContainer, text: String, icon: String) -> IconTile:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	row.add_child(box)
	var tile := IconTile.new(icon)
	box.add_child(tile)
	var caption := UiKit.label(text, 28, Paper.theme.card_text)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption)
	return tile


func _add_switch(column: VBoxContainer, text: String) -> SlideSwitch:
	var result := SlideSwitch.new()
	_add_row(column, text).add_child(result)
	return result


func _add_row(column: VBoxContainer, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, 78)
	row.add_theme_constant_override("separation", 14)
	var caption := UiKit.label(text, 36, Paper.theme.card_text)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	column.add_child(row)
	return row
