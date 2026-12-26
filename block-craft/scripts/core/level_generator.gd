class_name LevelGenerator
extends RefCounted
## Makes level data from a level number. The same number, version and attempt
## always give the same level. LevelBuilder checks the result with the bot.

## Raise this when the generator or the bot changes. Levels that a player has
## already reached are stored, so a new version never changes them.
const VERSION := 1

const UNLOCKS := {
	"lines": 6, "pin": 11, "star": 26, "tape": 51, "box": 101, "weight": 151,
	"lock": 201, "limit": 301, "chain": 401, "mix": 501,
}
const FIRST_ENDLESS := 1201
## Each new element is in every level this long after it first appears.
const SHOWCASE := 5

## Patterns to put things on. They get flipped and turned at random.
const TEMPLATES: Array[Array] = [
	["X......X", ".X....X.", "........", "........", "........", "........", ".X....X.", "X......X"],
	["........", "........", "..XXXX..", "..X..X..", "..X..X..", "..XXXX..", "........", "........"],
	["X.......", ".X......", "..X.....", "...X....", "....X...", ".....X..", "......X.", ".......X"],
	["...XX...", "........", "........", "X......X", "X......X", "........", "........", "...XX..."],
	["XX....XX", "X......X", "........", "........", "........", "........", "X......X", "XX....XX"],
	["........", ".X.XX.X.", "........", ".X....X.", ".X....X.", "........", ".X.XX.X.", "........"],
	["........", "........", "X.X..X.X", "........", "........", "X.X..X.X", "........", "........"],
	["..X.....", "..X.....", "........", ".....X..", "..X.....", "........", ".....X..", ".....X.."],
	["........", "...XX...", "..X..X..", ".X....X.", ".X....X.", "..X..X..", "...XX...", "........"],
	["X.X.X.X.", "........", "........", "........", "........", "........", "........", ".X.X.X.X"],
	["........", ".XX..XX.", ".X....X.", "........", "........", ".X....X.", ".XX..XX.", "........"],
	["........", "........", "...XX...", "..XXXX..", "..XXXX..", "...XX...", "........", "........"],
]


## How hard level n should be, from 0 to 1.
static func difficulty(n: int) -> float:
	var base := 0.15 + 0.65 * (1.0 - exp(-n / 350.0))
	if n >= FIRST_ENDLESS:
		# Slow waves from 0.55 to 0.9 that go on for ever.
		base = 0.725 + 0.175 * sin(TAU * (n - FIRST_ENDLESS) / 200.0)
	match Journey.tag_of(n):
		"hard":
			base += 0.12
		"super_hard":
			base += 0.2
		_:
			if n > 10 and n % Journey.HARD_EVERY in [1, 2]:
				base -= 0.1
	return clampf(base, 0.1, 0.95)


## strength makes the level harder or easier than its number asks for, so the
## builder can tune it: 0.0 = as easy as possible, 1.0 = as hard as possible.
static func generate(n: int, attempt: int, strength: float) -> Level:
	var rng := RandomNumberGenerator.new()
	rng.seed = StableHash.of_ints([VERSION, n, attempt])
	var level := Level.new()
	level.id = n
	level.run_seed = rng.randi() & 0x7FFFFFFF
	level.difficulty = snappedf(clampf(strength, 0.0, 1.0), 0.01)
	level.kinds.resize(Board.SIZE * Board.SIZE)
	var elements := _pick_elements(rng, n)
	_place_elements(rng, level, elements, strength)
	_pick_goals(rng, level, n, strength)
	return level


## The special cells of this level, e.g. ["pin", "star"].
static func _pick_elements(rng: RandomNumberGenerator, n: int) -> Array[String]:
	var known: Array[String] = []
	var newest := ""
	for name: String in ["pin", "star", "tape", "box", "weight", "lock"]:
		if n >= UNLOCKS[name]:
			known.append(name)
			if n < UNLOCKS[name] + SHOWCASE:
				newest = name
	var result: Array[String] = []
	if known.is_empty():
		return result
	var count := rng.randi_range(0, 2)
	if n >= UNLOCKS["mix"]:
		count = rng.randi_range(1, 3)
	elif n >= UNLOCKS["box"]:
		# Now and then an empty board, as a change.
		count = 0 if rng.randf() < 0.12 else rng.randi_range(1, 2)
	if n < UNLOCKS["star"]:
		count = rng.randi_range(0, 1)
	if newest != "":
		result.append(newest)
	while result.size() < mini(count, known.size()):
		var pick := known[rng.randi_range(0, known.size() - 1)]
		if not result.has(pick):
			result.append(pick)
	return result


static func _place_elements(rng: RandomNumberGenerator, level: Level, elements: Array[String], strength: float) -> void:
	# A shared budget: with more kinds of obstacles there are fewer of each.
	var obstacles := 0
	for name: String in elements:
		obstacles += 1 if name in ["pin", "tape", "box"] else 0
	var share := 1.0 / maxi(1, obstacles)
	for name: String in elements:
		match name:
			"pin":
				_scatter(rng, level, Board.Kind.PIN, 3 + roundi(13 * strength * share))
			"tape":
				_scatter(rng, level, Board.Kind.TAPE, 2 + roundi(9 * strength * share))
			"box":
				_scatter(rng, level, Board.Kind.BOX, 2 + roundi(6 * strength * share))
			"star":
				_scatter(rng, level, Board.Kind.STAR, 3 + roundi(7 * strength))
			"weight":
				_scatter(rng, level, Board.Kind.WEIGHT, 1 + roundi(5 * strength))
			"lock":
				_place_lock(rng, level, 2 + roundi(6 * strength))


