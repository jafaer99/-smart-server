extends SceneTree
## Headless tests. Run from the project folder:
##   godot --headless -s tests/run_tests.gd
## Exit code is 0 when everything passes.

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_test_piece()
	_test_board()
	_test_lines()
	_test_scoring()
	_test_pieces_data()
	_test_dealer()
	_test_run()
	await _test_dragging()
	# Let the freed scene and its sounds go away before quitting.
	await create_timer(0.2).timeout
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAILED: " + what)


func _test_piece() -> void:
	var l := Piece.from_rows(["X.", "X.", "XX"], 2)
	check(l.cells.size() == 4, "L has 4 cells")
	check(l.size == Vector2i(2, 3), "L is 2x3")


func _test_board() -> void:
	var board := Board.new()
	var square := Piece.from_rows(["XX", "XX"], 1)
	check(board.can_place(square, Vector2i(6, 6)), "fits in the corner")
	check(not board.can_place(square, Vector2i(7, 6)), "right edge blocks")
	check(not board.can_place(square, Vector2i(-1, 0)), "left edge blocks")
	check(board.place(square, Vector2i(0, 0)), "place works")
	check(board.get_cell(Vector2i(1, 1)) == 1, "cell keeps its color")
	check(not board.place(square, Vector2i(1, 1)), "overlap is refused")
	check(board.is_empty_at(Vector2i(2, 2)), "refused drop changes nothing")

	# Checkerboard: a single fits, a domino does not.
	board.clear()
	var single := Piece.from_rows(["X"], 0)
	for y in Board.SIZE:
		for x in Board.SIZE:
			if (x + y) % 2 == 0:
				board.place(single, Vector2i(x, y))
	check(board.fits_anywhere(single), "single fits on a checkerboard")
	check(not board.fits_anywhere(Piece.from_rows(["XX"], 0)), "domino does not")


## Fills a rectangle of cells, one single square at a time.
func _fill(board: Board, area: Rect2i) -> void:
	var single := Piece.from_rows(["X"], 3)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			board.place(single, Vector2i(x, y))


func _test_lines() -> void:
	var board := Board.new()
	var single := Piece.from_rows(["X"], 0)
	# Row 2 and column 5 are full except for the cell where they cross.
	_fill(board, Rect2i(0, 2, 5, 1))
	_fill(board, Rect2i(6, 2, 2, 1))
	_fill(board, Rect2i(5, 0, 1, 2))
	_fill(board, Rect2i(5, 3, 1, 5))
	_fill(board, Rect2i(0, 7, 1, 1))
	check(board.full_lines().count() == 0, "nothing full yet")
	var preview := board.lines_after(single, Vector2i(5, 2))
	check(preview.rows == [2] and preview.cols == [5], "preview finds the row and the column")
	check(board.is_empty_at(Vector2i(5, 2)), "preview changes nothing")
	board.place(single, Vector2i(5, 2))
	check(board.clear_lines(board.full_lines()).size() == 15, "crossing cell is counted once")
	check(board.is_empty_at(Vector2i(0, 2)) and board.is_empty_at(Vector2i(5, 7)), "both lines are empty")
	check(not board.is_empty_at(Vector2i(0, 7)), "other cells stay")


## Scores a pretend move with the given number of cleared rows.
func _score_move(scoring: Scoring, line_count: int, empty: bool = false) -> MoveResult:
	var result := MoveResult.new()
	result.lines = Lines.new()
	for i in line_count:
		result.lines.rows.append(i)
	result.board_empty = empty
	scoring.apply(result, 4)
	return result


func _test_scoring() -> void:
	var expected: Array[int] = [0, 10, 30, 60, 100, 150, 200, 250]
	for i in expected.size():
		check(Scoring.points_for_lines(i) == expected[i], "points for %d lines" % i)

	var scoring := Scoring.new()
	check(_score_move(scoring, 0).total == 4 and scoring.chain == 0, "placing scores 1 per cell")
	check(_score_move(scoring, 1).total == 14, "first clear is not multiplied")
	_score_move(scoring, 1)
	_score_move(scoring, 1)
	check(_score_move(scoring, 2).line_points == 120, "2 lines at chain x4 give 120")
	_score_move(scoring, 0)
	_score_move(scoring, 0)
	check(scoring.chain == 4 and scoring.misses == 2, "chain survives 2 misses")
	_score_move(scoring, 1)
	check(scoring.chain == 5 and scoring.misses == 0, "a clear resets the misses")
	for i in 3:
		_score_move(scoring, 0)
	check(scoring.chain == 0, "chain breaks after 3 misses")
	for i in 12:
		_score_move(scoring, 1)
	check(scoring.chain == 10, "chain stops at x10")
	var full := _score_move(scoring, 1, true)
	check(full.bonus == 300 and full.total == 4 + 100 + 300, "empty board bonus is not multiplied")
	check(full.praise_level() == 4 and _score_move(scoring, 2).praise_level() == 1, "praise levels")
	check(_score_move(scoring, 1).praise_level() == 0, "no praise for one line")


