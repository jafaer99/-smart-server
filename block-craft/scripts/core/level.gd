class_name Level
extends RefCounted
## One Journey level as plain data. See to_dict() for the file format.

const GOAL_TYPES: Array[String] = ["score", "lines", "stars", "obstacles", "chain"]

var id: int = 0
var run_seed: int = 0
## 0.0 to 1.0. Also sets how big the dealt pieces are.
var difficulty: float = 0.0
## Board.Kind per cell, row by row.
var kinds: PackedInt32Array = PackedInt32Array()
## Each goal: {"type": String, "target": int}.
var goals: Array[Dictionary] = []
## 0 = unlimited.
var piece_limit: int = 0
## Optional family -> weight, replacing the normal weights.
var piece_weights: Dictionary = {}
## Finish with at most this many pieces for 3 stars, and for 2 stars.
var star_pieces: Array[int] = [0, 0]


## Returns null if the data is not a valid level.
static func from_dict(data: Dictionary) -> Level:
	var rows: Variant = data.get("board")
	var saved_goals: Variant = data.get("goals")
	if not rows is Array or rows.size() != Board.SIZE or not saved_goals is Array or saved_goals.is_empty():
		return null
	var level := Level.new()
	level.id = int(data.get("id", 0))
	level.run_seed = int(data.get("seed", 0))
	level.difficulty = clampf(float(data.get("difficulty", 0.0)), 0.0, 1.0)
	for row: Variant in rows:
		if not row is String or row.length() != Board.SIZE:
			return null
		for code: String in row:
			var kind := Board.KIND_CODES.find(code)
			if kind < 0:
				return null
			level.kinds.append(kind)
	for goal: Variant in saved_goals:
		if not goal is Dictionary or not goal.get("type") in GOAL_TYPES or int(goal.get("target", 0)) <= 0:
			return null
		level.goals.append({"type": goal["type"], "target": int(goal["target"])})
	level.piece_limit = int(data.get("piece_limit", 0))
	level.piece_weights = data.get("piece_weights", {})
	var limits: Array = data.get("star_pieces", [0, 0])
	level.star_pieces.assign(limits.map(func(value: Variant) -> int: return int(value)))
	return level


func to_dict() -> Dictionary:
	var rows: Array[String] = []
	for y in Board.SIZE:
		var row := ""
		for x in Board.SIZE:
			row += Board.KIND_CODES[kinds[y * Board.SIZE + x]]
		rows.append(row)
	return {
		"id": id, "world": Journey.world_of(id), "seed": run_seed, "difficulty": difficulty,
		"tag": Journey.tag_of(id), "board": rows, "goals": goals, "piece_limit": piece_limit,
		"piece_weights": piece_weights, "star_pieces": star_pieces,
	}


## 1 to 3 stars for a finished level: fewer pieces, more stars.
func stars_for(pieces_used: int) -> int:
	if pieces_used <= star_pieces[0]:
		return 3
	return 2 if pieces_used <= star_pieces[1] else 1
