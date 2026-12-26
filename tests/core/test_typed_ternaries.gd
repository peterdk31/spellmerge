extends "res://tests/support/suite.gd"
## A cast at the end of a ternary casts the whole ternary: `a if ok else [] as Array[X]` is
## `(a if ok else []) as Array[X]`, which leaves the empty list untyped. Put into a typed variable it
## stops the function with a script error, and only on the branch that is seldom played (the Equipment
## panel's drawing with an empty hand, 2026-12-26). Written `else ([] as Array[X])` it is typed. No
## script of the game or its tests may have the first form.

const FOLDERS: Array[String] = ["res://core", "res://gameplay", "res://hud", "res://net", "res://content", "res://bench", "res://tools", "res://tests"]
## This file, whose examples have the form.
const SELF: String = "res://tests/core/test_typed_ternaries.gd"
const CASTS: Array[String] = [" as Array[", " as Dictionary["]
const OPEN: String = "([{"
const CLOSE: String = ")]}"


func test_no_ternary_ends_in_a_bare_cast_to_a_typed_list() -> void:
	var paths: Array[String] = []
	for folder in FOLDERS:
		_scripts_in(folder, paths)
	check(paths.size() > 500, "the game's scripts are found (%d)" % paths.size())
	var wrong: Array[String] = []
	for path in paths:
		if path == SELF:
			continue
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for at in lines.size():
			if is_bare(lines[at]):
				wrong.append("%s:%d" % [path, at + 1])
	check_equal(wrong, [] as Array[String], "write `else ([] as Array[X])`: a bare cast casts the whole ternary and leaves the list untyped")


func test_the_scan_tells_the_two_forms_apart() -> void:
	for bare: String in ["var a: Array[int] = b() if c else [] as Array[int]", "return (b if c else {} as Dictionary[int, int])", "return b if c else [f(1), 2] as Array[int]"]:
		check(is_bare(bare), "bare: %s" % bare)
	for fine: String in ["var a: Array[int] = b() if c else ([] as Array[int])", "return [] as Array[int] if c else b()", "f(b if c else 1, [] as Array[int])", "## a if ok else [] as Array[int]"]:
		check(not is_bare(fine), "not bare: %s" % fine)


## Whether a ternary's `else` in `line` is followed by a cast to a typed list in no brackets of its own.
static func is_bare(line: String) -> bool:
	if line.strip_edges().begins_with("#"):
		return false
	var from: int = line.find(" else ")
	while from >= 0:
		var depth: int = 0
		for at in range(from + 6, line.length()):
			var letter: String = line[at]
			if depth == 0:
				if letter == ",":
					break
				for cast in CASTS:
					if line.substr(at, cast.length()) == cast:
						return true
			if OPEN.contains(letter):
				depth += 1
			elif CLOSE.contains(letter):
				depth -= 1
				if depth < 0:
					break
		from = line.find(" else ", from + 6)
	return false


func _scripts_in(folder: String, into: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			into.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		_scripts_in(folder.path_join(inner), into)
