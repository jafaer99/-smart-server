extends Node
## Stands in for BillingClient.gd: one Google account that may own "remove_ads".

signal connected
signal disconnected
signal connect_error(response_code: int, debug_message: String)
signal query_product_details_response(response: Dictionary)
signal query_purchases_response(response: Dictionary)
signal on_purchase_updated(response: Dictionary)

var online: bool = true
var purchases: Array = []
## Result of the next payment: 0 OK, 1 canceled, 7 already owned.
var answer: int = 0
## 1 = purchased, 2 = pending.
var next_state: int = 1
var acknowledged: Array[String] = []


func start_connection() -> void:
	if online:
		connected.emit()
	else:
		connect_error.emit(2, "offline")


func query_product_details(ids: PackedStringArray, _type: int) -> void:
	query_product_details_response.emit({"response_code": 0, "product_details": [
		{"product_id": ids[0], "one_time_purchase_offer_details_list": [{"formatted_price": "$2.99"}]}]})


func query_purchases(_type: int, _suspended: bool = false) -> void:
	query_purchases_response.emit({"response_code": 0, "purchases": purchases})


func purchase(id: String, _option: String = "", _offer: String = "", _personal: bool = false) -> Dictionary:
	if answer == 0:
		purchases = [{"product_ids": [id], "purchase_state": next_state, "is_acknowledged": false, "purchase_token": "t1"}]
	on_purchase_updated.emit({"response_code": answer, "purchases": purchases if answer == 0 else []})
	return {"response_code": 0}


func acknowledge_purchase(token: String) -> void:
	acknowledged.append(token)
	purchases[0]["is_acknowledged"] = true
