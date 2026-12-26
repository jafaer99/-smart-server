@tool
extends EditorPlugin
## Adds reminder.aar to Android builds. Rebuild it with tools/build_reminder.sh.

var _exporter := Exporter.new()


func _enter_tree() -> void:
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)


class Exporter extends EditorExportPlugin:
	func _get_name() -> String:
		return "DailyReminder"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["res://addons/daily_reminder/reminder.aar"])
