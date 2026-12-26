extends SceneTree
## Draws the app icons and all Google Play pictures. Needs a window:
##   godot --resolution 1080x1920 -s tools/store_art.gd
## Only some of it: add "-- icons", "-- en" or "-- ar".
## Writes assets/icons/android_*.png and store/*.png.

const SHOT := Vector2i(1080, 1920)
const CAPTIONS := {
	"en": ["Clear rows and columns", "1200 levels and more", "A new challenge every day", "Six paper worlds to collect", "Help when you are stuck", "Gifts and achievements"],
	"ar": ["املأ الصفوف والأعمدة", "أكثر من 1200 مرحلة", "تحدٍّ جديد كل يوم", "ستة أشكال من الورق", "مساعدة عندما تحتاجها", "هدايا وإنجازات"],
}


## Loaded late, because these scripts use autoloads.
var _kit: GDScript
var _paper: GDScript


func _initialize() -> void:
	await process_frame
	_kit = load("res://scripts/ui/ui_kit.gd")
	_paper = load("res://scripts/ui/paper.gd")
	DirAccess.make_dir_recursive_absolute("res://store")
	var save: Node = root.get_node("Save")
	var path := "user://store_art_%d.json" % OS.get_process_id()
	save.open(path)
	save.music_on = false
	save.sound_on = false
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or parts.has("icons"):
		await _icons()
		await _feature()
	for language: String in CAPTIONS:
		if parts.is_empty() or parts.has(language):
			await _screenshots(language)
	DirAccess.remove_absolute(path)
	quit()


# --- Icons -----------------------------------------------------------------

func _icons() -> void:
	for size: int in [512, 192]:
		await _icon(size, "both", "res://store/icon_512.png" if size == 512 else "res://assets/icons/android_main.png")
	await _icon(432, "background", "res://assets/icons/android_background.png")
	await _icon(432, "front", "res://assets/icons/android_foreground.png")
	await _icon(432, "mono", "res://assets/icons/android_mono.png")


func _icon(size: int, kind: String, path: String) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(size, size)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var paint := Control.new()
	paint.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paint.draw.connect(_draw_icon.bind(paint, float(size), kind))
	view.add_child(paint)
	for i in 3:
		await process_frame
	var image := view.get_texture().get_image()
	if kind == "both" or kind == "background":
		image.convert(Image.FORMAT_RGB8)
	image.save_png(path)
	view.queue_free()


func _draw_icon(paint: Control, size: float, kind: String) -> void:
	# Android cuts adaptive icons, so their picture stays in the middle.
	var cell := size * (0.30 if kind == "both" else 0.20)
	if kind == "both" or kind == "background":
		paint.draw_rect(Rect2(0, 0, size, size), Color("#F6DFB4"))
		paint.draw_rect(Rect2(0, size * 0.5, size, size * 0.5), Color("#F0D29C"))
		var step := size / (8.0 if kind == "both" else 10.8)
		var lines := int(size / step) + 1
		for i in lines:
			var at := size / 2.0 + (i - lines / 2) * step
			paint.draw_line(Vector2(at, 0), Vector2(at, size), Color(1, 1, 1, 0.5), size / 170.0)
			paint.draw_line(Vector2(0, at), Vector2(size, at), Color(1, 1, 1, 0.5), size / 170.0)
	if kind == "background":
		return
	var middle := Vector2(size, size) / 2.0
	var spots := {Vector2(-1, -1): 0, Vector2(-1, 0): 2, Vector2(0, 0): 1}
	if kind != "mono":
		for spot: Vector2 in spots:
			_paper.draw_shadow(paint, middle + spot * cell, cell, 0.4, Vector2(0, cell * 0.08))
	for spot: Vector2 in spots:
		if kind == "mono":
			paint.draw_rect(Rect2(middle + spot * cell, Vector2(cell, cell)).grow(-cell * 0.05), Color.WHITE)
		else:
			_paper.draw_square(paint, middle + spot * cell, cell, spots[spot])
	paint.draw_set_transform(middle + Vector2(0.56, -0.56) * cell, -0.6)
	var side := cell * 1.12
	paint.draw_texture_rect(_paper.theme.plane, Rect2(-side / 2.0, -side / 2.0, side, side), false,
		Color.WHITE if kind == "mono" else _paper.theme.pieces[3])
	paint.draw_set_transform(Vector2.ZERO)


# --- Feature graphic -------------------------------------------------------

