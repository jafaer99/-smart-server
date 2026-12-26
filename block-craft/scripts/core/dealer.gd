class_name Dealer
extends RefCounted
## Chooses the pieces for the tray: 3 at the start, then a new one for each
## piece that is placed.
##
## FAIRNESS RULE: the dealer must NEVER read ad state, ad revenue, purchases or
## the player's record. It only knows the seed, how many deals there were, the
## board, and how far the current run has come. Do not add anything else here.
##
## Every deal has its own random stream made from (seed, deal number). So the
## same seed gives the same pieces, a saved run only needs these two numbers,
## and an unusual board does not change the deals that come later.

const TRAY_SIZE := 3
const COLOR_COUNT := 6
const MAX_DRAWS := 20
## Above this share of filled cells, pieces that fit become twice as likely.
const MERCY_FILL := 0.65
const MERCY_FACTOR := 2.0
## A new single piece suits the board: one that fits is this much more likely.
## Not a promise, or a run would never end. Measured with a simple player: runs
## take about 70 pieces with trays of 3, 200 with single pieces and factor 1,
## 300 with factor 3 and over 1000 with factor 8.
const FIT_FACTOR := 3.0

var run_seed: int
## The first tray counts as one deal, and so does every single new piece.
var trays_dealt: int = 0
## Off in the Daily Challenge, where everybody must get the same pieces.
var mercy_on: bool = true
## Journey levels may replace the weight of some families.
var family_weights: Dictionary = {}


func _init(new_seed: int) -> void:
	run_seed = new_seed


## progress: 0.0 = start weights, 1.0 = late weights.
func deal(board: Board, progress: float) -> Array[Piece]:
	var rng := RandomNumberGenerator.new()
	rng.seed = StableHash.of_ints([run_seed, trays_dealt])
	trays_dealt += 1

	var weights := weights_for(board, progress, mercy_on, family_weights)
	for draw in MAX_DRAWS:
		var tray := _draw_tray(rng, weights)
		if _any_fits(board, tray):
			return tray
	return _small_tray(rng, board, progress)


## One new piece for the place of the one just used. `others` are the pieces
## still in the tray.
func deal_one(board: Board, progress: float, others: Array[Piece]) -> Piece:
	var rng := RandomNumberGenerator.new()
	rng.seed = StableHash.of_ints([run_seed, trays_dealt])
	trays_dealt += 1
	BitBoard.prepare()
	var bits := BitBoard.read(board)
	var taken := bits[0] | bits[1]
	var weights := PackedFloat32Array()
	for entry: PieceLibrary.Entry in PieceLibrary.entries():
		var weight := _base_weight(entry, progress, family_weights)
		if mercy_on and BitBoard.fits(entry.id, taken):
			weight *= FIT_FACTOR
		# Never the same piece in all 3 slots.
		if others.size() == TRAY_SIZE - 1 and others.all(func(piece: Piece) -> bool: return piece.id == entry.id):
			weight = 0.0
		weights.append(weight)
	return PieceLibrary.entries()[_weighted_pick(rng, weights)].piece.with_color(rng.randi_range(0, COLOR_COUNT - 1))


static func _base_weight(entry: PieceLibrary.Entry, progress: float, replaced: Dictionary) -> float:
	if replaced.has(entry.family):
		return float(replaced[entry.family]) / entry.family_size
	return entry.weight(progress)


## Three small pieces, as help after a failed level.
func deal_small(board: Board, progress: float) -> Array[Piece]:
	var rng := RandomNumberGenerator.new()
	rng.seed = StableHash.of_ints([run_seed, trays_dealt])
	trays_dealt += 1
	return _small_tray(rng, board, progress)


## One weight per PieceLibrary entry, with the mercy rule applied.
static func weights_for(board: Board, progress: float, allow_mercy: bool = true, replaced: Dictionary = {}) -> PackedFloat32Array:
	var mercy := allow_mercy and board.fill_ratio() > MERCY_FILL
	var weights := PackedFloat32Array()
	for entry: PieceLibrary.Entry in PieceLibrary.entries():
		var weight := _base_weight(entry, progress, replaced)
		if mercy and board.fits_anywhere(entry.piece):
			weight *= MERCY_FACTOR
		weights.append(weight)
	return weights


func _draw_tray(rng: RandomNumberGenerator, weights: PackedFloat32Array) -> Array[Piece]:
	var picks: Array[int] = []
	var tray: Array[Piece] = []
	for slot in TRAY_SIZE:
		var allowed := weights
		if slot == TRAY_SIZE - 1 and picks.count(picks[0]) == picks.size():
			# Never the same piece in all 3 slots.
			allowed = weights.duplicate()
			allowed[picks[0]] = 0.0
		var pick := _weighted_pick(rng, allowed)
		picks.append(pick)
		tray.append(PieceLibrary.entries()[pick].piece.with_color(rng.randi_range(0, COLOR_COUNT - 1)))
	return tray


## Last resort on a crowded board: only 1x1, 1x2 and 1x3. The first one is
## chosen from those that fit; a single always does while any cell is empty.
func _small_tray(rng: RandomNumberGenerator, board: Board, progress: float) -> Array[Piece]:
	var small := PackedFloat32Array()
	var fitting := PackedFloat32Array()
	for entry: PieceLibrary.Entry in PieceLibrary.entries():
		var weight := entry.weight(progress) if entry.is_small else 0.0
		small.append(weight)
		fitting.append(weight if board.fits_anywhere(entry.piece) else 0.0)
	var tray := _draw_tray(rng, small)
	if not _any_fits(board, tray):
		var pick := _weighted_pick(rng, fitting)
		tray[0] = PieceLibrary.entries()[pick].piece.with_color(tray[0].color)
	return tray


func _any_fits(board: Board, tray: Array[Piece]) -> bool:
	for piece: Piece in tray:
		if board.fits_anywhere(piece):
			return true
	return false


func _weighted_pick(rng: RandomNumberGenerator, weights: PackedFloat32Array) -> int:
	var total := 0.0
	for weight: float in weights:
		total += weight
	var left := rng.randf() * total
	var last := 0
	for i in weights.size():
		if weights[i] <= 0.0:
			continue
		last = i
		left -= weights[i]
		if left < 0.0:
			return i
	return last
