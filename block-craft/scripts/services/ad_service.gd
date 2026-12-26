extends Node
## All ads go through this service (autoload "Ads"). The rest of the game never
## talks to an ad plugin directly.
##
## For now the ads are FAKE: a small box in the size and place of the real
## banner, and a short waiting screen for full-screen ads. Milestone 12 replaces
## them with AdMob, using test IDs.

## Sent when the space needed by the banner changes, so screens can lay out again.
signal banner_space_changed

const CONFIG_PATH := "res://data/ads_config.json"
const ANDROID_BASE_DPI := 160.0
## Game units per dp when the real screen density is unknown (desktop, tests).
const DEFAULT_UNITS_PER_DP := 2.0

## Set by the "Remove Ads" purchase (Milestone 13).
var ads_removed: bool = false:
	set(value):
		ads_removed = value
		_refresh()

## How long the fake full-screen ads stay.
var fake_seconds: float = 2.0
var interstitials_shown: int = 0

var _config: Dictionary = {}
var _wanted: bool = false
var _layer: CanvasLayer
var _box: Label
var _full_screen_open: bool = false
var _last_rewarded_ms: int = -1000000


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
	await _show_fake("TEST_REWARDED")
	_last_rewarded_ms = Time.get_ticks_msec()
	return true


## Shows a full-screen ad at a natural break: moment is "loss" or "win". Use
## with await. Does nothing right after a rewarded ad or without ads.
func show_interstitial(moment: String) -> void:
	if _full_screen_open or ads_removed or not bool(_config.get("interstitial_after_" + moment, false)):
		return
	var pause := float(_config.get("interstitial_seconds_after_rewarded", 30)) * 1000.0
	if Time.get_ticks_msec() - _last_rewarded_ms < pause:
		return
	interstitials_shown += 1
	await _show_fake("TEST_INTERSTITIAL")


func _show_fake(message: String) -> void:
	_full_screen_open = true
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
	await get_tree().create_timer(fake_seconds).timeout
	layer.queue_free()
	_full_screen_open = false


func _refresh() -> void:
	if _layer != null:
		_layer.visible = is_banner_visible()
		banner_space_changed.emit()


func _units_per_dp() -> float:
	if not OS.has_feature("mobile"):
		return DEFAULT_UNITS_PER_DP
	var pixels_per_dp := DisplayServer.screen_get_dpi() / ANDROID_BASE_DPI
	return pixels_per_dp / get_viewport().get_screen_transform().get_scale().x
