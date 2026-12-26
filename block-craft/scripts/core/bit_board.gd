class_name BitBoard
extends RefCounted
## The board as 64-bit numbers, one bit per cell (bit = y * 8 + x). Trying a
## piece everywhere is then many times faster than with Board. The solver bot
## and the dealer use it.


## All ways to put one piece on the board.
class Placements:
	extends RefCounted
	var masks: PackedInt64Array = PackedInt64Array()
	var origins: Array[Vector2i] = []
	## Lines that the piece touches, as indexes into lines.
	var touched: Array[PackedInt32Array] = []


## Rows 0 to 7, then columns 0 to 7.
static var lines: PackedInt64Array = PackedInt64Array()
## Piece id -> Placements.
static var placements: Dictionary = {}


## Builds the tables. Call once on the main thread before another one uses them.
static func prepare() -> void:
	if not lines.is_empty():
		return
	var made := PackedInt64Array()
	for y in Board.SIZE:
		made.append(0xFF << (y * 8))
	for x in Board.SIZE:
		var column := 0
		for y in Board.SIZE:
			column |= 1 << (y * 8 + x)
		made.append(column)
	for entry: PieceLibrary.Entry in PieceLibrary.entries():
		placements[entry.id] = _find_placements(entry.piece)
	lines = made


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
			result.touched.append(touched)
	return result


## [cells that count as full, cells of closed locks]
static func read(board: Board) -> Array[int]:
	var filled := 0
	var locked := 0
	for i in Board.SIZE * Board.SIZE:
		var value := board.get_cell(Vector2i(i % Board.SIZE, i / Board.SIZE))
		if value == Board.LOCKED:
			locked |= 1 << i
		elif value != Board.EMPTY:
			filled |= 1 << i
	return [filled, locked]


## True if the piece fits somewhere on a board with these cells taken.
static func fits(piece_id: String, taken: int) -> bool:
	var places: Placements = placements[piece_id]
	for mask: int in places.masks:
		if taken & mask == 0:
			return true
	return false


## Number of 1 bits.
static func count(bits: int) -> int:
	bits -= (bits >> 1) & 0x5555555555555555
	bits = (bits & 0x3333333333333333) + ((bits >> 2) & 0x3333333333333333)
	bits = (bits + (bits >> 4)) & 0x0F0F0F0F0F0F0F0F
	return (bits * 0x0101010101010101) >> 56
