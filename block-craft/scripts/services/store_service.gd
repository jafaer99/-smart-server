extends Node
## Google Play purchases (autoload "Store"). There is one product: "Remove Ads",
## bought once and kept forever. It hides the banner and the full-screen ads;
## rewarded ads stay, because the player asks for them.
##
## Without Google Play (computer, tests, an APK sent by hand) a debug build
## pretends to buy. A release build never does.

signal changed

const PRODUCT := "remove_ads"
const PLUGIN := "GodotGooglePlayBilling"

## The local price from Google Play, or "" while unknown.
var price: String = ""

var _client: Node = null
var _connected: bool = false
## The player pressed "Restore" and waits for an answer.
var _telling: bool = false


func _ready() -> void:
	# A pretend purchase lasts until the game is opened again, or a tester
	# wonders where the ads went. A real one comes back from Google Play.
	if Save.ads_removed:
		undo_test_purchase()
	if Engine.has_singleton(PLUGIN):
		use_client(load("res://addons/GodotGooglePlayBilling/BillingClient.gd").new())


## Tests pass a pretend client here.
func use_client(client: Node) -> void:
	_client = client
	add_child(client)
	client.connected.connect(_on_connected)
	client.disconnected.connect(func() -> void: _connected = false)
	client.connect_error.connect(func(_code: int, _message: String) -> void:
		_connected = false
		_answer("STORE_CLOSED"))
	client.query_product_details_response.connect(_on_details)
	client.query_purchases_response.connect(_on_owned)
	client.on_purchase_updated.connect(_on_purchase)
	client.start_connection()


func _notification(what: int) -> void:
	# A slow payment can finish while the game is in the background.
	if what == NOTIFICATION_APPLICATION_RESUMED and _client != null:
		if _connected:
			_client.query_purchases(BillingClient.ProductType.INAPP)
		else:
			_client.start_connection()


## Google sells only in some countries. Without a price there is nothing to buy.
func can_buy() -> bool:
	return not price.is_empty() or OS.is_debug_build()


func buy() -> void:
	if Save.ads_removed:
		return
	if price.is_empty():
		if OS.is_debug_build():
			Toast.show_text("TEST_PURCHASE")
			_set_owned(true)
			return
		Toast.show_text("STORE_CLOSED")
		if _client != null:
			_connect_or_ask()
		return
	var result: Dictionary = _client.purchase(PRODUCT)
	if int(result.get("response_code", BillingClient.BillingResponseCode.ERROR)) != BillingClient.BillingResponseCode.OK:
		_on_purchase(result)


## Looks for an earlier purchase of this Google account.
func restore() -> void:
	if _client == null:
		Toast.show_text("STORE_CLOSED")
		return
	_telling = true
	_connect_or_ask()


## Only in test builds: brings the ads back, to test buying again.
func undo_test_purchase() -> void:
	if OS.is_debug_build():
		_set_owned(false)


func _connect_or_ask() -> void:
	if _connected:
		_client.query_purchases(BillingClient.ProductType.INAPP)
	else:
		_client.start_connection()


func _on_connected() -> void:
	_connected = true
	_client.query_purchases(BillingClient.ProductType.INAPP)
	_client.query_product_details([PRODUCT], BillingClient.ProductType.INAPP)


func _on_details(result: Dictionary) -> void:
	if int(result.get("response_code", -1)) != BillingClient.BillingResponseCode.OK:
		return
	for product: Dictionary in result.get("product_details", []):
		var offers: Variant = product.get("one_time_purchase_offer_details_list")
		if product.get("product_id") == PRODUCT and offers != null and not offers.is_empty():
			price = str(offers[0]["formatted_price"])
			changed.emit()


## The full list of what this account owns, so a refund brings the ads back.
func _on_owned(result: Dictionary) -> void:
	if int(result.get("response_code", -1)) != BillingClient.BillingResponseCode.OK:
		_answer("STORE_CLOSED")
		return
	var owned := _take(result.get("purchases", []))
	# A pretend purchase in a test build has no price from Google Play.
	if not owned and Save.ads_removed and not (OS.is_debug_build() and price.is_empty()):
		_set_owned(false)
	_answer("RESTORED" if owned else "NOTHING_TO_RESTORE")


func _on_purchase(result: Dictionary) -> void:
	match int(result.get("response_code", BillingClient.BillingResponseCode.ERROR)):
		BillingClient.BillingResponseCode.OK:
			if _take(result.get("purchases", [])):
				Toast.show_text("THANK_YOU")
		BillingClient.BillingResponseCode.USER_CANCELED:
			pass
		BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED:
			restore()
		_:
			Toast.show_text("STORE_CLOSED")


## Google refunds a purchase that is not acknowledged within 3 days.
func _take(purchases: Variant) -> bool:
	var owned := false
	for purchase: Dictionary in purchases:
		if not Array(purchase.get("product_ids", [])).has(PRODUCT):
			continue
		if int(purchase["purchase_state"]) == BillingClient.PurchaseState.PENDING:
			Toast.show_text("PURCHASE_PENDING")
		elif int(purchase["purchase_state"]) == BillingClient.PurchaseState.PURCHASED:
			owned = true
			if not purchase.get("is_acknowledged", false):
				_client.acknowledge_purchase(purchase["purchase_token"])
	if owned:
		_set_owned(true)
	return owned


func _set_owned(owned: bool) -> void:
	if Save.ads_removed != owned:
		Save.ads_removed = owned
		Save.write()
	Ads.ads_removed = owned
	changed.emit()


func _answer(text: String) -> void:
	if _telling:
		_telling = false
		Toast.show_text(text)
