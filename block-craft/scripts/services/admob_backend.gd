extends Node
## Talks to the AdMob plugin (Android only). Order: ask Google's consent form
## (UMP), start the SDK, then keep one ad of each kind loaded. AdService loads
## this script only when the plugin exists.

## Full-screen ad gone: "earned", "closed" or "failed".
signal finished(result: String)
signal loaded(kind: String)

const FIRST_RETRY := 20.0
const LONGEST_RETRY := 300.0
## The banner and the first contact with Google are tried again much sooner,
## or the place of the banner stays empty for minutes after a bad connection.
const BANNER_FIRST_RETRY := 5.0
const BANNER_LONGEST_RETRY := 60.0
## A request without any answer counts as lost after this time.
const BANNER_LOST_MS := 60 * 1000
## Google drops ads that wait longer than an hour.
const FRESH_MS := 55 * 60 * 1000
## If nothing opens by then, the game goes on without the ad.
const OPEN_TIMEOUT := 8.0

var _ids: Dictionary = {}
var _rating: String = ""
var _started: bool = false
var _asking: bool = false
var _ads: Dictionary = {}
var _loaded_at: Dictionary = {}
var _loaders: Dictionary = {}
var _retry: Dictionary = {}
var _banner: AdView
var _banner_wanted: bool = false
var _banner_loaded: bool = false
var _banner_loading: bool = false
var _banner_asked_at: int = 0
## Counts shows, so a late callback of an old ad changes nothing.
var _show_number: int = 0
var _earned: bool = false
var _opened: bool = false


func start(ids: Dictionary, rating: String) -> void:
	_ids = ids
	_rating = rating
	_ask_consent()


func _notification(what: int) -> void:
	# The player may have just turned the internet on.
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_wake()


# --- Consent ---------------------------------------------------------------

func _ask_consent() -> void:
	if _started or _asking:
		return
	_asking = true
	UserMessagingPlatform.consent_information.update(ConsentRequestParameters.new(),
		_on_consent_known, func(_error: FormError) -> void: _start_if_allowed())


func _on_consent_known() -> void:
	var info := UserMessagingPlatform.consent_information
	if info.get_consent_status() != ConsentInformation.ConsentStatus.REQUIRED or not info.get_is_consent_form_available():
		_start_if_allowed()
		return
	UserMessagingPlatform.load_consent_form(
		func(form: ConsentForm) -> void:
			form.show(func(_error: FormError) -> void: _start_if_allowed()),
		func(_error: FormError) -> void: _start_if_allowed())


## Without a known answer no ad is requested. Tried again later, for example
## when the first start was offline.
func _start_if_allowed() -> void:
	_asking = false
	if _started:
		return
	var status := UserMessagingPlatform.consent_information.get_consent_status()
	if not status in [ConsentInformation.ConsentStatus.NOT_REQUIRED, ConsentInformation.ConsentStatus.OBTAINED]:
		_later("consent", _ask_consent, BANNER_FIRST_RETRY, BANNER_LONGEST_RETRY)
		return
	_started = true
	var request := RequestConfiguration.new()
	request.max_ad_content_rating = _rating
	MobileAds.set_request_configuration(request)
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_status: InitializationStatus) -> void:
		_load("rewarded")
		_load("interstitial")
		_load("app_open")
		_refresh_banner()
	MobileAds.initialize(listener)


func needs_privacy_button() -> bool:
	return UserMessagingPlatform.consent_information.get_privacy_options_requirement_status() \
		== ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED


func show_privacy_options() -> void:
	UserMessagingPlatform.show_privacy_options_form()


# --- Banner ----------------------------------------------------------------

func set_banner(wanted: bool) -> void:
	_banner_wanted = wanted
	_refresh_banner()
	if wanted:
		_wake()


## Tries at once whatever is still missing, without waiting for the next retry.
func _wake() -> void:
	if not _started:
		if not _ids.is_empty():
			_ask_consent()
	else:
		_load_banner()


func _refresh_banner() -> void:
	if not _started or _ids.get("banner", "") == "":
		return
	if _banner == null:
		if not _banner_wanted:
			return
		_banner = AdView.new(_ids["banner"], AdSize.BANNER, AdPosition.BOTTOM)
		_banner.ad_listener.on_ad_loaded = func() -> void:
			_banner_loading = false
			_banner_loaded = true
			_retry.erase("banner")
			_refresh_banner()
		_banner.ad_listener.on_ad_failed_to_load = func(_error: LoadAdError) -> void:
			_banner_loading = false
			_banner_loaded = false
			_later("banner", _load_banner, BANNER_FIRST_RETRY, BANNER_LONGEST_RETRY)
		_load_banner()
	if _banner_wanted:
		_banner.show()
	else:
		_banner.hide()


