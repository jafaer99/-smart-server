extends Control
## Main menu: the three modes, the best score and the settings.

const GAME_SCENE := "res://scenes/game.tscn"
const DAILY_SCENE := "res://scenes/daily.tscn"
const JOURNEY_SCENE := "res://scenes/journey.tscn"

var _settings: SettingsPanel
var _gear: GearButton
var _best: Label
var _column: VBoxContainer


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	Ads.hide_banner()
	add_child(Paper.background())
	add_child(DriftingPlanes.new())

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 26)
	center.add_child(_column)

	_column.add_child(LogoView.new())
	var title := UiKit.label("Block Craft", 92)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_column.add_child(title)
	_best = UiKit.label("", 34, Color(Paper.theme.text, 0.75))
	_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(_best)

	var has_run := GameState.from_dict(Save.classic_run) != null
	var classic := _add_mode("CLASSIC_CONTINUE" if has_run else "CLASSIC", 2)
	classic.pressed.connect(func() -> void:
		Session.mode = Session.CLASSIC
		get_tree().change_scene_to_file(GAME_SCENE))
	_add_mode("JOURNEY", 3).pressed.connect(func() -> void: get_tree().change_scene_to_file(JOURNEY_SCENE))
	_add_mode("DAILY", 4).pressed.connect(func() -> void: get_tree().change_scene_to_file(DAILY_SCENE))

	_gear = GearButton.new()
	_gear.pressed.connect(func() -> void: _settings.open())
	add_child(_gear)
	_settings = SettingsPanel.new(false)
	add_child(_settings)
	resized.connect(_layout)
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_layout()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _settings.visible:
			_settings.hide()
		else:
			get_tree().quit()


func _layout() -> void:
	_best.text = tr("BEST") % Save.best_classic
	_best.visible = Save.best_classic > 0
	var safe := UiKit.safe_rect(self)
	_gear.size = Vector2(110, 110)
	_gear.position = safe.position + Vector2(28.0 if Save.is_rtl() else safe.size.x - 138.0, 14.0)


func _add_mode(text: String, color_index: int) -> Button:
	var result := UiKit.button(text, Paper.theme.pieces[color_index], 44)
	result.custom_minimum_size = Vector2(500, 116)
	_column.add_child(result)
	return result
