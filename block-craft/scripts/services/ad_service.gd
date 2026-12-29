extends Node
## All ads go through this service (autoload "Ads"). The rest of the game never
## talks to an ad plugin directly.
##
## On Android with the AdMob plugin the ads are real (admob_backend.gd). Anywhere
## else they are FAKE: a box in the place of the banner and a short waiting
## screen. Test builds always use Google's test ads. The real ad unit IDs live
## in secrets/ads_ids.json, which is never in git.

## Sent when the space needed by the banner changes, so screens can lay out again.
signal banner_space_changed
## A full-screen ad opened or closed.
signal full_screen_changed(open: bool)

const CONFIG_PATH := "res://data/ads_config.json"
const REAL_IDS_PATH := "res://secrets/ads_ids.json"
const BACKEND_PATH := "res://scripts/services/admob_backend.gd"
## How long the player waits for a rewarded ad that is not loaded yet.
const LOAD_WAIT := 7.0
## After a cold start the opening ad may still come within this time, as long as
## the player is in the main menu.
const APP_OPEN_WAIT_MS := 10000
## Away for less than this is a system dialog, not a player coming back.
const APP_OPEN_AWAY_MS := 3000
const ANDROID_BASE_DPI := 160.0
## Game units per dp when the real screen density is unknown (desktop, tests).
const DEFAULT_UNITS_PER_DP := 2.0

## Set by the "Remove Ads" purchase.
var ads_removed: bool = false:
	set(value):
		ads_removed = value
		_refresh()

## How long the fake full-screen ads stay.
var fake_seconds: float = 2.0
var interstitials_shown: int = 0
## The AdMob backend, or null for fake ads.
var backend: Node = null

var _config: Dictionary = {}
var _wanted: bool = false
var _layer: CanvasLayer
var _box: Label
var _full_screen_open: bool = false
var _last_rewarded_ms: int = -1000000
var _last_interstitial_ms: int = -1000000
var _app_open_until: int = 0
## When the player left the game, or -1. Our own ads do not count.
var _left_ms: int = -1


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if parsed is Dictionary:
		_config = parsed
	_layer = CanvasLayer.new()
	_layer.layer = 10
	_layer.hide()
	add_child(_layer)
	_box = Label.new()
	_box.text = "TEST_AD"
	_box.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_box.add_theme_font_size_override("font_size", 30)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#5B544C")
	_box.add_theme_stylebox_override("normal", style)
	_layer.add_child(_box)
	ads_removed = Save.ads_removed
	if Engine.has_singleton("PoingGodotAdMob"):
		use_backend(load(BACKEND_PATH).new())


func use_backend(new_backend: Node) -> void:
	backend = new_backend
	add_child(backend)
	_app_open_until = Time.get_ticks_msec() + APP_OPEN_WAIT_MS
	backend.loaded.connect(_on_loaded)
	backend.start(ad_ids(), str(_config.get("max_content_rating", "")))
	_refresh()


## Google's test IDs, except in a release build that has the real ones.
func ad_ids() -> Dictionary:
	if not OS.is_debug_build() and FileAccess.file_exists(REAL_IDS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REAL_IDS_PATH))
		if parsed is Dictionary:
			return parsed
	return _config.get("test_ids", {})


func needs_privacy_button() -> bool:
	return backend != null and backend.needs_privacy_button()


func show_privacy_options() -> void:
	if backend != null:
		backend.show_privacy_options()


func show_banner() -> void:
	_wanted = true
	_refresh()


func hide_banner() -> void:
	_wanted = false
	_refresh()


func is_banner_visible() -> bool:
	return _wanted and not ads_removed and bool(_config.get("banner_enabled", false))


## Banner size in game units, or zero when no banner is shown. The space stays
## reserved with no network too, so the board never jumps while playing.
func banner_size() -> Vector2:
	if not is_banner_visible():
		return Vector2.ZERO
	return Vector2(float(_config.get("banner_width_dp", 320)),
		float(_config.get("banner_height_dp", 50))) * _units_per_dp()


## Screens call this to say where the banner goes: centered, bottom edge at y.
func place_banner(center_x: float, bottom_y: float) -> void:
	_box.size = banner_size()
	_box.position = Vector2(center_x - _box.size.x / 2.0, bottom_y - _box.size.y)


