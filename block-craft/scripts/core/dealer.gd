class_name Dealer
extends RefCounted
## Chooses the 3 pieces for the tray.
##
## FAIRNESS RULE: the dealer must NEVER read ad state, ad revenue, purchases or
## the player's record. It only knows the seed, how many trays were dealt, the
## board, and how far the current run has come. Do not add anything else here.
##
## Every tray has its own random stream made from (seed, tray number). So the
## same seed gives the same trays, a saved run only needs these two numbers,
## and one emergency redraw does not change the trays that come later.

const TRAY_SIZE := 3
const COLOR_COUNT := 6
const MAX_DRAWS := 20
## Above this share of filled cells, pieces that fit become twice as likely.
const MERCY_FILL := 0.65
const MERCY_FACTOR := 2.0

var run_seed: int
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
		var weight := entry.weight(progress)
		if replaced.has(entry.family):
			weight = float(replaced[entry.family]) / entry.family_size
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
