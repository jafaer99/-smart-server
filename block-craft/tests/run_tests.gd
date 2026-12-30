extends SceneTree
## Headless tests. Run from the project folder:
##   godot --headless -s tests/run_tests.gd
## Faster, both at once: add "-- logic" and "-- screens".
## Exit code is 0 when everything passes.

const ALL_TOPICS: Array[String] = ["guide", "helpers", "pin", "star", "tape", "box", "weight", "key", "limit", "chain"]

## Every process has its own file, so two can run at once.
var TEST_SAVE := "user://test_save_%d.json" % OS.get_process_id()
var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	# Autoloads become ready on the first frame. Then leave the real save alone.
	await process_frame
	root.get_node("Save").open(TEST_SAVE)
	# No tutorial cards in the way, and short fake ads.
	root.get_node("Save").seen.assign(ALL_TOPICS)
	root.get_node("Ads").fake_seconds = 0.05
	var part := "" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	if part != "screens":
		_test_piece()
		_test_board()
		_test_lines()
		_test_scoring()
		_test_pieces_data()
		_test_dealer()
		_test_run()
		_test_helpers()
		_test_economy()
		_test_missions()
		_test_saving()
		_test_daily_logic()
		_test_journey_logic()
		_test_generated_levels()
		await _test_endless()
	if part != "logic":
		await _test_dragging()
		await _test_resume()
		await _test_effects_and_menu()
		await _test_daily_screens()
		await _test_journey_screens()
		await _test_helper_screens()
		await _test_money_screens()
		await _test_guide()
		await _test_store()
		await _test_real_ads()
	# Stop the music, or the engine reports it as a leak when quitting.
	root.get_node("Save").music_on = false
	root.get_node("Feedback").refresh_music()
	# Let the freed scene and its sounds go away before quitting.
	await create_timer(0.2).timeout
	DirAccess.remove_absolute(TEST_SAVE)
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
	check(board.clear_lines(board.full_lines()).removed.size() == 15, "crossing cell is counted once")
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
	run.play(0, Vector2i(0, 0))
	check(run.tray[0] != null and run.tray[0] != single and run.tray[1] == single and run.tray[2] == single, "a used piece is replaced at once, the others stay")
	check(run.play(1, Vector2i(0, 0)) == null and run.tray[1] == single, "a refused piece stays in the tray")

	# On a crowded board most new pieces fit, but not all.
	var crowded := Board.new()
	_fill(crowded, Rect2i(0, 0, 8, 6))
	var suited := 0
	var plain := 0
	for i in 600:
		var helpful := Dealer.new(i)
		var neutral := Dealer.new(i)
		neutral.mercy_on = false
		suited += 1 if crowded.fits_anywhere(helpful.deal_one(crowded, 0.5, [])) else 0
		plain += 1 if crowded.fits_anywhere(neutral.deal_one(crowded, 0.5, [])) else 0
	check(suited > plain + 60 and suited < 600, "new pieces suit the board (%d against %d of 600)" % [suited, plain])
	var pair: Array[Piece] = [PieceLibrary.create("single_0", 0), PieceLibrary.create("single_0", 1)]
	var tripled := false
	for i in 300:
		tripled = tripled or Dealer.new(i).deal_one(run.board, 0.0, pair).id == "single_0"
	check(not tripled, "never 3 equal pieces after a refill")

	# The move that fills the last hole clears first, so the run goes on.
	run = GameState.new(5)
	_fill(run.board, Rect2i(0, 0, 7, 8))
	_fill(run.board, Rect2i(7, 0, 1, 7))
	run.tray.assign([single, big, big])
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
	run.tray.assign([single, big, big])
	_only_big_pieces(run)
	run.play(0, Vector2i(1, 0))
	check(run.is_over, "game over when nothing fits")

	# Random play ends sooner or later.
	var finished := 0
	for run_seed in 60:
		run = GameState.new(run_seed)
		var picker := RandomNumberGenerator.new()
		picker.seed = run_seed
		for step in 400:
			var move := _random_move(run, picker)
			if move.is_empty():
				break
			run.play(move[0], move[1])
			if run.is_over:
				finished += 1
				break
	check(finished > 40, "runs do end")

	var a := GameState.new(77)
	var b := GameState.new(77)
	var same := true
	for slot in GameState.TRAY_SIZE:
		same = same and a.tray[slot].cells == b.tray[slot].cells
	check(same, "same seed gives the same pieces")


## New pieces of this run are all 3x3.
func _only_big_pieces(run: GameState) -> void:
	for entry: PieceLibrary.Entry in PieceLibrary.entries():
		run.dealer.family_weights[entry.family] = 1 if entry.family == "square3" else 0


func _test_helpers() -> void:
	var helpers := Helpers.new()
	check(helpers.count("hint") == 3 and helpers.count("scissors") == 1, "a new player starts with 3 hints")
	for i in 3:
		helpers.use("hint")
	check(helpers.count("hint") == 0 and not helpers.use("hint"), "an empty stock can't be used")
	helpers.add_from_ad("hint")
	helpers.add_from_ad("swap")
	var copy := Helpers.from_dict(JSON.parse_string(JSON.stringify(helpers.to_dict())))
	check(copy.count("hint") == 1 and copy.count("swap") == 2, "ads add up and the stock survives saving")

	# Every shape turns inside the library and is back after 4 turns.
	var turns_ok := true
	for entry: PieceLibrary.Entry in PieceLibrary.entries():
		var piece := entry.piece
		for i in 4:
			var turned := PieceLibrary.rotated(piece)
			piece = piece if turned == null else turned
		turns_ok = turns_ok and piece.id == entry.id
	check(turns_ok and PieceLibrary.rotated(PieceLibrary.create("square2_0", 0)) == null, "4 turns bring a piece back, a square never turns")

	var run := GameState.new(5)
	run.tray[0] = PieceLibrary.create("line3_0", 2)
	check(run.rotate(0) and run.tray[0].size == Vector2i(1, 3) and run.tray[0].color == 2, "rotate turns a tray piece")
	# One free column of 3: lying down the piece would fit nowhere.
	run = GameState.new(5)
	for y in Board.SIZE:
		for x in Board.SIZE:
			if (x + y) % 2 == 0 and not (x == 0 and y < 3):
				run.board.place(Piece.from_rows(["X"], 0), Vector2i(x, y))
	var big := PieceLibrary.create("square3_0", 0)
	run.tray.assign([PieceLibrary.create("line3_1", 0), big, big])
	run.refresh_game_over()
	check(not run.is_over and not run.rotate(0) and not run.is_over and run.tray[0].id == "line3_1", "rotate never ends the run")
	run.swap()
	check(not run.is_over and run.tray.count(null) == 0, "swap brings pieces that fit")

	check(GameState.cut_area(Vector2i(0, 7)).has(Vector2i(0, 7)) and GameState.cut_area(Vector2i(0, 7)).has(Vector2i(2, 5)), "the cut stays on the board")
	var level := _level({0: "PBWS....", 1: "L......K"}, [{"type": "obstacles", "target": 2}, {"type": "stars", "target": 1}])
	run = GameState.new(level.run_seed, 0, level)
	check(run.cut(Vector2i(5, 5)) == null, "cutting nothing is refused")
	var result := run.cut(Vector2i(1, 1))
	check(result.obstacles == [Vector2i(0, 0)] and run.board.hits_left(Vector2i(1, 0)) == 2 and run.board.get_cell(Vector2i(2, 0)) == Board.BLOCKED and run.board.get_cell(Vector2i(0, 1)) == Board.LOCKED, "scissors hit obstacles, but not weights and locks")
	check(run.board.kind_at(Vector2i(3, 0)) == Board.Kind.STAR and run.pieces_used == 0 and run.scoring.score == 0, "an uncovered star stays, and it is no move")
	run.board.place(Piece.from_rows(["X"], 0), Vector2i(3, 0))
	run.cut(Vector2i(3, 1))
	check(run.stars_collected == 1, "a covered star is collected")

	run = GameState.new(9)
	var move := SolverBot.new().best_move(run)
	check(run.board.can_place(run.tray[move[0]], move[1]), "a hint is a legal move in Classic too")
	check(load("res://scripts/ui/tutorial_panel.gd").topics_for(level) == ["helpers", "pin", "star", "box", "weight", "key"], "new things of a level are found")


