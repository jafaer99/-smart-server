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

## Journey only; null in the other modes.
var level: Level = null
var is_won: bool = false
var pieces_used: int = 0
var lines_cleared: int = 0
var stars_collected: int = 0
var best_chain: int = 0
## The "+3 small pieces" help can be used once per attempt.
var was_helped: bool = false


func _init(run_seed: int, daily_day: int = 0, journey_level: Level = null) -> void:
	day = daily_day
	level = journey_level
	dealer = Dealer.new(run_seed)
	dealer.mercy_on = day == 0
	if level != null:
		board.set_kinds(level.kinds)
		dealer.family_weights = level.piece_weights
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
	var report := board.clear_lines(result.lines)
	result.cleared = report.removed
	result.obstacles.assign(report.destroyed.keys())
	result.stars = report.stars
	result.keys = report.keys
	result.unlocked = report.unlocked
	result.board_empty = result.lines.count() > 0 and board.is_empty()
	scoring.apply(result, piece.cells.size())
	if level != null and _update_goals(result):
		return result
	if tray.count(null) == TRAY_SIZE:
		_deal()
		result.dealt = true
	refresh_game_over()
	return result


## Counts the move toward the goals. Returns true if the level is now won.
func _update_goals(result: MoveResult) -> bool:
	pieces_used += 1
	lines_cleared += result.lines.count()
	stars_collected += result.stars.size()
	best_chain = maxi(best_chain, scoring.chain)
	for i in level.goals.size():
		if goal_progress(i) < level.goals[i]["target"]:
			return false
	is_won = true
	is_over = true
	return true


func goal_progress(index: int) -> int:
	var target: int = level.goals[index]["target"]
	match level.goals[index]["type"]:
		"score":
			return mini(scoring.score, target)
		"lines":
			return mini(lines_cleared, target)
		"stars":
			return mini(stars_collected, target)
		"obstacles":
			return clampi(target - board.obstacles_left(), 0, target)
		_:
			return mini(best_chain, target)


## Pieces left before a level with a piece limit ends, or -1 without a limit.
func pieces_left() -> int:
	if level == null or level.piece_limit == 0:
		return -1
	return maxi(0, level.piece_limit + (TRAY_SIZE if was_helped else 0) - pieces_used)


## After a failed level: 3 small pieces to go on with. They also raise the limit.
func help() -> void:
	was_helped = true
	tray = dealer.deal_small(board, _progress())
	refresh_game_over()


func fits(slot: int) -> bool:
	return tray[slot] != null and board.fits_anywhere(tray[slot])


func refresh_game_over() -> void:
	is_over = true
	if pieces_left() == 0:
		return
	for slot in TRAY_SIZE:
		if fits(slot):
			is_over = false


func _deal() -> void:
	tray = dealer.deal(board, _progress())


## How far the piece weights have moved from "start" to "late".
func _progress() -> float:
	if level != null:
		return level.difficulty
	if day > 0:
		# By tray number, not by score: the same pieces for every player.
		return minf(1.0, float(dealer.trays_dealt) / Daily.trays_to_late())
	return PieceLibrary.progress_for(scoring.score)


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
		"level": 0 if level == null else level.id,
		"board": board.to_dict(),
		"tray": pieces,
		"score": scoring.score,
		"chain": scoring.chain,
		"misses": scoring.misses,
		"pieces_used": pieces_used,
		"lines_cleared": lines_cleared,
		"stars_collected": stars_collected,
		"best_chain": best_chain,
		"was_helped": was_helped,
	}


## Rebuilds a saved run. Returns null if the data is damaged or the run is over.
static func from_dict(data: Dictionary) -> GameState:
	for key: String in ["seed", "trays_dealt", "score", "chain", "misses"]:
		if not (data.get(key) is float or data.get(key) is int):
			return null
	if not data.get("board") is Dictionary or not data.get("tray") is Array or data["tray"].size() != TRAY_SIZE:
		return null
	var level_id := _whole(data, "level")
	var saved_level: Level = LevelSource.load_level(level_id) if level_id > 0 else null
	if level_id > 0 and saved_level == null:
		return null
	if saved_level != null and saved_level.run_seed != int(data["seed"]):
		# The level's data changed since this was saved.
		return null
	var run := GameState.new(int(data["seed"]), _whole(data, "day"), saved_level)
	if not run.board.load_dict(data["board"]):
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
	run.pieces_used = _whole(data, "pieces_used")
	run.lines_cleared = _whole(data, "lines_cleared")
	run.stars_collected = _whole(data, "stars_collected")
	run.best_chain = _whole(data, "best_chain")
	run.was_helped = data.get("was_helped") == true
	run.refresh_game_over()
	return null if run.is_over else run


static func _whole(data: Dictionary, key: String) -> int:
	var value: Variant = data.get(key)
	return maxi(0, int(value)) if value is float or value is int else 0
