extends Control
## The play screen: board, tray of 3 draggable pieces, game over panel.
## All rules live in GameState; this script only shows them and reads fingers.

const MARGIN := 28.0
const HEADER_TOP := 14.0
const TOP_SPACE := 142.0
const TRAY_MIN_HEIGHT := 300.0
## The tray pieces sit high, close to the board, far from the banner.
const TRAY_CENTER := 150.0
## Empty space above the banner, so a drag never starts on the ad by mistake.
const BANNER_GAP := 36.0
## Below the helper buttons when there is no banner.
const BOTTOM_GAP := 24.0
## Room for the helper buttons between the tray and the banner.
const BAR_SPACE := HelperBar.BUTTON + 6.0
const TRAY_CELL_RATIO := 0.55
## The longest piece is 5 cells and must fit in one tray slot.
const LONGEST_PIECE := 5
## The held piece floats this many cells above the finger.
const LIFT_CELLS := 1.0
const PICK_UP_TIME := 0.09
const RETURN_TIME := 0.2
const DIM := Color(1, 1, 1, 0.35)
const GAME_OVER_DELAY := 0.6
const SCORE_COUNT_TIME := 0.35
## Chain level or praise level that releases confetti.
const CONFETTI_CHAIN := 5
const CONFETTI_PRAISE := 3
const DEAL_TIME := 0.28
const MENU_SCENE := "res://scenes/menu.tscn"
const DAILY_SCENE := "res://scenes/daily.tscn"
const JOURNEY_SCENE := "res://scenes/journey.tscn"
const STAR_FLY_TIME := 0.7
const NONE := -1

var state: GameState

var _is_daily: bool = Session.mode == Session.DAILY
var _is_journey: bool = Session.mode == Session.JOURNEY

var _board_view: BoardView
var _piece_views: Array[PieceView] = []
var _tweens: Array[Tween] = [null, null, null]
var _gear: GearButton
var _settings: SettingsPanel
var _over_panel: Control
## Journey only.
var _end_panel: LevelEndPanel
var _goals: GoalsView
var _left_label: Label
## Hints and boosters. Hidden in the Daily Challenge.
var _bar: HelperBar
var _help_panel: HelpPanel
var _tutorial: TutorialPanel
var _rate_panel: RatePanel
## "rotate" or "scissors" while waiting for the player to choose where.
var _tool: String = ""
## The finger that aims the scissors.
var _tool_finger: int = NONE
var _has_hint: bool = false
var _over_score: Label
var _over_coins: Label
var _over_double: Button
## Buttons of the last win or game over, for the "double" ad.
var _last_reward: int = 0
## The first steps of a new player, or null.
var _guide: Guide = null
var _guide_hand: Panel
var _guide_tween: Tween
var _over_best: Label
var _over_help: Button
var _best_label: Label
## True once this run holds the record, so "New best!" shows only once.
var _is_record: bool = false
var _score_label: Label
var _score_tween: Tween
var _shown_score: int = 0
var _chain_view: ChainView
var _popups: Popups
var _effects: PaperEffects
var _over_tween: Tween
var _tray_rect: Rect2

var _finger: int = NONE
var _held: int = NONE
var _finger_pos: Vector2
var _pick_up_pos: Vector2
## 0 = still in the tray, 1 = fully lifted above the finger.
var _lift: float = 0.0


