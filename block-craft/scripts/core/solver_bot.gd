class_name SolverBot
extends RefCounted
## Plays Journey levels to check that they can be won. For each tray it tries
## the pieces in every order, keeping only the few best boards after each piece.
##
## The board is kept as 64-bit numbers, one bit per cell (bit = y * 8 + x),
## which makes thousands of tries per second possible on a phone.

## Boards kept after each piece.
const BEAM := 4
## Random part of every try, so two runs are not the same.
const NOISE := 1.5

const W_FILLED := 1.0
const W_EDGES := 0.7
const W_TARGET_LINES := 0.4
const W_LINE := 3.0
const W_LINE_GOAL := 8.0
const W_HIT := 8.0
const W_COLLECT := 12.0

const NOT_LAST_COLUMN := 0x7F7F7F7F7F7F7F7F
const NOT_LAST_ROW := 0x00FFFFFFFFFFFFFF


## All ways to put one piece on the board.
class Placements:
	extends RefCounted
	var masks: PackedInt64Array = PackedInt64Array()
	var origins: Array[Vector2i] = []
	## Lines that the piece touches, as indexes into _lines.
	var lines: Array[PackedInt32Array] = []


class Node64:
	extends RefCounted
	var filled: int
	var locked: int
	## Obstacles, and those with at least 2 and 3 clears left.
	var hit_1: int
	var hit_2: int
	var hit_3: int
	var stars: int
	var keys: int
	var gain: float
	var score: float
	## Slots already used, one bit each.
	var used: int
	var moves: Array = []


## Rows 0 to 7, then columns 0 to 7.
static var _lines: PackedInt64Array = PackedInt64Array()
static var _placements: Dictionary = {}

var _rng := RandomNumberGenerator.new()


## Call once on the main thread before a bot runs on another one.
static func prepare() -> void:
	if not _lines.is_empty():
		return
	var lines := PackedInt64Array()
	for y in Board.SIZE:
		lines.append(0xFF << (y * 8))
	for x in Board.SIZE:
		var column := 0
		for y in Board.SIZE:
			column |= 1 << (y * 8 + x)
		lines.append(column)
	for entry: PieceLibrary.Entry in PieceLibrary.entries():
		_placements[entry.id] = _find_placements(entry.piece)
	_lines = lines


static func _find_placements(piece: Piece) -> Placements:
	var result := Placements.new()
	for y in Board.SIZE - piece.size.y + 1:
		for x in Board.SIZE - piece.size.x + 1:
			var mask := 0
			for cell: Vector2i in piece.cells:
				mask |= 1 << ((y + cell.y) * 8 + x + cell.x)
			var touched := PackedInt32Array()
			for i in piece.size.y:
				touched.append(y + i)
			for i in piece.size.x:
				touched.append(8 + x + i)
			result.masks.append(mask)
			result.origins.append(Vector2i(x, y))
			result.lines.append(touched)
	return result


## Plays the whole level. Returns the number of pieces used, or 0 for a loss.
## Runs longer than max_pieces count as lost. The level's own limit is obeyed.
func play_level(level: Level, bot_seed: int, max_pieces: int) -> int:
	prepare()
	_rng.seed = StableHash.of_ints([level.id, bot_seed])
	var state := GameState.new(level.run_seed, 0, level)
	while not state.is_over and state.pieces_used < max_pieces:
		for move: Array in best_moves(state):
			state.play(move[0], move[1])
			if state.is_over:
				break
	return state.pieces_used if state.is_won else 0


## The moves for the current tray, each [slot, origin].
func best_moves(state: GameState) -> Array:
	var line_weight := W_LINE
	for goal: Dictionary in state.level.goals:
		if goal["type"] in ["lines", "chain", "score"]:
			line_weight = W_LINE_GOAL
	var root := _read(state)
	# Lines through something that still has to be cleared.
	var wanted := root.hit_1 | root.stars | root.keys
	var target_lines := 0
	for line: int in _lines:
		if line & wanted != 0 and line & root.locked == 0:
			target_lines |= line

	var beam: Array[Node64] = [root]
	for depth in GameState.TRAY_SIZE:
		var next: Array[Node64] = []
		for node: Node64 in beam:
			_expand(node, state.tray, next, line_weight, target_lines)
		if next.is_empty():
			break
		beam = next
	return beam[0].moves


