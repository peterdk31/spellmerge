extends RefCounted
## What the guards of the views' reads share (perf plan change 4, T4-10: docs/milestones/perf-plan.md;
## tests/core/test_view_reads_actors.gd, test_view_reads_bodies.gd, test_view_reads_spells.gd and
## test_view_reads_sim.gd): which scripts are the frame's, their lines, a script's own members by
## name, and the report of the counts against the budgets. What a guard looks for in a line is its
## own.
##
## The frame's code is every script of the view's folders (VIEWS), the looks in the simulation's
## folders (a script that says `VIEW_ONLY` or extends `ActorLook`, under LOOK_FOLDERS) and the
## frame's functions of the simulation's scripts (FRAME_FUNCTIONS).

const VIEWS: Array[String] = ["res://gameplay/feel", "res://hud", "res://core/audio"]
## Where the looks outside the view's folders are.
const LOOK_FOLDERS: Array[String] = ["res://gameplay", "res://core", "res://content"]
## The frame's functions in the simulation's scripts: the Tick's drawn frame, the bodies' looks
## pass, and the functions of a script's `VIEW` list (the shots' drawing, Flow's cameras).
const FRAME_FUNCTIONS: Dictionary[String, Array] = {
	"res://core/sim/tick.gd": ["_process"],
	"res://gameplay/actor/actor.gd": ["step_all_looks", "looks_due", "gd_looks_due", "step_looks_due", "_on_screen"],
	"res://core/projectiles/projectile_draw.gd": ["update_draw", "take_log", "_lay_end", "_give_off_sparks", "_give_off_spark"],
	"res://core/projectiles/projectile_manager.gd": ["_process", "update_draw", "_give_off_sparks", "_give_off_spark"],
	"res://gameplay/flow/flow.gd": ["_add_camera", "_add_camera_over", "_make_current", "_make_current_later"],
}


## The frame's scripts, each with the functions read in it (none: every function). A path that
## begins with one of `exempt` is left out (a guard's own view scripts, which read what they copy).
static func frame_scripts(exempt: Array[String] = []) -> Dictionary[String, Array]:
	var out: Dictionary[String, Array] = {}
	for folder in VIEWS:
		for path in scripts(folder):
			out[path] = []
	for folder in LOOK_FOLDERS:
		for path in scripts(folder):
			if out.has(path) or FRAME_FUNCTIONS.has(path):
				continue
			var text: String = FileAccess.get_file_as_string(path)
			if text.contains("const VIEW_ONLY: bool = true") or text.contains("\nextends ActorLook"):
				out[path] = []
	for path: String in FRAME_FUNCTIONS:
		out[path] = FRAME_FUNCTIONS[path]
	for path: String in out.keys():
		for prefix in exempt:
			if path.begins_with(prefix):
				out.erase(path)
	return out


## Every script under `folder`.
static func scripts(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(folder)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(scripts(folder.path_join(sub)))
	for file in dir.get_files():
		if file.ends_with(".gd"):
			out.append(folder.path_join(file))
	return out


## The functions and members of the script at `path` (but `skip` and its `_init`), by name.
static func api_of(path: String, skip: Array[String] = []) -> PackedStringArray:
	var names := PackedStringArray()
	var member := RegEx.create_from_string("^(?:static )?(?:func|var) ([a-z_0-9]+)")
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var hit: RegExMatch = member.search(line)
		if hit != null and not skip.has(hit.get_string(1)) and not hit.get_string(1).begins_with("_init"):
			names.append(hit.get_string(1))
	return names


## The lines of `path` a guard reads: those of its functions `only` (or of every function with
## none) that are no comment, each as [its number from 1, its function, its text].
static func lines_of(path: String, only: Array) -> Array[Array]:
	var out: Array[Array] = []
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	var func_start := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	var function: String = ""
	for at in lines.size():
		var line: String = lines[at]
		var start: RegExMatch = func_start.search(line)
		if start != null:
			function = start.get_string(1)
		if line.strip_edges().begins_with("#"):
			continue
		if function.is_empty() or (not only.is_empty() and not only.has(function)):
			continue
		out.append([at + 1, function, line])
	return out


## Count `here` reads at line `at` of `path` (in `function`) into `counts` and `found`.
static func note(path: String, at: int, function: String, here: int, counts: Dictionary[String, int], found: Dictionary[String, PackedStringArray]) -> void:
	if here <= 0:
		return
	counts[path] = int(counts.get(path, 0)) + here
	var list: PackedStringArray = found.get(path, PackedStringArray())
	list.append("%s:%d (%s)" % [path.get_file(), at, function])
	found[path] = list


## Hold `counts` to `budgets` by file, failing `suite` over one (with `fix`, the way to read
## instead), under one (naming the new budget) and for a budget of a file with nothing left.
## `reads` says what is counted ("asks the actor table itself"); `table` names the budgets.
## Returns how many are left.
static func report(suite: Object, counts: Dictionary[String, int], found: Dictionary[String, PackedStringArray], budgets: Dictionary, reads: String, fix: String, table: String = "BUDGETS") -> int:
	var left: int = 0
	for path: String in counts:
		left += counts[path]
		var where: String = "; ".join(found[path])
		suite.call(&"check", budgets.has(path), "%s %s %d times with no budget: %s: %s" % [path, reads, counts[path], fix, where])
		if budgets.has(path):
			var most: int = budgets[path]
			suite.call(&"check", counts[path] <= most, "%s %s %d times, over its budget of %d: %s (%s)" % [path, reads, counts[path], most, fix, where])
			suite.call(&"check", counts[path] >= most, "%s %s %d times, under its budget of %d: lower %s[\"%s\"]" % [path, reads, counts[path], most, table, path])
	for path: String in budgets:
		if not counts.has(path):
			suite.call(&"check", false, "%s %s no more: take it out of %s" % [path, reads, table])
	return left
