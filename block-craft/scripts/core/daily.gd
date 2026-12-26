class_name Daily
extends RefCounted
## Daily Challenge progress: stamps, attempts and the day streak. Pure logic.
## A day is a number like 20261225, always the phone's local date. The same
## number is the seed, so everybody gets the same pieces with no server.

const CONFIG_PATH := "res://data/daily_config.json"
const FREE_ATTEMPTS := 1
const MAX_EXTRA_ATTEMPTS := 1
const SECONDS_PER_DAY := 86400

## Day -> true.
var stamps: Dictionary = {}
## Missed days that a streak shield protected. Day -> true.
var shielded: Dictionary = {}
## Shields in stock. They are sold for Buttons from Milestone 11 on.
var shields: int = 0
## Months with every day stamped, like 202612. Unlocks the special theme.
var full_months: Dictionary = {}

## Attempts belong to one day and start again on the next.
var attempt_day: int = 0
var attempts_used: int = 0
var extra_attempts: int = 0
var best_today: int = 0

static var _config: Dictionary = {}


static func target_score() -> int:
	return int(_setting("target_score", 2000))


## Deals until the piece weights reach the "late" column.
static func deals_to_late() -> int:
	return maxi(1, int(_setting("deals_to_late", 90)))


static func _setting(key: String, fallback: Variant) -> Variant:
	if _config.is_empty():
		_config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	return _config.get(key, fallback)


# --- Dates -----------------------------------------------------------------

static func today() -> int:
	return _day_from(Time.get_date_dict_from_system())


static func add_days(day: int, count: int) -> int:
	return _day_from(Time.get_date_dict_from_unix_time(_unix(day) + count * SECONDS_PER_DAY))


static func days_between(from: int, to: int) -> int:
	return (_unix(to) - _unix(from)) / SECONDS_PER_DAY


## 0 = Sunday.
static func weekday(day: int) -> int:
	return Time.get_date_dict_from_unix_time(_unix(day))["weekday"]


static func days_in_month(day: int) -> int:
	var first := day / 100 * 100 + 1
	var next_month := add_days(first, 31) / 100 * 100 + 1
	return days_between(first, next_month)


static func _day_from(date: Dictionary) -> int:
	return date["year"] * 10000 + date["month"] * 100 + date["day"]


static func _unix(day: int) -> int:
	return Time.get_unix_time_from_datetime_dict(
		{"year": day / 10000, "month": day / 100 % 100, "day": day % 100, "hour": 0, "minute": 0, "second": 0})


# --- Attempts --------------------------------------------------------------

func attempts_left(day: int) -> int:
	_roll_to(day)
	return FREE_ATTEMPTS + extra_attempts - attempts_used


func can_add_extra(day: int) -> bool:
	return attempts_left(day) == 0 and extra_attempts < MAX_EXTRA_ATTEMPTS


## After a rewarded ad.
func add_extra(day: int) -> void:
	if can_add_extra(day):
		extra_attempts += 1


## Uses up one attempt. Returns false if there is none.
func start_attempt(day: int) -> bool:
	if attempts_left(day) <= 0:
		return false
	attempts_used += 1
	return true


func _roll_to(day: int) -> void:
	if day != attempt_day:
		attempt_day = day
		attempts_used = 0
		extra_attempts = 0
		best_today = 0


# --- Stamps and streak -----------------------------------------------------

## Call after every move. Returns true the moment the day earns its stamp.
func report_score(day: int, score: int) -> bool:
	if day == attempt_day:
		best_today = maxi(best_today, score)
	if score < target_score() or stamps.has(day):
		return false
	stamps[day] = true
	var month := day / 100
	var complete := true
	for i in days_in_month(day):
		complete = complete and stamps.has(month * 100 + i + 1)
	if complete:
		full_months[month] = true
	return true


## Stamped days in a row, up to today, or up to yesterday while today is still
## open. Shielded days keep the streak alive but do not count.
func streak(day: int) -> int:
	var count := 0
	var at := day if stamps.has(day) else add_days(day, -1)
	while stamps.has(at) or shielded.has(at):
		if stamps.has(at):
			count += 1
		at = add_days(at, -1)
	return count


## Spends shields on the days missed since the last stamp, one per day, but only
## if there are enough to save the streak. Returns how many were used.
func use_shields(day: int) -> int:
	var missed: Array[int] = []
	var at := add_days(day, -1)
	while not stamps.has(at) and not shielded.has(at):
		missed.append(at)
		if missed.size() > shields:
			return 0
		at = add_days(at, -1)
	for missed_day: int in missed:
		shielded[missed_day] = true
	shields -= missed.size()
	return missed.size()


# --- Saving ----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"stamps": stamps.keys(), "shielded": shielded.keys(), "full_months": full_months.keys(),
		"shields": shields, "attempt_day": attempt_day, "attempts_used": attempts_used,
		"extra_attempts": extra_attempts, "best_today": best_today,
	}


static func from_dict(data: Dictionary) -> Daily:
	var daily := Daily.new()
	daily.stamps = _day_set(data.get("stamps"))
	daily.shielded = _day_set(data.get("shielded"))
	daily.full_months = _day_set(data.get("full_months"))
	daily.shields = _count(data, "shields")
	daily.attempt_day = _count(data, "attempt_day")
	daily.attempts_used = _count(data, "attempts_used")
	daily.extra_attempts = mini(_count(data, "extra_attempts"), MAX_EXTRA_ATTEMPTS)
	daily.best_today = _count(data, "best_today")
	return daily


static func _day_set(values: Variant) -> Dictionary:
	var result := {}
	if values is Array:
		for value: Variant in values:
			if value is float or value is int:
				result[int(value)] = true
	return result


static func _count(data: Dictionary, key: String) -> int:
	var value: Variant = data.get(key)
	return maxi(0, int(value)) if value is float or value is int else 0