func _ready() -> void:
	# The board is never mirrored; _layout() places the header for each language.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	var sheet := Paper.background()
	add_child(sheet)

	_board_view = BoardView.new()
	if _is_journey:
		var colors := Paper.world_colors(Journey.world_of(Session.level))
		sheet.self_modulate = colors["background"]
		_board_view.mat_color = colors["board"]
	_board_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board_view)

	_gear = GearButton.new()
	_gear.pressed.connect(_open_settings)
	add_child(_gear)

	_best_label = UiKit.label("", 26, Color(Paper.theme.text, 0.7))
	_best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_best_label)
	_score_label = UiKit.label("", 68)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_score_label)
	_goals = GoalsView.new()
	_goals.visible = _is_journey
	_score_label.visible = not _is_journey
	add_child(_goals)
	_left_label = UiKit.label("", 30)
	_left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_left_label)
	_chain_view = ChainView.new()
	add_child(_chain_view)

	for slot in GameState.TRAY_SIZE:
		var view := PieceView.new()
		add_child(view)
		_piece_views.append(view)

	_effects = PaperEffects.new()
	_effects.z_index = 1
	add_child(_effects)
	_popups = Popups.new()
	_popups.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popups.z_index = 1
	add_child(_popups)

	_over_panel = _make_over_panel()
	add_child(_over_panel)
	_end_panel = LevelEndPanel.new()
	_end_panel.z_index = 2
	_end_panel.next_pressed.connect(_leave_level.bind(_play_next_level))
	_end_panel.retry_pressed.connect(_leave_level.bind(_new_run))
	_end_panel.help_pressed.connect(_help_after_ad)
	_end_panel.map_pressed.connect(_leave_level.bind(_go_to_menu))
	_end_panel.double_pressed.connect(_double_reward)
	add_child(_end_panel)
	_bar = HelperBar.new()
	_bar.visible = not _is_daily
	_bar.helper_pressed.connect(_use_helper)
	_bar.more_pressed.connect(_open_help)
	add_child(_bar)
	move_child(_bar, _over_panel.get_index())
	_help_panel = HelpPanel.new()
	_help_panel.stock_changed.connect(_refresh_bar)
	add_child(_help_panel)
	_tutorial = TutorialPanel.new()
	add_child(_tutorial)
	_rate_panel = RatePanel.new()
	add_child(_rate_panel)
	_settings = SettingsPanel.new(true, not _is_daily)
	_settings.new_game_requested.connect(_new_run)
	_settings.menu_requested.connect(_go_to_menu)
	_settings.look_changed.connect(_redraw_pieces)
	add_child(_settings)

	if Save.is_new_player() and not Save.seen.has("guide"):
		_start_guide()
	else:
		_begin()
	resized.connect(_layout)
	Ads.banner_space_changed.connect(_layout)
	Ads.show_banner()
	_layout()


## Goes on with the saved run, or starts a new one.
func _begin() -> void:
	var saved := GameState.from_dict(_saved_run())
	if saved != null and _is_daily and saved.day != Daily.today():
		saved = null
	if saved != null and _is_journey and saved.level.id != Session.level:
		saved = null
	if saved != null:
		start_state(saved)
	else:
		_new_run()
	if not _is_daily:
		_tutorial.show_new(state.level)


func _notification(what: int) -> void:
	# A call or the home button can swallow the "finger up" event.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _finger != NONE:
			_cancel_drag()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_best()
		_layout()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if Ads.is_open() or _tutorial.visible:
			return
		if _settings.visible:
			_settings.hide()
		elif _rate_panel.visible:
			_rate_panel.hide()
		elif _help_panel.visible:
			_help_panel.hide()
		elif _tool != "":
			_set_tool("")
		else:
			_go_to_menu.call_deferred()


## The run is already saved after every move.
func _go_to_menu() -> void:
	var target := MENU_SCENE
	if _is_daily:
		target = DAILY_SCENE
	elif _is_journey:
		target = JOURNEY_SCENE
	get_tree().change_scene_to_file(target)


func _redraw_pieces() -> void:
	_board_view.queue_redraw()
	for view: PieceView in _piece_views:
		view.queue_redraw()


func _is_covered() -> bool:
	return _settings.visible or _help_panel.visible or _tutorial.visible or Ads.is_open()


func _input(event: InputEvent) -> void:
	if _tool != "":
		if not _is_covered():
			_tool_input(event)
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			if _finger == NONE and not state.is_over and not _is_covered():
				_start_drag(touch.index, touch.position)
		elif touch.index == _finger:
			_finger_pos = touch.position
			if touch.canceled:
				_cancel_drag()
			else:
				_drop()
		return
	var drag := event as InputEventScreenDrag
	if drag != null and drag.index == _finger:
		_finger_pos = drag.position
		_update_drag()


# --- Helpers ---------------------------------------------------------------

## Three moves on prepared boards, then the real run. Nothing here is saved.
func _start_guide() -> void:
	_guide = Guide.new()
	_guide_hand = Panel.new()
	_guide_hand.size = Vector2(64, 64)
	_guide_hand.z_index = 2
	_guide_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.box(Color(1, 1, 1, 0.75), 32, 0)
	style.set_border_width_all(5)
	style.border_color = Color(Paper.theme.card_text, 0.8)
	_guide_hand.add_theme_stylebox_override("panel", style)
	add_child(_guide_hand)
	_bar.hide()
	start_state(GameState.new(1))
	_show_guide_step()