## Puts `count` cells on a template, in pairs opposite each other.
static func _scatter(rng: RandomNumberGenerator, level: Level, kind: Board.Kind, count: int) -> void:
	var cells := _template_cells(rng)
	# Not enough room on the pattern: go on with random cells.
	for i in 40:
		cells.append(Vector2i(rng.randi_range(0, 7), rng.randi_range(0, 7)))
	var placed := 0
	for cell: Vector2i in cells:
		for spot: Vector2i in [cell, Vector2i(7, 7) - cell]:
			if placed < count and _is_free(level, spot) and _line_has_room(level, spot, kind):
				level.kinds[spot.y * 8 + spot.x] = kind
				placed += 1


## The key must be reachable, so no lock shares its row or column.
static func _place_lock(rng: RandomNumberGenerator, level: Level, count: int) -> void:
	var key := Vector2i(rng.randi_range(0, 7), rng.randi_range(0, 7))
	while not _is_free(level, key):
		key = Vector2i(rng.randi_range(0, 7), rng.randi_range(0, 7))
	level.kinds[key.y * 8 + key.x] = Board.Kind.KEY
	var cells := _template_cells(rng)
	for i in 40:
		cells.append(Vector2i(rng.randi_range(0, 7), rng.randi_range(0, 7)))
	var placed := 0
	for cell: Vector2i in cells:
		if placed < count and cell.x != key.x and cell.y != key.y and _is_free(level, cell):
			level.kinds[cell.y * 8 + cell.x] = Board.Kind.LOCK
			placed += 1


## A pattern, turned and flipped at random, in random order.
static func _template_cells(rng: RandomNumberGenerator) -> Array[Vector2i]:
	var rows: Array = TEMPLATES[rng.randi_range(0, TEMPLATES.size() - 1)]
	var turn := rng.randi_range(0, 7)
	var cells: Array[Vector2i] = []
	for y in 8:
		for x in 8:
			if rows[y][x] == "X":
				var cell := Vector2i(x, y)
				if turn & 1:
					cell.x = 7 - cell.x
				if turn & 2:
					cell.y = 7 - cell.y
				if turn & 4:
					cell = Vector2i(cell.y, cell.x)
				cells.append(cell)
	# Not Array.shuffle(): that uses the global random numbers.
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swapped := cells[i]
		cells[i] = cells[j]
		cells[j] = swapped
	return cells


static func _is_free(level: Level, cell: Vector2i) -> bool:
	return level.kinds[cell.y * 8 + cell.x] == Board.Kind.NONE


## Keeps lines from being mostly obstacles, and paperweights apart.
static func _line_has_room(level: Level, cell: Vector2i, kind: Board.Kind) -> bool:
	if kind == Board.Kind.STAR:
		return true
	var in_row := 0
	var in_col := 0
	for i in 8:
		var row_kind := level.kinds[cell.y * 8 + i]
		var col_kind := level.kinds[i * 8 + cell.x]
		if kind == Board.Kind.WEIGHT and (row_kind == kind or col_kind == kind):
			return false
		in_row += 1 if Board.HITS.has(row_kind) or row_kind == Board.Kind.WEIGHT else 0
		in_col += 1 if Board.HITS.has(col_kind) or col_kind == Board.Kind.WEIGHT else 0
	return in_row < 5 and in_col < 5


static func _pick_goals(rng: RandomNumberGenerator, level: Level, n: int, strength: float) -> void:
	var stars := level.kinds.count(Board.Kind.STAR)
	var obstacles := level.kinds.count(Board.Kind.PIN) + level.kinds.count(Board.Kind.TAPE) + level.kinds.count(Board.Kind.BOX)
	# What is on the board is always a goal, at most two goals in all.
	if stars > 0:
		level.goals.append({"type": "stars", "target": stars})
	if obstacles > 0:
		level.goals.append({"type": "obstacles", "target": obstacles})
	var others: Array[String] = ["score"]
	if n >= UNLOCKS["lines"]:
		others.append("lines")
	if n >= UNLOCKS["chain"]:
		others.append("chain")
		if n < UNLOCKS["chain"] + SHOWCASE:
			others = ["chain"]
	var wants_two := rng.randf() < 0.15 + 0.5 * strength and n > UNLOCKS["pin"]
	var has_board_goal := not level.goals.is_empty()
	while level.goals.is_empty() or (wants_two and level.goals.size() < 2 and not others.is_empty()):
		var type := others[rng.randi_range(0, others.size() - 1)]
		others.erase(type)
		# As a second goal it is smaller: the board already asks for work.
		var part := 0.6 if has_board_goal else 1.0
		var target := 0
		match type:
			"score":
				target = roundi((120 + 1100 * strength) * part / 10.0) * 10
			"lines":
				target = roundi((5 + 21 * strength) * part)
			"chain":
				target = 3 + roundi(5 * strength * part)
		level.goals.append({"type": type, "target": target})
