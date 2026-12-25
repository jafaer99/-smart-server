extends SceneTree
## Headless tests. Run from the project folder:
##   godot --headless -s tests/run_tests.gd
## Exit code is 0 when everything passes.

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_test_piece()
	_test_board()
	await _test_dragging()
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


## Plays the real scene with simulated fingers.
func _test_dragging() -> void:
	var game: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var board: Board = game.board
	var view: BoardView = game._board_view
	var held: PieceView = game._piece_view
	var tray: Vector2 = game._tray_rect.get_center()

	# First sample is the L (2x3). Aim its top-left cell at the board's (3, 4),
	# a bit off-center to check snapping.
	var cell := view.cell_size
	var aim := view.position + Vector2(3, 4) * cell + Vector2(cell, cell * 4.5) + Vector2(20, -20)
	_touch(0, tray, true)
	_drag(0, aim)
	await create_timer(0.2).timeout
	check(is_equal_approx(held.cell_size, cell), "held piece grows to board size")
	check(is_equal_approx(held.position.y + held.pixel_size().y + cell * 1.5, aim.y), "floats 1.5 cells above the finger")
	check(view._ghost_piece != null and view._ghost_origin == Vector2i(3, 4), "ghost shows the landing spot")
	_touch(1, tray, true)
	_touch(1, tray, false)
	await process_frame
	check(game._finger == 0, "second finger is ignored")
	_touch(0, aim, false)
	await process_frame
	check(board.get_cell(Vector2i(3, 4)) == 0 and board.get_cell(Vector2i(4, 6)) == 0, "piece lands on the ghost")
	check(view._ghost_piece == null, "ghost disappears after the drop")

	# Second sample is the 2x2 square: drop it on top of the L.
	var second := held.piece
	var home := held.position
	var bad := view.position + Vector2(3, 5) * cell + Vector2(cell, cell * 3.5)
	_touch(0, tray, true)
	_drag(0, bad)
	await create_timer(0.2).timeout
	check(view._ghost_piece == null, "no ghost on an invalid spot")
	_touch(0, bad, false)
	await create_timer(0.4).timeout
	check(held.piece == second and held.position.is_equal_approx(home), "invalid drop returns to the tray")
	check(board.is_empty_at(Vector2i(4, 5)), "invalid drop places nothing")
	game.queue_free()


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
