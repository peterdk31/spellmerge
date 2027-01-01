extends RefCounted
## What the guards of the views' reads share (perf plan change 4, T4-10: docs/milestones/perf-plan.md;
## tests/core/test_view_reads_actors.gd, test_view_reads_bodies.gd, test_view_reads_spells.gd and
## test_view_reads_sim.gd): which scripts are the frame's, their lines, a script's own members by
## name, and the rule itself. What a guard looks for in a line is its own.
##
## The frame's code is every script of the view's folders (VIEWS), the looks in the simulation's
## folders (a script that says `VIEW_ONLY`, or extends `ActorLook` or `StaffForm`, a staff's drawn
## form; under LOOK_FOLDERS) and the frame's functions of the simulation's scripts (FRAME_FUNCTIONS).
##
## **The rule** (T4-10g): the frame asks the views. A direct read of the simulation in the frame's
## code is an error, with its file, its line and the view to ask, unless it is one of a guard's
## NAMED ALLOWANCES: a category (CATEGORIES: what it is and why it may stay), a file, a function
## and an exact count. More reads than allowed fail, fewer fail naming the new count, and so does
## an allowance with nothing left. A read no allowance names is a plain frame read: there are none.
## A moment's function must be one a view hears with (`ViewLater.hear_at`, `hear_sent`) or a helper only moments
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
	"res://gameplay/feel/feel.gd": ["_moment_table"],
	"res://gameplay/feel/feel_cues.gd": ["_cue_tag", "_body_of", "_place_of", "anchor_of", "body_moment"],
	"res://gameplay/feel/feel_casts.gd": ["_moves_along", "_staff_of_tag"],
	"res://gameplay/feel/feel_hits.gd": ["_told"],
	"res://gameplay/actor/damage_numbers.gd": ["start_position"],
	"res://hud/panels/codex_keeper.gd": ["_seat_of"],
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


## The frame's scripts, each with the functions read in it (none: every function): a script that is
## view only as a whole, by its own `VIEW_ONLY` or its base's. A path that
## begins with one of `exempt` is left out (a guard's own view scripts, which read what they copy).
static func frame_scripts(exempt: Array[String] = []) -> Dictionary[String, Array]:
	var out: Dictionary[String, Array] = {}
	for folder in VIEWS:
		for path in scripts(folder):
			out[path] = []
	for path: String in looks():
		if not out.has(path) and not FRAME_FUNCTIONS.has(path):
			out[path] = []
	for path: String in FRAME_FUNCTIONS:
		out[path] = FRAME_FUNCTIONS[path]
	for path: String in out.keys():
		for prefix in exempt:
			if path.begins_with(prefix):
				out.erase(path)
	return out


## The scripts that are view only as a whole, by path: those that say `VIEW_ONLY`, and those whose base
## does (`ActorLook` and `StaffForm` among them), however far up.
static func looks() -> Dictionary[String, bool]:
	var out: Dictionary[String, bool] = {}
	var texts: Dictionary[String, String] = {}
	var bases: Dictionary[String, bool] = {"ActorLook": true, "StaffForm": true}
	for folder in LOOK_FOLDERS:
		for path in scripts(folder):
			var text: String = FileAccess.get_file_as_string(path)
			if text.contains("const VIEW_ONLY: bool = true"):
				out[path] = true
				bases[_word_after(text, "class_name ")] = true
			else:
				texts[path] = text
	var found: bool = true
	while found:
		found = false
		for path: String in texts.keys():
			if bases.has(_word_after(texts[path], "extends ")):
				out[path] = true
				bases[_word_after(texts[path], "class_name ")] = true
				texts.erase(path)
				found = true
	return out


## The word after the line of the script `text` that begins with `before`; `before` itself for none.
static func _word_after(text: String, before: String) -> String:
	var at: int = ("\n" + text).find("\n" + before)
	return text.substr(at + before.length()).get_slice("\n", 0).get_slice(" ", 0) if at >= 0 else before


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