func _test_helper_screens() -> void:
	var save: Node = root.get_node("Save")
	var ads: Node = root.get_node("Ads")
	save.helpers = Helpers.new()
	save.classic_run = {}
	save.seen.assign(["guide"])
	Session.mode = Session.CLASSIC
	change_scene_to_file("res://scenes/game.tscn")
	await create_timer(0.1).timeout
	var game: Control = current_scene
	check(game._tutorial.visible and save.seen == ["guide", "helpers"], "the helpers are explained once")
	game._tutorial._show_next()
	check(not game._tutorial.visible, "then the game goes on")
	var bar_rect: Rect2 = game._bar.get_global_rect()
	for button: Control in game._bar.get_children():
		bar_rect = bar_rect.merge(button.get_global_rect())
	check(bar_rect.position.y >= game._tray_rect.end.y and bar_rect.end.y < ads._box.position.y - 20.0, "the buttons sit between the tray and the banner")

	game._use_helper("hint")
	game._use_helper("hint")
	check(game._board_view._hint_piece != null and save.helpers.count("hint") == 2, "the same hint costs only once")
	game._use_helper("swap")
	check(save.helpers.count("swap") == 0 and game._board_view._hint_piece == null, "swap uses one and clears the hint")
	game._use_helper("swap")
	check(game._help_panel.visible, "an empty helper opens the panel")
	await game._help_panel._watch_ad("swap")
	await game._help_panel._watch_ad("swap")
	check(save.helpers.count("swap") == 2, "two ads give two")
	game._help_panel.hide()

	game.state.tray[1] = PieceLibrary.create("line4_0", 1)
	game._show_tray()
	game._use_helper("rotate")
	_touch(0, game._slot_rect(1).get_center(), true)
	_touch(0, game._slot_rect(1).get_center(), false)
	check(game.state.tray[1].id == "line4_1" and save.helpers.count("rotate") == 0 and game._tool == "", "tapping a piece turns it")
	_fill(game.state.board, Rect2i(0, 0, 3, 3))
	game._use_helper("scissors")
	var spot: Vector2 = game._board_view.position + Vector2(1.5, 1.5) * game._board_view.cell_size
	_touch(0, spot, true)
	check(game._board_view._highlight.size() == 9, "the cut area is shown first")
	_touch(0, spot, false)
	check(game.state.board.is_empty() and save.helpers.count("scissors") == 0, "scissors cut 3x3 cells")

	# A loss shows an ad, then the panel. Not right after a rewarded ad.
	var shown: int = ads.interstitials_shown
	game.state.is_over = true
	game._show_game_over()
	await create_timer(0.9).timeout
	check(ads.interstitials_shown == shown and game._over_panel.visible, "no ad right after a rewarded one")
	ads._last_rewarded_ms = -1000000
	game._new_run()
	game.state.is_over = true
	game._show_game_over()
	await create_timer(0.9).timeout
	check(ads.interstitials_shown == shown + 1 and game._over_panel.visible and game._over_help.visible, "every loss shows an ad, then the panel")
	await game._help_after_ad()
	check(not game.state.is_over and game.state.was_helped and not game._over_panel.visible, "a second chance in Classic")
	ads._last_rewarded_ms = -1000000
	ads.ads_removed = true
	await ads.show_interstitial("loss")
	ads.ads_removed = false
	check(ads.interstitials_shown == shown + 1, "remove ads stops these ads")
	save.classic_run = {}
	save.seen.assign(ALL_TOPICS)


func _test_economy() -> void:
	var economy := Economy.new()
	check(not economy.spend(1) and economy.buttons == 0, "nothing to spend at first")
	check(Economy.classic_reward(1250) == 12, "a Button for every 100 points")
	check(Economy.win_reward(3, 0, 3) == 20 and Economy.win_reward(3, 1, 3) == 10 and Economy.win_reward(3, 3, 3) == 0, "a replay only pays for new stars")
	check(Economy.win_reward(10, 0, 1) > Economy.win_reward(9, 0, 1) and Economy.win_reward(50, 0, 1) > Economy.win_reward(10, 0, 1), "hard levels pay more")
	var chests: Array[String] = [Economy.chest_booster(1), Economy.chest_booster(2), Economy.chest_booster(3), Economy.chest_booster(4)]
	check(chests == ["rotate", "swap", "scissors", "rotate"], "chests take turns")
	var got: Array[int] = []
	for day: int in [20270101, 20270101, 20270102, 20261230, 20270105, 20270106, 20270107, 20270108, 20270109, 20270110]:
		got.append(economy.take_gift(day))
	check(got == [20, 0, 30, 0, 40, 50, 70, 90, 150, 20], "the gift grows for 7 days, once a day, never back in time")
	check(economy.buttons == 470, "gifts add up")
	check(economy.buy_theme("night", 300) and not economy.buy_theme("night", 0) and not economy.buy_theme("news", 600), "a theme is bought once, with enough Buttons")
	var goal: Dictionary = Economy.achievements()[0]
	check(economy.claim(goal, 99) == 0 and economy.claim(goal, 100) == 30 and economy.claim(goal, 100) == 0, "an achievement pays once")
	economy.count_up("lines", 3)
	economy.raise_to("chain", 4)
	economy.raise_to("chain", 2)
	economy.theme = "night"
	var copy := Economy.from_dict(JSON.parse_string(JSON.stringify(economy.to_dict())))
	check(copy.to_dict() == economy.to_dict() and copy.stats == {"lines": 3, "chain": 4}, "the economy survives saving")
	check(Economy.from_dict({"buttons": -5, "theme": "neon", "themes": 3, "stats": []}).theme == "kraft", "a damaged economy is repaired")
	var ids: Dictionary = {}
	for achievement: Dictionary in Economy.achievements():
		ids[Economy.id_of(achievement)] = true
	check(ids.size() == Economy.achievements().size(), "achievement ids are unique")
	for id: String in Paper.THEMES:
		var shown := Paper.load_theme(id)
		check(shown.id == id and shown.pieces.size() == 6 and shown.square != null, "theme %s is complete" % id)
		check(absf(shown.text.get_luminance() - shown.background.get_luminance()) > 0.4, "theme %s has readable text" % id)


