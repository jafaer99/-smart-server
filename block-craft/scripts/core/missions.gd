class_name Missions
extends RefCounted
## Three small missions that are new every day. The day is the seed, so nothing
## has to be downloaded. Pure logic. The numbers are in data/missions_config.json.

const CONFIG_PATH := "res://data/missions_config.json"
const PER_DAY := 3

var day: int = 0
## What was done today, by the name of the mission.
var done: Dictionary = {}
## Missions of today whose reward was taken.
var claimed: Array[String] = []

static var _config: Dictionary = {}


static func reward() -> int:
	return int(_setting("reward"))


## The missions of a day: [{"stat": "lines", "target": 20}, ...]
static func of_day(for_day: int) -> Array[Dictionary]:
	var random := RandomNumberGenerator.new()
	random.seed = for_day
	var pool: Dictionary = _setting("pool").duplicate()
	var result: Array[Dictionary] = []
	for i in PER_DAY:
		var stat: String = pool.keys()[random.randi_range(0, pool.size() - 1)]
		var targets: Array = pool[stat]
		result.append({"stat": stat, "target": int(targets[random.randi_range(0, targets.size() - 1)])})
		pool.erase(stat)
	return result


func today() -> Array[Dictionary]:
	return of_day(day)


## Starts a new day. Days only count forward. Returns the Buttons of finished
## missions that nobody took, so nothing is lost overnight.
func roll(new_day: int) -> int:
	if new_day <= day:
		return 0
	var owed := 0
	if day > 0:
		for mission: Dictionary in today():
			if can_claim(mission):
				owed += reward()
	day = new_day
	done.clear()
	claimed.clear()
	return owed


## Returns true when this finishes one of today's missions.
func add(stat: String, amount: int = 1) -> bool:
	return _set_done(stat, progress(stat) + amount)


## For missions about a best value, like the longest chain.
func raise_to(stat: String, value: int) -> bool:
	return _set_done(stat, maxi(progress(stat), value))


func progress(stat: String) -> int:
	return int(done.get(stat, 0))


func can_claim(mission: Dictionary) -> bool:
	return progress(mission["stat"]) >= int(mission["target"]) and not claimed.has(mission["stat"])


func has_reward() -> bool:
	return day > 0 and today().any(can_claim)


## Returns the Buttons received.
func claim(mission: Dictionary) -> int:
	if not can_claim(mission):
		return 0
	claimed.append(mission["stat"])
	return reward()


func to_dict() -> Dictionary:
	return {"day": day, "done": done, "claimed": claimed}


static func from_dict(data: Dictionary) -> Missions:
	var missions := Missions.new()
	missions.day = _number(data.get("day"))
	if data.get("done") is Dictionary:
		for stat: String in data["done"]:
			missions.done[stat] = _number(data["done"][stat])
	if data.get("claimed") is Array:
		for stat: Variant in data["claimed"]:
			missions.claimed.append(str(stat))
	return missions


func _set_done(stat: String, value: int) -> bool:
	var before := progress(stat)
	done[stat] = value
	for mission: Dictionary in today():
		if mission["stat"] == stat and before < int(mission["target"]) and value >= int(mission["target"]):
			return true
	return false


static func _setting(key: String) -> Variant:
	if _config.is_empty():
		_config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	return _config[key]


static func _number(value: Variant) -> int:
	return maxi(0, int(value)) if value is float or value is int else 0