## The functions the frame's scripts hear a moment with (`ViewLater.hear_at`'s and `hear_sent`'s third argument, with or without
## values bound to it), by name.
static func moment_functions() -> PackedStringArray:
	var names := PackedStringArray()
	var heard := RegEx.create_from_string("\\bhear_(?:at|sent)\\([^,]+,[^,]+,\\s*(?:[A-Za-z_0-9.]+\\.)?([A-Za-z_0-9]+)(?:\\.bindv?\\((?:[^()]|\\([^()]*\\))*\\))?\\s*[,)]")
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


# --- The moments' rule (perf plan T4-11f) ----------------------------------------------

## The members of a view its moments may read: its **services**, set only as the view is set up
## and never while the game plays, so a moment made on the tick's thread reads a word no frame is
## writing. By script, each with the functions of that script that may set it (its declaration
## may, too). A service set by whoever builds the view (the game's set-up, a test: `feel.spells =
## ...` before play) has no function to name: `[]`, and no frame's script may set it through a
## link (LINKS).
const MOMENT_SERVICES: Dictionary[String, Dictionary] = {
	"res://gameplay/feel/feel.gd": {
		"events": ["_ready"], "registry": ["_ready"], "combat": ["_ready"], "projectiles": ["_ready"], "spells": ["_ready"],
		"actors": [], "_moment_actors": ["_ready"], "preset": ["_ready"],
		"_job_hits": [], "_job_cues": [], "_job_casts": [],
	},
	"res://gameplay/feel/feel_cues.gd": {"feel": ["link"]},
	"res://gameplay/feel/feel_casts.gd": {"feel": ["link"], "_job_cues": ["link"]},
	"res://gameplay/feel/feel_hits.gd": {"feel": ["link"]},
	"res://gameplay/feel/feel_statuses.gd": {"feel": ["link"]},
	"res://gameplay/feel/feel_beams.gd": {"feel": ["link"], "_job_cues": ["link"], "_job_casts": ["link"]},
	"res://gameplay/feel/spectacle.gd": {"projectiles": ["attach"]},
	"res://gameplay/actor/actor_look.gd": {"actor": ["setup"]},
	"res://gameplay/actor/stand_beams.gd": {"actor": ["_ready"]},
	"res://gameplay/actor/damage_numbers.gd": {"lift": [], "heals": []},
	"res://hud/panels/codex_keeper.gd": {"actors": ["bind"]},
}
## A view's members that are another frame's script (a job's `feel`, Feel's jobs): what a moment
## reads or calls through one is held to that script's services and helpers.
const LINKS: Dictionary[String, Dictionary] = {
	"res://gameplay/feel/feel.gd": {"_job_hits": "res://gameplay/feel/feel_hits.gd", "_job_cues": "res://gameplay/feel/feel_cues.gd", "_job_casts": "res://gameplay/feel/feel_casts.gd"},
	"res://gameplay/feel/feel_cues.gd": {"feel": "res://gameplay/feel/feel.gd"},
	"res://gameplay/feel/feel_casts.gd": {"feel": "res://gameplay/feel/feel.gd", "_job_cues": "res://gameplay/feel/feel_cues.gd"},
	"res://gameplay/feel/feel_hits.gd": {"feel": "res://gameplay/feel/feel.gd"},
	"res://gameplay/feel/feel_statuses.gd": {"feel": "res://gameplay/feel/feel.gd"},
	"res://gameplay/feel/feel_beams.gd": {"feel": "res://gameplay/feel/feel.gd", "_job_cues": "res://gameplay/feel/feel_cues.gd", "_job_casts": "res://gameplay/feel/feel_casts.gd"},
}
## A node's built-ins no moment calls, on any receiver: on the tick's thread the engine refuses
## them of a node in the tree (core/sim/README.md, "The tick's thread"), and of a view's node the
## frame may be changing it. What a moment asks of a body it asks of its row (`Actor.place_of`,
## `TreeLater.in_play`).
const NODE_BUILTINS: Array[String] = [
	"get_node", "get_node_or_null", "has_node", "find_child", "find_children", "get_child", "get_children", "get_child_count", "get_parent",
	"get_tree", "get_viewport", "get_window", "is_inside_tree", "is_node_ready", "add_child", "remove_child", "move_child", "queue_free", "free",
	"reparent", "get_path", "get_index", "can_process", "is_visible_in_tree", "to_local", "to_global", "get_global_transform", "get_global_position",
	"position", "global_position", "rotation", "global_rotation", "scale", "global_transform", "transform", "visible", "modulate", "z_index",
]
## What of today's moments breaks the rule and may stay, each with its reason, by
## "file|function|what" (as a problem names it) and an exact count: more fail, fewer fail naming
## the new count.
const MOMENT_RULE_ALLOWED: Dictionary[String, int] = {
	# A body's own node asked whether it is in the tree: the simulation's body, not the view's. Kept
	# (perf plan T4-11e): the engine allows `is_inside_tree()` from the tick's thread, a body joins
	# and leaves the tree only at a tick's end with that thread parked, and `TreeLater.in_play`
	# would answer yes for a body entering play in these steps, whose staff shown as it is set up
	# plays no cue today. The listener asks again at the close.
	"feel_cues.gd|_staff_shown_moment|calls the node built-in `is_inside_tree`": 1,
}