func _show_guide_step() -> void:
	if _guide.is_done():
		_guide = null
		_guide_hand.queue_free()
		Save.seen.append("guide")
		Save.write()
		_bar.visible = not _is_daily
		_begin()
		_layout()
		return
	_guide.prepare(state)
	start_state(state)
	_board_view.set_hint(state.tray[Guide.SLOT], _guide.target())
	_show_pieces_left()
	_move_guide_hand()


## A finger mark that shows the drag again and again.
func _move_guide_hand() -> void:
	if _guide_tween != null:
		_guide_tween.kill()
	if _guide == null or _guide.is_done() or state.tray[Guide.SLOT] == null:
		return
	var half := _guide_hand.size / 2.0
	var from := _tray_pos(Guide.SLOT) + Vector2(state.tray[Guide.SLOT].size) * _tray_cell() / 2.0
	# The finger stays below the piece, as in a real drag.
	var to := _board_view.position + (Vector2(_guide.target()) + Vector2(state.tray[Guide.SLOT].size) * Vector2(0.5, 1.0) + Vector2(0, LIFT_CELLS)) * _board_view.cell_size
	_guide_hand.show()
	_guide_tween = create_tween().set_loops()
	_guide_tween.tween_property(_guide_hand, "position", from - half, 0.0)
	_guide_tween.tween_property(_guide_hand, "modulate:a", 1.0, 0.2).from(0.0)
	_guide_tween.tween_property(_guide_hand, "position", to - half, 0.9).set_trans(Tween.TRANS_SINE)
	_guide_tween.tween_property(_guide_hand, "modulate:a", 0.0, 0.3)
	_guide_tween.tween_interval(0.4)


func _drop_in_guide(origin: Vector2i, landed: Vector2) -> void:
	if origin != _guide.target():
		_cancel_drag()
		return
	var slot := _held
	var result := state.play(slot, origin)
	_release()
	_kill_tween(slot)
	# The state deals a new piece, but the guide brings its own.
	state.tray.assign([null, null, null])
	_guide.step += 1
	_clear_hint()
	_guide_tween.kill()
	_guide_hand.hide()
	_show_tray()
	_board_view.queue_redraw()
	_play_move_effects(result, landed)
	_show_pieces_left()
	_over_tween = create_tween()
	_over_tween.tween_interval(GAME_OVER_DELAY * 2.0)
	_over_tween.tween_callback(_show_guide_step)


func _refresh_bar() -> void:
	_bar.refresh(Save.helpers, _tool)


func _open_help() -> void:
	if state.is_over or _is_covered():
		return
	if _finger != NONE:
		_cancel_drag()
	_set_tool("")
	_help_panel.open()


func _use_helper(name: String) -> void:
	if _guide != null or state.is_over or _is_covered() or _finger != NONE:
		return
	Feedback.pickup()
	if _tool == name:
		_set_tool("")
		return
	_set_tool("")
	if Save.helpers.count(name) == 0:
		_help_panel.open()
		return
	match name:
		"hint":
			_show_hint()
		"swap":
			_spend(name)
			state.swap()
			_clear_hint()
			_show_tray()
			for slot in GameState.TRAY_SIZE:
				_slide_in(slot)
			_save_run()
		_:
			_set_tool(name)


## Takes one helper from the stock.
func _spend(name: String) -> void:
	Save.helpers.use(name)
	Save.economy.count_up("helpers")
	Save.write()
	_refresh_bar()


func _set_tool(name: String) -> void:
	_tool = name
	_tool_finger = NONE
	_board_view.set_highlight([])
	_refresh_bar()
	_show_pieces_left()


func _show_hint() -> void:
	# Asking again before the next move shows the same hint and costs nothing.
	if _has_hint:
		return
	var move := SolverBot.new().best_move(state)
	if move.is_empty():
		return
	_spend("hint")
	_has_hint = true
	_board_view.set_hint(state.tray[move[0]], move[1])
	_pop_piece(move[0])


func _clear_hint() -> void:
	_has_hint = false
	_board_view.set_hint(null)


