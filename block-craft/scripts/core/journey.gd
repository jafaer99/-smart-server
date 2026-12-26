class_name Journey
extends RefCounted
## Journey rules by level number, and the player's progress. Only progress is
## saved: the highest open level and the stars of each finished one.

const WORLD_SIZE := 50
const HARD_EVERY := 10
const WORLDS_PATH := "res://data/worlds.json"

## The next level to beat. Everything below it can be replayed.
var highest: int = 1
## One digit per finished level, starting at level 1.
var stars: String = ""

static var _worlds: Dictionary = {}


## Worlds count from 1.
static func world_of(level: int) -> int:
	return (level - 1) / WORLD_SIZE + 1


static func tag_of(level: int) -> String:
	if level % WORLD_SIZE == 0:
		return "super_hard"
	return "hard" if level % HARD_EVERY == 0 else "normal"


## World name in the given language. Names repeat after the last one, with a
## season number that starts at 2: {"name": String, "season": int}.
static func world_name(world: int, language: String) -> Dictionary:
	var names: Array = _data()["names"]
	return {"name": names[(world - 1) % names.size()][language], "season": (world - 1) / names.size() + 1}


## Paper colors of a world: {"background": Color, "board": Color, "accent": Color}.
static func palette(world: int) -> Dictionary:
	var palettes: Array = _data()["palettes"]
	var colors: Dictionary = palettes[(world - 1) % palettes.size()]
	return {"background": Color(colors["background"]), "board": Color(colors["board"]), "accent": Color(colors["accent"])}


static func _data() -> Dictionary:
	if _worlds.is_empty():
		_worlds = JSON.parse_string(FileAccess.get_file_as_string(WORLDS_PATH))
	return _worlds


func stars_of(level: int) -> int:
	return stars[level - 1].to_int() if level >= 1 and level <= stars.length() else 0


func total_stars() -> int:
	var total := 0
	for i in range(1, 4):
		total += stars.count(str(i)) * i
	return total


## Saves a win. Keeps the best result of a replayed level.
func record_win(level: int, earned: int) -> void:
	if level > highest:
		return
	if level > stars.length():
		stars += str(earned)
	elif earned > stars_of(level):
		stars = stars.substr(0, level - 1) + str(earned) + stars.substr(level)
	highest = maxi(highest, level + 1)


func to_dict() -> Dictionary:
	return {"highest": highest, "stars": stars}


static func from_dict(data: Dictionary) -> Journey:
	var journey := Journey.new()
	var saved: Variant = data.get("stars")
	if saved is String:
		for digit: String in saved:
			if not digit in ["1", "2", "3"]:
				break
			journey.stars += digit
	# Levels open one by one, so the star list also tells the highest level.
	journey.highest = journey.stars.length() + 1
	return journey
