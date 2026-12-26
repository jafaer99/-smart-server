extends Node
## Autoload "Endless": makes the levels after the pack on a background thread,
## a few ahead of the player, and stores each one for ever. Because the level
## itself is stored, not only its number, a new generator can never change a
## level that somebody has already seen.

signal level_ready(level: int)

const PATH := "user://endless_levels.jsonl"
const AHEAD := 3
## Fewer than in the pack: this runs on a phone.
const PLAYS := 5
const MAX_ATTEMPTS := 10
const NO_TASK := -1
## Levels made by test versions before this one are thrown away. Never raise it
## after the game is published.
const OLDEST_VERSION := 2

var _path: String = PATH
var _queue: Array[int] = []
var _task: int = NO_TASK
var _stopping: bool = false


func _ready() -> void:
	open(PATH)
	prepare(Save.journey.highest)


func _exit_tree() -> void:
	_stopping = true
	if _task != NO_TASK:
		WorkerThreadPool.wait_for_task_completion(_task)


## Loads the stored levels.
func open(path: String) -> void:
	_path = path
	LevelSource.endless.clear()
	if not FileAccess.file_exists(path):
		return
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		var data: Variant = JSON.parse_string(line)
		# The first line of a level counts, so a stored level never changes.
		if data is Dictionary and int(data.get("version", 0)) >= OLDEST_VERSION and Level.from_dict(data) != null and not LevelSource.endless.has(int(data["id"])):
			LevelSource.endless[int(data["id"])] = line


## Makes sure this level and the next few exist, or soon will.
func prepare(level: int) -> void:
	for id in range(maxi(level, LevelSource.pack_size() + 1), level + AHEAD + 1):
		if not LevelSource.endless.has(id) and not _queue.has(id):
			_queue.append(id)
	_start_next()


func _start_next() -> void:
	if _task != NO_TASK or _queue.is_empty() or _stopping:
		return
	# Shared tables must exist before the thread reads them.
	BitBoard.prepare()
	Journey.tag_of(1)
	_task = WorkerThreadPool.add_task(_make.bind(_queue[0]), false, "endless level")


## Runs on the thread.
func _make(id: int) -> void:
	var result := LevelBuilder.build(id, PLAYS, MAX_ATTEMPTS, func() -> bool: return _stopping)
	if result == null:
		return
	var data := result.level.to_dict()
	data["version"] = LevelGenerator.VERSION
	_finish.call_deferred(id, JSON.stringify(data))


func _finish(id: int, line: String) -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = NO_TASK
	_queue.erase(id)
	LevelSource.endless[id] = line
	var file := FileAccess.open(_path, FileAccess.READ_WRITE if FileAccess.file_exists(_path) else FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_line(line)
		file.close()
	level_ready.emit(id)
	_start_next()