func _tool_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if _tool == "rotate":
		if touch == null or not touch.pressed:
			return
		for slot in GameState.TRAY_SIZE:
			if _slot_rect(slot).has_point(touch.position) and state.rotate(slot):
				_spend("rotate")
				_set_tool("")
				_clear_hint()
				_rest_slot(slot)
				_refresh_dimming()
				_pop_piece(slot)
				_save_run()
				return
		return
	# Scissors: aim with the finger, cut when it is lifted.
	var drag := event as InputEventScreenDrag
	if touch != null and touch.pressed and _tool_finger == NONE:
		if Rect2(_board_view.position, _board_view.size).has_point(touch.position):
			_tool_finger = touch.index
			_board_view.set_highlight(GameState.cut_area(_cell_at(touch.position)))
	elif drag != null and drag.index == _tool_finger:
		_board_view.set_highlight(GameState.cut_area(_cell_at(drag.position)))
	elif touch != null and not touch.pressed and touch.index == _tool_finger:
		if touch.canceled:
			_tool_finger = NONE
			_board_view.set_highlight([])
		else:
			_cut(_cell_at(touch.position))


func _cell_at(pos: Vector2) -> Vector2i:
	var cell := Vector2i(((pos - _board_view.position) / _board_view.cell_size).floor())
	return cell.clamp(Vector2i.ZERO, Vector2i.ONE * (Board.SIZE - 1))


func _cut(cell: Vector2i) -> void:
	var result := state.cut(cell)
	if result == null:
		_tool_finger = NONE
		_board_view.set_highlight([])
		return
	_spend("scissors")
	_set_tool("")
	_clear_hint()
	_board_view.queue_redraw()
	_fly_cleared(result, _board_view.position + (Vector2(cell) + Vector2(0.5, 0.5)) * _board_view.cell_size)
	Feedback.clear(1)
	_refresh_dimming()
	if _is_journey:
		_after_journey_move()
	_save_run()


## A small jump that points at a tray piece.
func _pop_piece(slot: int) -> void:
	var view := _piece_views[slot]
	_kill_tween(slot)
	var home := _tray_pos(slot)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		tween.tween_property(view, "position", home - Vector2(0, 26), 0.14)
		tween.tween_property(view, "position", home, 0.14)
	_tweens[slot] = tween


func _after_journey_move() -> void:
	_goals.queue_redraw()
	_show_pieces_left()
	if state.is_won:
		_finish_level()


# --- Run -------------------------------------------------------------------

func _new_run() -> void:
	if _finger != NONE:
		_cancel_drag()
	if _guide != null:
		return
	if state != null and not _is_daily and not _is_journey:
		_pay_classic()
	if _is_journey:
		# The same level always deals the same pieces.
		var level := LevelSource.load_level(Session.level)
		start_state(GameState.new(level.run_seed, 0, level))
		_save_run()
		return
	if _is_daily:
		var day := Daily.today()
		var allowed: bool = Save.daily.start_attempt(day)
		start_state(GameState.new(day, day))
		if allowed:
			_save_run()
		else:
			_go_to_menu.call_deferred()
		return
	var picker := RandomNumberGenerator.new()
	picker.randomize()
	start_state(GameState.new(picker.randi()))
	_save_run()


func _saved_run() -> Dictionary:
	if _is_daily:
		return Save.daily_run
	return Save.journey_run if _is_journey else Save.classic_run


func _save_run() -> void:
	var run := {} if state.is_over else state.to_dict()
	if _is_daily:
		Save.daily_run = run
	elif _is_journey:
		Save.journey_run = run
	else:
		Save.classic_run = run
	Save.write()


func _open_settings() -> void:
	if _finger != NONE:
		_cancel_drag()
	_settings.open()


## Keeps the best score up to date. Returns true the moment the record falls.
func _update_best() -> bool:
	if state.scoring.score <= Save.best_classic:
		return false
	Save.best_classic = state.scoring.score
	_show_best()
	var just_beaten := not _is_record
	_is_record = true
	return just_beaten


## The line above the tray: pieces left in levels with a limit (red near the
## end), or what to do with the chosen booster.
func _show_pieces_left() -> void:
	if _guide != null:
		_left_label.visible = true
		_left_label.text = "WELL_DONE" if state.tray[Guide.SLOT] == null else "GUIDE_%d" % _guide.step
		_left_label.add_theme_color_override("font_color", Paper.theme.text)
		return
	var left := state.pieces_left()
	_left_label.visible = left >= 0 or _tool != ""
	_left_label.text = tr("PIECES_LEFT") % left if _tool == "" else tr("CHOOSE_" + _tool)
	var color := Paper.ink(Paper.theme.pieces[0]) if left <= 5 and _tool == "" else Paper.theme.text
	_left_label.add_theme_color_override("font_color", color)


