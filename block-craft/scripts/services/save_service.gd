extends Node
## Everything the game remembers (autoload "Save"): settings, best score and the
## current run. One small JSON file on the phone.

signal buttons_changed

const DEFAULT_PATH := "user://save.json"
const VERSION := 1

var best_classic: int = 0
## GameState.to_dict() of the unfinished Classic run, or empty.
var classic_run: Dictionary = {}
var daily := Daily.new()
## Today's unfinished Daily run, or empty.
var daily_run: Dictionary = {}
var journey := Journey.new()
## The unfinished Journey level, or empty.
var journey_run: Dictionary = {}
var helpers := Helpers.new()
var economy := Economy.new()
var missions := Missions.new()
## "Remove Ads" was bought. The store checks it again at every start.
var ads_removed: bool = false
## One notification a day, only if the player turned it on.
var reminder_on: bool = false
## Tutorial cards already shown.
var seen: Array[String] = []
var music_on: bool = true
var sound_on: bool = true
var vibration_on: bool = true
## Marks on the pieces for color-blind players.
var patterns_on: bool = false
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
	daily = Daily.from_dict(data["daily"] if data.get("daily") is Dictionary else {})
	daily_run = data["daily_run"] if data.get("daily_run") is Dictionary else {}
	journey = Journey.from_dict(data["journey"] if data.get("journey") is Dictionary else {})
	journey_run = data["journey_run"] if data.get("journey_run") is Dictionary else {}
	helpers = Helpers.from_dict(data["helpers"] if data.get("helpers") is Dictionary else {})
	economy = Economy.from_dict(data["economy"] if data.get("economy") is Dictionary else {})
	missions = Missions.from_dict(data["missions"] if data.get("missions") is Dictionary else {})
	ads_removed = _flag(data, "ads_removed", false)
	reminder_on = _flag(data, "reminder_on", false)
	Paper.theme = Paper.load_theme(economy.theme if economy.theme in Paper.THEMES else Economy.FREE_THEME)
	seen.clear()
	if data.get("seen") is Array:
		for topic: Variant in data["seen"]:
			seen.append(str(topic))
	music_on = _flag(data, "music_on", true)
	sound_on = _flag(data, "sound_on", true)
	vibration_on = _flag(data, "vibration_on", true)
	patterns_on = _flag(data, "patterns_on", false)
	Paper.show_patterns = patterns_on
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
		"daily": daily.to_dict(),
		"daily_run": daily_run,
		"journey": journey.to_dict(),
		"journey_run": journey_run,
		"helpers": helpers.to_dict(),
		"economy": economy.to_dict(),
		"missions": missions.to_dict(),
		"ads_removed": ads_removed,
		"reminder_on": reminder_on,
		"seen": seen,
		"music_on": music_on,
		"sound_on": sound_on,
		"vibration_on": vibration_on,
		"patterns_on": patterns_on,
		"language": language,
	}))
	file.close()
	if stored:
		DirAccess.rename_absolute(_path + ".tmp", _path)


func earn(amount: int) -> void:
	economy.earn(amount)
	write()
	buttons_changed.emit()


## Returns false if there are not enough Buttons.
func spend(amount: int) -> bool:
	if not economy.spend(amount):
		return false
	write()
	buttons_changed.emit()
	return true


## New missions after midnight. Finished ones that were not taken are paid.
func roll_missions() -> void:
	var before := missions.day
	var owed := missions.roll(Daily.today())
	if missions.day != before:
		earn(owed)


## Counts for today's missions. The caller saves.
func count_mission(name: String, amount: int = 1) -> void:
	roll_missions()
	if missions.add(name, amount):
		Toast.show_text("MISSION_DONE")


func raise_mission(name: String, value: int) -> void:
	roll_missions()
	if missions.raise_to(name, value):
		Toast.show_text("MISSION_DONE")


## The value behind an achievement.
func stat(name: String) -> int:
	match name:
		"best":
			return best_classic
		"levels":
			return journey.highest - 1
		"stars":
			return journey.total_stars()
		"stamps":
			return daily.stamps.size()
		"themes":
			return economy.themes.size()
	return int(economy.stats.get(name, 0))


func has_reward_to_claim() -> bool:
	for achievement: Dictionary in Economy.achievements():
		if stat(achievement["stat"]) >= int(achievement["target"]) and not economy.claimed.has(Economy.id_of(achievement)):
			return true
	return false


## The special theme belongs to everyone with a full month of stamps.
func owns_theme(id: String) -> bool:
	return economy.themes.has(id)


func use_theme(id: String) -> void:
	economy.theme = id
	Paper.theme = Paper.load_theme(id)
	write()


func is_new_player() -> bool:
	return best_classic == 0 and journey.highest == 1 and daily.stamps.is_empty() \
		and classic_run.is_empty() and journey_run.is_empty() and daily_run.is_empty()


func set_patterns(value: bool) -> void:
	patterns_on = value
	Paper.show_patterns = value
	write()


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


func _flag(data: Dictionary, key: String, fallback: bool) -> bool:
	return data[key] if data.get(key) is bool else fallback
