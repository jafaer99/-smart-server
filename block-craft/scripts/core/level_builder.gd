class_name LevelBuilder
extends RefCounted
## Turns generated levels into checked ones: the bot plays each try many times,
## and the level is kept if it can be won and is about as hard as it should be.

## Longer runs count as lost, so no level drags on.
const MAX_PIECES := 75
## Shorter levels are over before they start.
const MIN_PIECES := 8
const BAND := 0.15


class Result:
	extends RefCounted
	var level: Level
	## Share of bot runs that won, and one seed that did.
	var win_rate: float = 0.0
	var winning_seed: int = -1
	var attempts: int = 0
	## False when no try matched and the closest one was used.
	var in_band: bool = false


## The share of runs the bot should win at this difficulty.
static func wanted_rate(difficulty: float) -> float:
	return clampf(1.12 - 0.72 * difficulty, 0.4, 1.0)


## Returns null only if stopped early by should_stop.
static func build(n: int, plays: int, max_attempts: int, should_stop: Callable = Callable()) -> Result:
	var difficulty := LevelGenerator.difficulty(n)
	var wanted := wanted_rate(difficulty)
	var strength := difficulty
	var best: Result = null
	for attempt in max_attempts:
		var level := LevelGenerator.generate(n, attempt, strength)
		var used: Array[int] = []
		var winning_seed := -1
		for run in plays:
			if should_stop.is_valid() and should_stop.call():
				return null
			var pieces := SolverBot.new().play_level(level, run, MAX_PIECES)
			if pieces > 0:
				used.append(pieces)
				winning_seed = run if winning_seed < 0 else winning_seed
			# Already too many losses to be useful.
			if run - used.size() + 1 > plays * (1.0 - wanted + BAND * 2.0):
				break
		var rate := float(used.size()) / plays
		if used.is_empty() or used.size() == 1 and plays > 5:
			strength = maxf(0.05, strength - 0.1)
			continue
		used.sort()
		if used[used.size() / 2] < MIN_PIECES:
			strength = minf(1.0, strength + 0.06)
			continue
		if _wants_limit(n, attempt) and rate >= wanted:
			_add_limit(level, used, wanted, plays)
			rate = float(used.filter(func(pieces: int) -> bool: return pieces <= level.piece_limit).size()) / plays
			winning_seed = _seed_within_limit(level, plays)
		_set_star_limits(level, used)
		if winning_seed >= 0 and (best == null or absf(rate - wanted) < absf(best.win_rate - wanted)):
			best = Result.new()
			best.level = level
			best.win_rate = rate
			best.winning_seed = winning_seed
		if best != null:
			best.attempts = attempt + 1
			if absf(best.win_rate - wanted) <= BAND:
				best.in_band = true
				return best
		strength = clampf(strength + (0.06 if rate > wanted else -0.06), 0.05, 1.0)
	return best if best != null else _fallback(n, plays, should_stop)


## An easy level without obstacles. It always works.
static func _fallback(n: int, plays: int, should_stop: Callable) -> Result:
	var result := Result.new()
	result.level = LevelGenerator.generate(n, 0, 0.1)
	result.level.kinds.fill(Board.Kind.NONE)
	result.level.goals = [{"type": "score", "target": 200}]
	result.level.star_pieces = [18, 26]
	for run in plays:
		if should_stop.is_valid() and should_stop.call():
			return null
		if SolverBot.new().play_level(result.level, run, MAX_PIECES) > 0:
			result.win_rate = 1.0
			result.winning_seed = run
			break
	return result


## The first levels with a limit all have it, later about half of them.
static func _wants_limit(n: int, attempt: int) -> bool:
	var unlock: int = LevelGenerator.UNLOCKS["limit"]
	if n < unlock:
		return false
	return n < unlock + LevelGenerator.SHOWCASE or StableHash.of_ints([n, attempt, 77]) % 100 < 55


## Sets the limit so that the wanted share of the bot's runs still wins.
static func _add_limit(level: Level, used: Array[int], wanted: float, plays: int) -> void:
	var index := clampi(roundi(wanted * plays) - 1, 0, used.size() - 1)
	level.piece_limit = used[index] + 1


static func _seed_within_limit(level: Level, plays: int) -> int:
	for run in plays:
		if SolverBot.new().play_level(level, run, MAX_PIECES) > 0:
			return run
	return -1


## 3 stars for playing about as well as the bot usually does. With a limit all
## three steps must lie below it.
static func _set_star_limits(level: Level, used: Array[int]) -> void:
	var middle: int = used[used.size() / 2] + 1
	var limits: Array[int] = [middle, ceili(middle * 1.4)]
	if level.piece_limit > 0:
		limits[0] = mini(middle, roundi(level.piece_limit * 0.8))
		limits[1] = roundi(level.piece_limit * 0.9)
	level.star_pieces = limits
