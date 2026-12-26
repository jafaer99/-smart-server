class_name MoveResult
extends RefCounted
## What happened in one move. The screen uses it to play effects.

var lines: Lines
## Cleared cell (Vector2i) -> the color index it had.
var cleared: Dictionary = {}
## Journey: cells of removed obstacles and collected stars.
var obstacles: Array[Vector2i] = []
## Obstacles that were hit but are still there.
var damaged: Array[Vector2i] = []
var stars: Array[Vector2i] = []
var keys: Array[Vector2i] = []
var unlocked: Array[Vector2i] = []
## True when a clear left the whole board empty.
var board_empty: bool = false

## Filled in by Scoring.
var chain: int = 0
var line_points: int = 0
var bonus: int = 0
var total: int = 0


## 0 = no praise, then 1 (2 lines) up to 4 (5+ lines or an empty board).
func praise_level() -> int:
	if board_empty:
		return 4
	return clampi(lines.count() - 1, 0, 4)