## True while a full-screen ad covers the game.
func is_open() -> bool:
	return _full_screen_open


## Shows a rewarded ad. Use with await: true means the player earned the reward.
## Works after "Remove Ads" too, because the player asks for these.
func show_rewarded() -> bool:
	if _full_screen_open:
		return false
	var result := await _show("rewarded", "TEST_REWARDED")
	if result == "failed":
		Toast.show_text("NO_AD_NOW")
	if result != "earned":
		return false
	_last_rewarded_ms = Time.get_ticks_msec()
	return true


## Shows a full-screen ad at a natural break: moment is "loss" or "win". Use
## with await. Does nothing right after a rewarded ad or without ads.
func show_interstitial(moment: String) -> void:
	if _full_screen_open or ads_removed or not bool(_config.get("interstitial_after_" + moment, false)):
		return
	Save.economy.count_up("breaks")
	if Save.economy.stats["breaks"] <= int(_config.get("interstitial_free_runs", 0)):
		return
	var now := Time.get_ticks_msec()
	if now - _last_rewarded_ms < _config_ms("interstitial_seconds_after_rewarded", 30) \
			or now - _last_interstitial_ms < _config_ms("interstitial_min_seconds_apart", 0):
		return
	if backend != null and not backend.has_ad("interstitial"):
		backend.hurry("interstitial")
		return
	interstitials_shown += 1
	await _show("interstitial", "TEST_INTERSTITIAL")
	_last_interstitial_ms = Time.get_ticks_msec()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_left_ms = -1 if _full_screen_open else Time.get_ticks_msec()
	elif what == NOTIFICATION_APPLICATION_RESUMED and _left_ms >= 0:
		var away := Time.get_ticks_msec() - _left_ms
		_left_ms = -1
		if away >= APP_OPEN_AWAY_MS:
			show_app_open()


func _on_loaded(kind: String) -> void:
	var scene := get_tree().current_scene
	if kind == "app_open" and Time.get_ticks_msec() < _app_open_until and scene != null and scene.name == "Menu":
		show_app_open()


## The ad when the game is opened or the player comes back. Never waits: with no
## ad ready the game just goes on.
func show_app_open() -> void:
	if _full_screen_open or ads_removed or not bool(_config.get("app_open_enabled", false)):
		return
	if backend == null or not backend.has_ad("app_open"):
		return
	_app_open_until = 0
	await _show("app_open", "")


func _config_ms(key: String, fallback: int) -> float:
	return float(_config.get(key, fallback)) * 1000.0


## Returns "earned", "closed" or "failed".
func _show(kind: String, fake_text: String) -> String:
	_set_open(true)
	var result := "earned"
	if backend == null:
		var layer := _cover(fake_text)
		await get_tree().create_timer(fake_seconds).timeout
		layer.queue_free()
	else:
		# The cover also stops touches while the real ad opens and closes.
		var layer := _cover("AD_LOADING")
		if not backend.has_ad(kind):
			backend.hurry(kind)
			var deadline := Time.get_ticks_msec() + LOAD_WAIT * 1000.0
			while not backend.has_ad(kind) and Time.get_ticks_msec() < deadline:
				await get_tree().create_timer(0.1).timeout
		if backend.has_ad(kind):
			backend.show_ad.call_deferred(kind)
			result = await backend.finished
		else:
			result = "failed"
		layer.queue_free()
	_set_open(false)
	return result


func _set_open(open: bool) -> void:
	_full_screen_open = open
	full_screen_changed.emit(open)


## A dark screen with a text.
func _cover(message: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 20
	var shade := ColorRect.new()
	shade.color = Color("#2E2A26")
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var text := Label.new()
	text.text = message
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 48)
	layer.add_child(text)
	add_child(layer)
	return layer


func _refresh() -> void:
	if _layer != null:
		_layer.visible = is_banner_visible() and backend == null
		if backend != null:
			backend.set_banner(is_banner_visible())
		banner_space_changed.emit()


func _units_per_dp() -> float:
	if not OS.has_feature("mobile"):
		return DEFAULT_UNITS_PER_DP
	var pixels_per_dp := DisplayServer.screen_get_dpi() / ANDROID_BASE_DPI
	return pixels_per_dp / get_viewport().get_screen_transform().get_scale().x
