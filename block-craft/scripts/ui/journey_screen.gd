extends Control
## Journey: the world map with a small header, and the level card.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"

var _map: MapView
var _card: LevelCard
var _back: Button
var _stars: Label
## Only in test builds: opens the next 50 levels.
var _skip: Button


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	Ads.hide_banner()
	Endless.prepare(Save.journey.highest)
	_map = MapView.new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.level_tapped.connect(_open_card)
	add_child(_map)

	_back = UiKit.button("MAIN_MENU", Paper.theme.pieces[3], 30)
	_back.pressed.connect(_go_back)
	add_child(_back)
	_stars = UiKit.label("", 36, Paper.theme.card_text)
	_stars.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_stars.text = str(Save.journey.total_stars())
	_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plate := UiKit.box(Paper.theme.card, 16, 8)
	# Room for the star picture.
	plate.content_margin_left = 66
	_stars.add_theme_stylebox_override("normal", plate)
	_stars.draw.connect(func() -> void:
		StarRow.draw_star(_stars, Vector2(36, _stars.size.y / 2.0), 42.0, StarRow.GOLD))
	add_child(_stars)

	if OS.is_debug_build():
		_skip = UiKit.button("TEST_SKIP", Paper.theme.pieces[4], 26)
		_skip.pressed.connect(_skip_world)
		add_child(_skip)

	_card = LevelCard.new()
	_card.play_pressed.connect(_play)
	add_child(_card)
	resized.connect(_layout)
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _card.visible:
			_card.hide()
		else:
			_go_back.call_deferred()


func _layout() -> void:
	var safe := UiKit.safe_rect(self)
	_back.size = Vector2(260, 72)
	_stars.size = Vector2(176, 64)
	var left := safe.position.x + 24.0
	var right := safe.end.x - 24.0
	var top := safe.position.y + 20.0
	_back.position = Vector2(right - _back.size.x if Save.is_rtl() else left, top)
	_stars.position = Vector2(left if Save.is_rtl() else right - _stars.size.x, top)
	if _skip != null:
		_skip.size = Vector2(300, 64)
		_skip.position = Vector2(safe.get_center().x - 150.0, safe.end.y - 84.0)
	_map.center_on(Save.journey.highest)


func _skip_world() -> void:
	for i in Journey.WORLD_SIZE:
		Save.journey.record_win(Save.journey.highest, 1)
	Save.write()
	get_tree().reload_current_scene()


func _open_card(level: int) -> void:
	_card.open(level, int(Save.journey_run.get("level", 0)) == level)


func _play(level: int) -> void:
	Session.mode = Session.JOURNEY
	Session.level = level
	get_tree().change_scene_to_file(GAME_SCENE)


func _go_back() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