func _test_missions() -> void:
	var seen_stats: Dictionary = {}
	var fine := true
	for i in 60:
		var day := Daily.add_days(20270101, i)
		var list := Missions.of_day(day)
		var names: Dictionary = {}
		for mission: Dictionary in list:
			names[mission["stat"]] = true
			seen_stats[mission["stat"]] = true
		fine = fine and names.size() == 3 and list == Missions.of_day(day)
	check(fine, "every day has three different missions, always the same for one day")
	check(seen_stats.size() == 6 and Missions.of_day(20270101) != Missions.of_day(20270102), "the missions change with the day")
	check(Missions.reward() == 10, "a mission gives 10 Buttons")
	var missions := Missions.new()
	missions.roll(20270101)
	var first: Dictionary = missions.today()[0]
	var second: Dictionary = missions.today()[1]
	check(missions.claim(first) == 0 and not missions.has_reward(), "nothing is paid before the target")
	check(missions.raise_to(first["stat"], first["target"]) and not missions.add(first["stat"]), "finishing is reported once")
	check(missions.has_reward() and missions.claim(first) == 10 and missions.claim(first) == 0, "and paid once")
	missions.add(second["stat"], second["target"])
	var copy := Missions.from_dict(JSON.parse_string(JSON.stringify(missions.to_dict())))
	check(copy.to_dict() == missions.to_dict() and copy.claimed.size() == 1, "missions survive saving")
	check(Missions.from_dict({"day": "x", "done": 3, "claimed": 1}).day == 0, "damaged missions are repaired")
	check(missions.roll(20261230) == 0 and missions.day == 20270101, "turning the clock back changes nothing")
	check(missions.roll(20270102) == 10 and missions.done.is_empty() and missions.claimed.is_empty(), "a new day pays what was not taken and starts again")


func _open(scene: String) -> Control:
	change_scene_to_file("res://scenes/%s.tscn" % scene)
	await create_timer(0.1).timeout
	return current_scene


func _test_money_screens() -> void:
	var save: Node = root.get_node("Save")
	var store: Node = root.get_node("Store")
	save.economy = Economy.new()
	save.helpers = Helpers.new()
	save.best_classic = 2500
	var menu := await _open("menu")
	check(menu._gift_panel.visible, "the gift opens by itself once a day")
	menu._gift_panel._take()
	check(save.economy.buttons == 20 and menu._chip._number.text == "20", "the gift is paid and shown")
	await menu._gift_panel._double(20)
	check(save.economy.buttons == 40, "an ad doubles the gift")
	check(menu._has_news(menu._trophies) and not menu._has_news(menu._gift), "a dot shows waiting rewards")
	menu = await _open("menu")
	check(not menu._gift_panel.visible, "the gift stays closed after it was taken")
	var money: int = save.economy.buttons
	var mission: Dictionary = save.missions.today()[0]
	save.count_mission(mission["stat"], mission["target"])
	check(menu._has_news(menu._missions), "a dot shows a finished mission")
	menu._missions_panel.open()
	menu._missions_panel._claim(mission)
	check(save.economy.buttons == money + 10 and not menu._has_news(menu._missions), "a mission is paid in the menu")
	await process_frame
	await process_frame
	menu._missions_panel._window.closed.emit()
	check(not menu._missions_panel.visible, "the X closes the window")
	save.economy.buttons = money
	var list := await _open("achievements")
	list._claim({"stat": "best", "target": 2000, "reward": 40})
	list._claim({"stat": "best", "target": 2000, "reward": 40})
	check(save.economy.buttons == 80, "an achievement is paid once")

	var shop := await _open("shop")
	shop._buy("scissors")
	check(save.helpers.count("scissors") == 1 and save.economy.buttons == 80, "too few Buttons buy nothing")
	shop._buy("rotate")
	check(save.helpers.count("rotate") == 2 and save.economy.buttons == 20, "a booster costs Buttons")
	await shop._watch_for_buttons(30)
	check(save.economy.buttons == 50, "an ad gives Buttons")
	save.earn(400)
	shop._buy("shield")
	check(save.daily.shields == 1, "a shield can be bought")
	shop._buy_theme("night", 300)
	await create_timer(0.1).timeout
	check(Paper.theme.id == "night" and save.economy.theme == "night" and save.economy.buttons == 0, "a bought theme is used at once")
	shop = current_scene
	# Dragging that starts on a button scrolls and presses nothing.
	Input.emulate_touch_from_mouse = true
	var theme_count: int = save.economy.themes.size()
	save.economy.buttons = 5000
	var from := Vector2(shop._scroll.global_position + Vector2(shop._scroll.size.x - 120.0, 760))
	for i in 14:
		var mouse: InputEventMouse = InputEventMouseMotion.new()
		if i == 0 or i == 13:
			mouse = InputEventMouseButton.new()
			(mouse as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
			(mouse as InputEventMouseButton).pressed = i == 0
		else:
			(mouse as InputEventMouseMotion).relative = Vector2(0, -25)
		mouse.position = from - Vector2(0, 25.0 * mini(i, 12))
		root.push_input(mouse)
		await process_frame
	Input.emulate_touch_from_mouse = false
	check(save.economy.themes.size() == theme_count, "scrolling buys nothing")
	save.economy.buttons = 0
	# A headless run has no touch screen, so Godot does not scroll there.
	if DisplayServer.is_touchscreen_available():
		check(shop._scroll.scroll_vertical > 100, "the list scrolls")
	store.buy()
	check(save.ads_removed and root.get_node("Ads").ads_removed, "a test build can pretend to buy")
	store.undo_test_purchase()
	check(not save.ads_removed and not root.get_node("Ads").ads_removed, "and take it back")

	# The Android back button.
	for scene: String in ["shop", "achievements", "daily", "journey", "game"]:
		await _open(scene)
		root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await create_timer(0.1).timeout
		check(current_scene != null and current_scene.scene_file_path.ends_with("menu.tscn"), "back leads from %s to the menu" % scene)

	# Rewards after a run, and doubling them.
	save.classic_run = {}
	Session.mode = Session.CLASSIC
	var game := await _open("game")
	game.state.scoring.score = 1250
	game.state.is_over = true
	game._show_game_over()
	check(save.economy.buttons == 12, "a game over pays")
	await game._double_reward()
	check(save.economy.buttons == 24, "an ad doubles it")
	game.state.scoring.score = 1500
	game._show_game_over()
	check(save.economy.buttons == 27, "after a second chance only the rest is paid")
	game._new_run()
	check(save.economy.buttons == 27, "and nothing twice")
	var journey: Journey = save.journey
	save.journey = Journey.from_dict({"stars": "1".repeat(49)})
	Session.mode = Session.JOURNEY
	Session.level = 50
	game = await _open("game")
	var before: int = save.helpers.count("rotate")
	game.state.is_over = true
	game.state.is_won = true
	game._finish_level()
	check(save.helpers.count("rotate") == before + 1 and save.economy.buttons >= 27 + 100, "the last level of a world opens a chest")
	await create_timer(0.8).timeout
	check(game._end_panel.visible and game._end_panel._double.visible, "the win panel offers to double the Buttons")
	check(not game._rate_panel.visible, "no rating question after one star")
	var sharing: GDScript = load("res://scripts/services/sharing.gd")
	_share_button(game._end_panel).pressed.emit()
	check(sharing.last_text.contains("50") and sharing.last_text.ends_with("id=com.blockcraft.paperpuzzle"), "a win can be shared")
	await _test_rating(save, game)
	Session.mode = Session.CLASSIC
	game = await _open("game")
	game.state.scoring.score = 4321
	_share_button(game._over_panel).pressed.emit()
	check(sharing.last_text.contains("4321"), "a score can be shared")
	save.classic_run = {}
	save.journey = journey
	save.journey_run = {}
	save.use_theme("kraft")


func _share_button(window: Node) -> Button:
	return window.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "SHARE").back()


