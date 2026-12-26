class_name Economy
extends RefCounted
## Buttons (the game's money), owned themes, the daily gift and achievements.
## Pure logic. All numbers are in data/economy_config.json.

const CONFIG_PATH := "res://data/economy_config.json"
const FREE_THEME := "kraft"

var buttons: int = 0
var themes: Array[String] = [FREE_THEME]
var theme: String = FREE_THEME
## Gifts taken so far. A missed day does not start the week again.
var gifts_taken: int = 0
var last_gift_day: int = 0
## Counters that nothing else saves: lines, chain, empty, helpers.
var stats: Dictionary = {}
## Achievement ids whose reward was taken.
var claimed: Array[String] = []

static var _config: Dictionary = {}


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	return _config


static func price(item: String) -> int:
	return int(config()["prices"][item])


func earn(amount: int) -> void:
	buttons += maxi(0, amount)


## Returns false, and takes nothing, if there is not enough.
func spend(amount: int) -> bool:
	if amount < 0 or amount > buttons:
		return false
	buttons -= amount
	return true


# --- Rewards ---------------------------------------------------------------

static func classic_reward(score: int) -> int:
	return score / int(config()["classic_points_per_button"])


## Buttons for a win. A replay only pays for stars the level did not have yet.
static func win_reward(level: int, old_stars: int, new_stars: int) -> int:
	var total := maxi(0, new_stars - old_stars) * int(config()["win_per_new_star"])
	if old_stars == 0:
		total += int(config()["win_first"])
		var tag := Journey.tag_of(level)
		if tag != "normal":
			total += int(config()["win_" + tag])
	return total


## The booster in the chest at the end of a world.
static func chest_booster(world: int) -> String:
	return Helpers.NAMES[1 + (world - 1) % (Helpers.NAMES.size() - 1)]


# --- Daily gift ------------------------------------------------------------

## Days only count forward, so turning the clock back gives nothing.
func gift_ready(day: int) -> bool:
	return day > last_gift_day


## 0 to 6: the place of the next gift in the week.
func gift_step() -> int:
	return gifts_taken % gift_amounts().size()


static func gift_amounts() -> Array:
	return config()["gift"]


## Returns the Buttons received, or 0 if today's gift was already taken.
func take_gift(day: int) -> int:
	if not gift_ready(day):
		return 0
	var amount := int(gift_amounts()[gift_step()])
	gifts_taken += 1
	last_gift_day = day
	earn(amount)
	return amount


# --- Themes ----------------------------------------------------------------

func buy_theme(id: String, theme_price: int) -> bool:
	if themes.has(id) or not spend(theme_price):
		return false
	themes.append(id)
	return true


# --- Achievements ----------------------------------------------------------

func count_up(stat: String, amount: int = 1) -> void:
	stats[stat] = int(stats.get(stat, 0)) + amount


func raise_to(stat: String, value: int) -> void:
	stats[stat] = maxi(int(stats.get(stat, 0)), value)


static func achievements() -> Array:
	return config()["achievements"]


static func id_of(achievement: Dictionary) -> String:
	return "%s_%d" % [achievement["stat"], achievement["target"]]


## Takes the reward if the target is reached. Returns the Buttons received.
func claim(achievement: Dictionary, value: int) -> int:
	var id := id_of(achievement)
	if claimed.has(id) or value < int(achievement["target"]):
		return 0
	claimed.append(id)
	earn(int(achievement["reward"]))
	return int(achievement["reward"])


# --- Saving ----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"buttons": buttons, "themes": themes, "theme": theme, "gifts_taken": gifts_taken,
		"last_gift_day": last_gift_day, "stats": stats, "claimed": claimed,
	}


static func from_dict(data: Dictionary) -> Economy:
	var economy := Economy.new()
	economy.buttons = _number(data.get("buttons"))
	economy.gifts_taken = _number(data.get("gifts_taken"))
	economy.last_gift_day = _number(data.get("last_gift_day"))
	for id: String in _texts(data.get("themes")):
		if not economy.themes.has(id):
			economy.themes.append(id)
	if data.get("theme") is String and economy.themes.has(data["theme"]):
		economy.theme = data["theme"]
	economy.claimed = _texts(data.get("claimed"))
	if data.get("stats") is Dictionary:
		for stat: String in data["stats"]:
			economy.stats[stat] = _number(data["stats"][stat])
	return economy


static func _number(value: Variant) -> int:
	return maxi(0, int(value)) if value is float or value is int else 0


static func _texts(values: Variant) -> Array[String]:
	var result: Array[String] = []
	if values is Array:
		for value: Variant in values:
			if value is String:
				result.append(value)
	return result
