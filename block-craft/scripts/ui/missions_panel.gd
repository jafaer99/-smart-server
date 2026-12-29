class_name MissionsPanel
extends Control
## Today's three missions. Finished ones give Buttons when tapped.

const ROW := Vector2(560, 108)
const COLORS: Array[int] = [1, 3, 4]

var _window: PaperWindow


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2
	hide()


func open() -> void:
	Save.roll_missions()
	if _window != null:
		_window.queue_free()
	_window = PaperWindow.new("MISSIONS")
	_window.closed.connect(hide)
	add_child(_window)
	var today: Array[Dictionary] = Save.missions.today()
	for i in today.size():
		_window.card.add_child(_make_row(today[i], COLORS[i]))
	_window.add_text("MISSIONS_RENEW", 26, Color(Paper.theme.card_text, 0.7))
	show()


func _make_row(mission: Dictionary, color: int) -> Control:
	var target := int(mission["target"])
	var progress := mini(Save.missions.progress(mission["stat"]), target)
	var row := HBoxContainer.new()
	row.custom_minimum_size = ROW
	row.add_theme_constant_override("separation", 16)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 6)
	var title := UiKit.label(tr("MISSION_" + mission["stat"]) % target, 30, Paper.theme.card_text)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(title)
	texts.add_child(_make_bar(progress, target, Paper.theme.pieces[color]))
	row.add_child(texts)

	var side: Control
	if Save.missions.claimed.has(mission["stat"]):
		side = UiKit.label("ACH_TAKEN", 30, Color(Paper.theme.card_text, 0.6))
		(side as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.modulate.a = 0.6
	elif Save.missions.can_claim(mission):
		var take := UiKit.button("", Paper.theme.pieces[2], 28)
		take.pressed.connect(_claim.bind(mission))
		var tag := UiKit.coins("+%d" % Missions.reward(), 32, UiKit.ink_on(Paper.theme.pieces[2]))
		tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tag.offset_bottom = -7
		take.add_child(tag)
		side = take
	else:
		side = UiKit.coins(str(Missions.reward()), 30, Color(Paper.theme.card_text, 0.6))
	side.custom_minimum_size = Vector2(150, 80)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(side)
	return row


func _make_bar(progress: int, target: int, color: Color) -> Control:
	var bar := ProgressBar.new()
	bar.max_value = target
	bar.value = progress
	bar.show_percentage = false
	bar.custom_minimum_size.y = 34
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UiKit.box(Color(Paper.theme.card_text, 0.12), 17, 0))
	bar.add_theme_stylebox_override("fill", UiKit.box(color, 17, 0))
	var number := UiKit.label("%d / %d" % [progress, target], 24, Paper.theme.card_text)
	number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	number.text_direction = Control.TEXT_DIRECTION_LTR
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The letters are taller than the bar.
	number.grow_vertical = Control.GROW_DIRECTION_BOTH
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.add_child(number)
	return bar


func _claim(mission: Dictionary) -> void:
	var amount: int = Save.missions.claim(mission)
	if amount > 0:
		Save.earn(amount)
		Feedback.clear(3)
	open.call_deferred()
