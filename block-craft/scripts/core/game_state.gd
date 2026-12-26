class_name GameState
extends RefCounted
## One run of the game: board, tray of 3, clearing, score and game over.
## Pure logic, no nodes, so it can be tested headless.

const TRAY_SIZE := Dealer.TRAY_SIZE

var board := Board.new()
## Always TRAY_SIZE entries; null means that piece was already placed.
var tray: Array[Piece] = []
var scoring := Scoring.new()
var is_over: bool = false
var dealer: Dealer


func _init(run_seed: int) -> void:
	dealer = Dealer.new(run_seed)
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


func _deal() -> void:
	tray = dealer.deal(board, PieceLibrary.progress_for(scoring.score))
