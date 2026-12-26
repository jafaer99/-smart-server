class_name Scoring
extends RefCounted
## Score and chain (combo) for one run. Pure logic.

const LINE_POINTS: Array[int] = [0, 10, 30, 60, 100, 150]
const EXTRA_LINE_POINTS := 50
const BOARD_CLEAR_BONUS := 300
const MAX_CHAIN := 10
## The chain breaks after this many moves in a row without a clear.
const CHAIN_MISSES := 3

var score: int = 0
## 0 = no chain. The first clear makes it 1, so its points are not multiplied.
var chain: int = 0
## Moves without a clear since the last clear.
var misses: int = 0


static func points_for_lines(count: int) -> int:
	var top := LINE_POINTS.size() - 1
	if count <= top:
		return LINE_POINTS[count]
	return LINE_POINTS[top] + (count - top) * EXTRA_LINE_POINTS


## Scores one move and fills in the point fields of the result.
func apply(result: MoveResult, cells_placed: int) -> void:
	var line_count := result.lines.count()
	if line_count > 0:
		chain = mini(chain + 1, MAX_CHAIN)
		misses = 0
	elif chain > 0:
		misses += 1
		if misses >= CHAIN_MISSES:
			chain = 0
			misses = 0
	result.chain = chain
	result.line_points = points_for_lines(line_count) * chain
	result.bonus = BOARD_CLEAR_BONUS if result.board_empty else 0
	result.total = cells_placed + result.line_points + result.bonus
	score += result.total
