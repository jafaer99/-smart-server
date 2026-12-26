extends SceneTree
## Builds the 1200 Journey levels ahead of time. Run from the project folder:
##   godot --headless -s tools/build_levels.gd -- build 1 1200
##   godot --headless -s tools/build_levels.gd -- merge
##   godot --headless -s tools/build_levels.gd -- check
## Every finished level is written at once, so a stopped build goes on where it
## was. To use more processor cores, start several copies with "part count" at
## the end, like: build 1 1200 0 4
##
## After the game is published, do NOT build the pack again: levels that people
## have played must never change.

const FOLDER := "res://build/levels/"
const PACK := "res://data/levels_pack.json"
const PLAYS := 20
const MAX_ATTEMPTS := 30


func _initialize() -> void:
	SolverBot.prepare()
	var args := OS.get_cmdline_user_args()
	var numbers: Array[int] = []
	for i in range(1, args.size()):
		numbers.append(int(args[i]))
	var part := numbers[2] if numbers.size() > 3 else 0
	var parts := numbers[3] if numbers.size() > 3 else 1
	match args[0] if args.size() > 0 else "":
		"build":
			_build(numbers[0], numbers[1], part, parts)
		"merge":
			_merge()
		"check":
			_check(numbers[0] if numbers.size() > 1 else 0, numbers[1] if numbers.size() > 1 else 1)
		_:
			print("Say what to do: build, merge or check")
	quit()


## All finished levels in the work folder: number -> one line of JSON.
func _finished() -> Dictionary:
	var done := {}
	for file_name: String in DirAccess.get_files_at(FOLDER):
		for line: String in FileAccess.get_file_as_string(FOLDER + file_name).split("\n", false):
			var data: Variant = JSON.parse_string(line)
			if data is Dictionary:
				done[int(data["id"])] = line
	return done


func _build(from: int, to: int, part: int, parts: int) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var done := _finished()
	var path := FOLDER + "part_%d.jsonl" % part
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	for n in range(from, to + 1):
		if done.has(n) or n % parts != part:
			continue
		var result := LevelBuilder.build(n, PLAYS, MAX_ATTEMPTS)
		var data := result.level.to_dict()
		data["version"] = LevelGenerator.VERSION
		data["bot"] = [result.winning_seed, snappedf(result.win_rate, 0.01)]
		file.store_line(JSON.stringify(data))
		file.flush()
		print("%d/%d  wins %d%%  tries %d%s" % [n, to, roundi(result.win_rate * 100), result.attempts, "" if result.in_band else "  (closest)"])


func _merge() -> void:
	var done := _finished()
	var lines: Array[String] = []
	while done.has(lines.size() + 1):
		lines.append(done[lines.size() + 1])
	var file := FileAccess.open(PACK, FileAccess.WRITE)
	# Valid JSON, but with one level per line, so the game can read just one.
	file.store_string("[\n" + ",\n".join(lines) + "\n]\n")
	print("%d levels in %s" % [lines.size(), PACK])


## Plays the winning run of every level again.
func _check(part: int, parts: int) -> void:
	var lost: Array[int] = []
	var count := LevelSource.pack_size()
	for n in range(1, count + 1):
		if n % parts != part:
			continue
		var data := LevelSource.pack_data(n)
		if SolverBot.new().play_level(Level.from_dict(data), int(data["bot"][0]), LevelBuilder.MAX_PIECES) == 0:
			lost.append(n)
	print("checked part %d of %d levels, not won: %s" % [part, count, lost])
