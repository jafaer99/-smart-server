extends Control
## Daily Challenge screen: month calendar, streak and today's attempt.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"

var _day: int
var _column: VBoxContainer
var _play: Button
var _info: Label


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	Ads.hide_banner()
	_day = Daily.today()
	if int(Save.daily_run.get("day", 0)) != _day:
		# Yesterday's unfinished run is over.
		Save.daily_run = {}
	Save.daily.use_shields(_day)
	Save.write()

	add_child(Paper.background())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 20)
	center.add_child(_column)
	_build()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Later: the tree is busy while it hands out this message.
		_go_back.call_deferred()
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready() and Daily.today() != _day:
		# The app was left open overnight.
		get_tree().reload_current_scene.call_deferred()


func _build() -> void:
	_add_label("DAILY", 56, Paper.theme.text)
	var streak := Save.daily.streak(_day)
	_add_label(tr("STREAK") % streak, 36, Paper.ink(Paper.theme.pieces[0]))

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(Paper.theme.card, 28, 24))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(card)
	var inside := VBoxContainer.new()
	card.add_child(inside)
	var month := UiKit.label("%s %d" % [tr("MONTH_%d" % (_day / 100 % 100)), _day / 10000], 36, Paper.theme.card_text)
	month.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inside.add_child(month)
	inside.add_child(CalendarView.new(_day, Save.daily))

	_info = _add_label("", 34, Paper.theme.text)
	_play = UiKit.button("", Paper.theme.pieces[2], 42)
	_play.custom_minimum_size = Vector2(560, 112)
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play.pressed.connect(_on_play)
	_column.add_child(_play)
	var back := UiKit.button("MAIN_MENU", Paper.theme.pieces[3], 34)
	back.custom_minimum_size = Vector2(560, 84)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_go_back)
	_column.add_child(back)
	_refresh()


func _refresh() -> void:
	var daily: Daily = Save.daily
	_info.text = tr("DAILY_TARGET") % Daily.target_score()
	if daily.attempts_left(_day) < Daily.FREE_ATTEMPTS or daily.best_today > 0:
		_info.text += "  •  " + tr("DAILY_BEST") % daily.best_today
	_play.disabled = false
	UiKit.set_icon(_play, "")
	if not Save.daily_run.is_empty():
		_play.text = "CONTINUE"
	elif daily.attempts_left(_day) > 0:
		_play.text = "DAILY_PLAY"
	elif daily.can_add_extra(_day):
		_play.text = "DAILY_EXTRA"
		UiKit.set_icon(_play, "ad")
	else:
		_play.text = "DAILY_TOMORROW"
		_play.disabled = true


func _on_play() -> void:
	var daily: Daily = Save.daily
	if Save.daily_run.is_empty() and daily.can_add_extra(_day):
		_play.disabled = true
		var watched: bool = await Ads.show_rewarded()
		if watched:
			daily.add_extra(_day)
			Save.write()
		_refresh()
		return
	Session.mode = Session.DAILY
	get_tree().change_scene_to_file(GAME_SCENE)


func _go_back() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


func _add_label(text: String, font_size: int, color: Color) -> Label:
	var result := UiKit.label(text, font_size, color)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(result)
	return result
