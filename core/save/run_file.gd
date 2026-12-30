class_name RunFile
extends RefCounted
## The file of one slot's saved run (run saves RS1, docs/milestones/run-saves.md): bytes it does not
## read into (a `RunCheckpoint`'s), kept whole. Its path is made by `SaveSlots` (`run_of`), under
## `user://` only.
##
## **Whole or the old one:** `write` writes a file beside it (NEW) and then gives it the name, so a stop
## at any moment leaves the save before or this one. The bytes stand behind a head that says how many
## they are and their SHA-256, so a cut or damaged file is known (`read` refuses it). Where the system
## takes the old file away before the new one has its name (Windows), a stop between the two leaves the
## new one alone, whole: `read` takes it.
##
## Never in a tick's step: the view writes it, after the steps (core/save/README.md).

const MAGIC: PackedByteArray = [0x53, 0x4d, 0x52, 0x4e]
const FORMAT: int = 1
## Magic, format (a byte), the bytes' count (32 bits) and their SHA-256.
const HEAD: int = 4 + 1 + 4 + 32
const MAX_BYTES: int = 1024 * 1024
## What the file being written is called, after the path.
const NEW: String = ".new"

## Where it lives (empty: nowhere, a path elsewhere was refused).
var path: String = ""
## True when the last file read was written by a later version of the game, in a format of its own.
var is_newer: bool = false
## What was wrong with the last file read ("" for nothing, a file that is not there among it).
var problem: String = ""


func _init(at: String) -> void:
	if at.begins_with("user://") and not at.contains(".."):
		path = at
	elif at != "":
		push_warning("RunFile: '%s' is not under user://; no run is kept." % at)


func exists() -> bool:
	return path != "" and (FileAccess.file_exists(path) or FileAccess.file_exists(path + NEW))


## Keep `bytes` in place of what is there. False when they could not be written: the old ones stay.
func write(bytes: PackedByteArray) -> bool:
	if path == "" or bytes.is_empty() or bytes.size() > MAX_BYTES:
		return false
	# A new one alone is the saved run (a stop on Windows): given its name before it is written over.
	if not FileAccess.file_exists(path) and not _read_at(path + NEW).is_empty():
		if DirAccess.rename_absolute(path + NEW, path) != OK:
			return false
	var file: FileAccess = FileAccess.open(path + NEW, FileAccess.WRITE)
	if file == null:
		return false
	var head: PackedByteArray = MAGIC.duplicate()
	head.append(FORMAT)
	head.resize(9)
	head.encode_u32(5, bytes.size())
	head.append_array(_sum(bytes))
	file.store_buffer(head)
	file.store_buffer(bytes)
	file.close()
	# Read back: a full disk is only met as the file closes, and closing tells nothing.
	if _read_at(path + NEW) != bytes:
		DirAccess.remove_absolute(path + NEW)
		return false
	return DirAccess.rename_absolute(path + NEW, path) == OK


## The bytes kept, or none (`problem` says why, when there is a file).
func read() -> PackedByteArray:
	problem = ""
	is_newer = false
	if not exists():
		return PackedByteArray()
	if FileAccess.file_exists(path):
		var bytes: PackedByteArray = _read_at(path)
		if not bytes.is_empty() or not FileAccess.file_exists(path + NEW):
			return bytes
	problem = ""
	return _read_at(path + NEW)


## Take the saved run away. True when there is none now.
func delete() -> bool:
	if path == "":
		return false
	# The new one first, or a stop between the two would leave it as the saved run.
	for at: String in [path + NEW, path]:
		if FileAccess.file_exists(at) and DirAccess.remove_absolute(at) != OK:
			return false
	return true


func _read_at(at: String) -> PackedByteArray:
	if not FileAccess.file_exists(at):
		return _refuse("no file")
	var file: FileAccess = FileAccess.open(at, FileAccess.READ)
	if file == null:
		return _refuse("it cannot be opened")
	var length: int = file.get_length()
	# Whose it is first: a later format may be longer, or shorter, than this one knows.
	var all: PackedByteArray = file.get_buffer(mini(length, HEAD + MAX_BYTES))
	if all.size() <= MAGIC.size() or all.slice(0, MAGIC.size()) != MAGIC:
		return _refuse("no saved run")
	if all[4] != FORMAT:
		is_newer = all[4] > FORMAT
		return _refuse("a file of format %d" % all[4])
	if length < HEAD or all.size() != length:
		return _refuse("a file of %d bytes" % length)
	var bytes: PackedByteArray = all.slice(HEAD)
	if bytes.is_empty() or all.decode_u32(5) != bytes.size():
		return _refuse("a file cut short")
	if all.slice(9, HEAD) != _sum(bytes):
		return _refuse("a damaged file")
	return bytes


func _refuse(why: String) -> PackedByteArray:
	problem = why
	return PackedByteArray()


static func _sum(bytes: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(bytes)
	return hashing.finish()
