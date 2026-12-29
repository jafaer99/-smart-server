extends ListScreen
## The shop: Remove Ads (real money), free Buttons for an ad, themes and
## boosters (Buttons).


func _ready() -> void:
	super()
	Store.changed.connect(_reload)


func _title_text() -> String:
	return "SHOP"


func _build() -> void:
	var colors := Paper.theme.pieces
	if not Save.ads_removed and not Store.can_buy():
		pass
	elif not Save.ads_removed:
		var price: String = Store.price if not Store.price.is_empty() else "BUY"
		_add_card(_badge(UiKit.icon("no_ads"), colors[0]), "REMOVE_ADS", "ABOUT_REMOVE_ADS",
			_small_button(price, colors[2], Store.buy))
	elif OS.is_debug_build():
		_add_card(_badge(UiKit.icon("no_ads"), colors[5]), "ADS_REMOVED", "TEST_UNDO_ABOUT",
			_small_button("TEST_UNDO", colors[4], Store.undo_test_purchase))
	else:
		_add_card(_badge(UiKit.icon("no_ads"), colors[5]), "ADS_REMOVED", "THANK_YOU", null)
	var per_ad := int(Economy.config()["buttons_per_ad"])
	_add_card(UiKit.picture("coin", 92), "FREE_BUTTONS", "",
		_small_button("\u200e+%d" % per_ad, colors[1], _watch_for_buttons.bind(per_ad), "ad"))

	_add_heading("THEMES")
	for id: String in Paper.THEMES:
		_add_theme(id)
	_add_heading("HELPERS")
	for name: String in Helpers.NAMES:
		if name == "hint":
			# Hints only come from ads, never from Buttons.
			continue
		var icon: Texture2D = Paper.theme.helper_icons[Helpers.NAMES.find(name)]
		_add_card(_badge(icon, colors[HelperBar.COLORS[name]]),
			"%s: %d" % [tr("HELPER_" + name), Save.helpers.count(name)], "ABOUT_" + name,
			_price_button(Economy.price(name), _buy.bind(name)))
	_add_card(_badge(UiKit.icon("shield"), colors[3]), "%s: %d" % [tr("SHIELD"), Save.daily.shields], "ABOUT_SHIELD",
		_price_button(Economy.price("shield"), _buy.bind("shield")))
	if not Save.ads_removed and Store.can_buy():
		var restore := UiKit.button("RESTORE", Paper.theme.pieces[3], 28)
		restore.pressed.connect(Store.restore)
		_list.add_child(restore)


func _add_theme(id: String) -> void:
	var theme_shown := Paper.load_theme(id)
	var action: Control
	var about := ""
	if Save.economy.theme == id:
		action = _small_button("IN_USE", Paper.theme.pieces[5], func() -> void: pass)
		(action as Button).disabled = true
	elif Save.owns_theme(id):
		action = _small_button("USE", Paper.theme.pieces[3], _use_theme.bind(id))
	elif theme_shown.price < 0:
		about = "ABOUT_THEME_stamp"
		action = null
	else:
		action = _price_button(theme_shown.price, _buy_theme.bind(id, theme_shown.price))
	_add_card(ThemePreview.new(theme_shown), "THEME_" + id, about, action)


func _buy(item: String) -> void:
	if not Save.spend(Economy.price(item)):
		Toast.show_text("NOT_ENOUGH")
		return
	if item == "shield":
		Save.daily.shields += 1
	else:
		Save.helpers.add(item)
	Save.write()
	_reload()


func _buy_theme(id: String, price: int) -> void:
	if not Save.economy.buy_theme(id, price):
		Toast.show_text("NOT_ENOUGH")
		return
	_use_theme(id)


func _use_theme(id: String) -> void:
	Save.use_theme(id)
	get_tree().reload_current_scene()


func _watch_for_buttons(amount: int) -> void:
	var watched: bool = await Ads.show_rewarded()
	if watched:
		Save.earn(amount)
		_reload()


## Keeps the place in the list.
func _reload() -> void:
	rebuild.call_deferred()
