extends Node
## Everything the game remembers (autoload "Save"): settings, best score and the
## current run. One small JSON file on the phone.

const DEFAULT_PATH := "user://save.json"
const VERSION := 1

var best_classic: int = 0
## GameState.to_dict() of the unfinished Classic run, or empty.
var classic_run: Dictionary = {}
var sound_on: bool = true
var vibration_on: bool = true
## "ar", "en", or "" to follow the phone.
var language: String = ""

var _path: String = DEFAULT_PATH


func _ready() -> void:
	open(DEFAULT_PATH)


## Reads a save file. A missing or damaged file gives the defaults.
func open(path: String) -> void:
	_path = path
	var data := _read(path)
	if data.is_empty():
		# The app may have been killed between writing and renaming.
		data = _read(path + ".tmp")
	best_classic = maxi(0, _number(data, "best_classic", 0))
	classic_run = data["classic_run"] if data.get("classic_run") is Dictionary else {}
	sound_on = _flag(data, "sound_on")
	vibration_on = _flag(data, "vibration_on")
	language = data["language"] if data.get("language") in ["ar", "en"] else ""
	apply_language()


## Writes to a second file first, so a crash can never leave half a save.
func write() -> void:
	var file := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return
	var stored := file.store_string(JSON.stringify({
		"version": VERSION,
		"best_classic": best_classic,
		"classic_run": classic_run,
		"sound_on": sound_on,
		"vibration_on": vibration_on,
		"language": language,
	}))
	file.close()
	if stored:
		DirAccess.rename_absolute(_path + ".tmp", _path)


func set_language(code: String) -> void:
	language = code
	apply_language()
	write()


func apply_language() -> void:
	var code := language
	if code.is_empty():
		code = "ar" if OS.get_locale_language() == "ar" else "en"
	TranslationServer.set_locale(code)


func is_rtl() -> bool:
	return TranslationServer.get_locale().begins_with("ar")


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data


func _number(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key)
	return int(value) if value is float or value is int else fallback


func _flag(data: Dictionary, key: String) -> bool:
	return data[key] if data.get(key) is bool else true
