class_name LevelSource
extends RefCounted
## Finds the data of a Journey level: a hand-tuned override first, then the
## pack of ready levels, then the endless levels made on this phone.

const OVERRIDE_PATH := "res://data/levels_override/%04d.json"
const PACK_PATH := "res://data/levels_pack.json"

## Level number -> one line of JSON. The Endless service fills this.
static var endless: Dictionary = {}

## One level per line, parsed only when needed.
static var _pack: PackedStringArray = PackedStringArray()


## Returns null if the level is not there (an endless level not made yet).
static func load_level(id: int) -> Level:
	var path := OVERRIDE_PATH % id
	if FileAccess.file_exists(path):
		return _parse(FileAccess.get_file_as_string(path))
	if id >= 1 and id <= pack_size():
		return Level.from_dict(pack_data(id))
	return _parse(endless[id]) if endless.has(id) else null


static func pack_size() -> int:
	if _pack.is_empty():
		_pack = FileAccess.get_file_as_string(PACK_PATH).split("\n", false)
	# The first and last lines are the brackets.
	return maxi(0, _pack.size() - 2)


static func pack_data(id: int) -> Dictionary:
	pack_size()
	return JSON.parse_string(_pack[id].trim_suffix(","))


static func _parse(text: String) -> Level:
	var data: Variant = JSON.parse_string(text)
	return Level.from_dict(data) if data is Dictionary else null