func _test_rating(save: Node, game: Control) -> void:
	var rating: GDScript = load("res://scripts/ui/rate_panel.gd")
	var sharing: GDScript = load("res://scripts/services/sharing.gd")
	var seen: Array = save.seen.duplicate()
	for topic: String in ["rate_5", "rate_30", "rated"]:
		save.seen.erase(topic)
	save.journey = Journey.from_dict({"stars": "3333"})
	check(not rating.is_due(), "new players are not asked for a rating")
	save.journey = Journey.from_dict({"stars": "33333"})
	check(rating.is_due(), "after five levels they are")
	game._rate_panel.open()
	check(game._rate_panel.visible and not rating.is_due(), "only once")
	game._rate_panel.hide()
	save.journey = Journey.from_dict({"stars": "3".repeat(30)})
	check(rating.is_due(), "and once more much later")
	game._rate_panel.open()
	game._rate_panel._rate()
	check(sharing.last_page.contains("com.blockcraft.paperpuzzle") and not game._rate_panel.visible, "Rate opens the store page")
	save.seen.erase("rate_30")
	check(not rating.is_due(), "nobody is asked after rating")
	# The whole way: a win with three stars brings the question.
	save.seen.erase("rated")
	game = await _open("game")
	game.state.is_over = true
	game.state.is_won = true
	game._finish_level()
	await create_timer(3.0).timeout
	check(game._end_panel.visible and game._rate_panel.visible, "the question comes after a win with three stars")
	save.seen.assign(seen)


func _test_guide() -> void:
	var save: Node = root.get_node("Save")
	var best: int = save.best_classic
	var journey: Journey = save.journey
	var daily: Daily = save.daily
	var lines: int = save.stat("lines")
	save.best_classic = 0
	save.journey = Journey.new()
	save.daily = Daily.new()
	save.daily_run = {}
	save.classic_run = {}
	save.journey_run = {}
	save.seen.clear()
	Session.mode = Session.CLASSIC
	var game := await _open("game")
	check(game._guide != null and not game._bar.visible and save.classic_run.is_empty(), "a new player gets the guide")
	for i in Guide.STEPS.size():
		var piece: Piece = game.state.tray[Guide.SLOT]
		_touch(0, game._slot_rect(Guide.SLOT).get_center(), true)
		await create_timer(0.12).timeout
		var wrong := _finger_for(game, piece, Vector2i(0, 0))
		_drag(0, wrong)
		_touch(0, wrong, false)
		check(game._guide.step == i and game.state.tray[Guide.SLOT] == piece, "a wrong place sends the piece back")
		await create_timer(0.25).timeout
		_touch(0, game._slot_rect(Guide.SLOT).get_center(), true)
		await create_timer(0.12).timeout
		var right := _finger_for(game, piece, Guide.STEPS[i]["at"])
		_drag(0, right)
		_touch(0, right, false)
		check(game._guide.step == i + 1 and game.state.board.is_empty(), "guide move %d clears the board" % (i + 1))
		await create_timer(1.35).timeout
	check(game._guide == null and save.seen.has("guide") and game._bar.visible, "then the real run starts")
	check(game.state.scoring.score == 0 and not save.classic_run.is_empty(), "with no points from the guide")
	check(save.stat("lines") == lines, "guide lines are not counted")
	save.best_classic = best
	save.journey = journey
	save.daily = daily
	save.classic_run = {}
	save.seen.assign(ALL_TOPICS)


func _test_store() -> void:
	var save: Node = root.get_node("Save")
	var ads: Node = root.get_node("Ads")
	var store: Node = load("res://scripts/services/store_service.gd").new()
	var google: Node = load("res://tests/fake_billing.gd").new()
	root.add_child(store)
	google.online = false
	store.use_client(google)
	check(store.price.is_empty(), "no price while offline")
	google.online = true
	store.restore()
	check(store.price == "$2.99" and not save.ads_removed, "the price comes from Google Play")
	google.answer = 1
	store.buy()
	check(not save.ads_removed, "a canceled payment buys nothing")
	google.answer = 0
	google.next_state = 2
	store.buy()
	check(not save.ads_removed and google.acknowledged.is_empty(), "a pending payment is not owned yet")
	google.purchases[0]["purchase_state"] = 1
	store._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(save.ads_removed and ads.ads_removed and google.acknowledged == ["t1"], "it counts once it is paid, and is acknowledged")
	save.ads_removed = false
	ads.ads_removed = false
	store.restore()
	check(save.ads_removed and google.acknowledged.size() == 1, "a new install gets the purchase back")
	google.purchases = []
	store.restore()
	check(not save.ads_removed and not ads.ads_removed, "a refund brings the ads back")
	google.answer = 7
	google.purchases = [{"product_ids": ["remove_ads"], "purchase_state": 1, "is_acknowledged": true, "purchase_token": "t1"}]
	store.buy()
	check(save.ads_removed, "buying again when it is owned restores it")
	google.purchases = []
	store.restore()
	store.queue_free()
	save.ads_removed = true
	ads.ads_removed = true
	store = load("res://scripts/services/store_service.gd").new()
	root.add_child(store)
	check(not save.ads_removed and not ads.ads_removed, "a pretend purchase ends when the game is opened again")
	store.queue_free()


