extends Control
## Main menu: the three modes, the best score, the daily gift, today's missions, the shop, the
## achievements and the settings.

const GAME_SCENE := "res://scenes/game.tscn"
const DAILY_SCENE := "res://scenes/daily.tscn"
const JOURNEY_SCENE := "res://scenes/journey.tscn"
const SHOP_SCENE := "res://scenes/shop.tscn"
const ACHIEVEMENTS_SCENE := "res://scenes/achievements.tscn"
const SMALL_BUTTON := Vector2(113, 116)

var _settings: SettingsPanel
var _gear: GearButton
var _best: Label
var _column: VBoxContainer
var _chip: CoinChip
var _gift_panel: GiftPanel
var _gift: Button
var _trophies: Button
var _missions: Button
var _missions_panel: MissionsPanel


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	Ads.hide_banner()
	Save.roll_missions()
	add_child(Paper.background())
	add_child(DriftingPlanes.new())

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 22)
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

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_column.add_child(row)
	_gift = _add_small(row, "gift", 0, func() -> void: _gift_panel.open())
	_missions = _add_small(row, "missions", 2, func() -> void: _missions_panel.open())
	_add_small(row, "shop", 1, func() -> void: get_tree().change_scene_to_file(SHOP_SCENE))
	_trophies = _add_small(row, "trophy", 5, func() -> void: get_tree().change_scene_to_file(ACHIEVEMENTS_SCENE))
	_chip = CoinChip.new()
	add_child(_chip)
	_gift_panel = GiftPanel.new()
	_gift_panel.closed.connect(_refresh_dots)
	add_child(_gift_panel)

	_missions_panel = MissionsPanel.new()
	add_child(_missions_panel)

	_gear = GearButton.new()
	_gear.pressed.connect(func() -> void: _settings.open())
	add_child(_gear)
	_settings = SettingsPanel.new(false)
	add_child(_settings)
	resized.connect(_layout)
	_layout()
	Save.buttons_changed.connect(_refresh_dots)
	# Not in the very first minute: a new player should play first.
	if Save.economy.gift_ready(Daily.today()) and not Save.is_new_player():
		_gift_panel.open()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_layout()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _settings.visible:
			_settings.hide()
		elif Ads.is_open():
			return
		elif _missions_panel.visible:
			_missions_panel.hide()
		elif _gift_panel.visible:
			_gift_panel.close()
		else:
			get_tree().quit()


func _layout() -> void:
	_best.text = tr("BEST") % Save.best_classic
	_best.visible = Save.best_classic > 0
	var safe := UiKit.safe_rect(self)
	_gear.size = Vector2(110, 110)
	_gear.position = safe.position + Vector2(28.0 if Save.is_rtl() else safe.size.x - 138.0, 14.0)
	_chip.size = CoinChip.SIZE
	_chip.position = safe.position + Vector2(safe.size.x - 28.0 - _chip.size.x if Save.is_rtl() else 28.0, 34.0)


## A square button with a picture. A red dot says that something waits there.
func _add_small(row: HBoxContainer, icon: String, color: int, action: Callable) -> Button:
	var result := UiKit.button("", Paper.theme.pieces[color], 20)
	result.custom_minimum_size = SMALL_BUTTON
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var texture := UiKit.icon(icon)
	result.draw.connect(func() -> void:
		result.draw_texture_rect(texture, Rect2(result.size / 2.0 - Vector2(34, 38), Vector2(68, 68)), false)
		if _has_news(result):
			result.draw_circle(Vector2(result.size.x - 12.0, 12.0), 18.0, Color.WHITE, true, -1.0, true)
			result.draw_circle(Vector2(result.size.x - 12.0, 12.0), 13.0, Color("#E03A2F"), true, -1.0, true))
	result.pressed.connect(action)
	row.add_child(result)
	return result


func _has_news(button: Button) -> bool:
	if button == _gift:
		return Save.economy.gift_ready(Daily.today())
	if button == _missions:
		return Save.missions.has_reward()
	return button == _trophies and Save.has_reward_to_claim()


func _refresh_dots() -> void:
	_gift.queue_redraw()
	_trophies.queue_redraw()
	_missions.queue_redraw()


func _add_mode(text: String, color_index: int) -> Button:
	var result := UiKit.button(text, Paper.theme.pieces[color_index], 44)
	result.custom_minimum_size = Vector2(500, 116)
	_column.add_child(result)
	return result