func _load_banner() -> void:
	if _banner == null or not _banner_wanted or _banner_loaded:
		return
	var now := Time.get_ticks_msec()
	if _banner_loading and now - _banner_asked_at < BANNER_LOST_MS:
		return
	_banner_loading = true
	_banner_asked_at = now
	_banner.load_ad(AdRequest.new())


# --- Full-screen ads -------------------------------------------------------

func has_ad(kind: String) -> bool:
	if not _ads.has(kind):
		return false
	if Time.get_ticks_msec() - int(_loaded_at[kind]) > FRESH_MS:
		_ads[kind].destroy()
		_ads.erase(kind)
		_load(kind)
		return false
	return true


## Called when the player asks for an ad and none is there.
func hurry(kind: String) -> void:
	if not _started:
		_ask_consent()
	elif not _ads.has(kind):
		_load(kind)


func _load(kind: String) -> void:
	if not _started or _ads.has(kind) or _loaders.has(kind) or _ids.get(kind, "") == "":
		return
	var on_loaded := func(ad: Object) -> void:
		_loaders.erase(kind)
		_retry.erase(kind)
		_ads[kind] = ad
		_loaded_at[kind] = Time.get_ticks_msec()
		loaded.emit(kind)
	var on_failed := func(_error: LoadAdError) -> void:
		_loaders.erase(kind)
		_later(kind, _load.bind(kind))
	if kind == "rewarded":
		var callback := RewardedAdLoadCallback.new()
		callback.on_ad_loaded = on_loaded
		callback.on_ad_failed_to_load = on_failed
		_loaders[kind] = RewardedAdLoader.new()
		_loaders[kind].load(_ids[kind], AdRequest.new(), callback)
	elif kind == "app_open":
		var callback := AppOpenAdLoadCallback.new()
		callback.on_ad_loaded = on_loaded
		callback.on_ad_failed_to_load = on_failed
		_loaders[kind] = AppOpenAdLoader.new()
		_loaders[kind].load(_ids[kind], AdRequest.new(), callback)
	else:
		var callback := InterstitialAdLoadCallback.new()
		callback.on_ad_loaded = on_loaded
		callback.on_ad_failed_to_load = on_failed
		_loaders[kind] = InterstitialAdLoader.new()
		_loaders[kind].load(_ids[kind], AdRequest.new(), callback)


## Waits longer after every failure, so an offline phone is left alone.
func _later(kind: String, action: Callable, first: float = FIRST_RETRY, longest: float = LONGEST_RETRY) -> void:
	var wait: float = _retry.get(kind, first)
	_retry[kind] = minf(wait * 2.0, longest)
	get_tree().create_timer(wait).timeout.connect(action)


## Shows a loaded ad. The result comes with the signal "finished".
func show_ad(kind: String) -> void:
	var ad: Object = _ads[kind]
	_ads.erase(kind)
	_show_number += 1
	var number := _show_number
	_earned = false
	_opened = false
	var callback: FullScreenContentCallback = ad.full_screen_content_callback
	callback.on_ad_showed_full_screen_content = func() -> void:
		if number == _show_number:
			_opened = true
	callback.on_ad_dismissed_full_screen_content = func() -> void:
		# The reward can arrive in the same moment as the closing.
		await get_tree().create_timer(0.15).timeout
		_end(ad, kind, number, "earned" if _earned else "closed")
	callback.on_ad_failed_to_show_full_screen_content = func(_error: AdError) -> void:
		_end(ad, kind, number, "failed")
	if kind == "rewarded":
		var listener := OnUserEarnedRewardListener.new()
		listener.on_user_earned_reward = func(_item: RewardedItem) -> void:
			if number == _show_number:
				_earned = true
		ad.show(listener)
	else:
		ad.show()
	get_tree().create_timer(OPEN_TIMEOUT).timeout.connect(func() -> void:
		if not _opened:
			_end(ad, kind, number, "failed"))


func _end(ad: Object, kind: String, number: int, result: String) -> void:
	if number != _show_number:
		return
	_show_number += 1
	ad.destroy()
	_load(kind)
	finished.emit(result)