func _test_real_ads() -> void:
	var ads: Node = root.get_node("Ads")
	var fake: RefCounted = load("res://tests/fake_admob.gd").new()
	fake.install()
	fake.consent.offline = true
	fake.banner.offline = true
	await _open("menu")
	(current_scene as Control)._gift_panel.hide()
	ads.use_backend(load("res://scripts/services/admob_backend.gd").new())
	await create_timer(0.1).timeout
	check(fake.rewarded.loads == 0 and fake.ads.configured.is_empty(), "no ad before the consent is known")
	check(ads.backend._retry["consent"] == 10.0, "a bad connection at the start is tried again after seconds")
	fake.consent.offline = false
	ads.backend.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await create_timer(0.1).timeout
	await create_timer(0.3).timeout
	check(fake.app_open.destroyed == 1 and fake.app_open.loads == 2 and not ads.is_open(), "an ad opens with the game")
	check(fake.messages.forms_shown == 1 and fake.rewarded.loads == 1 and fake.interstitial.loads == 1, "after the consent form ads are loaded")
	check(ads.needs_privacy_button(), "the consent can be changed later")
	check(fake.ads.configured["max_ad_content_rating"] == "PG", "the content rating is set")
	ads.show_banner()
	await create_timer(0.05).timeout
	check(fake.banner.loads == 1 and ads.backend._retry["banner"] == 10.0, "a banner that fails is tried again after seconds")
	ads.backend._retry["banner"] = 0.05
	fake.banner.offline = false
	ads.backend._later("banner", ads.backend._load_banner, 0.05, 0.05)
	await create_timer(0.15).timeout
	check(fake.banner.loads == 2 and ads.backend._banner_loaded, "the retry brings the banner")
	ads.hide_banner()
	ads.show_banner()
	await process_frame
	check(fake.banner.loads == 2, "a loaded banner is not asked for again")
	check(fake.banner.visible and not ads._layer.visible and fake.banner.unit == ads.ad_ids()["banner"], "the real banner replaces the fake one")
	ads.hide_banner()
	check(not fake.banner.visible, "and hides in the menu")

	check(await ads.show_rewarded(), "a watched ad gives the reward")
	check(not ads.is_open() and fake.rewarded.loads == 2 and fake.rewarded.destroyed == 1, "then the next one is loaded")
	fake.rewarded.play = "close early"
	check(not await ads.show_rewarded(), "closing early gives nothing")
	fake.rewarded.play = "fail"
	check(not await ads.show_rewarded() and not ads.is_open(), "a broken ad gives nothing and the game goes on")
	ads._last_rewarded_ms = -1000000
	var count: int = ads.interstitials_shown
	await ads.show_interstitial("loss")
	check(ads.interstitials_shown == count + 1 and not ads.is_open(), "a full-screen ad after a loss")
	fake.interstitial.offline = true
	await create_timer(0.05).timeout
	await ads.show_interstitial("loss")
	await create_timer(0.05).timeout
	await ads.show_interstitial("win")
	check(not ads.is_open() and ads.interstitials_shown == count + 2, "without a loaded ad the game does not wait")
	check(ads.backend._retry["interstitial"] == 40.0, "and it is tried again later")
	# Coming back to the game.
	ads.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ads.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not ads.is_open(), "a short system dialog brings no ad")
	ads.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ads._left_ms -= 5000
	ads.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(ads.is_open(), "coming back brings the opening ad")
	ads.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(ads._left_ms == -1, "our own ad is not leaving the game")
	await create_timer(0.3).timeout
	check(not ads.is_open() and fake.app_open.destroyed == 2, "then the game goes on")
	ads.ads_removed = true
	ads.show_app_open()
	check(not ads.is_open(), "not after Remove Ads")
	ads.ads_removed = false
	ads.backend.queue_free()
	ads.backend = null
	fake.remove()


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


func _through_json(run: GameState) -> GameState:
	return GameState.from_dict(JSON.parse_string(JSON.stringify(run.to_dict())))


func _test_saving() -> void:
	# Two copies of a run, one saved and loaded after every move, stay equal.
	var same := true
	for run_seed in 10:
		var run := GameState.new(4000000000 + run_seed)
		var copy := _through_json(run)
		var picker := RandomNumberGenerator.new()
		picker.seed = run_seed
		while not run.is_over:
			var move := _random_move(run, picker)
			run.play(move[0], move[1])
			copy.play(move[0], move[1])
			same = same and JSON.stringify(run.to_dict()) == JSON.stringify(copy.to_dict())
			if run.is_over:
				check(_through_json(run) == null, "a finished run is not resumed")
			else:
				copy = _through_json(copy)
				if copy == null:
					same = false
					break
	check(same, "a run survives saving after every move")

	var good := GameState.new(1).to_dict()
	for broken: Dictionary in [{}, {"board": {}}, {"tray": [null]}, {"tray": [{"id": "nope"}, null, null]}, {"score": "x"}]:
		var data: Dictionary = {} if broken.is_empty() else good.merged(broken, true)
		check(GameState.from_dict(data) == null, "damaged run is refused: %s" % broken)

	var save: Node = root.get_node("Save")
	var path := TEST_SAVE
	DirAccess.remove_absolute(path)
	save.open(path)
	check(save.best_classic == 0 and save.sound_on and save.classic_run.is_empty(), "a new player gets the defaults")
	save.best_classic = 777
	save.sound_on = false
	save.set_language("en")
	save.open(path)
	check(save.best_classic == 777 and not save.sound_on and save.vibration_on and save.language == "en", "settings are kept")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	save.open(path)
	check(save.best_classic == 0, "a broken file gives the defaults, no crash")
	save.write()


## Closes and reopens the real scene in the middle of a run.
func _test_resume() -> void:
	var save: Node = root.get_node("Save")
	save.best_classic = 5
	save.classic_run = {}
	save.set_language("ar")
	var game: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var piece: Piece = game.state.tray[0]
	var spot := _finger_for(game, piece, Vector2i(0, 0))
	_touch(0, game._slot_rect(0).get_center(), true)
	_drag(0, spot)
	_touch(0, spot, false)
	var before := JSON.stringify(game.state.to_dict())
	check(game.state.scoring.score == piece.cells.size(), "a move was made")
	game.free()
	save.open(TEST_SAVE)
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(JSON.stringify(game.state.to_dict()) == before, "the game continues where it was")

	check(game._gear.position.x < 200.0 and game._best_label.text.begins_with("الأفضل"), "Arabic layout")
	game._open_settings()
	_touch(0, game._slot_rect(1).get_center(), true)
	check(game._finger == game.NONE, "no dragging behind the settings")
	_touch(0, game._slot_rect(1).get_center(), false)
	save.set_language("en")
	await process_frame
	check(game._gear.position.x > 500.0 and game._best_label.text.begins_with("Best"), "English layout")
	var was_on: bool = save.sound_on
	game._settings._sound.pressed.emit()
	check(save.sound_on != was_on and game._settings._sound.is_on == save.sound_on, "a switch changes its setting")
	game._settings._sound.pressed.emit()
	game._settings.hide()

	# Beating the record is announced once.
	game.start_state(GameState.new(2))
	save.best_classic = 3
	game._is_record = false
	game.state.scoring.score = 4
	check(game._update_best() and save.best_classic == 4, "new best is noticed")
	game.state.scoring.score = 9
	check(not game._update_best() and save.best_classic == 9, "and only once")
	game.queue_free()


