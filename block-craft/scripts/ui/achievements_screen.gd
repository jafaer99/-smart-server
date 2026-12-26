extends ListScreen
## Achievements with their progress. Finished ones give Buttons when tapped.


func _title_text() -> String:
	return "ACHIEVEMENTS"


func _build() -> void:
	# Rewards waiting to be taken come first, taken ones last.
	var groups: Array[Array] = [[], [], []]
	for achievement: Dictionary in Economy.achievements():
		var done: bool = Save.stat(achievement["stat"]) >= int(achievement["target"])
		var taken: bool = Save.economy.claimed.has(Economy.id_of(achievement))
		groups[2 if taken else (0 if done else 1)].append(achievement)
	for i in 3:
		for achievement: Dictionary in groups[i]:
			_add(achievement, i)


func _add(achievement: Dictionary, group: int) -> void:
	var target := int(achievement["target"])
	var action: Control
	if group == 0:
		var take := _small_button("", Paper.theme.pieces[2], _claim.bind(achievement))
		var tag := UiKit.coins("+%d" % achievement["reward"], 32, Color.WHITE)
		tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tag.offset_bottom = -7
		take.add_child(tag)
		action = take
	elif group == 1:
		action = UiKit.coins(str(int(achievement["reward"])), 30, Color(Paper.theme.card_text, 0.6))
	var about := "ACH_TAKEN" if group == 2 else "\u200e%d / %d" % [mini(Save.stat(achievement["stat"]), target), target]
	_add_card(_badge(UiKit.icon("trophy"), Paper.theme.pieces[[1, 3, 5][group]]),
		tr("ACH_" + achievement["stat"]) % target, about, action)


func _claim(achievement: Dictionary) -> void:
	if Save.economy.claim(achievement, Save.stat(achievement["stat"])) > 0:
		Save.earn(0)
		Feedback.clear(3)
		rebuild.call_deferred()