func _read(state: GameState) -> Node64:
	var node := Node64.new()
	for y in Board.SIZE:
		for x in Board.SIZE:
			var cell := Vector2i(x, y)
			var bit := 1 << (y * 8 + x)
			var value := state.board.get_cell(cell)
			if value == Board.LOCKED:
				node.locked |= bit
			elif value != Board.EMPTY:
				node.filled |= bit
			var hits := state.board.hits_left(cell)
			if hits >= 1:
				node.hit_1 |= bit
			if hits >= 2:
				node.hit_2 |= bit
			if hits >= 3:
				node.hit_3 |= bit
			match state.board.kind_at(cell):
				Board.Kind.STAR:
					node.stars |= bit
				Board.Kind.KEY:
					node.keys |= bit
				Board.Kind.WEIGHT:
					# Never goes away: more hits than any level can make.
					node.hit_1 |= bit
					node.hit_2 |= bit
					node.hit_3 |= bit
	return node


## Tries every remaining piece everywhere and keeps the best boards in `best`,
## sorted, at most BEAM of them.
func _expand(node: Node64, tray: Array[Piece], best: Array[Node64], line_weight: float, target_lines: int) -> void:
	var taken := node.filled | node.locked
	var done_ids: Array[String] = []
	for slot in GameState.TRAY_SIZE:
		var piece := tray[slot]
		if piece == null or node.used & (1 << slot) != 0 or done_ids.has(piece.id):
			continue
		done_ids.append(piece.id)
		var places: Placements = _placements[piece.id]
		for i in places.masks.size():
			var mask := places.masks[i]
			if taken & mask != 0:
				continue
			var filled := node.filled | mask
			var cleared := 0
			var count := 0
			for line: int in places.lines[i]:
				var line_mask := _lines[line]
				if filled & line_mask == line_mask:
					cleared |= line_mask
					count += 1
			var gain := node.gain
			if count > 0:
				var hit := cleared & node.hit_1
				filled &= ~(cleared & ~(hit & node.hit_2))
				gain += line_weight * count + W_HIT * _count(hit) \
					+ W_COLLECT * _count(cleared & (node.stars | node.keys))
			var score := gain + _rng.randf() * NOISE \
				- W_FILLED * _count(filled) \
				- W_EDGES * _count((filled ^ (filled >> 1)) & NOT_LAST_COLUMN) \
				- W_EDGES * _count((filled ^ (filled >> 8)) & NOT_LAST_ROW) \
				+ W_TARGET_LINES * _count(filled & target_lines)
			if best.size() == BEAM and score <= best[BEAM - 1].score:
				continue
			_insert(best, _child(node, slot, places.origins[i], filled, cleared, gain, score))


func _child(node: Node64, slot: int, origin: Vector2i, filled: int, cleared: int, gain: float, score: float) -> Node64:
	var child := Node64.new()
	child.filled = filled
	child.hit_1 = node.hit_1 & ~(cleared & ~node.hit_2)
	child.hit_2 = node.hit_2 & ~(cleared & ~node.hit_3)
	child.hit_3 = node.hit_3
	child.stars = node.stars & ~cleared
	child.keys = node.keys & ~cleared
	child.locked = 0 if node.keys != 0 and child.keys == 0 else node.locked
	child.gain = gain
	child.score = score
	child.used = node.used | (1 << slot)
	child.moves = node.moves.duplicate()
	child.moves.append([slot, origin])
	return child


func _insert(best: Array[Node64], child: Node64) -> void:
	var at := best.size()
	while at > 0 and best[at - 1].score < child.score:
		at -= 1
	best.insert(at, child)
	if best.size() > BEAM:
		best.pop_back()


## Number of 1 bits.
static func _count(bits: int) -> int:
	bits -= (bits >> 1) & 0x5555555555555555
	bits = (bits & 0x3333333333333333) + ((bits >> 2) & 0x3333333333333333)
	bits = (bits + (bits >> 4)) & 0x0F0F0F0F0F0F0F0F
	return (bits * 0x0101010101010101) >> 56
