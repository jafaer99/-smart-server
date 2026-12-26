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
## 0 in Classic; the date, like 20261225, in the Daily Challenge.
var day: int = 0


func _init(run_seed: int, daily_day: int = 0) -> void:
	day = daily_day
	dealer = Dealer.new(run_seed)
	dealer.mercy_on = day == 0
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
	var progress := PieceLibrary.progress_for(scoring.score)
	if day > 0:
		# By tray number, not by score: the same pieces for every player.
		progress = minf(1.0, float(dealer.trays_dealt) / Daily.trays_to_late())
	tray = dealer.deal(board, progress)


# --- Saving ----------------------------------------------------------------

## Plain data that survives JSON.
func to_dict() -> Dictionary:
	var pieces: Array = []
	for piece: Piece in tray:
		pieces.append(null if piece == null else {"id": piece.id, "color": piece.color})
	return {
		"day": day,
		"seed": dealer.run_seed,
		"trays_dealt": dealer.trays_dealt,
		"board": Array(board.to_array()),
		"tray": pieces,
		"score": scoring.score,
		"chain": scoring.chain,
		"misses": scoring.misses,
	}


## Rebuilds a saved run. Returns null if the data is damaged or the run is over.
static func from_dict(data: Dictionary) -> GameState:
	for key: String in ["seed", "trays_dealt", "score", "chain", "misses"]:
		if not (data.get(key) is float or data.get(key) is int):
			return null
	if not data.get("board") is Array or not data.get("tray") is Array or data["tray"].size() != TRAY_SIZE:
		return null
	var saved_day: Variant = data.get("day", 0)
	var run := GameState.new(int(data["seed"]), int(saved_day) if saved_day is float or saved_day is int else 0)
	if not run.board.load_array(data["board"], Dealer.COLOR_COUNT):
		return null
	for slot in TRAY_SIZE:
		var saved: Variant = data["tray"][slot]
		run.tray[slot] = null
		if saved is Dictionary:
			var color := clampi(int(saved.get("color", 0)), 0, Dealer.COLOR_COUNT - 1)
			run.tray[slot] = PieceLibrary.create(str(saved.get("id", "")), color)
			if run.tray[slot] == null:
				return null
	run.dealer.trays_dealt = int(data["trays_dealt"])
	run.scoring.score = maxi(0, int(data["score"]))
	run.scoring.chain = clampi(int(data["chain"]), 0, Scoring.MAX_CHAIN)
	run.scoring.misses = clampi(int(data["misses"]), 0, Scoring.CHAIN_MISSES - 1)
	run.refresh_game_over()
	return null if run.is_over else run
