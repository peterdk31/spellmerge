class_name GameFiles
extends RefCounted
## The game's own files by number: the same number names the same file on every machine that has this build, so what a
## machine sends another names no path (core/sim/README.md, "The state on the wire"). A number is a place in the sorted
## list of one kind's files; one outside the list is no file. `stamp()` sums the lists up: two machines whose stamps
## are the same mean the same files by the same numbers. What is in the files is not in it: that both machines have
## the same build is checked before, by the run's header (`Replay.build`).
##
##     var number: int = GameFiles.number_of(GameFiles.CONTENT, "res://content/rooms/hub/hub.tres")
##     var room: Resource = GameFiles.load_at(GameFiles.CONTENT, number)
##
## Listed once a process, when first asked (`res://` does not change while the game runs). Every build ships the same
## files of these kinds in these folders (export_presets.cfg leaves out tests and lists only).

## A simulation script (`SCRIPT_FOLDERS`, `SCRIPT_FILES`), and content (`CONTENT_FOLDERS`: resources, scenes, shaders, pictures).
const SCRIPTS: int = 0
const CONTENT: int = 1

## Where the scripts of objects that are state live: the walker's folders less its view ones, the content classes (a
## staff changed in play is one of them), and the few of `core/sim/` an area holds.
const SCRIPT_FOLDERS: Array[String] = StateWalk.FOLDERS + ["res://core/base/"]
const SCRIPT_FILES: Array[String] = [
	"res://core/sim/run_meta.gd",
	"res://core/sim/run_unlocks.gd",
	"res://core/sim/session_rules.gd",
	"res://core/sim/sim.gd",
]
const CONTENT_FOLDERS: Array[String] = ["res://art/", "res://content/", "res://core/", "res://gameplay/"]
const CONTENT_TYPES: PackedStringArray = ["gdshader", "png", "tres", "tscn"]
## The JSON that is content too: a room's shape (`RoomBase.ground_shape`).
const SHAPE_FILE: String = ".shape.json"
## Left out of the players' builds (export_presets.cfg), so never numbered.
const TEST_FILE: String = "test_"

static var _paths: Array[PackedStringArray] = []
static var _numbers: Array[Dictionary] = []
static var _stamp: int = 0
## The listing under way on another thread (`list_beside`), or null, and its task.
static var _listing: Listing = null
static var _task: int = -1


## The lists being made, apart from everything else: another thread may make them.
class Listing:
	extends RefCounted
	var paths: Array[PackedStringArray] = []
	var numbers: Array[Dictionary] = []
	var stamp: int = 0

	func make() -> void:
		var scripts := PackedStringArray(SCRIPT_FILES)
		for folder in SCRIPT_FOLDERS:
			GameFiles._collect(folder, PackedStringArray(["gd"]), StateWalk.VIEW_FOLDERS, scripts)
		var content := PackedStringArray()
		for folder in CONTENT_FOLDERS:
			GameFiles._collect(folder, CONTENT_TYPES, [], content)
		for found: PackedStringArray in [scripts, content]:
			found.sort()
			var places: Dictionary[String, int] = {}
			for i in found.size():
				places[found[i]] = i
			paths.append(found)
			numbers.append(places)
		stamp = "\n".join(paths[SCRIPTS] + paths[CONTENT]).md5_text().left(15).hex_to_int()


## How many files of `kind` there are.
static func count(kind: int) -> int:
	_list()
	return _paths[kind].size()


## The number of the file at `path`, or -1 for one that is not listed.
static func number_of(kind: int, path: String) -> int:
	_list()
	return int(_numbers[kind].get(path, -1))


## The path of file `number`, or "" for a number outside the list.
static func path_of(kind: int, number: int) -> String:
	_list()
	return _paths[kind][number] if number >= 0 and number < _paths[kind].size() else ""


## File `number` loaded, or null for a number outside the list.
static func load_at(kind: int, number: int) -> Resource:
	var path: String = path_of(kind, number)
	return ResourceLoader.load(path) if path != "" else null


## Both lists as one number, to compare with another machine's.
static func stamp() -> int:
	_list()
	return _stamp


## Has the lists made on another thread (some 50 ms of work), so whoever asks first need not wait for them. True once
## they are there; call it again until then.
static func list_beside() -> bool:
	if not _paths.is_empty():
		return true
	if _listing == null:
		_listing = Listing.new()
		_task = WorkerThreadPool.add_task(_listing.make)
	if not WorkerThreadPool.is_task_completed(_task):
		return false
	_list()
	return true


static func _list() -> void:
	if not _paths.is_empty():
		return
	if _listing == null:
		_listing = Listing.new()
		_listing.make()
	else:
		WorkerThreadPool.wait_for_task_completion(_task)
	_paths = _listing.paths
	_numbers = _listing.numbers
	_stamp = _listing.stamp
	_listing = null


## Every file below `folder` with one of `extensions`, but below one of `skipped`, into `found`.
static func _collect(folder: String, extensions: PackedStringArray, skipped: Array[String], found: PackedStringArray) -> void:
	if skipped.has(folder):
		return
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		return
	var seen: Dictionary[String, bool] = {}
	for entry: String in dir.get_files():
		# An export renames what it packs: a script `.gdc` (with a `.remap`), an imported picture `.import`.
		var name: String = entry.trim_suffix(".remap").trim_suffix(".import")
		if name.get_extension() == "gdc":
			name = name.get_basename() + ".gd"
		if (extensions.has(name.get_extension()) or (extensions == CONTENT_TYPES and name.ends_with(SHAPE_FILE))) and not name.begins_with(TEST_FILE) and not name.begins_with("."):
			seen[folder + name] = true
	for path: String in seen:
		found.append(path)
	for sub: String in dir.get_directories():
		if not sub.begins_with("."):
			_collect(folder + sub + "/", extensions, skipped, found)