## The moments' rule (perf plan T4-11f, docs/milestones/perf-t4-11.md "Moments"; the class doc
## of core/sim/view_later.gd): a moment runs in the tick's steps, on the tick's thread once it
## has one, while a frame may be writing its view. So a moment, a moments' helper
## (MOMENT_HELPERS) and a static function of a frame's script that one calls
## - reads, of its view's members, only its services (MOMENT_SERVICES), and of another frame's
##   script it holds (LINKS) only that script's services;
## - writes no member of its view;
## - calls, of its view's functions, only moments' helpers and static functions (held to the
##   same rule), never a function the frame calls too;
## - calls no node built-in (NODE_BUILTINS).
## And a service is set only in the functions MOMENT_SERVICES names for it.
## What is wrong, one line a problem, against MOMENT_RULE_ALLOWED; none when the rule holds.
##
## What the scan does not see: a member reached through `get`, `call` or a `Callable`; a local
## that hides a member's name is read as the local from its `var` on; what a service (the
## simulation's) does when asked, and a service changed by a call of its own (`x.append(...)`); a
## node's own property read bare in a moment of a node's script (`position` with no dot: only a
## call or a dotted read is found), and a dotted `.position` of what is no node is found all the
## same (name it in MOMENT_RULE_ALLOWED with why); a service set by another script than its view's and its
## links' (the game's set-up, a test).
static func moment_rule_problems() -> PackedStringArray:
	var texts: Dictionary[String, String] = {}
	for path: String in frame_scripts():
		texts[path] = FileAccess.get_file_as_string(path)
	return moment_rule_problems_of(texts, moment_functions(), MOMENT_RULE_ALLOWED)


