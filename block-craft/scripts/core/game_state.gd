class_name GameState
extends RefCounted
## One run of the game: board, tray of 3, clearing, score and game over.
## Pure logic, no nodes, so it can be tested headless.

const TRAY_SIZE := 3
const COLOR_COUNT := 6
const MAX_DEAL_TRIES := 20

## Temporary shapes with equal chances. Milestone 4 replaces this with the
## full weighted list and the real dealer.
const SAMPLES: Array = [
	["X"], ["XX"], ["X", "X"], ["XXX"], ["X", "X", "X"],
	["XX", "XX"], ["XX", "X."], [".X", "XX"], ["XXXX"], ["X", "X", "X", "X"],
	["X.", "X.", "XX"], ["XXX", "X.."], ["XXX", ".X."], [".XX", "XX."],
	["XXX", "XXX"], ["XXX", "XXX", "XXX"],
]

var board := Board.new()
## Always TRAY_SIZE entries; null means that piece was already placed.
var tray: Array[Piece] = []
var scoring := Scoring.new()
var is_over: bool = false

var _rng := RandomNumberGenerator.new()


func _init(run_seed: int) -> void:
	_rng.seed = run_seed
	_deal()


## Places a tray piece, clears full lines, refills an empty tray and checks for
## game over. Returns null if the move is not allowed.
func play(slot: int, origin: Vector2i) -> MoveResult:
	var piece := tray[slot]
	if is_over or piece == null or not board.place(piece, origin):
		return null
	tray[slot] = null
	var result := MoveResult.new()
	result.lines = board.full_lines()
	for cell: Vector2i in result.lines.cells():
		result.cleared[cell] = board.get_cell(cell)
	board.clear_lines(result.lines)
	result.board_empty = result.lines.count() > 0 and board.is_empty()
	scoring.apply(result, piece.cells.size())
	if tray.count(null) == TRAY_SIZE:
		_deal()
		result.dealt = true
	refresh_game_over()
	return result


func fits(slot: int) -> bool:
	return tray[slot] != null and board.fits_anywhere(tray[slot])


func refresh_game_over() -> void:
	is_over = true
	for slot in TRAY_SIZE:
		if fits(slot):
			is_over = false


## Deals 3 pieces, at least one of which can be placed right now.
func _deal() -> void:
	for attempt in MAX_DEAL_TRIES:
		tray.clear()
		for slot in TRAY_SIZE:
			tray.append(_random_piece(_rng.randi_range(0, SAMPLES.size() - 1)))
		for slot in TRAY_SIZE:
			if fits(slot):
				return
	# Very crowded board: a single square always fits, because a move never
	# leaves the board completely full.
	tray[0] = _random_piece(0)


func _random_piece(sample: int) -> Piece:
	var rows: Array[String] = []
	rows.assign(SAMPLES[sample])
	return Piece.from_rows(rows, _rng.randi_range(0, COLOR_COUNT - 1))