## Plays the real scene with simulated fingers.
func _test_dragging() -> void:
	root.get_node("Save").seen.assign(ALL_TOPICS)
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
	check(view._ghost_piece == null and held.visible and held.piece == run.tray[0], "the ghost disappears and a new piece comes")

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
	run.tray.assign([Piece.from_rows(["X"], 0), big, big])
	_only_big_pieces(run)
	game.start_state(run)
	check(game._piece_views[1].modulate.a < 0.5 and game._piece_views[0].modulate.a == 1.0, "only the piece that can't fit is dimmed")
	var spot := _finger_for(game, run.tray[0], Vector2i(1, 0))
	_touch(0, game._slot_rect(0).get_center(), true)
	_drag(0, spot)
	_touch(0, spot, false)
	check(run.is_over, "last move ends the run")
	await create_timer(0.8).timeout
	check(game._over_panel.visible, "game over panel is shown")
	# Beside the window, so the tap does not press one of its buttons.
	var beside: Vector2 = game._slot_rect(0).position + Vector2(6, 60)
	_touch(0, beside, true)
	check(game._finger == game.NONE, "no dragging after game over")
	_touch(0, beside, false)
	check(not ads.is_open(), "the tap pressed no button")
	game._new_run()
	check(not game._over_panel.visible and not game.state.is_over and game.state.board.is_empty_at(Vector2i(0, 0)), "restart gives a clean board")
	game.queue_free()


## Where the finger must be to hold the piece exactly over a board cell.
func _finger_for(game: Control, piece: Piece, origin: Vector2i) -> Vector2:
	var cell: float = game._board_view.cell_size
	return game._board_view.position + Vector2(origin) * cell \
		+ Vector2(piece.size.x * cell / 2.0, (piece.size.y + game.LIFT_CELLS) * cell)


func _test_daily_logic() -> void:
	check(Daily.add_days(20261231, 1) == 20270101 and Daily.add_days(20280301, -1) == 20280229, "dates cross months and leap years")
	check(Daily.weekday(20261225) == 5 and Daily.days_in_month(20280210) == 29 and Daily.days_in_month(20261225) == 31, "weekday and month length")

	var daily := Daily.new()
	check(daily.start_attempt(20261225) and not daily.start_attempt(20261225), "one free attempt a day")
	daily.add_extra(20261225)
	check(daily.start_attempt(20261225) and not daily.can_add_extra(20261225), "one extra attempt")
	check(daily.attempts_left(20261226) == 1, "a new day, a new attempt")

	var goal := Daily.target_score()
	check(not daily.report_score(20261225, goal - 1) and daily.report_score(20261225, goal), "stamp at the goal")
	check(not daily.report_score(20261225, goal + 50), "only one stamp a day")
	daily.report_score(20261224, goal)
	check(daily.streak(20261225) == 2 and daily.streak(20261226) == 2 and daily.streak(20261227) == 0, "streak ends after a missed day")
	daily.shields = 1
	check(daily.use_shields(20261228) == 0 and daily.shields == 1, "one shield can't save two missed days")
	check(daily.use_shields(20261227) == 1 and daily.shields == 0 and daily.streak(20261227) == 2, "a shield saves one missed day")
	check(Daily.new().use_shields(20261227) == 0, "nothing to protect for a new player")
	for i in 28:
		daily.report_score(20270201 + i, goal)
	check(daily.full_months.has(202702) and not daily.full_months.has(202612), "a full month is noticed")
	var copy := Daily.from_dict(JSON.parse_string(JSON.stringify(daily.to_dict())))
	check(JSON.stringify(copy.to_dict()) == JSON.stringify(daily.to_dict()), "daily progress survives saving")

	# Two players place pieces differently but get the same pieces, one by one.
	var different := 0
	var compared := 0
	for i in 20:
		var lists: Array[Array] = [[], []]
		for player in 2:
			var run := GameState.new(20270101 + i, 20270101 + i)
			var picker := RandomNumberGenerator.new()
			picker.seed = i + player * 1000
			while not run.is_over:
				var move := _random_move(run, picker)
				run.play(move[0], move[1])
				lists[player].append(run.tray[move[0]].id)
		for n in mini(lists[0].size(), lists[1].size()):
			compared += 1
			different += 1 if lists[0][n] != lists[1][n] else 0
	check(compared > 200 and different <= compared / 20, "daily pieces are the same for everyone (%d of %d differ)" % [different, compared])


func _level(rows: Dictionary, goals: Array) -> Level:
	var board: Array[String] = []
	for y in Board.SIZE:
		board.append(rows.get(y, "........"))
	return Level.from_dict({"id": 7, "seed": 5, "board": board, "goals": goals, "star_pieces": [6, 9]})


## Fills a row by hand except its last cell, then plays one square there.
func _finish_row(run: GameState, y: int) -> MoveResult:
	var one := Piece.from_rows(["X"], 0)
	for x in Board.SIZE - 1:
		if run.board.is_empty_at(Vector2i(x, y)):
			run.board.place(one, Vector2i(x, y))
	run.tray[0] = one
	return run.play(0, Vector2i(Board.SIZE - 1, y))