## `moment_rule_problems` of the scripts `texts` (path to text), whose moments are `moments` by
## name, against `allowed` (as MOMENT_RULE_ALLOWED).
static func moment_rule_problems_of(texts: Dictionary[String, String], moments: PackedStringArray, allowed: Dictionary[String, int]) -> PackedStringArray:
	var found: Array[Array] = []
	var shapes: Dictionary[String, Dictionary] = {}
	for path: String in texts:
		shapes[path] = _shape_of(texts[path])
		shapes[path]["text"] = texts[path]
	_inherit(shapes)
	# The moments' code: the moments and helpers of each script, and the statics they reach.
	var todo: Array[Array] = []
	var seen: Dictionary[String, bool] = {}
	for path: String in texts:
		var funcs: Dictionary = shapes[path]["funcs"]
		for name: String in funcs:
			if moments.has(name) or (MOMENT_HELPERS.has(path) and (MOMENT_HELPERS[path] as Array).has(name)):
				todo.append([path, name])
				seen[path + "|" + name] = true
	while not todo.is_empty():
		var next: Array = todo.pop_back()
		for reached: Array in _moment_function(next[0] as String, next[1] as String, shapes, moments, found):
			var key: String = "%s|%s" % reached
			if not seen.has(key):
				seen[key] = true
				todo.append(reached)
	# A service is set only where its line says.
	for path: String in MOMENT_SERVICES:
		if not texts.has(path):
			continue
		for member: String in MOMENT_SERVICES[path]:
			var setters: Array = MOMENT_SERVICES[path][member]
			if not (shapes[path]["vars"] as Dictionary).has(member):
				found.append([path, 0, MEMBERS, "names the service `%s`, which the script has not" % member])
			for holder: String in texts:
				var through: String = ""
				if holder != path:
					for link: String in LINKS.get(holder, {}):
						if LINKS[holder][link] == path:
							through = link
					if through.is_empty():
						continue
				var write := RegEx.create_from_string("^\\s*(?:self\\.)?%s%s\\s*[-+*/]?=(?!=)" % [(through + "\\.") if not through.is_empty() else "", member])
				for row: Array in lines_of_text(texts[holder], []):
					if row[1] == MEMBERS or (holder == path and setters.has(row[1])):
						continue
					if write.search(_code_of(row[2] as String)) != null:
						found.append([holder, row[0], row[1], "sets the service `%s`" % member])
	return _rule_lines(found, allowed)


## What the script `text` has, by name: "vars" (its members), "funcs" (its functions: true for a
## static one), "aliases" (a constant that is a preloaded script, or its own `class_name`: to the
## script's path).
static func _shape_of(text: String) -> Dictionary:
	var vars: Dictionary[String, bool] = {}
	var funcs: Dictionary[String, bool] = {}
	var aliases: Dictionary[String, String] = {}
	var member := RegEx.create_from_string("^(?:@[a-z_]+(?:\\([^)]*\\))? )*(static )?(func|var) ([A-Za-z_0-9]+)")
	var named := RegEx.create_from_string("^(class_name|extends) \"?([A-Za-z_0-9:/.]+)\"?")
	var names: Dictionary[String, String] = {}
	var alias := RegEx.create_from_string("^const ([A-Za-z_0-9]+) := preload\\(\"(res://[^\"]+\\.gd)\"\\)")
	for line in text.split("\n"):
		var hit: RegExMatch = member.search(line)
		if hit != null:
			if hit.get_string(2) == "var":
				vars[hit.get_string(3)] = true
			else:
				funcs[hit.get_string(3)] = not hit.get_string(1).is_empty()
		hit = alias.search(line)
		if hit != null:
			aliases[hit.get_string(1)] = hit.get_string(2)
		hit = named.search(line)
		if hit != null and not names.has(hit.get_string(1)):
			names[hit.get_string(1)] = hit.get_string(2)
	return {"vars": vars, "funcs": funcs, "aliases": aliases, "class_name": names.get("class_name", ""), "extends": names.get("extends", ""), "base": ""}


## Each of `shapes` takes what the frame's script it extends has (its members and functions, its
## own first), and knows it as its "base": a look's `actor` is `ActorLook`'s.
static func _inherit(shapes: Dictionary[String, Dictionary]) -> void:
	var by_name: Dictionary[String, String] = {}
	for path: String in shapes:
		if not (shapes[path]["class_name"] as String).is_empty():
			by_name[shapes[path]["class_name"]] = path
	for path: String in shapes:
		var at: String = path
		for depth in 8:
			var above: String = shapes[at]["extends"]
			var base: String = above if shapes.has(above) else by_name.get(above, "")
			if base.is_empty():
				break
			if at == path:
				shapes[path]["base"] = base
			for kind: String in ["vars", "funcs"]:
				for name: String in shapes[base][kind]:
					if not (shapes[path][kind] as Dictionary).has(name):
						shapes[path][kind][name] = shapes[base][kind][name]
			at = base


