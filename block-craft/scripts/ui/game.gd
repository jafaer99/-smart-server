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
const NONE := -1

var state: GameState

var _board_view: BoardView
var _piece_views: Array[PieceView] = []
var _tweens: Array[Tween] = [null, null, null]
var _restart_button: Button
var _over_panel: Control
var _over_score: Label
var _score_label: Label
var _score_tween: Tween
var _shown_score: int = 0
var _chain_view: ChainView
var _popups: Popups
var _feedback: Feedback
var _over_tween: Tween
var _tray_rect: Rect2

var _finger: int = NONE
var _held: int = NONE
var _finger_pos: Vector2
var _pick_up_pos: Vector2
## 0 = still in the tray, 1 = fully lifted above the finger.
var _lift: float = 0.0


func _ready() -> void:
	_feedback = Feedback.new()
	add_child(_feedback)

	_board_view = BoardView.new()
	_board_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board_view)

	_restart_button = _make_button("إعادة")
	add_child(_restart_button)

	_score_label = Label.new()
	_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 80)
	_score_label.add_theme_color_override("font_color", Paper.TEXT)
	add_child(_score_label)
	_chain_view = ChainView.new()
	add_child(_chain_view)

	for slot in GameState.TRAY_SIZE:
		var view := PieceView.new()
		add_child(view)
		_piece_views.append(view)

	_popups = Popups.new()
	_popups.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popups.z_index = 1
	add_child(_popups)

	_over_panel = _make_over_panel()
	add_child(_over_panel)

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


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			if _finger == NONE and not state.is_over:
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
	var picker := RandomNumberGenerator.new()
	picker.randomize()
	start_state(GameState.new(picker.randi()))


func start_state(new_state: GameState) -> void:
	state = new_state
	if _over_tween != null:
		_over_tween.kill()
	_over_panel.hide()
	_board_view.board = state.board
	_board_view.stop_clear()
	_popups.clear_all()
	_chain_view.show_chain(state.scoring.chain, state.scoring.misses)
	if _score_tween != null:
		_score_tween.kill()
	_set_shown_score(state.scoring.score)
	_show_tray()


## Everything the player sees, hears and feels after a move.
func _play_move_effects(result: MoveResult) -> void:
	var scoring := state.scoring
	if _score_tween != null:
		_score_tween.kill()
	_score_tween = create_tween()
	_score_tween.tween_method(_set_shown_score, _shown_score, scoring.score, SCORE_COUNT_TIME)
	_chain_view.show_chain(scoring.chain, scoring.misses)
	if result.lines.count() == 0:
		_feedback.drop()
		return
	_feedback.clear(result.chain)
	_chain_view.pop()
	_board_view.play_clear(result.cleared)
	# Points float where the lines were; praise sits in the middle of the board.
	var sum := Vector2.ZERO
	for cell: Vector2i in result.cleared:
		sum += Vector2(cell) + Vector2(0.5, 0.5)
	var spot := _board_view.position + sum / result.cleared.size() * _board_view.cell_size
	var middle := _board_view.position + _board_view.size / 2.0
	if result.praise_level() > 0:
		_popups.show_praise(result.praise_level(), middle - Vector2(0, 60))
		spot = middle + Vector2(0, 60)
	_popups.show_points(result.line_points + result.bonus, spot)


func _set_shown_score(value: int) -> void:
	_shown_score = value
	_score_label.text = str(value)


func _show_game_over() -> void:
	_over_score.text = str(state.scoring.score)
	_over_tween = create_tween()
	_over_tween.tween_interval(GAME_OVER_DELAY)
	_over_tween.tween_callback(_over_panel.show)
	_over_tween.tween_callback(_feedback.game_over)


# --- Layout ----------------------------------------------------------------

func _layout() -> void:
	if _finger != NONE:
		_cancel_drag()
	var safe := _safe_rect()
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
	_restart_button.size = Vector2(190, 76)
	_restart_button.position = Vector2(safe.end.x - MARGIN - 190.0, safe.position.y + HEADER_TOP)
	_score_label.size = Vector2(safe.size.x - 440.0, 110)
	_score_label.position = Vector2(safe.position.x + 220.0, safe.position.y + HEADER_TOP)
	_chain_view.position = safe.position + Vector2(MARGIN, HEADER_TOP)
	_show_tray()


## The area not covered by a notch or the system bars, in game coordinates.
func _safe_rect() -> Rect2:
	var full := Rect2(Vector2.ZERO, size)
	if not OS.has_feature("mobile"):
		return full
	var to_game := get_viewport().get_screen_transform().affine_inverse()
	var safe := to_game * Rect2(DisplayServer.get_display_safe_area())
	var inside := full.intersection(safe)
	return inside if inside.has_area() else full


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
			view.cell_size = _tray_cell()
			view.position = _tray_pos(slot)
	_refresh_dimming()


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
			view.z_index = 1
			_feedback.pickup()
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
	var result := state.play(_held, _target_origin())
	if result == null:
		_cancel_drag()
		return
	var slot := _held
	_release()
	_kill_tween(slot)
	_piece_views[slot].hide()
	_board_view.queue_redraw()
	_play_move_effects(result)
	if result.dealt:
		_show_tray()
	else:
		_refresh_dimming()
	if state.is_over:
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
# Arabic text is fixed here for now; Milestone 5 moves all text to translations.
# Glyphs come from the phone's own Arabic font until a game font is added.

func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 34)
	button.pressed.connect(_new_run)
	return button


func _make_over_panel() -> Control:
	var shade := ColorRect.new()
	shade.color = Color(Paper.TEXT, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.z_index = 2
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 40)
	center.add_child(box)
	var title := Label.new()
	title.text = "لا توجد حركات أخرى"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	box.add_child(title)
	_over_score = Label.new()
	_over_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_score.add_theme_font_size_override("font_size", 120)
	_over_score.add_theme_color_override("font_color", Paper.PIECES[1])
	box.add_child(_over_score)
	var again := _make_button("العب مجددًا")
	again.custom_minimum_size = Vector2(340, 110)
	again.add_theme_font_size_override("font_size", 44)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(again)
	return shade
