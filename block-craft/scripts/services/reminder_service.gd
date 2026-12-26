extends Node
## One notification a day about the Daily Challenge (autoload "Reminder"). Off
## until the player turns it on and Android allows it. The Java part is in
## addons/daily_reminder; it stops by itself after a few unread days.

signal changed

const JAVA_CLASS := "com.blockcraft.reminder.Reminder"
const PERMISSION := "android.permission.POST_NOTIFICATIONS"
const HOUR := 19
const MINUTE := 10


func _ready() -> void:
	get_tree().on_request_permissions_result.connect(_on_answer)
	refresh()


func set_on(value: bool) -> void:
	if value and OS.has_feature("android") and not OS.request_permission(PERMISSION):
		# Android asks the player now; the answer comes in _on_answer().
		return
	_store(value)


## Sets the next alarm, or takes it away. Called at every start and after a stamp.
func refresh() -> void:
	if not OS.has_feature("android"):
		return
	var runtime := Engine.get_singleton("AndroidRuntime")
	var java := JavaClassWrapper.wrap(JAVA_CLASS)
	if runtime == null or java == null:
		return
	if Save.reminder_on:
		java.schedule(runtime.getActivity(), HOUR, MINUTE, Save.daily.stamps.has(Daily.today()),
			tr("REMINDER_TITLE"), tr("REMINDER_TEXT"))
	else:
		java.cancel(runtime.getActivity())


func _on_answer(permission: String, granted: bool) -> void:
	if permission == PERMISSION:
		if not granted:
			Toast.show_text("REMINDER_DENIED")
		_store(granted)


func _store(value: bool) -> void:
	Save.reminder_on = value
	Save.write()
	refresh()
	changed.emit()
