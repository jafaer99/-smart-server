class_name PieceLibrary
extends RefCounted
## All piece shapes and their weights, loaded once from data/pieces.json.
## Every orientation is its own entry, e.g. "l4_0" to "l4_7".

const PATH := "res://data/pieces.json"


class Entry:
	extends RefCounted
	var id: String
	var family: String
	var piece: Piece
	## Family weight divided equally between its orientations.
	var weight_start: float
	var weight_late: float
	var is_small: bool
	## Number of orientations in the family.
	var family_size: int

	func weight(progress: float) -> float:
		return lerpf(weight_start, weight_late, progress)


static var _entries: Array[Entry] = []
static var _late_score: int = 1


static func entries() -> Array[Entry]:
	_load()
	return _entries


## 0.0 at the start of a run, 1.0 from the "late" score on.
static func progress_for(score: int) -> float:
	_load()
	return clampf(float(score) / _late_score, 0.0, 1.0)


## A fresh piece by id, or null if the id is unknown.
static func create(id: String, color: int) -> Piece:
	for entry: Entry in entries():
		if entry.id == id:
			return entry.piece.with_color(color)
	return null


## The piece turned a quarter to the right, or null if that looks the same.
static func rotated(piece: Piece) -> Piece:
	var turned: Array[Vector2i] = []
	for cell: Vector2i in piece.cells:
		turned.append(Vector2i(piece.size.y - 1 - cell.y, cell.x))
	for entry: Entry in entries():
		var same := entry.piece.cells.size() == turned.size()
		for cell: Vector2i in entry.piece.cells:
			same = same and turned.has(cell)
		if same:
			return null if entry.id == piece.id else entry.piece.with_color(piece.color)
	return null


static func _load() -> void:
	if not _entries.is_empty():
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_late_score = int(data["late_score"])
	var small: Array = data["small_families"]
	for family: Dictionary in data["families"]:
		var shapes: Array = family["shapes"]
		for i in shapes.size():
			var entry := Entry.new()
			entry.family = family["id"]
			entry.id = "%s_%d" % [entry.family, i]
			var rows: Array[String] = []
			rows.assign(shapes[i])
			entry.piece = Piece.from_rows(rows, 0)
			entry.piece.id = entry.id
			entry.weight_start = float(family["weight_start"]) / shapes.size()
			entry.weight_late = float(family["weight_late"]) / shapes.size()
			entry.family_size = shapes.size()
			entry.is_small = small.has(entry.family)
			_entries.append(entry)
