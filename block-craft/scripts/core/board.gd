class_name Board
extends RefCounted
## The 8x8 grid. Pure game logic: no nodes, no drawing, testable headless.

const SIZE := 8
const EMPTY := -1
## Cell value of an obstacle that fills its cell. _kinds says which one.
const BLOCKED := 6
## Cell value of a closed lock: no piece fits there and no line through it is
## full. All locks open when the last key is collected.
const LOCKED := 7

## Special cells of Journey levels. A paperweight is never removed.
enum Kind { NONE, PIN, TAPE, BOX, WEIGHT, LOCK, STAR, KEY }
## The same list as letters, for level files.
const KIND_CODES := ".PTBWLSK"
## Clears needed to remove an obstacle.
const HITS := {Kind.PIN: 1, Kind.TAPE: 2, Kind.BOX: 3}

## One int per cell, row by row: EMPTY, a color index or BLOCKED.
var _cells: PackedInt32Array = PackedInt32Array()
var _kinds: PackedInt32Array = PackedInt32Array()
## Clears left for obstacles.
var _hits: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_cells.resize(SIZE * SIZE)
	_kinds.resize(SIZE * SIZE)
	_hits.resize(SIZE * SIZE)
	clear()


func clear() -> void:
	_cells.fill(EMPTY)
	_kinds.fill(Kind.NONE)
	_hits.fill(0)


static func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE


func get_cell(cell: Vector2i) -> int:
	return _cells[cell.y * SIZE + cell.x]


func is_empty_at(cell: Vector2i) -> bool:
	return is_inside(cell) and get_cell(cell) == EMPTY


func is_empty() -> bool:
	return _cells.count(EMPTY) == _cells.size()


func fill_ratio() -> float:
	return 1.0 - float(_cells.count(EMPTY)) / _cells.size()


## True if every cell of the piece lands on an empty board cell.
func can_place(piece: Piece, origin: Vector2i) -> bool:
	for offset: Vector2i in piece.cells:
		if not is_empty_at(origin + offset):
			return false
	return true


## Places the piece. Returns false and changes nothing if it does not fit.
func place(piece: Piece, origin: Vector2i) -> bool:
	if not can_place(piece, origin):
		return false
	for offset: Vector2i in piece.cells:
		var cell := origin + offset
		_cells[cell.y * SIZE + cell.x] = piece.color
	return true


func fits_anywhere(piece: Piece) -> bool:
	for y in SIZE - piece.size.y + 1:
		for x in SIZE - piece.size.x + 1:
			if can_place(piece, Vector2i(x, y)):
				return true
	return false


## Rows and columns that are full right now.
func full_lines() -> Lines:
	return _find_lines({})


## Rows and columns that would be full if the piece were placed at origin.
func lines_after(piece: Piece, origin: Vector2i) -> Lines:
	var extra := {}
	for offset: Vector2i in piece.cells:
		extra[origin + offset] = true
	return _find_lines(extra)


## Clears the given lines together: colored cells empty, obstacles take a hit,
## and stars under cleared cells are collected.
func clear_lines(lines: Lines) -> ClearReport:
	return clear_cells(lines.cells())


## The same for any cells, used by the scissors. Skips empty and locked cells.
func clear_cells(cells: Array[Vector2i]) -> ClearReport:
	var report := ClearReport.new()
	for cell: Vector2i in cells:
		var i := cell.y * SIZE + cell.x
		if _cells[i] == EMPTY or _cells[i] == LOCKED:
			continue
		if _cells[i] == BLOCKED:
			if not HITS.has(_kinds[i]):
				continue
			_hits[i] -= 1
			if _hits[i] > 0:
				report.damaged.append(cell)
				continue
			report.destroyed[cell] = _kinds[i]
			_kinds[i] = Kind.NONE
		else:
			report.removed[cell] = _cells[i]
			if _kinds[i] == Kind.STAR:
				report.stars.append(cell)
				_kinds[i] = Kind.NONE
			elif _kinds[i] == Kind.KEY:
				report.keys.append(cell)
				_kinds[i] = Kind.NONE
		_cells[i] = EMPTY
	if not report.keys.is_empty() and _kinds.count(Kind.KEY) == 0:
		for i in _cells.size():
			if _cells[i] == LOCKED:
				_cells[i] = EMPTY
				_kinds[i] = Kind.NONE
				report.unlocked.append(Vector2i(i % SIZE, i / SIZE))
	return report


# --- Journey cells ---------------------------------------------------------

func kind_at(cell: Vector2i) -> Kind:
	return _kinds[cell.y * SIZE + cell.x] as Kind


func hits_left(cell: Vector2i) -> int:
	return _hits[cell.y * SIZE + cell.x]


func set_kinds(kinds: PackedInt32Array) -> void:
	clear()
	_kinds = kinds.duplicate()
	for i in _kinds.size():
		if HITS.has(_kinds[i]) or _kinds[i] == Kind.WEIGHT:
			_cells[i] = BLOCKED
			_hits[i] = HITS.get(_kinds[i], 0)
		elif _kinds[i] == Kind.LOCK:
			_cells[i] = LOCKED


## Obstacles that a level can ask to remove.
func obstacles_left() -> int:
	return _kinds.count(Kind.PIN) + _kinds.count(Kind.TAPE) + _kinds.count(Kind.BOX)


func _is_full(cell: Vector2i) -> bool:
	var value := get_cell(cell)
	return value != EMPTY and value != LOCKED


func _find_lines(extra: Dictionary) -> Lines:
	var lines := Lines.new()
	for i in SIZE:
		var row_full := true
		var col_full := true
		for j in SIZE:
			var in_row := Vector2i(j, i)
			var in_col := Vector2i(i, j)
			row_full = row_full and (_is_full(in_row) or extra.has(in_row))
			col_full = col_full and (_is_full(in_col) or extra.has(in_col))
		if row_full:
			lines.rows.append(i)
		if col_full:
			lines.cols.append(i)
	return lines


func to_dict() -> Dictionary:
	return {"cells": Array(_cells), "kinds": Array(_kinds), "hits": Array(_hits)}


## Loads a saved board. Returns false and changes nothing if it is not valid.
func load_dict(data: Dictionary) -> bool:
	var cells := _int_list(data.get("cells"), EMPTY, LOCKED)
	var kinds := _int_list(data.get("kinds"), 0, KIND_CODES.length() - 1)
	var hits := _int_list(data.get("hits"), 0, 3)
	if cells.is_empty() or kinds.is_empty() or hits.is_empty():
		return false
	for i in cells.size():
		if (cells[i] == BLOCKED) != (HITS.has(kinds[i]) or kinds[i] == Kind.WEIGHT) or (cells[i] == LOCKED) != (kinds[i] == Kind.LOCK):
			return false
	_cells = cells
	_kinds = kinds
	_hits = hits
	return true


## Empty if the value is not a full board of whole numbers in the range.
func _int_list(values: Variant, lowest: int, highest: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	if not values is Array or values.size() != SIZE * SIZE:
		return result
	for value: Variant in values:
		if not (value is float or value is int) or value < lowest or value > highest:
			return PackedInt32Array()
		result.append(int(value))
	return result