func _show_best() -> void:
	if _is_journey:
		_best_label.text = tr("LEVEL") % state.level.id
		return
	if _is_daily:
		_best_label.text = tr("DAILY_TARGET") % Daily.target_score()
		_over_best.text = tr("DAILY_STAMPED") if Save.daily.stamps.has(state.day) else _best_label.text
		return
	_best_label.text = tr("BEST") % Save.best_classic
	_over_best.text = _best_label.text


func start_state(new_state: GameState) -> void:
	state = new_state
	if _over_tween != null:
		_over_tween.kill()
	_over_panel.hide()
	_end_panel.hide()
	_goals.state = state
	_goals.queue_redraw()
	_board_view.board = state.board
	_clear_hint()
	_set_tool("")
	_effects.clear_all()
	_popups.clear_all()
	_chain_view.show_chain(state.scoring.chain, state.scoring.misses)
	if _score_tween != null:
		_score_tween.kill()
	_set_shown_score(state.scoring.score)
	# With no record yet, the very first run should not celebrate every move.
	_is_record = Save.best_classic == 0 or state.scoring.score >= Save.best_classic
	_show_best()
	_show_tray()


## Everything the player sees, hears and feels after a move.
func _play_move_effects(result: MoveResult, landed: Vector2) -> void:
	var scoring := state.scoring
	if _score_tween != null:
		_score_tween.kill()
	_score_tween = create_tween()
	_score_tween.tween_method(_set_shown_score, _shown_score, scoring.score, SCORE_COUNT_TIME)
	_chain_view.show_chain(scoring.chain, scoring.misses)
	if result.lines.count() == 0:
		Feedback.drop()
		return
	Feedback.clear(result.chain)
	_chain_view.pop()
	_fly_cleared(result, landed)
	# Points float where the lines were; praise sits in the middle of the board.
	var sum := Vector2.ZERO
	for cell: Vector2i in result.cleared:
		sum += Vector2(cell) + Vector2(0.5, 0.5)
	var spot := _board_view.position + sum / result.cleared.size() * _board_view.cell_size
	var middle := _board_view.position + _board_view.size / 2.0
	if result.chain >= CONFETTI_CHAIN or result.praise_level() >= CONFETTI_PRAISE:
		_effects.play_confetti(middle)
	if result.praise_level() > 0:
		_popups.show_praise(result.praise_level(), middle - Vector2(0, 60))
		spot = middle + Vector2(0, 60)
	_popups.show_points(result.line_points + result.bonus, spot)


## Cleared squares and removed obstacles fly away as paper planes.
func _fly_cleared(result: MoveResult, landed: Vector2) -> void:
	var flying := result.cleared.duplicate()
	for cell: Vector2i in result.obstacles:
		flying[cell] = 0
	for cell: Vector2i in result.unlocked:
		flying[cell] = 1
	for cell: Vector2i in result.stars:
		_fly_star(cell)
	_effects.play_clear(flying, _board_view.position, _board_view.cell_size, landed)


## A collected star flies from the board to its goal in the header.
func _fly_star(cell: Vector2i) -> void:
	var star := TextureRect.new()
	star.texture = Paper.theme.star
	star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.modulate = StarRow.GOLD
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.size = Vector2.ONE * _board_view.cell_size
	star.z_index = 1
	star.position = _board_view.position + Vector2(cell) * _board_view.cell_size
	add_child(star)
	var target := _goals.position + Vector2(_goals.size.x / 2.0, GoalsView.ICON / 2.0)
	for i in state.level.goals.size():
		if state.level.goals[i]["type"] == "stars":
			target = _goals.position + _goals.icon_center(i)
	var tween := star.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(star, "position", target - Vector2.ONE * GoalsView.ICON / 2.0, STAR_FLY_TIME)
	tween.tween_property(star, "size", Vector2.ONE * GoalsView.ICON, STAR_FLY_TIME)
	tween.chain().tween_callback(star.queue_free)


func _set_shown_score(value: int) -> void:
	_shown_score = value
	_score_label.text = str(value)


## Goes on with 3 small pieces after a rewarded ad, once per run.
func _help_after_ad() -> void:
	var watched: bool = await Ads.show_rewarded()
	if not watched or not state.is_over or state.was_helped:
		return
	state.help()
	start_state(state)
	_save_run()
	if state.is_over:
		_show_game_over()


