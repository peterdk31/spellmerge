class_name NetLog
extends RefCounted
## A session's counters kept as a file (netcode spike S4, docs/milestones/netcode-spike.md; what S5
## reads): `user://net/host.log` or `user://net/client.log`, a line of JSON per row, written fresh
## by each session of that side. The two paths are written out here; nothing of a path comes from
## its holder or the wire.

## The most lines of a parted state that are written.
const MOST_LINES: int = 200000

var _file: FileAccess = null


## Start this side's log afresh. False when it cannot be written: rows are then dropped.
func open(hosting: bool) -> bool:
	close()
	if DirAccess.make_dir_recursive_absolute("user://net") != OK:
		return false
	# What an earlier session's parting left would be taken for this one's.
	if hosting and FileAccess.file_exists("user://net/parted_host.txt"):
		DirAccess.remove_absolute("user://net/parted_host.txt")
	elif not hosting and FileAccess.file_exists("user://net/parted_client.txt"):
		DirAccess.remove_absolute("user://net/parted_client.txt")
	if hosting:
		_file = FileAccess.open("user://net/host.log", FileAccess.WRITE)
	else:
		_file = FileAccess.open("user://net/client.log", FileAccess.WRITE)
	return _file != null


func row(values: Dictionary) -> void:
	if _file != null:
		_file.store_line(JSON.stringify(values))
		_file.flush()


## The areas `named` as they stand after tick `tick`, a value a line, for the two sides' files to be compared (all of
## them: a check names only the areas it came to since they parted): `user://net/parted_host.txt` and
## `parted_client.txt`, the last parting's.
static func leaves(hosting: bool, tick: int, named: Dictionary) -> void:
	var out: FileAccess = null
	if hosting:
		out = FileAccess.open("user://net/parted_host.txt", FileAccess.WRITE)
	else:
		out = FileAccess.open("user://net/parted_client.txt", FileAccess.WRITE)
	if out == null:
		return
	var lines: PackedStringArray = ["tick %d" % tick]
	SimHash.areas(named, StateWalk.new(), func(area: String, path: String, value: Variant) -> void:
		if lines.size() < MOST_LINES:
			lines.append(("%s | %s = %s" % [area, path, var_to_str(value)]).replace("\n", " ")))
	out.store_string("\n".join(lines) + "\n")
	out.close()


func close() -> void:
	if _file != null:
		_file.close()
		_file = null