func _test_journey_logic() -> void:
	check(_level({}, []) == null and _level({0: "?......."}, [{"type": "score", "target": 5}]) == null, "bad level data is refused")
	var level := _level({0: "P..S....", 1: "T......."}, [{"type": "obstacles", "target": 2}, {"type": "stars", "target": 1}])
	check(JSON.stringify(Level.from_dict(JSON.parse_string(JSON.stringify(level.to_dict()))).to_dict()) == JSON.stringify(level.to_dict()), "level survives its file format")

	var run := GameState.new(level.run_seed, 0, level)
	check(not run.board.is_empty_at(Vector2i(0, 0)) and run.board.is_empty_at(Vector2i(3, 0)), "a pin fills its cell, a star does not")
	var result := _finish_row(run, 0)
	check(result.obstacles == [Vector2i(0, 0)] and result.stars == [Vector2i(3, 0)], "one clear removes a pin and collects a star")
	check(run.goal_progress(0) == 1 and run.goal_progress(1) == 1 and not run.is_won, "goals count up")
	result = _finish_row(run, 1)
	check(result.obstacles.is_empty() and run.board.hits_left(Vector2i(0, 1)) == 1 and not run.board.is_empty_at(Vector2i(0, 1)), "tape survives the first clear")
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(_with_sample_id(run).to_dict())))
	check(copy != null and copy.board.hits_left(Vector2i(0, 1)) == 1 and copy.stars_collected == 1 and copy.pieces_used == 2, "a level in progress survives saving")
	result = _finish_row(run, 1)
	check(result.obstacles == [Vector2i(0, 1)] and run.is_won and run.is_over, "the second clear removes tape and wins")
	check(level.stars_for(6) == 3 and level.stars_for(9) == 2 and level.stars_for(10) == 1, "fewer pieces, more stars")

	run = GameState.new(1, 0, _level({}, [{"type": "score", "target": 100000}]))
	var random := RandomNumberGenerator.new()
	random.seed = 4
	while not run.is_over:
		var move := _random_move(run, random)
		run.play(move[0], move[1])
	run.help()
	check(not run.is_won and not run.is_over and run.was_helped and run.tray.count(null) == 0, "help brings 3 pieces that fit")

	var journey := Journey.new()
	journey.record_win(1, 2)
	journey.record_win(1, 1)
	journey.record_win(3, 3)
	check(journey.highest == 2 and journey.stars == "2", "only open levels count, best stars stay")
	journey.record_win(1, 3)
	journey.record_win(2, 1)
	var same := Journey.from_dict(JSON.parse_string(JSON.stringify(journey.to_dict())))
	check(same.stars == "31" and same.highest == 3 and same.total_stars() == 4, "journey progress survives saving")
	check(Journey.world_of(50) == 1 and Journey.world_of(51) == 2 and Journey.tag_of(50) == "super_hard" and Journey.tag_of(20) == "hard" and Journey.tag_of(7) == "normal", "worlds and tags")
	check(Journey.world_name(24, "en")["season"] == 1 and Journey.world_name(25, "ar")["season"] == 2 and Journey.world_name(25, "ar")["name"] == Journey.world_name(1, "ar")["name"], "names repeat with a season")
	check(LevelSource.load_level(0) == null, "there is no level 0")


func _test_generated_levels() -> void:
	# Key and locks: the lock is no filled cell, and opens with the last key.
	var level := _level({0: "K.......", 1: ".L......"}, [{"type": "lines", "target": 5}])
	var run := GameState.new(level.run_seed, 0, level)
	var one := Piece.from_rows(["X"], 0)
	check(not run.board.can_place(one, Vector2i(1, 1)), "no piece fits on a lock")
	for x in Board.SIZE:
		if x != 1:
			run.board.place(one, Vector2i(x, 1))
	check(run.board.full_lines().count() == 0, "a row with a lock is not full")
	var result := _finish_row(run, 0)
	check(result.keys == [Vector2i(0, 0)] and result.unlocked == [Vector2i(1, 1)] and run.board.can_place(one, Vector2i(1, 1)), "the key opens the lock")

	level = _level({0: "W......B"}, [{"type": "obstacles", "target": 1}])
	run = GameState.new(level.run_seed, 0, level)
	for i in 2:
		for x in range(1, 7):
			run.board.place(one, Vector2i(x, 0))
		run.board.clear_lines(run.board.full_lines())
	check(run.board.hits_left(Vector2i(7, 0)) == 1 and not run.board.is_empty_at(Vector2i(0, 0)), "a box needs three clears, a paperweight stays")

	level = _level({}, [{"type": "score", "target": 100000}])
	level.piece_limit = 4
	run = GameState.new(level.run_seed, 0, level)
	var random := RandomNumberGenerator.new()
	while not run.is_over:
		var move := _random_move(run, random)
		run.play(move[0], move[1])
	check(run.pieces_used == 4 and run.pieces_left() == 0, "the piece limit ends the level")
	run.help()
	check(run.pieces_left() == 3 and not run.is_over, "help adds 3 pieces to the limit")

	# The generator.
	for n: int in [30, 260, 700, 1500]:
		var a := JSON.stringify(LevelGenerator.generate(n, 3, 0.6).to_dict())
		check(a == JSON.stringify(LevelGenerator.generate(n, 3, 0.6).to_dict()), "level %d is always the same" % n)
	var built := JSON.stringify(LevelBuilder.build(1300, 5, 10).level.to_dict())
	check(built == JSON.stringify(LevelBuilder.build(1300, 5, 10).level.to_dict()), "building a level is repeatable")
	check(LevelGenerator.difficulty(40) > LevelGenerator.difficulty(39) and LevelGenerator.difficulty(41) < LevelGenerator.difficulty(39), "hard levels, then a rest")
	var lowest := 1.0
	var highest := 0.0
	for n in range(1201, 1601):
		if Journey.tag_of(n) == "normal" and n % 10 > 2:
			lowest = minf(lowest, LevelGenerator.difficulty(n))
			highest = maxf(highest, LevelGenerator.difficulty(n))
	check(absf(lowest - 0.55) < 0.02 and absf(highest - 0.9) < 0.02, "endless levels swing between 0.55 and 0.9")

	# The pack. tools/build_levels.gd "check" replays all of it.
	check(LevelSource.pack_size() == 1200, "the pack has 1200 levels")
	var all_valid := true
	var early := ""
	for n in range(1, LevelSource.pack_size() + 1):
		var ready := LevelSource.load_level(n)
		all_valid = all_valid and ready != null and ready.id == n
		for pair: Array in [["pin", Board.Kind.PIN], ["star", Board.Kind.STAR], ["tape", Board.Kind.TAPE], ["box", Board.Kind.BOX], ["weight", Board.Kind.WEIGHT], ["lock", Board.Kind.LOCK]]:
			if ready.kinds.has(pair[1]) and n < LevelGenerator.UNLOCKS[pair[0]]:
				early += " %d" % n
		if ready.piece_limit > 0 and (n < 301 or ready.star_pieces[1] > ready.piece_limit):
			early += " %d" % n
	check(all_valid, "every level loads")
	check(early == "", "nothing appears before it unlocks:" + early)
	for n in range(1, 1201, 29):
		var data := LevelSource.pack_data(n)
		check(SolverBot.new().play_level(Level.from_dict(data), int(data["bot"][0]), LevelBuilder.MAX_PIECES) > 0, "the bot wins level %d" % n)
	for n in range(1, 21):
		var won := false
		for run_seed in 5:
			won = won or SolverBot.new().play_level(LevelSource.load_level(n), run_seed, LevelBuilder.MAX_PIECES) > 0
		check(won, "the bot wins hand-made level %d" % n)


