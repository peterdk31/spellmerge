class_name NetReturn
extends RefCounted
## A friend's machine finds its way back to the host's game (docs/milestones/online-runs.md, step 5): it keeps the last
## code the host told it and its own number, in `user://` too, so a game that crashed or a tab that was closed can still
## come back from the main menu ("Join again"). After a lost link it tries by itself every TRY_STEPS, as long as a code
## can work.
##
## **The number is never sent** (`proof`): the machine says only what the number and the code it comes in by make
## together. The host that gave the number knows it again by that; another host learns nothing it could use, not even
## that it is the same machine as before.
##
## The file is this machine's own, and read as strictly as the wire: four lines, the version, the code, the number, when.

const VERSION: String = "1"
## The room server closes a room after this long, in seconds: a code is no use after that.
const GOOD_S: int = 15 * 60
## Physics steps between two tries.
const TRY_STEPS: int = 3 * 60
## The file is written at most this often, in seconds: a host may tell new codes as fast as it likes.
const WRITE_EVERY_S: int = 5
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
## Whether the file is behind, and when it was written (unix seconds).
var _unsaved: bool = false
var _saved_at: int = 0
var _wait: int = 0
var _turned_away: int = 0


## The host said how to come back.
func heard(told_code: String, told_key: int) -> void:
	code = told_code
	key = told_key
	heard_at = _now()
	_unsaved = true
	write_down()


## The file is written, if it is behind or gone (another game on this computer has the same) and was not looked at just now.
func write_down() -> void:
	if key == 0 or not keeps_file or absi(_now() - _saved_at) < WRITE_EVERY_S:
		return
	_saved_at = _now()
	if not _unsaved and FileAccess.file_exists("user://online_back.txt"):
		return
	_unsaved = false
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
	if not is_possible():
		forget()


## Whether the code may still work.
func is_possible() -> bool:
	return code != "" and _now() - heard_at >= 0 and _now() - heard_at < GOOD_S


## What this machine says of itself as it comes in by `room_code` (0: nothing, it was nowhere).
func proof_for(room_code: String) -> int:
	return proof(key, room_code) if key != 0 and room_code != "" and is_possible() else 0


## What machine number `its_key` says of itself as it comes in by `room_code`: never 0.
static func proof(its_key: int, room_code: String) -> int:
	var secret := PackedByteArray()
	secret.resize(8)
	secret.encode_s64(0, its_key)
	var made: int = Crypto.new().hmac_digest(HashingContext.HASH_SHA256, secret, room_code.to_utf8_buffer()).decode_s64(0)
	return made if made != 0 else 1


## Nothing to come back to: it left by choice, or the host did.
func forget() -> void:
	code = ""
	key = 0
	is_on = false
	_unsaved = false
	_saved_at = 0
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