func _play_next_level() -> void:
	var next := state.level.id + 1
	if LevelSource.load_level(next) == null or Journey.world_of(next) != Journey.world_of(Session.level):
		# A new world starts on the map.
		_go_to_menu()
		return
	Session.level = next
	_new_run()
	_tutorial.show_new(state.level)


func _finish_level() -> void:
	var earned := state.level.stars_for(state.pieces_used)
	var id := state.level.id
	var before: int = Save.journey.stars_of(id)
	_last_reward = Economy.win_reward(id, before, earned)
	var chest := ""
	if before == 0 and id % Journey.WORLD_SIZE == 0:
		var world := Journey.world_of(id)
		chest = Economy.chest_booster(world)
		Save.helpers.add(chest)
		_last_reward += int(Economy.config()["world_chest"])
		_refresh_bar()
	Save.count_mission("wins")
	Save.earn(_last_reward)
	Save.journey.record_win(state.level.id, earned)
	Endless.prepare(Save.journey.highest)
	_over_tween = create_tween()
	_over_tween.tween_interval(GAME_OVER_DELAY)
	_over_tween.tween_callback(func() -> void:
		_end_panel.open_won(id, earned, state.pieces_used, _last_reward, chest)
		_effects.play_confetti(_board_view.position + _board_view.size / 2.0)
		Feedback.clear(CONFETTI_CHAIN))
	if earned == 3 and RatePanel.is_due():
		_over_tween.tween_interval(RatePanel.WAIT)
		_over_tween.tween_callback(func() -> void:
			if _end_panel.visible and not Ads.is_open():
				_rate_panel.open())


## One Button for every 100 points, paid once.
func _pay_classic() -> void:
	var total := Economy.classic_reward(state.scoring.score)
	_last_reward = total - state.buttons_paid
	state.buttons_paid = total
	if _last_reward > 0:
		Save.earn(_last_reward)


## Pays the last reward once more after a rewarded ad.
func _double_reward() -> void:
	var amount := _last_reward
	var watched: bool = await Ads.show_rewarded()
	if not watched or amount <= 0:
		return
	_last_reward = 0
	Save.earn(amount)
	Feedback.clear(CONFETTI_CHAIN)
	if _is_journey:
		_end_panel.show_doubled(amount * 2)
	else:
		_over_coins.text = "+%d" % (amount * 2)
		_over_double.hide()


## A moment to see the board, then an ad, then the panel.
func _after_loss(show_panel: Callable) -> void:
	var lost := state
	Feedback.game_over()
	_over_tween = create_tween()
	_over_tween.tween_interval(GAME_OVER_DELAY)
	_over_tween.tween_callback(func() -> void:
		await Ads.show_interstitial("loss")
		if state == lost and state.is_over:
			show_panel.call())


## Buttons of the end panel. After a win the ad comes here, between two levels;
## after a loss it was already shown.
func _leave_level(action: Callable) -> void:
	if Ads.is_open():
		return
	if state.is_won:
		await Ads.show_interstitial("win")
	action.call()


func _show_game_over() -> void:
	if _is_journey:
		_after_loss(func() -> void:
			_end_panel.open_failed(state.level.id, not state.was_helped, state.pieces_left() == 0))
		return
	_over_score.text = str(state.scoring.score)
	_over_help.visible = not _is_daily and not state.was_helped
	if not _is_daily:
		_pay_classic()
	_over_coins.text = "+%d" % _last_reward
	_over_coins.get_parent().visible = _last_reward > 0
	_over_double.visible = _last_reward > 0
	_after_loss(_over_panel.show)


# --- Layout ----------------------------------------------------------------