func _test_pieces_data() -> void:
	var orientations := {
		"single": 1, "domino": 2, "line3": 2, "corner3": 4, "square2": 1, "line4": 2,
		"l4": 8, "t4": 4, "sz4": 4, "line5": 2, "corner5": 4, "rect6": 2, "square3": 1,
	}
	var found := {}
	var shapes := {}
	for entry: PieceLibrary.Entry in PieceLibrary.entries():
		found[entry.family] = found.get(entry.family, 0) + 1
		shapes[str(entry.piece.cells)] = true
	check(found == orientations, "every family has the right orientations")
	check(shapes.size() == 37, "37 different shapes")
	check(PieceLibrary.create("rect6_0", 4).cells.size() == 6, "pieces can be made by id")


func _tray_ids(tray: Array[Piece]) -> Array[String]:
	var ids: Array[String] = []
	for piece: Piece in tray:
		ids.append("%s/%d" % [piece.id, piece.color])
	return ids


func _test_dealer() -> void:
	check(StableHash.of_ints([1]) == StableHash.of_ints([1]) and StableHash.of_ints([1, 2]) != StableHash.of_ints([2, 1]), "stable hash")
	var empty := Board.new()

	# Same seed, same pieces; and an unusual board only changes its own tray.
	var a := Dealer.new(20261225)
	var b := Dealer.new(20261225)
	var crowded := Board.new()
	for y in Board.SIZE:
		for x in Board.SIZE:
			if (x + y) % 2 == 0:
				crowded.place(Piece.from_rows(["X"], 0), Vector2i(x, y))
	var same := true
	for i in 50:
		same = same and _tray_ids(a.deal(empty, 0.0)) == _tray_ids(b.deal(empty, 0.0))
	check(same, "same seed gives the same 50 trays")
	a.deal(crowded, 0.0)
	b.deal(empty, 0.0)
	check(_tray_ids(a.deal(empty, 0.0)) == _tray_ids(b.deal(empty, 0.0)), "later trays stay the same")
	check(_tray_ids(Dealer.new(1).deal(empty, 0.0)) != _tray_ids(Dealer.new(2).deal(empty, 0.0)), "other seed, other pieces")

	_check_weights(0.0, "start")
	_check_weights(1.0, "late")
	check(PieceLibrary.progress_for(1500) == 0.5 and PieceLibrary.progress_for(9000) == 1.0, "progress ends at 3000 points")

	# Only single holes are left, so nearly every draw fails. 50% full: no mercy.
	var dealer := Dealer.new(3)
	var unfair := 0
	var triples := 0
	for i in 500:
		var tray := dealer.deal(crowded, 1.0)
		if not tray.any(crowded.fits_anywhere):
			unfair += 1
		if tray[0].id == tray[1].id and tray[1].id == tray[2].id:
			triples += 1
	check(unfair == 0, "every tray has a piece that fits, even on the worst board")
	check(triples == 0, "never 3 equal pieces")
	check(Dealer.weights_for(crowded, 0.0) == Dealer.weights_for(empty, 0.0), "no mercy at 50% full")

	# 6 full rows = 75%: a line5 fits lying down but not standing up.
	var full := Board.new()
	_fill(full, Rect2i(0, 0, 8, 6))
	var normal := Dealer.weights_for(empty, 0.0)
	var mercy := Dealer.weights_for(full, 0.0)
	var right := true
	for i in normal.size():
		var fits := full.fits_anywhere(PieceLibrary.entries()[i].piece)
		right = right and is_equal_approx(mercy[i], normal[i] * (2.0 if fits else 1.0))
	check(right, "mercy doubles exactly the pieces that fit")


