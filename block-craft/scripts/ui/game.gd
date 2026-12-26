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
var _over_score: Label
var _over_best: Label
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
		var colors := Journey.palette(Journey.world_of(Session.level))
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
	_end_panel.next_pressed.connect(_play_next_level)
	_end_panel.retry_pressed.connect(_new_run)
	_end_panel.help_pressed.connect(_help_after_ad)
	_end_panel.map_pressed.connect(_go_to_menu)
	add_child(_end_panel)
	_settings = SettingsPanel.new(true, not _is_daily)
	_settings.new_game_requested.connect(_new_run)
	_settings.menu_requested.connect(_go_to_menu)
	_settings.look_changed.connect(_redraw_pieces)
	add_child(_settings)

	var saved := GameState.from_dict(_saved_run())
	if saved != null and _is_daily and saved.day != Daily.today():
		saved = null
	if saved != null and _is_journey and saved.level.id != Session.level:
		saved = null
	if saved != null:
		start_state(saved)
	else:
		_new_run()
	resized.connect(_layout)
	Ads.banner_space_changed.connect(_layout)
	Ads.show_banner()
	_layout()


func _notification(what: int) -> void:
	# A call or the home button can swallow the "finger up" event.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _finger != NONE:
			_cancel_drag()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_best()
		_layout()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _settings.visible:
			_settings.hide()
		else:
			_go_to_menu()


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


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			if _finger == NONE and not state.is_over and not _settings.visible:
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


# --- Run -------------------------------------------------------------------

func _new_run() -> void:
	if _finger != NONE:
		_cancel_drag()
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


## Only levels with a piece limit show this. It turns red near the end.
func _show_pieces_left() -> void:
	var left := state.pieces_left()
	_left_label.visible = left >= 0
	_left_label.text = tr("PIECES_LEFT") % left
	var color := Paper.theme.pieces[0].darkened(0.2) if left <= 5 else Paper.theme.text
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
	_show_pieces_left()
	_goals.queue_redraw()
	_board_view.board = state.board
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
	var flying := result.cleared.duplicate()
	for cell: Vector2i in result.obstacles:
		flying[cell] = 0
	for cell: Vector2i in result.unlocked:
		flying[cell] = 1
	for cell: Vector2i in result.stars:
		_fly_star(cell)
	_effects.play_clear(flying, _board_view.position, _board_view.cell_size, landed)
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


## Goes on with 3 small pieces after a rewarded ad, once per attempt.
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


func _finish_level() -> void:
	var earned := state.level.stars_for(state.pieces_used)
	Save.journey.record_win(state.level.id, earned)
	Endless.prepare(Save.journey.highest)
	_over_tween = create_tween()
	_over_tween.tween_interval(GAME_OVER_DELAY)
	_over_tween.tween_callback(func() -> void:
		_end_panel.open_won(state.level.id, earned, state.pieces_used)
		_effects.play_confetti(_board_view.position + _board_view.size / 2.0)
		Feedback.clear(CONFETTI_CHAIN))


func _show_game_over() -> void:
	if _is_journey:
		_over_tween = create_tween()
		_over_tween.tween_interval(GAME_OVER_DELAY)
		_over_tween.tween_callback(func() -> void:
			_end_panel.open_failed(state.level.id, not state.was_helped, state.pieces_left() == 0)
			Feedback.game_over())
		return
	_over_score.text = str(state.scoring.score)
	_over_tween = create_tween()
	_over_tween.tween_interval(GAME_OVER_DELAY)
	_over_tween.tween_callback(_over_panel.show)
	_over_tween.tween_callback(Feedback.game_over)


# --- Layout ----------------------------------------------------------------

func _layout() -> void:
	if _finger != NONE:
		_cancel_drag()
	var safe := UiKit.safe_rect(self)
	var banner := Ads.banner_size()
	if banner.y > 0.0:
		Ads.place_banner(safe.get_center().x, safe.end.y)
		safe.size.y -= banner.y + BANNER_GAP
	var cell := floorf(minf(
		(safe.size.x - MARGIN * 2.0) / Board.SIZE,
		(safe.size.y - TOP_SPACE - TRAY_MIN_HEIGHT) / Board.SIZE))
	var side := cell * Board.SIZE
	_board_view.cell_size = cell
	_board_view.size = Vector2(side, side)
	_board_view.position = Vector2(
		safe.position.x + (safe.size.x - side) / 2.0, safe.position.y + TOP_SPACE)
	_board_view.queue_redraw()

	var tray_top := _board_view.position.y + side + 20.0
	_tray_rect = Rect2(_board_view.position.x, tray_top, side, safe.end.y - tray_top)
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


## Puts every remaining piece at rest in its slot.
func _show_tray() -> void:
	for slot in GameState.TRAY_SIZE:
		_kill_tween(slot)
		var view := _piece_views[slot]
		view.piece = state.tray[slot]
		view.visible = view.piece != null
		if view.visible:
			view.lifted = false
			view.scale = Vector2.ONE
			view.cell_size = _tray_cell()
			view.position = _tray_pos(slot)
	_refresh_dimming()


## New pieces slide up into place, one after the other.
func _slide_in_tray() -> void:
	for slot in GameState.TRAY_SIZE:
		var view := _piece_views[slot]
		view.position.y += 90.0
		view.scale = Vector2.ZERO
		var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(view, "position", _tray_pos(slot), DEAL_TIME).set_delay(slot * 0.06)
		tween.tween_property(view, "scale", Vector2.ONE, DEAL_TIME).set_delay(slot * 0.06)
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
	var result := state.play(_held, origin)
	if result == null:
		_cancel_drag()
		return
	var slot := _held
	_release()
	_kill_tween(slot)
	_piece_views[slot].hide()
	_board_view.queue_redraw()
	_play_move_effects(result, landed)
	if _is_daily:
		if Save.daily.report_score(state.day, state.scoring.score):
			_effects.play_confetti(_board_view.position + _board_view.size / 2.0)
			_popups.show_stamped(_board_view.position + Vector2(_board_view.size.x / 2.0, 90))
		_show_best()
	elif _is_journey:
		_goals.queue_redraw()
		_show_pieces_left()
		if state.is_won:
			_finish_level()
	elif _update_best():
		_popups.show_new_best(_board_view.position + Vector2(_board_view.size.x / 2.0, 90))
	_save_run()
	if result.dealt:
		_show_tray()
		_slide_in_tray()
	else:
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
	var made := UiKit.overlay(false)
	var column: VBoxContainer = made[1]
	var title := UiKit.label("NO_MORE_MOVES", 60, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_over_score = UiKit.label("", 120, Paper.theme.pieces[1])
	_over_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_over_score)
	_over_best = UiKit.label("", 40, Color.WHITE)
	_over_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_over_best)
	var again := UiKit.button("CONTINUE" if _is_daily else "PLAY_AGAIN", Paper.theme.pieces[2], 46)
	again.custom_minimum_size = Vector2(340, 110)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(_go_to_menu if _is_daily else _new_run)
	column.add_child(again)
	return made[0]
