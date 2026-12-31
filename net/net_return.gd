class_name NetReturn
extends RefCounted
## A friend's machine finds its way back to the host's game (docs/milestones/online-runs.md, step 5): it keeps the last
## code the host told it and its own number, in `user://` too, so a game that crashed or a tab that was closed can still
## come back from the main menu ("Join again"). After a lost link it tries by itself every TRY_STEPS, as long as a code
## can work.
##
## The file is this machine's own, and read as strictly as the wire: four lines, the version, the code, the number, when.

const VERSION: String = "1"
## The room server closes a room after this long, in seconds: a code is no use after that.
const GOOD_S: int = 15 * 60
## Physics steps between two tries.
const TRY_STEPS: int = 3 * 60
## A host that turned it away this many times in a row does not want it back.
const TRIES: int = 5

## The last code told ("": none), this machine's number (0: none), and when the code came (unix seconds).
var code: String = ""
var key: int = 0
var heard_at: int = 0
## Whether the link was lost and it tries to come back.
var is_on: bool = false
## The clock in unix seconds (a test's own).
var clock: Callable = Callable()
## Whether the file is written and read (a test's own say).
var keeps_file: bool = true
var _wait: int = 0
var _turned_away: int = 0


## The host said how to come back.
func heard(told_code: String, told_key: int) -> void:
	code = told_code
	key = told_key
	heard_at = _now()
	if not keeps_file:
		return
	var out: FileAccess = FileAccess.open("user://online_back.txt", FileAccess.WRITE)
	if out != null:
		out.store_string("%s\n%s\n%d\n%d\n" % [VERSION, code, key, heard_at])


## Read what the last game left; nothing is taken of a file out of form or too old.
func remember() -> void:
	if not keeps_file or not FileAccess.file_exists("user://online_back.txt"):
		return
	var saved: FileAccess = FileAccess.open("user://online_back.txt", FileAccess.READ)
	if saved == null or saved.get_length() > 256:
		return
	var lines: PackedStringArray = saved.get_as_text().split("\n")
	if lines.size() != 5 or lines[0] != VERSION or not NetSignal.is_room_code(lines[1]) or not lines[2].is_valid_int() or not lines[3].is_valid_int():
		return
	code = lines[1]
	key = lines[2].to_int()
	heard_at = lines[3].to_int()


## Whether the code may still work.
func is_possible() -> bool:
	return code != "" and _now() - heard_at >= 0 and _now() - heard_at < GOOD_S


## Nothing to come back to: it left by choice, or the host did.
func forget() -> void:
	code = ""
	key = 0
	is_on = false
	if keeps_file and FileAccess.file_exists("user://online_back.txt"):
		DirAccess.remove_absolute("user://online_back.txt")


## The link was lost: the first try is at the next step.
func start() -> void:
	is_on = true
	_wait = 0
	_turned_away = 0


## A try failed, for `why` (a name of `OnlineWhy`). True when there will be another, in a while.
func failed(why: StringName) -> bool:
	_wait = TRY_STEPS
	_turned_away = _turned_away + 1 if why == OnlineWhy.TURNED_AWAY else 0
	return is_possible() and _turned_away < TRIES and why != OnlineWhy.NO_ROOM and why != OnlineWhy.ROOM_CLOSED


## A physics step between two tries: true when it is time for one.
func step() -> bool:
	_wait -= 1
	return _wait < 0


func _now() -> int:
	return int(clock.call()) if clock.is_valid() else int(Time.get_unix_time_from_system())