func _layout() -> void:
	if _finger != NONE:
		_cancel_drag()
	var safe := UiKit.safe_rect(self)
	var banner := Ads.banner_size()
	if banner.y > 0.0:
		Ads.place_banner(safe.get_center().x, safe.end.y)
		safe.size.y -= banner.y + BANNER_GAP
	else:
		safe.size.y -= BOTTOM_GAP
	var bar_space := 0.0 if _is_daily else BAR_SPACE
	var cell := floorf(minf(
		(safe.size.x - MARGIN * 2.0) / Board.SIZE,
		(safe.size.y - TOP_SPACE - TRAY_MIN_HEIGHT - bar_space) / Board.SIZE))
	var side := cell * Board.SIZE
	_board_view.cell_size = cell
	_board_view.size = Vector2(side, side)
	_board_view.position = Vector2(
		safe.position.x + (safe.size.x - side) / 2.0, safe.position.y + TOP_SPACE)
	_board_view.queue_redraw()

	var tray_top := _board_view.position.y + side + 20.0
	_tray_rect = Rect2(_board_view.position.x, tray_top, side, safe.end.y - tray_top - bar_space)
	_bar.position = Vector2(_board_view.position.x, safe.end.y - HelperBar.BUTTON)
	_bar.size = Vector2(side, HelperBar.BUTTON)
	_bar.arrange()
	_left_label.size = Vector2(side, 40)
	_left_label.position = Vector2(_board_view.position.x, tray_top - 6.0)
	var top := safe.position.y + HEADER_TOP
	_best_label.size = Vector2(safe.size.x - 440.0, 34)
	_best_label.position = Vector2(safe.position.x + 220.0, top - 6.0)
	_score_label.size = Vector2(safe.size.x - 440.0, 84)
	_score_label.position = Vector2(safe.position.x + 220.0, top + 28.0)
	_goals.size = _score_label.size
	_goals.position = _score_label.position + Vector2(0, 4)
	# Arabic reads right to left, so the two corners swap.
	_gear.size = Vector2(110, 110)
	var left := safe.position.x + MARGIN
	var right := safe.end.x - MARGIN
	_gear.position = Vector2(left if Save.is_rtl() else right - _gear.size.x, top)
	_chain_view.position = Vector2(right - _chain_view.size.x if Save.is_rtl() else left, top)
	_show_tray()
	if _guide != null:
		_move_guide_hand()


# --- Tray ------------------------------------------------------------------

func _slot_rect(slot: int) -> Rect2:
	var width := _tray_rect.size.x / GameState.TRAY_SIZE
	return Rect2(_tray_rect.position + Vector2(width * slot, 0), Vector2(width, _tray_rect.size.y))


func _tray_cell() -> float:
	return minf(_board_view.cell_size * TRAY_CELL_RATIO,
		_slot_rect(0).size.x * 0.92 / LONGEST_PIECE)


func _tray_pos(slot: int) -> Vector2:
	var slot_rect := _slot_rect(slot)
	var center := Vector2(slot_rect.get_center().x,
		slot_rect.position.y + minf(TRAY_CENTER, slot_rect.size.y / 2.0))
	return center - Vector2(state.tray[slot].size) * _tray_cell() / 2.0


## Puts every piece at rest in its slot.
func _show_tray() -> void:
	for slot in GameState.TRAY_SIZE:
		_rest_slot(slot)
	_refresh_dimming()


func _rest_slot(slot: int) -> void:
	_kill_tween(slot)
	var view := _piece_views[slot]
	view.piece = state.tray[slot]
	view.visible = view.piece != null
	if view.visible:
		view.lifted = false
		view.scale = Vector2.ONE
		view.cell_size = _tray_cell()
		view.position = _tray_pos(slot)


## A new piece slides up into place.
func _slide_in(slot: int) -> void:
	var view := _piece_views[slot]
	view.position.y += 90.0
	view.scale = Vector2.ZERO
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(view, "position", _tray_pos(slot), DEAL_TIME)
	tween.tween_property(view, "scale", Vector2.ONE, DEAL_TIME)
	_tweens[slot] = tween


func _refresh_dimming() -> void:
	for slot in GameState.TRAY_SIZE:
		_piece_views[slot].modulate = Color.WHITE if state.fits(slot) else DIM


# --- Dragging --------------------------------------------------------------

func _start_drag(finger: int, pos: Vector2) -> void:
	for slot in GameState.TRAY_SIZE:
		if state.tray[slot] != null and _slot_rect(slot).has_point(pos):
			_kill_tween(slot)
			_finger = finger
			_held = slot
			_finger_pos = pos
			var view := _piece_views[slot]
			_pick_up_pos = view.position
			view.lifted = true
			view.scale = Vector2.ONE
			view.z_index = 1
			Feedback.pickup()
			_tweens[slot] = create_tween()
			_tweens[slot].tween_method(_set_lift, 0.0, 1.0, PICK_UP_TIME)
			return


func _set_lift(value: float) -> void:
	_lift = value
	_update_drag()


## Where the held piece's top-left corner goes once fully lifted.
func _held_pos() -> Vector2:
	var cell := _board_view.cell_size
	var piece_px := Vector2(state.tray[_held].size) * cell
	return _finger_pos - Vector2(piece_px.x / 2.0, piece_px.y + LIFT_CELLS * cell)


