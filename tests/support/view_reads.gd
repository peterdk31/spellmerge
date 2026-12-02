extends RefCounted
## What the guards of the views' reads share (perf plan change 4, T4-10: docs/milestones/perf-plan.md;
## tests/core/test_view_reads_actors.gd, test_view_reads_bodies.gd, test_view_reads_spells.gd and
## test_view_reads_sim.gd): which scripts are the frame's, their lines, a script's own members by
## name, and the rule itself. What a guard looks for in a line is its own.
##
## The frame's code is every script of the view's folders (VIEWS), the looks in the simulation's
## folders (a script that says `VIEW_ONLY` or extends `ActorLook`, under LOOK_FOLDERS) and the
## frame's functions of the simulation's scripts (FRAME_FUNCTIONS).
##
## **The rule** (T4-10g): the frame asks the views. A direct read of the simulation in the frame's
## code is an error, with its file, its line and the view to ask, unless it is one of a guard's
## NAMED ALLOWANCES: a category (CATEGORIES: what it is and why it may stay), a file, a function
## and an exact count. More reads than allowed fail, fewer fail naming the new count, and so does
## an allowance with nothing left. A read no allowance names is a plain frame read: there are none.
## A moment's function must be one a view hears with (`ViewLater.hear_at`) or a helper only moments
## call (MOMENT_HELPERS), which `moment_problems` checks in the code.
##
## What no scan sees (each guard's header says its own gaps too): a member named through
## `call_deferred`, `callv` or a `Callable` made by name, and a moments' helper called through a
## `Callable`.

## The allowances' categories, each with what it is and why it may stay.
const MOMENT: String = "moment"
const SETUP: String = "set-up"
const PLACES: String = "places"
const OTHER: String = "other"
const CATEGORIES: Dictionary[String, String] = {
	MOMENT: "a read inside an event the frame hears at the tick's end (`ViewLater.hear_at`'s moment): made in the tick's steps as the event is sent, so of the simulation as it is then, and handed on as values",
	SETUP: "a read as a look or a view is set up, once, with no value kept reading (a signal's hook heard through `ViewLater`, a body's fixed numbers, a room's walls as its places are laid)",
	PLACES: "the room grid's places: fixed content, laid only when no frame draws (perf plan, \"For T4-11\": the biome's laying is a hand-over point)",
	OTHER: "what could not be moved, each with its reason (the perf plan's T4-10g lists them)",
}
## The function a line outside every function is read under (a member's initializer).
const MEMBERS: String = "(members)"
## An allowance for every function of its file (the places: the category is what is asked, PLACES
## of tests/core/test_view_reads_sim.gd, wherever it is asked).
const ANY: String = "*"
## The helpers only moments call, by the script that has them: a read in one is a moment's.
const MOMENT_HELPERS: Dictionary[String, Array] = {
	"res://gameplay/feel/feel_cues.gd": ["_cue_tag", "_body_of", "_place_of", "anchor_of", "body_moment"],
	"res://gameplay/feel/feel_casts.gd": ["_moves_along", "_staff_of_tag"],
	"res://gameplay/feel/feel_hits.gd": ["_told"],
	"res://gameplay/actor/damage_numbers.gd": ["start_position"],
}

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


## The lines of `path` a guard reads: those of its functions `only` (or of every function, and its
## members' own lines under MEMBERS, with none) that are no comment, each as [its number from 1,
## its function, its text].
static func lines_of(path: String, only: Array) -> Array[Array]:
	return lines_of_text(FileAccess.get_file_as_string(path), only)


## `lines_of` of the script `text`.
static func lines_of_text(text: String, only: Array) -> Array[Array]:
	var out: Array[Array] = []
	var lines: PackedStringArray = text.split("\n")
	var func_start := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	var function: String = ""
	for at in lines.size():
		var line: String = lines[at]
		var start: RegExMatch = func_start.search(line)
		if start != null:
			function = start.get_string(1)
		if line.strip_edges().begins_with("#"):
			continue
		if function.is_empty():
			# A member's own line (`var x = spells.y()`): read as the script is made, for a script
			# read whole.
			if only.is_empty() and not line.strip_edges().is_empty():
				out.append([at + 1, MEMBERS, line])
			continue
		if not only.is_empty() and not only.has(function):
			continue
		out.append([at + 1, function, line])
	return out