## Deals many trays and compares how often each family comes with its weight.
func _check_weights(progress: float, what: String) -> void:
	var wanted := {}
	var total := 0.0
	for entry: PieceLibrary.Entry in PieceLibrary.entries():
		wanted[entry.family] = wanted.get(entry.family, 0.0) + entry.weight(progress)
		total += entry.weight(progress)
	var dealer := Dealer.new(99)
	var board := Board.new()
	var got := {}
	for i in 5000:
		for piece: Piece in dealer.deal(board, progress):
			var family := piece.id.get_slice("_", 0)
			got[family] = got.get(family, 0) + 1
	var worst := 0.0
	for family: String in wanted:
		worst = maxf(worst, absf(got.get(family, 0) / 15000.0 - wanted[family] / total))
	check(worst < 0.012, "%s weights match the table (off by %.4f)" % [what, worst])


func _test_run() -> void:
	var single := Piece.from_rows(["X"], 0)
	var big := Piece.from_rows(["XXX", "XXX", "XXX"], 1)

	var run := GameState.new(5)
	run.tray.assign([single, single, single])
	check(not run.play(0, Vector2i(0, 0)).dealt, "no new pieces after the first drop")
	check(run.play(0, Vector2i(3, 3)) == null, "an empty slot can't be played")
	check(run.play(1, Vector2i(0, 0)) == null and run.tray[1] == single, "a refused piece stays in the tray")
	run.play(1, Vector2i(1, 0))
	check(run.play(2, Vector2i(2, 0)).dealt and run.tray.count(null) == 0, "3 new pieces after the third")

	# The move that fills the last hole clears first, so the run goes on.
	run = GameState.new(5)
	_fill(run.board, Rect2i(0, 0, 7, 8))
	_fill(run.board, Rect2i(7, 0, 1, 7))
	run.tray.assign([single, big, null])
	var last := run.play(0, Vector2i(7, 7))
	check(last.lines.count() == 16 and last.cleared.size() == 64, "a full board clears completely")
	check(not run.is_over, "game over is checked after clearing")
	check(last.board_empty and run.scoring.score == 1 + 700 + 300, "full board clear is scored")

	# Only scattered holes left: the 3x3 fits nowhere.
	run = GameState.new(5)
	for y in Board.SIZE:
		for x in Board.SIZE:
			if (x + y) % 2 == 0:
				run.board.place(single, Vector2i(x, y))
	run.tray.assign([single, big, null])
	run.play(0, Vector2i(1, 0))
	check(run.is_over, "game over when nothing fits")

	# Bot plays many random runs: a deal must always leave a legal move.
	var stuck_after_deal := 0
	var finished := 0
	for run_seed in 60:
		run = GameState.new(run_seed)
		var picker := RandomNumberGenerator.new()
		picker.seed = run_seed
		for step in 400:
			var move := _random_move(run, picker)
			if move.is_empty():
				break
			var result := run.play(move[0], move[1])
			if result.dealt and run.is_over:
				stuck_after_deal += 1
			if run.is_over:
				finished += 1
				break
	check(stuck_after_deal == 0, "a fresh deal always has a legal move")
	check(finished > 0, "runs do end")

	var a := GameState.new(77)
	var b := GameState.new(77)
	var same := true
	for slot in GameState.TRAY_SIZE:
		same = same and a.tray[slot].cells == b.tray[slot].cells
	check(same, "same seed gives the same pieces")


func _random_move(run: GameState, picker: RandomNumberGenerator) -> Array:
	var moves: Array = []
	for slot in GameState.TRAY_SIZE:
		if run.tray[slot] == null:
			continue
		for y in Board.SIZE:
			for x in Board.SIZE:
				if run.board.can_place(run.tray[slot], Vector2i(x, y)):
					moves.append([slot, Vector2i(x, y)])
	return [] if moves.is_empty() else moves[picker.randi_range(0, moves.size() - 1)]