func _test_endless() -> void:
	var endless: Node = root.get_node("Endless")
	var path := "user://test_endless.jsonl"
	DirAccess.remove_absolute(path)
	endless.open(path)
	check(LevelSource.load_level(1201) == null, "level 1201 is not in the pack")
	endless.prepare(1201)
	var waited := 0
	while not LevelSource.endless.has(1204) and waited < 200:
		await create_timer(0.05).timeout
		waited += 1
	check(LevelSource.load_level(1201) != null and LevelSource.load_level(1204) != null, "levels 1201 to 1204 are made in the background")
	var before: String = LevelSource.endless[1201]
	endless.open(path)
	check(LevelSource.endless.size() == 4 and LevelSource.endless[1201] == before, "and stored for ever")


## Saves store only the level number, so point the run at a level that exists.
func _with_sample_id(run: GameState) -> GameState:
	run.level.id = 1
	run.dealer.run_seed = LevelSource.load_level(1).run_seed
	return run


func _test_journey_screens() -> void:
	var save: Node = root.get_node("Save")
	save.journey = Journey.new()
	save.journey_run = {}
	change_scene_to_file("res://scenes/journey.tscn")
	await create_timer(0.1).timeout
	var map: Control = current_scene._map
	var shown: Vector2i = map.visible_levels()
	check(shown.x == 1 and shown.y < 15, "the map draws only levels near the screen")
	map._tap(map.node_position(2))
	check(not current_scene._card.visible, "a locked level can't be opened")
	map._tap(map.node_position(1))
	check(current_scene._card.visible, "an open level shows its card")
	save.journey.stars = "3".repeat(3000)
	save.journey.highest = 3001
	map.center_on(3001)
	shown = map.visible_levels()
	check(shown.x > 2980 and shown.x < 3001 and shown.y > 3001 and shown.y - shown.x < 16, "level 3001 costs no more")
	save.journey = Journey.new()
	current_scene._skip_world()
	await create_timer(0.1).timeout
	check(save.journey.highest == 51, "the test button opens a world")
	save.journey = Journey.new()

	current_scene._play(1)
	await create_timer(0.1).timeout
	var game: Control = current_scene
	check(game.name == "Game" and game.state.level.id == 1 and not save.journey_run.is_empty(), "level 1 starts")
	game.state.scoring.score = game.state.level.goals[0]["target"] - 1
	var spot := _finger_for(game, game.state.tray[0], Vector2i(0, 0))
	_touch(0, game._slot_rect(0).get_center(), true)
	_drag(0, spot)
	_touch(0, spot, false)
	check(game.state.is_won and save.journey.highest == 2 and save.journey.stars == "3" and save.journey_run.is_empty(), "reaching the goal wins and opens level 2")
	await create_timer(0.8).timeout
	check(game._end_panel.visible, "the win panel is shown")
	game._play_next_level()
	check(game.state.level.id == 2 and not game._end_panel.visible, "next level starts")

	game.state.is_over = true
	game._show_game_over()
	await create_timer(0.9).timeout
	check(game._end_panel.visible, "the fail panel is shown")
	game._help_after_ad()
	await create_timer(0.3).timeout
	check(game.state.was_helped and not game.state.is_over and not game._end_panel.visible, "help after the ad goes on with the level")
	Session.mode = Session.CLASSIC


func _test_daily_screens() -> void:
	var save: Node = root.get_node("Save")
	save.daily = Daily.new()
	save.daily_run = {}
	var classic_before := JSON.stringify(save.classic_run)
	change_scene_to_file("res://scenes/daily.tscn")
	await create_timer(0.1).timeout
	check(current_scene._play.text == "DAILY_PLAY", "a fresh day can be played")
	current_scene._on_play()
	await create_timer(0.1).timeout
	var game: Control = current_scene
	check(game.name == "Game" and game.state.day == Daily.today() and save.daily.attempts_left(Daily.today()) == 0, "playing uses the attempt")

	# Leaving and coming back continues the same attempt.
	game._go_to_menu()
	await create_timer(0.1).timeout
	check(current_scene.name == "Daily" and current_scene._play.text == "CONTINUE", "back shows the calendar with Continue")
	current_scene._on_play()
	await create_timer(0.1).timeout
	game = current_scene

	# One point below the goal: the next move earns the stamp.
	game.state.scoring.score = Daily.target_score() - 1
	var spot := _finger_for(game, game.state.tray[0], Vector2i(0, 0))
	_touch(0, game._slot_rect(0).get_center(), true)
	_drag(0, spot)
	_touch(0, spot, false)
	check(save.daily.stamps.has(Daily.today()) and save.daily.streak(Daily.today()) == 1, "reaching the goal stamps the day")
	check(JSON.stringify(save.classic_run) == classic_before, "the Classic run is untouched")

	save.daily_run = {}
	change_scene_to_file("res://scenes/daily.tscn")
	await create_timer(0.1).timeout
	check(current_scene._play.text == "DAILY_EXTRA", "then an extra attempt is offered")
	current_scene._on_play()
	await create_timer(0.3).timeout
	check(current_scene._play.text == "DAILY_PLAY" and save.daily.attempts_left(Daily.today()) == 1, "the rewarded ad gives one attempt")
	save.daily.start_attempt(Daily.today())
	current_scene._refresh()
	check(current_scene._play.disabled, "after that, come back tomorrow")
	Session.mode = Session.CLASSIC


func _test_effects_and_menu() -> void:
	var effects := PaperEffects.new()
	root.add_child(effects)
	var cleared := {}
	for i in 64:
		cleared[Vector2i(i % 8, i / 8)] = i % 6
	effects.play_clear(cleared, Vector2.ZERO, 80.0, Vector2(320, 320))
	effects.play_confetti(Vector2(320, 320))
	check(effects._bits.size() == 64 + PaperEffects.CONFETTI_COUNT and effects.is_processing(), "effects start")
	await create_timer(1.9).timeout
	check(effects._bits.is_empty() and not effects.is_processing(), "effects end and sleep")
	effects.queue_free()

	var save: Node = root.get_node("Save")
	save.set_patterns(true)
	save.open(TEST_SAVE)
	check(save.patterns_on and Paper.show_patterns, "color marks setting is kept")
	save.set_patterns(false)

	# Menu -> game -> menu, with the banner only inside the game.
	var ads: Node = root.get_node("Ads")
	change_scene_to_file("res://scenes/menu.tscn")
	await create_timer(0.1).timeout
	check(current_scene.name == "Menu" and not ads.is_banner_visible(), "menu opens without a banner")
	change_scene_to_file("res://scenes/game.tscn")
	await create_timer(0.1).timeout
	check(current_scene.name == "Game" and ads.is_banner_visible(), "game opens with a banner")
	current_scene._go_to_menu()
	await create_timer(0.1).timeout
	check(current_scene.name == "Menu" and not ads.is_banner_visible(), "back to the menu")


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
