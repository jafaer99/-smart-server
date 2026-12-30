class_name RatePanel
extends Control
## Asks for a rating after a win with three stars: twice at most, never again
## after "Rate". Google forbids rewards for ratings, so there is none.

## Asked after this many finished levels.
const MOMENTS: Array[int] = [5, 30]
const WAIT := 1.6


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 3
	hide()


static func is_due() -> bool:
	if Save.seen.has("rated"):
		return false
	for moment in MOMENTS:
		if Save.journey.highest > moment and not Save.seen.has(_topic(moment)):
			return true
	return false


func open() -> void:
	# A player who is far already is asked once, not twice in a row.
	for moment in MOMENTS:
		if Save.journey.highest > moment and not Save.seen.has(_topic(moment)):
			Save.seen.append(_topic(moment))
	Save.write()
	for child in get_children():
		child.queue_free()
	var window := PaperWindow.new("RATE_TITLE")
	window.closed.connect(hide)
	add_child(window)
	window.card.add_child(StarRow.new(3, 110))
	var text := window.add_text("RATE_TEXT", 32)
	text.custom_minimum_size.x = 480
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	window.add_button("RATE", Paper.theme.pieces[1], _rate)
	window.add_button("LATER", Paper.theme.pieces[3], hide)
	show()


func _rate() -> void:
	Save.seen.append("rated")
	Save.write()
	hide()
	Sharing.open_store_page()


static func _topic(moment: int) -> String:
	return "rate_%d" % moment
