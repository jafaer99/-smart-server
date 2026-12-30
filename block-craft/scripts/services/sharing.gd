class_name Sharing
extends RefCounted
## Sending a result to friends, and the page of the game on Google Play.

const STORE_PAGE := "https://play.google.com/store/apps/details?id=com.blockcraft.paperpuzzle"

## For tests.
static var last_text: String = ""
static var last_page: String = ""


## Opens Android's own share sheet. On a computer the text goes to the clipboard.
static func share(text: String) -> void:
	last_text = "%s\n%s" % [text, STORE_PAGE]
	if not OS.has_feature("android"):
		DisplayServer.clipboard_set(last_text)
		return
	var runtime := Engine.get_singleton("AndroidRuntime")
	var intent_class := JavaClassWrapper.wrap("android.content.Intent")
	if runtime == null or intent_class == null:
		return
	var intent: Variant = intent_class.Intent()
	intent.setAction("android.intent.action.SEND")
	intent.putExtra("android.intent.extra.TEXT", last_text)
	intent.setType("text/plain")
	runtime.getActivity().startActivity(intent)


static func open_store_page() -> void:
	last_page = STORE_PAGE
	if OS.has_feature("android"):
		OS.shell_open(STORE_PAGE)