## The member a `call(` or `get(` names, whose opening bracket is at `from` in `line`: its name
## when it is written there (`call("aim"`, `get(&"aim")`), "?" for a name the scan cannot read (a
## constant, a variable), "" when no bracket opens there.
static func named_at(line: String, from: int) -> String:
	if line.substr(from, 1) != "(":
		return ""
	var rest: String = line.substr(from + 1).strip_edges(true, false)
	var hit: RegExMatch = RegEx.create_from_string("^&?\"([A-Za-z_0-9]+)\"").search(rest)
	return hit.get_string(1) if hit != null else "?"


## A read found: `what` is asked at line `at` of `path`, in `function`.
static func read(path: String, at: int, function: String, what: String) -> Array:
	return [path, at, function, what]


## The rule (see the class doc): what is wrong with `reads` (each a `read`) against `allowed`, by
## category, file and function (ANY: every function of the file), one line a problem; none when
## every read is a named allowance and every allowance is used in full. `asks` says what is read
## ("asks the actor table itself"), `fix` the view to ask, `table` names the allowances.
static func problems(reads: Array[Array], allowed: Dictionary, asks: String, fix: String, table: String = "ALLOWED") -> PackedStringArray:
	var out := PackedStringArray()
	var used: Dictionary[String, int] = {}
	var where: Dictionary[String, PackedStringArray] = {}
	for found: Array in reads:
		var path: String = found[0]
		var function: String = found[2]
		var key: String = _key_of(allowed, path, function)
		if key.is_empty():
			out.append("%s:%d (%s) %s (%s): a plain frame read of the simulation: %s" % [path, found[1], function, asks, found[3], fix])
			continue
		used[key] = int(used.get(key, 0)) + 1
		var lines: PackedStringArray = where.get(key, PackedStringArray())
		lines.append("%s:%d" % [path.get_file(), found[1]])
		where[key] = lines
	for category: String in allowed:
		if not CATEGORIES.has(category):
			out.append("%s names a category `%s` that is none of ViewReads.CATEGORIES" % [table, category])
		var files: Dictionary = allowed[category]
		for path: String in files:
			var functions: Dictionary = files[path]
			for function: String in functions:
				var key: String = "%s|%s|%s" % [category, path, function]
				var most: int = functions[function]
				var count: int = used.get(key, 0)
				var name: String = "%s[%s][\"%s\"][\"%s\"]" % [table, category, path, function]
				if count > most:
					out.append("%s (%s) %s %d times, over the %d its allowance names (%s): %s (%s)" % [path, function, asks, count, most, category, fix, "; ".join(where[key])])
				elif count == 0:
					out.append("%s (%s) %s no more: take %s out" % [path, function, asks, name])
				elif count < most:
					out.append("%s (%s) %s %d times, under its allowance of %d: lower %s" % [path, function, asks, count, most, name])
	return out


## How many of `reads` each category of `allowed` takes, by file ("plain" for a read no allowance
## names): the table a guard prints.
static func tally(reads: Array[Array], allowed: Dictionary) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	for found: Array in reads:
		var key: String = _key_of(allowed, found[0] as String, found[2] as String)
		var category: String = key.get_slice("|", 0) if not key.is_empty() else "plain"
		if not out.has(category):
			out[category] = {} as Dictionary[String, int]
		out[category][found[0]] = int(out[category].get(found[0], 0)) + 1
	return out


## `tally` as lines, a category each ("moment 5: feel_cues.gd 3, feel_hits.gd 2").
static func table_of(reads: Array[Array], allowed: Dictionary) -> String:
	var counted: Dictionary[String, Dictionary] = tally(reads, allowed)
	var lines := PackedStringArray()
	for category: String in [MOMENT, SETUP, PLACES, OTHER, "plain"]:
		var files: Dictionary = counted.get(category, {})
		var total: int = 0
		var parts := PackedStringArray()
		var paths: Array = files.keys()
		paths.sort()
		for path: String in paths:
			total += files[path] as int
			parts.append("%s %d" % [path.get_file(), files[path]])
		if total > 0 or category == "plain":
			lines.append("%s %d%s" % [category, total, (": " + ", ".join(parts)) if total > 0 else ""])
	return "; ".join(lines)


