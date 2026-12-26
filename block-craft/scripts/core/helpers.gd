class_name Helpers
extends RefCounted
## The player's stock of hints and boosters. A new player gets a few of each
## once. After that every rewarded ad adds some of the one the player picked.
## Not used in the Daily Challenge.

const NAMES: Array[String] = ["hint", "rotate", "swap", "scissors"]
const CONFIG_PATH := "res://data/helpers_config.json"

static var _config: Dictionary = {}

var _stock: Dictionary = {}


func _init() -> void:
	if _config.is_empty():
		_config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	for name: String in NAMES:
		_stock[name] = int(_config["start"][name])


func count(name: String) -> int:
	return _stock[name]


## Takes one away. Returns false if there is none.
func use(name: String) -> bool:
	if _stock[name] <= 0:
		return false
	_stock[name] -= 1
	return true


## The reward of one ad.
func add_from_ad(name: String) -> void:
	_stock[name] += int(_config["per_ad"])


## Bought or won.
func add(name: String, amount: int = 1) -> void:
	_stock[name] += amount


func to_dict() -> Dictionary:
	return _stock.duplicate()


static func from_dict(data: Dictionary) -> Helpers:
	var helpers := Helpers.new()
	for name: String in NAMES:
		if data.get(name) is float or data.get(name) is int:
			helpers._stock[name] = maxi(0, int(data[name]))
	return helpers
