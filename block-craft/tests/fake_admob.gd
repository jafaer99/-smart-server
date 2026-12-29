extends RefCounted
## Stands in for the native AdMob plugin, with the same names and signals, so
## admob_backend.gd can be tested on a computer. Register it with install()
## before any AdMob script is loaded.

class Main extends Object:
	signal on_initialization_complete(status: Dictionary)
	var configured: Dictionary = {}
	func initialize() -> void:
		on_initialization_complete.emit.call_deferred({})
	func set_request_configuration(config: Dictionary, _ids: Array) -> void:
		configured = config

class Consent extends Object:
	signal on_consent_info_updated_success
	signal on_consent_info_updated_failure(error: Dictionary)
	## ConsentInformation.ConsentStatus values: 0 unknown, 1 not required, 2 required, 3 obtained.
	var status: int = 0
	var next_status: int = 2
	var offline: bool = false
	func get_consent_status() -> int:
		return status
	func get_is_consent_form_available() -> bool:
		return status == 2
	func get_privacy_options_requirement_status() -> int:
		return 2 if status == 3 else 1
	func update(_request: Dictionary) -> void:
		if offline:
			on_consent_info_updated_failure.emit.call_deferred({"error_code": 2, "message": "offline"})
		else:
			status = next_status
			on_consent_info_updated_success.emit.call_deferred()

class Messages extends Object:
	signal on_consent_form_load_success_listener(uid: int)
	signal on_consent_form_load_failure_listener(error: Dictionary)
	signal on_consent_form_dismissed(uid: int, error: Dictionary)
	signal on_privacy_options_form_dismissed_listener(error: Dictionary)
	var consent: Consent
	var forms_shown: int = 0
	func load_consent_form() -> void:
		on_consent_form_load_success_listener.emit.call_deferred(7)
	func show_privacy_options_form() -> void:
		on_privacy_options_form_dismissed_listener.emit.call_deferred({})
	func show(uid: int) -> void:
		forms_shown += 1
		consent.status = 3
		on_consent_form_dismissed.emit.call_deferred(uid, {})

class Banner extends Object:
	signal on_ad_clicked(uid: int)
	signal on_ad_closed(uid: int)
	signal on_ad_failed_to_load(uid: int, error: Dictionary)
	signal on_ad_impression(uid: int)
	signal on_ad_loaded(uid: int)
	signal on_ad_opened(uid: int)
	signal on_ad_view_paid(uid: int, value: Dictionary)
	var visible: bool = false
	var unit: String = ""
	var offline: bool = false
	var loads: int = 0
	func create(data: Dictionary) -> int:
		unit = data["ad_unit_id"]
		return 0
	func load_ad(uid: int, _request: Dictionary, _keywords: Array) -> void:
		loads += 1
		if offline:
			on_ad_failed_to_load.emit.call_deferred(uid, {})
		else:
			on_ad_loaded.emit.call_deferred(uid)
	func show(_uid: int) -> void:
		visible = true
	func hide(_uid: int) -> void:
		visible = false

class FullScreen extends Object:
	## "earn", "close early", "break" (never opens) or "fail"
	var play: String = "earn"
	var offline: bool = false
	var loads: int = 0
	var destroyed: int = 0
	var _next: int = 0
	var _prefix: String
	func _init(prefix: String) -> void:
		_prefix = prefix
		for name: String in ["_loaded", "_failed_to_load", "_clicked", "_dismissed_full_screen_content", "_failed_to_show_full_screen_content",
				"_impression", "_showed_full_screen_content", "_user_earned_reward", "_paid"]:
			add_user_signal(prefix + name)
	func create() -> int:
		_next += 1
		return _next
	func load(_unit: String, _request: Dictionary, _keywords: Array, uid: int) -> void:
		loads += 1
		if offline:
			emit_signal.call_deferred(_prefix + "_failed_to_load", uid, {})
		else:
			emit_signal.call_deferred(_prefix + "_loaded", uid)
	func show(uid: int) -> void:
		if play == "break":
			return
		if play == "fail":
			emit_signal.call_deferred(_prefix + "_failed_to_show_full_screen_content", uid, {})
			return
		emit_signal.call_deferred(_prefix + "_showed_full_screen_content", uid)
		if play == "earn" and _prefix == "on_rewarded_ad":
			emit_signal.call_deferred(_prefix + "_user_earned_reward", uid, {"amount": 1, "type": "x"})
		emit_signal.call_deferred(_prefix + "_dismissed_full_screen_content", uid)
	func destroy(_uid: int) -> void:
		destroyed += 1

var ads := Main.new()
var consent := Consent.new()
var messages := Messages.new()
var banner := Banner.new()
var rewarded := FullScreen.new("on_rewarded_ad")
var interstitial := FullScreen.new("on_interstitial_ad")
var app_open := FullScreen.new("on_app_open_ad")


func install() -> void:
	messages.consent = consent
	var names := {"": ads, "ConsentInformation": consent, "UserMessagingPlatform": messages, "AdView": banner,
		"RewardedAd": rewarded, "InterstitialAd": interstitial, "AppOpenAd": app_open}
	for name: String in names:
		Engine.register_singleton("PoingGodotAdMob" + name, names[name])


func remove() -> void:
	for name: String in ["", "ConsentInformation", "UserMessagingPlatform", "AdView", "RewardedAd", "InterstitialAd", "AppOpenAd"]:
		Engine.unregister_singleton("PoingGodotAdMob" + name)
	for part: Object in [ads, consent, messages, banner, rewarded, interstitial, app_open]:
		part.free()