## Whether `member` is a service of the script `path` or of one it extends (MOMENT_SERVICES).
static func _is_service(shapes: Dictionary[String, Dictionary], path: String, member: String) -> bool:
	var at: String = path
	for depth in 8:
		if (MOMENT_SERVICES.get(at, {}) as Dictionary).has(member):
			return true
		at = shapes[at]["base"] if shapes.has(at) else ""
		if at.is_empty():
			break
	return false


## A line's code: no comment, and its strings emptied.
static func _code_of(line: String) -> String:
	var out: String = ""
	var quote: String = ""
	var at: int = 0
	while at < line.length():
		var c: String = line[at]
		if not quote.is_empty():
			if c == "\\":
				at += 1
			elif c == quote:
				quote = ""
				out += c
		elif c == "\"" or c == "'":
			quote = c
			out += c
		elif c == "#":
			break
		else:
			out += c
		at += 1
	return out


## Holds the moment code `function` of `path` to the rule, its problems appended to `found` (each
## [path, line, function, what]); returns the static functions it calls, each [path, name], to be
## held too.
static func _moment_function(path: String, function: String, shapes: Dictionary[String, Dictionary], moments: PackedStringArray, found: Array[Array]) -> Array[Array]:
	var reached: Array[Array] = []
	var text: String = shapes[path]["text"]
	var shape: Dictionary = shapes[path]
	var vars: Dictionary = shape["vars"]
	var funcs: Dictionary = shape["funcs"]
	var aliases: Dictionary = shape["aliases"]
	var links: Dictionary = LINKS.get(path, {})
	var word := RegEx.create_from_string("(?<![A-Za-z_0-9.])([A-Za-z_][A-Za-z_0-9]*)((?:\\.[A-Za-z_][A-Za-z_0-9]*)*)(\\s*\\()?")
	var local := RegEx.create_from_string("\\b(?:var|for) ([A-Za-z_][A-Za-z_0-9]*)")
	var param := RegEx.create_from_string("[(,]\\s*([A-Za-z_][A-Za-z_0-9]*)\\s*[:=,)]")
	var builtin := RegEx.create_from_string("(?<![A-Za-z_0-9])(%s)\\b" % "|".join(NODE_BUILTINS))
	var locals: Dictionary[String, bool] = {}
	for row: Array in lines_of_text(text, [function]):
		var at: int = row[0]
		var code: String = _code_of(row[2] as String)
		if code.begins_with("func ") or code.begins_with("static func "):
			for hit in param.search_all(code.get_slice("->", 0)):
				locals[hit.get_string(1)] = true
			continue
		for hit in local.search_all(code):
			locals[hit.get_string(1)] = true
		# A node's built-in, on any receiver (a local of the same name is no call of it).
		for hit in builtin.search_all(code):
			var name: String = hit.get_string(1)
			var dotted: bool = hit.get_start() > 0 and code[hit.get_start() - 1] == "."
			if (dotted or not locals.has(name)) and (dotted or code.substr(hit.get_end()).strip_edges(true, false).begins_with("(")):
				found.append([path, at, function, "calls the node built-in `%s`" % name])
		for hit in word.search_all(code):
			var head: String = hit.get_string(1)
			var chain: PackedStringArray = hit.get_string(2).split(".", false)
			var called: bool = not hit.get_string(3).is_empty()
			if head == "self" and not chain.is_empty():
				head = chain[0]
				chain.remove_at(0)
			elif locals.has(head):
				continue
			var home: String = path
			if aliases.has(head) and shapes.has(aliases[head] as String) and not chain.is_empty():
				# Another frame's script by its name: what is asked of it is its static.
				home = aliases[head]
				head = chain[0]
				chain.remove_at(0)
			var home_vars: Dictionary = shapes[home]["vars"]
			var home_funcs: Dictionary = shapes[home]["funcs"]
			if home_funcs.has(head) and (called and chain.is_empty() or home != path):
				_moment_call(path, at, function, home, head, home_funcs, moments, found, reached)
				continue
			if not home_vars.has(head):
				continue
			# Through a link the write is the linked script's member's (below), not the link's.
			var deeper: String = "" if home == path and links.has(head) else "(?:\\.[A-Za-z_0-9.]+)?"
			var written: bool = RegEx.create_from_string("^\\s*(?:self\\.)?%s%s(?:\\[.*\\])?\\s*[-+*/]?=(?!=)" % [head, deeper]).search(code) != null
			if written:
				found.append([path, at, function, "writes the view's member `%s`" % head])
			if not _is_service(shapes, home, head):
				found.append([path, at, function, "reads the view's member `%s`, which is no service" % head])
				continue
			if home == path and links.has(head) and not chain.is_empty():
				# Through a link: the other script's services, helpers and statics only.
				var far: String = links[head]
				var name: String = chain[0]
				if not shapes.has(far):
					continue
				if (shapes[far]["funcs"] as Dictionary).has(name):
					_moment_call(path, at, function, far, name, shapes[far]["funcs"] as Dictionary, moments, found, reached)
				elif (shapes[far]["vars"] as Dictionary).has(name):
					if code.contains("%s.%s" % [head, name]) and RegEx.create_from_string("%s\\.%s(?:\\.[A-Za-z_0-9.]+)?(?:\\[.*\\])?\\s*[-+*/]?=(?!=)" % [head, name]).search(code) != null:
						found.append([path, at, function, "writes the view's member `%s.%s`" % [head, name]])
					if not _is_service(shapes, far, name):
						found.append([path, at, function, "reads the view's member `%s.%s`, which is no service" % [head, name]])
	return reached


