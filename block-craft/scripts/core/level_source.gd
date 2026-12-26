class_name LevelSource
extends RefCounted
## Finds the data of a Journey level. A hand-tuned override always wins.
## Milestone 9 adds the generated pack and endless levels here.

const OVERRIDE_PATH := "res://data/levels_override/%04d.json"
## Hand-made test levels for Milestone 8. Milestone 9 removes this file.
const SAMPLE_PATH := "res://data/levels_sample.json"

static var _samples: Array = []


## Returns null if the level does not exist yet.
static func load_level(id: int) -> Level:
	var path := OVERRIDE_PATH % id
	if FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			return Level.from_dict(data)
	if _samples.is_empty():
		_samples = JSON.parse_string(FileAccess.get_file_as_string(SAMPLE_PATH))
	return Level.from_dict(_samples[id - 1]) if id >= 1 and id <= _samples.size() else null