## Plays the real scene with simulated fingers.
func _test_dragging() -> void:
	var game: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var square := Piece.from_rows(["XX", "XX"], 1)
	var big := Piece.from_rows(["XXX", "XXX", "XXX"], 4)
	var run := GameState.new(1)
	_fill(run.board, Rect2i(0, 7, 6, 1))
	run.tray.assign([Piece.from_rows(["X.", "X.", "XX"], 0), square, big])
	game.start_state(run)
	var view: BoardView = game._board_view
	var cell := view.cell_size

	# L (2x3) from slot 0, aimed slightly off-center to check snapping.
	var held: PieceView = game._piece_views[0]
	var tray: Vector2 = game._slot_rect(0).get_center()
	var aim := _finger_for(game, run.tray[0], Vector2i(3, 4)) + Vector2(20, -20)
	_touch(0, tray, true)
	_drag(0, aim)
	await create_timer(0.2).timeout
	check(is_equal_approx(held.cell_size, cell), "held piece grows to board size")
	check(is_equal_approx(held.position.y + held.pixel_size().y + cell * game.LIFT_CELLS, aim.y), "floats above the finger")
	check(view._ghost_piece != null and view._ghost_origin == Vector2i(3, 4), "ghost shows the landing spot")
	_touch(1, game._slot_rect(1).get_center(), true)
	_touch(1, game._slot_rect(1).get_center(), false)
	check(game._finger == 0 and game._held == 0, "second finger is ignored")
	_touch(0, aim, false)
	check(run.board.get_cell(Vector2i(3, 4)) == 0 and run.board.get_cell(Vector2i(4, 6)) == 0, "piece lands on the ghost")
	check(view._ghost_piece == null and not held.visible, "ghost and tray piece disappear")

	# Square onto the L: refused.
	held = game._piece_views[1]
	var home := held.position
	var bad := _finger_for(game, square, Vector2i(3, 5))
	_touch(0, game._slot_rect(1).get_center(), true)
	_drag(0, bad)
	await create_timer(0.2).timeout
	check(view._ghost_piece == null, "no ghost on an invalid spot")
	_touch(0, bad, false)
	await create_timer(0.3).timeout
	check(run.tray[1] == square and held.position.is_equal_approx(home), "invalid drop returns to the tray")

	# Square into the bottom right corner completes row 7.
	var good := _finger_for(game, square, Vector2i(6, 6))
	_touch(0, game._slot_rect(1).get_center(), true)
	_drag(0, good)
	await create_timer(0.2).timeout
	check(view._highlight.size() == 8, "the row about to clear is highlighted")
	_touch(0, good, false)
	check(run.board.is_empty_at(Vector2i(0, 7)) and run.board.is_empty_at(Vector2i(7, 7)), "row clears after the drop")
	check(run.board.get_cell(Vector2i(6, 6)) == 1, "the row above stays")
	await create_timer(0.5).timeout
	check(game._score_label.text == "18" and game._chain_view.visible, "score and chain are shown")

	# The banner never touches the tray, and its space is freed without ads.
	var ads: Node = root.get_node("Ads")
	var with_banner: Rect2 = game._tray_rect
	check(ads.is_banner_visible() and with_banner.end.y < ads._box.position.y, "tray ends above the banner")
	check(ads._box.position.y + ads._box.size.y <= game.size.y + 0.5, "banner is on the screen")
	ads.ads_removed = true
	check(not ads._layer.visible and game._tray_rect.end.y > with_banner.end.y, "remove ads frees the space")
	ads.ads_removed = false

	# Game over: the panel appears, blocks dragging, and restarts the run.
	run = GameState.new(1)
	for y in Board.SIZE:
		for x in Board.SIZE:
			if (x + y) % 2 == 0:
				run.board.place(Piece.from_rows(["X"], 0), Vector2i(x, y))
	run.tray.assign([Piece.from_rows(["X"], 0), big, null])
	game.start_state(run)
	check(game._piece_views[1].modulate.a < 0.5 and game._piece_views[0].modulate.a == 1.0, "only the piece that can't fit is dimmed")
	var spot := _finger_for(game, run.tray[0], Vector2i(1, 0))
	_touch(0, game._slot_rect(0).get_center(), true)
	_drag(0, spot)
	_touch(0, spot, false)
	check(run.is_over, "last move ends the run")
	await create_timer(0.8).timeout
	check(game._over_panel.visible, "game over panel is shown")
	_touch(0, game._slot_rect(1).get_center(), true)
	check(game._finger == game.NONE, "no dragging after game over")
	_touch(0, game._slot_rect(1).get_center(), false)
	game._new_run()
	check(not game._over_panel.visible and not game.state.is_over and game.state.board.is_empty_at(Vector2i(0, 0)), "restart gives a clean board")
	game.queue_free()


## Where the finger must be to hold the piece exactly over a board cell.
func _finger_for(game: Control, piece: Piece, origin: Vector2i) -> Vector2:
	var cell: float = game._board_view.cell_size
	return game._board_view.position + Vector2(origin) * cell \
		+ Vector2(piece.size.x * cell / 2.0, (piece.size.y + game.LIFT_CELLS) * cell)


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = pos
	event.pressed = pressed
	root.push_input(event, true)


func _drag(index: int, pos: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = pos
	root.push_input(event, true)