## A moment's call of the function `name` of the frame's script `home`: a moment's or a helper's
## (held already), a static's (reached: held next), else a problem.
static func _moment_call(path: String, at: int, function: String, home: String, name: String, home_funcs: Dictionary, moments: PackedStringArray, found: Array[Array], reached: Array[Array]) -> void:
	if moments.has(name) or (MOMENT_HELPERS.has(home) and (MOMENT_HELPERS[home] as Array).has(name)):
		return
	if home_funcs[name] as bool:
		reached.append([home, name])
		return
	found.append([path, at, function, "calls `%s`, a function of the view that is no moments' helper" % name])


## `found` (each [path, line, function, what]) against `allowed` ("file|function|what" to a count),
## as lines.
static func _rule_lines(found: Array[Array], allowed: Dictionary[String, int]) -> PackedStringArray:
	var out := PackedStringArray()
	var counted: Dictionary[String, int] = {}
	var where: Dictionary[String, PackedStringArray] = {}
	for problem: Array in found:
		var key: String = "%s|%s|%s" % [(problem[0] as String).get_file(), problem[2], problem[3]]
		counted[key] = int(counted.get(key, 0)) + 1
		var lines: PackedStringArray = where.get(key, PackedStringArray())
		lines.append("%s:%d" % [problem[0], problem[1]])
		where[key] = lines
	for key: String in counted:
		var most: int = allowed.get(key, 0)
		if counted[key] > most:
			out.append("%s: the moment code `%s` %s (%d, allowed %d): a moment reads the simulation and its view's services only, writes nothing of its view and calls no node built-in (ViewReads.moment_rule_problems); hand the value on, read the body's row, or name a service" % [", ".join(where[key]), key.get_slice("|", 1), key.get_slice("|", 2), counted[key], most])
		elif counted[key] < most:
			out.append("ViewReads.MOMENT_RULE_ALLOWED[\"%s\"] allows %d, and %d are left: lower it" % [key, most, counted[key]])
	for key: String in allowed:
		if not counted.has(key):
			out.append("ViewReads.MOMENT_RULE_ALLOWED[\"%s\"] allows what is there no more: take it out" % key)
	return out