## Hold `reads` to `allowed` for `suite` (`problems`, each a failure) and print the table under
## `title`.
static func hold(suite: Object, reads: Array[Array], allowed: Dictionary, title: String, asks: String, fix: String, table: String = "ALLOWED") -> void:
	for problem in problems(reads, allowed, asks, fix, table):
		suite.call(&"check", false, problem)
	print("%s: %s" % [title, table_of(reads, allowed)])


## The key (category|path|function) of the allowance of `allowed` for a read in `function` of
## `path`: its own, else its file's ANY; "" for none.
static func _key_of(allowed: Dictionary, path: String, function: String) -> String:
	for category: String in allowed:
		var files: Dictionary = allowed[category]
		if not files.has(path):
			continue
		var functions: Dictionary = files[path]
		if functions.has(function):
			return "%s|%s|%s" % [category, path, function]
		if functions.has(ANY):
			return "%s|%s|%s" % [category, path, ANY]
	return ""


## The functions the frame's scripts hear a moment with (`ViewLater.hear_at`'s third argument), by
## name.
static func moment_functions() -> PackedStringArray:
	var names := PackedStringArray()
	var heard := RegEx.create_from_string("\\bhear_at\\([^,]+,[^,]+,\\s*(?:[A-Za-z_0-9.]+\\.)?([A-Za-z_0-9]+)\\s*[,)]")
	var frame: Dictionary[String, Array] = frame_scripts()
	for path: String in frame:
		for hit in heard.search_all(FileAccess.get_file_as_string(path)):
			if not names.has(hit.get_string(1)):
				names.append(hit.get_string(1))
	return names


## What is wrong with the moments `allowed` names (its MOMENT category, by file and function):
## each must be a function a view hears a moment with (`moment_functions`) or one of
## MOMENT_HELPERS, and a helper must be called by moments and helpers only, wherever the frame's
## scripts call it (in its own script by its bare name, in another through a dot).
static func moment_problems(allowed: Dictionary, table: String = "ALLOWED") -> PackedStringArray:
	var out := PackedStringArray()
	var moments: PackedStringArray = moment_functions()
	var helpers := PackedStringArray()
	for path: String in MOMENT_HELPERS:
		for name: String in MOMENT_HELPERS[path]:
			helpers.append(name)
	var files: Dictionary = allowed.get(MOMENT, {})
	for path: String in files:
		for function: String in files[path]:
			var helps: bool = MOMENT_HELPERS.has(path) and (MOMENT_HELPERS[path] as Array).has(function)
			if not moments.has(function) and not helps:
				out.append("%s[moment][\"%s\"] names `%s`, which no view hears a moment with (`ViewLater.hear_at`) and ViewReads.MOMENT_HELPERS does not name: a read there is a frame's" % [table, path, function])
	return out


## What is wrong with MOMENT_HELPERS itself: a helper that is not in its script, or that something
## other than a moment or a helper calls (then a frame may read through it).
static func helper_problems() -> PackedStringArray:
	var out := PackedStringArray()
	var moments: PackedStringArray = moment_functions()
	var helpers := PackedStringArray()
	for path: String in MOMENT_HELPERS:
		for name: String in MOMENT_HELPERS[path]:
			helpers.append(name)
			if not FileAccess.get_file_as_string(path).contains("func %s(" % name):
				out.append("ViewReads.MOMENT_HELPERS names `%s`, which %s has not (renamed?)" % [name, path])
	var frame: Dictionary[String, Array] = frame_scripts()
	for home: String in MOMENT_HELPERS:
		for name: String in MOMENT_HELPERS[home]:
			var call := RegEx.create_from_string("(?<![A-Za-z_0-9])%s\\(" % name)
			for path: String in frame:
				var text: String = FileAccess.get_file_as_string(path)
				var own: bool = path != home and text.contains("func %s(" % name)
				for row: Array in lines_of_text(text, []):
					var line: String = (row[2] as String).get_slice("#", 0)
					if line.contains("func %s(" % name):
						continue
					for hit in call.search_all(line):
						var dotted: bool = hit.get_start() > 0 and line.substr(hit.get_start() - 1, 1) == "."
						if path != home and (own or not dotted):
							continue
						var function: String = row[1]
						if not moments.has(function) and not helpers.has(function):
							out.append("%s:%d (%s) calls the moments' helper `%s` outside a moment: what it reads there is a frame's read (ask a view, or hand the moment's value on)" % [path, row[0], function, name])
	return out
