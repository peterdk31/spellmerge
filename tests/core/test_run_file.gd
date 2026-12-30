extends "res://tests/support/suite.gd"
## `RunFile` (run saves RS1, core/save/README.md): a slot's saved run is written whole or not at all, a cut
## or damaged file is refused with a reason, and it goes with its slot.

const PREFIX: String = "user://test_run_file_"

var slots: SaveSlots


func before_each() -> void:
	slots = SaveSlots.new(PREFIX)
	_clean()


func after_each() -> void:
	_clean()


func _clean() -> void:
	for slot in SaveSlots.COUNT:
		slots.delete(slot)


func _bytes(of: int, size: int = 300) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size)
	out.fill(of)
	return out


func _put(path: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func test_a_run_is_written_read_and_replaced() -> void:
	var file: RunFile = slots.run_of(0)
	check(not file.exists() and file.read().is_empty() and file.problem == "", "none at first, and nothing wrong")
	check(file.write(_bytes(1)), "written")
	check_equal(slots.run_of(0).read(), _bytes(1), "read back")
	check(file.write(_bytes(2, 50)), "written again")
	check_equal(file.read(), _bytes(2, 50), "the new one in its place")
	check(not FileAccess.file_exists(file.path + RunFile.NEW), "and nothing beside it")
	check(not slots.run_of(1).exists(), "the other slots have none")
	check(not file.write(PackedByteArray()) and not file.write(_bytes(0, RunFile.MAX_BYTES + 1)), "nothing, or too much, is not written")
	check_equal(file.read(), _bytes(2, 50), "and the old one stays")
	check(file.delete() and not file.exists(), "taken away")


## A stop at each moment of a write: before the new file has its name the old one is read, whatever the
## new one holds; and a new one alone and whole (Windows, between the two) is the run.
func test_a_stop_in_a_write_leaves_a_whole_run() -> void:
	var file: RunFile = slots.run_of(0)
	file.write(_bytes(2))
	var after: PackedByteArray = FileAccess.get_file_as_bytes(file.path)
	file.write(_bytes(1))
	for cut: int in [0, 3, RunFile.HEAD - 1, RunFile.HEAD, after.size() - 1, after.size()]:
		_put(file.path + RunFile.NEW, after.slice(0, cut))
		check_equal(file.read(), _bytes(1), "%d bytes of the new one written: the old one is read" % cut)
	DirAccess.remove_absolute(file.path)
	check(file.exists(), "the new one alone is a saved run")
	check_equal(file.read(), _bytes(2), "and is read")
	check(file.write(_bytes(3)), "the next write takes its place")
	check_equal(file.read(), _bytes(3), "as ever")


## The new one alone, and a write that cannot be made: the only saved run is not written over.
func test_a_new_one_alone_is_named_before_the_next_write() -> void:
	var file: RunFile = slots.run_of(0)
	file.write(_bytes(2))
	DirAccess.rename_absolute(file.path, file.path + RunFile.NEW)
	check(file.write(_bytes(3)), "written")
	check_equal(file.read(), _bytes(3), "the next one")
	# A folder in the new one's place: nothing can be written there.
	DirAccess.make_dir_absolute(file.path + RunFile.NEW)
	check(not file.write(_bytes(4)), "not written, and said so")
	check_equal(file.read(), _bytes(3), "the one before stays")
	DirAccess.remove_absolute(file.path + RunFile.NEW)


## A full disk: Linux's `/dev/full` takes every byte and fails as the file closes.
func test_a_write_cut_by_a_full_disk_keeps_the_old_one() -> void:
	if not FileAccess.file_exists("/dev/full"):
		return
	var file: RunFile = slots.run_of(0)
	file.write(_bytes(2))
	var folder: DirAccess = DirAccess.open("user://")
	check_equal(folder.create_link("/dev/full", ProjectSettings.globalize_path(file.path + RunFile.NEW)), OK, "the new one goes nowhere")
	check(not file.write(_bytes(4)), "not written, and said so")
	check_equal(file.read(), _bytes(2), "the one before stays")


func test_a_file_that_is_not_whole_is_refused() -> void:
	var file: RunFile = slots.run_of(0)
	file.write(_bytes(1))
	var whole: PackedByteArray = FileAccess.get_file_as_bytes(file.path)
	var bad: Array[PackedByteArray] = [PackedByteArray(), whole.slice(0, 20), whole.slice(0, whole.size() - 1), whole + PackedByteArray([1])]
	# One byte changed: the magic, the format, the count, the sum, the run.
	for at: int in [0, 4, 5, 8, 9, RunFile.HEAD, whole.size() - 1]:
		var changed: PackedByteArray = whole.duplicate()
		changed[at] ^= 0x80
		bad.append(changed)
	for bytes: PackedByteArray in bad:
		_put(file.path, bytes)
		check(file.read().is_empty() and file.problem != "", "%d bytes refused: %s" % [bytes.size(), file.problem])


func test_it_goes_with_its_slot() -> void:
	slots.create(0)
	slots.run_of(0).write(_bytes(1))
	slots.create(0)
	check(not slots.run_of(0).exists(), "a new game has none")
	slots.run_of(0).write(_bytes(1))
	check(slots.delete(0) and not slots.run_of(0).exists(), "a deleted slot has none")
	check(slots.run_of(SaveSlots.NONE) == null, "no slot, no file")


func test_only_under_user() -> void:
	for path: String in ["res://a.run", "/tmp/a.run", "user://../a.run"]:
		var file := RunFile.new(path)
		check(not file.write(_bytes(1)) and not file.exists() and file.read().is_empty() and not file.delete(), "%s keeps nothing" % path)
