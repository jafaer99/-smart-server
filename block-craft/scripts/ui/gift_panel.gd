class_name GiftPanel
extends Control
## The daily gift: seven growing steps. A rewarded ad doubles today's gift.

signal closed

const STEP := Vector2(132, 124)

var _window: PaperWindow


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2
	hide()


## received: today's gift if it was just taken, so it can be doubled.
func open(received: int = 0) -> void:
	if _window != null:
		_window.queue_free()
	_window = PaperWindow.new("DAILY_GIFT")
	_window.closed.connect(close)
	add_child(_window)
	var column := _window.card
	var ready := Save.economy.gift_ready(Daily.today())
	# After taking the last gift of a week, still show that week.
	var step := Save.economy.gift_step() if ready else posmod(Save.economy.gifts_taken - 1, Economy.gift_amounts().size())
	var flow := HFlowContainer.new()
	flow.custom_minimum_size.x = STEP.x * 4.0 + 36.0
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	for i in Economy.gift_amounts().size():
		flow.add_child(_make_step(i, i == step, i < step or (i == step and not ready)))
	column.add_child(flow)
	if ready:
		_window.add_button("TAKE_GIFT", Paper.theme.pieces[2], _take, "gift")
	else:
		if received > 0:
			var got := UiKit.coins("+%d" % received, 56)
			column.add_child(got)
			_window.add_button("DOUBLE_GIFT", Paper.theme.pieces[1], _double.bind(received), "ad")
		else:
			_window.add_text("GIFT_TOMORROW", 32)
	show()


func close() -> void:
	hide()
	closed.emit()


func _take() -> void:
	var amount: int = Save.economy.take_gift(Daily.today())
	Save.earn(0)
	Feedback.clear(4)
	open(amount)


func _double(amount: int) -> void:
	var watched: bool = await Ads.show_rewarded()
	if watched:
		Save.earn(amount)
		Feedback.clear(5)
		open()


func _make_step(index: int, today: bool, taken: bool) -> Control:
	var cell := PanelContainer.new()
	cell.custom_minimum_size = STEP
	var style := UiKit.box(Color(Paper.theme.pieces[1], 0.45) if today else Color(Paper.theme.card_text, 0.07), 16, 6)
	if today:
		style.set_border_width_all(4)
		style.border_color = Paper.theme.pieces[1]
	cell.add_theme_stylebox_override("panel", style)
	var inside := VBoxContainer.new()
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.add_child(inside)
	var day := UiKit.label(tr("DAY") % (index + 1), 24, Color(Paper.theme.card_text, 0.7))
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inside.add_child(day)
	inside.add_child(UiKit.coins(str(int(Economy.gift_amounts()[index])), 32))
	if taken:
		cell.modulate.a = 0.45
	return cell