func _feature() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1024, 500)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var paint := Control.new()
	paint.size = Vector2(1024, 500)
	paint.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paint.draw.connect(func() -> void:
		paint.draw_rect(Rect2(0, 0, 1024, 500), Color("#F3D9A8"))
		for i in 14:
			paint.draw_line(Vector2(i * 80 + 24, 0), Vector2(i * 80 + 24, 500), Color(1, 1, 1, 0.45), 3)
			paint.draw_line(Vector2(0, i * 80 + 10), Vector2(1024, i * 80 + 10), Color(1, 1, 1, 0.45), 3)
		var cells := {Vector2i(0, 5): 0, Vector2i(1, 5): 0, Vector2i(2, 5): 2, Vector2i(0, 4): 0, Vector2i(3, 5): 2, Vector2i(9, 5): 1,
			Vector2i(10, 5): 1, Vector2i(11, 5): 3, Vector2i(11, 4): 3, Vector2i(10, 4): 1, Vector2i(11, 3): 3, Vector2i(8, 5): 4, Vector2i(0, 0): 5, Vector2i(1, 0): 5, Vector2i(11, 0): 4, Vector2i(10, 0): 4}
		for cell: Vector2i in cells:
			_paper.draw_shadow(paint, Vector2(24, 10) + Vector2(cell) * 80.0, 80, 0.35, Vector2(0, 6))
		for cell: Vector2i in cells:
			_paper.draw_square(paint, Vector2(24, 10) + Vector2(cell) * 80.0, 80, cells[cell])
		paint.draw_set_transform(Vector2(800, 130), -0.5)
		paint.draw_texture_rect(_paper.theme.plane, Rect2(-65, -65, 130, 130), false, _paper.theme.pieces[3])
		paint.draw_set_transform(Vector2.ZERO))
	view.add_child(paint)
	for line: Array in [["Block Craft", 120, 130.0], ["Paper Puzzle", 62, 270.0]]:
		var label: Label = _kit.label(line[0], line[1])
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.position = Vector2(0, line[2])
		label.size.x = 1024
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		view.add_child(label)
	for i in 3:
		await process_frame
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png("res://store/feature_1024x500.png")
	view.queue_free()


# --- Screenshots -----------------------------------------------------------

func _open(scene: String) -> Control:
	change_scene_to_file("res://scenes/%s.tscn" % scene)
	RenderingServer.render_loop_enabled = false
	await create_timer(0.3).timeout
	return current_scene


func _screenshots(language: String) -> void:
	var save: Node = root.get_node("Save")
	save.set_language(language)
	save.use_theme("kraft")
	save.ads_removed = true
	root.get_node("Ads").ads_removed = true
	save.seen.assign(["guide", "helpers", "pin", "star", "tape", "box", "weight", "key", "limit", "chain"])
	save.best_classic = 8420
	save.economy = Economy.from_dict({"buttons": 940, "themes": ["night", "pastel"], "gifts_taken": 4,
		"stats": {"lines": 640, "chain": 6, "helpers": 4}})
	save.classic_run = {}
	save.journey_run = {}
	Session.mode = Session.CLASSIC
	var game := await _open("game")
	_fill(game, 2)
	game.state.scoring.score = 6180
	game.state.scoring.chain = 4
	game._score_label.text = "6180"
	game._show_tray()
	await _shot(language, 0)

	save.journey = Journey.from_dict({"stars": "323323332332333323".repeat(8)})
	Session.mode = Session.JOURNEY
	Session.level = 138
	await _open("game")
	await _shot(language, 1)

	var today := Daily.today()
	save.daily = Daily.new()
	for i in range(1, today % 100):
		save.daily.stamps[today - today % 100 + i] = 2000
	await _open("daily")
	await _shot(language, 2)

	save.use_theme("night")
	Session.mode = Session.CLASSIC
	game = await _open("game")
	_fill(game, 5)
	game._score_label.text = "3420"
	game._show_tray()
	await _shot(language, 3)

	save.use_theme("pastel")
	game = await _open("game")
	_fill(game, 9)
	game._score_label.text = "5270"
	game._show_tray()
	game._use_helper("hint")
	await _shot(language, 4)

	save.use_theme("kraft")
	var menu := await _open("menu")
	menu._gift_panel.open()
	await _shot(language, 5)


## A half-full board, as in the middle of a good run.
func _fill(game: Control, number: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var board: Board = game.state.board
	board.clear()
	for i in 14:
		var ids: Array[String] = ["square2_0", "line3_0", "line3_1"]
		var piece := PieceLibrary.create(ids[rng.randi() % 3], rng.randi() % 6)
		for t in 20:
			if board.place(piece, Vector2i(rng.randi_range(0, 7), rng.randi_range(2, 7))):
				break
	game._board_view.queue_redraw()


## The screen under a caption.
func _shot(language: String, index: int) -> void:
	await create_timer(0.9).timeout
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	var screen := root.get_texture().get_image()
	var view := SubViewport.new()
	view.size = SHOT
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var picture := ImageTexture.create_from_image(screen)
	var paint := Control.new()
	paint.layout_direction = Control.LAYOUT_DIRECTION_LTR
	paint.size = SHOT
	paint.draw.connect(func() -> void:
		var color: Color = [Color("#2F9C95"), Color("#4A90D9"), Color("#8E5BA8"), Color("#33456F"), Color("#D9707A"), Color("#E0A02E")][index]
		paint.draw_rect(Rect2(Vector2.ZERO, SHOT), color)
		paint.draw_rect(Rect2(0, 1500, 1080, 420), color.darkened(0.12))
		var area := Rect2(115, 270, 850, 850.0 * 1920 / 1080)
		paint.draw_style_box(_kit.box(Color.WHITE, 30, 0), area.grow(16))
		paint.draw_texture_rect(picture, area, false))
	view.add_child(paint)
	var label: Label = _kit.label(CAPTIONS[language][index], 76, Color.WHITE)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.position = Vector2(0, 62)
	label.size.x = SHOT.x
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	view.add_child(label)
	for i in 3:
		await process_frame
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png("res://store/%s_%d.png" % [language, index + 1])
	view.queue_free()