## The board cell nearest to the held piece's top-left cell.
func _target_origin() -> Vector2i:
	return Vector2i(((_held_pos() - _board_view.position) / _board_view.cell_size).round())


func _update_drag() -> void:
	var view := _piece_views[_held]
	view.cell_size = lerpf(_tray_cell(), _board_view.cell_size, _lift)
	view.position = _pick_up_pos.lerp(_held_pos(), _lift)
	var origin := _target_origin()
	if state.board.can_place(state.tray[_held], origin):
		_board_view.set_ghost(state.tray[_held], origin)
	else:
		_board_view.set_ghost(null)


func _drop() -> void:
	var origin := _target_origin()
	var landed := _board_view.position + (Vector2(origin) + Vector2(state.tray[_held].size) / 2.0) * _board_view.cell_size
	if _guide != null:
		_drop_in_guide(origin, landed)
		return
	var result := state.play(_held, origin)
	if result == null:
		_cancel_drag()
		return
	var slot := _held
	_release()
	_kill_tween(slot)
	_piece_views[slot].hide()
	_clear_hint()
	_board_view.queue_redraw()
	_play_move_effects(result, landed)
	Save.economy.count_up("lines", result.lines.count())
	Save.economy.raise_to("chain", state.scoring.chain)
	if result.board_empty:
		Save.economy.count_up("empty")
	Save.count_mission("pieces")
	Save.count_mission("points", result.total)
	Save.count_mission("lines", result.lines.count())
	if result.lines.count() > 1:
		Save.count_mission("doubles")
	Save.raise_mission("chain", state.scoring.chain)
	if _is_daily:
		if Save.daily.report_score(state.day, state.scoring.score):
			_effects.play_confetti(_board_view.position + _board_view.size / 2.0)
			_popups.show_stamped(_board_view.position + Vector2(_board_view.size.x / 2.0, 90))
			if Save.daily.full_months.has(state.day / 100) and not Save.owns_theme("stamp"):
				Save.economy.themes.append("stamp")
				Toast.show_text("STAMP_THEME_WON")
			Reminder.refresh()
		_show_best()
	elif _is_journey:
		_after_journey_move()
	elif _update_best():
		_popups.show_new_best(_board_view.position + Vector2(_board_view.size.x / 2.0, 90))
	_save_run()
	_rest_slot(slot)
	if state.tray[slot] != null:
		_slide_in(slot)
	_refresh_dimming()
	if state.is_over and not state.is_won:
		_show_game_over()


## Sends the held piece smoothly back to the tray.
func _cancel_drag() -> void:
	var slot := _held
	var view := _piece_views[slot]
	_release()
	_kill_tween(slot)
	view.lifted = false
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(view, "position", _tray_pos(slot), RETURN_TIME)
	tween.tween_property(view, "cell_size", _tray_cell(), RETURN_TIME)
	_tweens[slot] = tween


func _release() -> void:
	_piece_views[_held].z_index = 0
	_finger = NONE
	_held = NONE
	_board_view.set_ghost(null)


func _kill_tween(slot: int) -> void:
	if _tweens[slot] != null:
		_tweens[slot].kill()
		_tweens[slot] = null


# --- Widgets ---------------------------------------------------------------

func _make_over_panel() -> Control:
	var window := PaperWindow.new("NO_MORE_MOVES")
	window.closed.connect(_go_to_menu)
	window.hide()
	_over_score = window.add_text("", 110, Paper.theme.pieces[0])
	_over_best = window.add_text("", 36)
	var coins := UiKit.coins("", 46)
	_over_coins = coins.get_child(1)
	window.card.add_child(coins)
	window.add_share(func() -> String:
		return tr("SHARE_DAILY" if _is_daily else "SHARE_SCORE") % state.scoring.score)
	_over_double = window.add_button("DOUBLE_REWARD", Paper.theme.pieces[5], _double_reward, "ad")
	_over_help = window.add_button("HELP_PIECES", Paper.theme.pieces[1], _help_after_ad, "ad")
	if _is_daily:
		window.add_button("CONTINUE", Paper.theme.pieces[2], _go_to_menu)
	else:
		var pair := window.add_row()
		window.add_button("PLAY_AGAIN", Paper.theme.pieces[2], _new_run, "rotate", pair)
		window.add_button("HOME", Paper.theme.pieces[3], _go_to_menu, "home", pair)
	return window
