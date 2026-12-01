extends "res://tests/support/suite.gd"
## The views read the actor table's view, never the table (perf plan change 4, T4-10c:
## docs/milestones/perf-plan.md). A tick on a thread of its own writes the table while a frame is
## drawn, so the frame's code (Feel, the HUD, audio, the frame's looks pass) asks `Actors.view`
## (core/actors/actors_view.gd), which is the table's own arrays today and a copy handed over at the
## tick's end then.
##
## A static scan: every script of the view's folders, the looks in the simulation's folders (a
## script that says `VIEW_ONLY` or extends `ActorLook`) and the frame's functions of the
## simulation's scripts (FRAME_FUNCTIONS) are read for a question asked of the table itself:
##
## - a member of the table's own (its functions and columns, read from core/actors/actors.gd) asked
##   of a name typed as the table (`table: ActorsScript`, a member, a parameter or a local), of
##   `_actor_table()`, of the `Actors` autoload or of a table held by another (`body.actors.key_of`);
##   `.view` is the way through, and handing the table on whole is no read;
## - a body's place read from its row of the table (`Actor.place_of`, `local_place_of`, `.place()`,
##   `.local_place()`): the view's is `ActorsView.place_of`;
## - a seat's body asked of Spells (`shown_of_seat`), which asks the table.
##
## Each file is held to a budget (BUDGETS: what is left and why), as tests/core/test_view_listeners.gd
## holds the listeners: over it fails, under it fails naming the new budget. What is left are the
## moments (`ViewLater.hear_at`: made in the tick's steps, as the event is sent, so they must read
## the table as it is then) and what the next steps move (T4-10d, T4-10e).

const ACTORS: String = "res://core/actors/actors.gd"
const VIEWS: Array[String] = ["res://gameplay/feel", "res://hud", "res://core/audio"]
## Where the looks outside the view's folders are.
const LOOK_FOLDERS: Array[String] = ["res://gameplay", "res://core"]
## The frame's functions in the simulation's scripts: the Tick's drawn frame and the bodies' looks pass.
const FRAME_FUNCTIONS: Dictionary[String, Array] = {
	"res://core/sim/tick.gd": ["_process"],
	"res://gameplay/actor/actor.gd": ["step_all_looks", "looks_due", "gd_looks_due", "step_looks_due", "_on_screen"],
}
## The table's own questions left in the view's code, by file, each with why.
const BUDGETS: Dictionary[String, int] = {
	# Moments (in the tick's steps): `_body_of` (`node_of`), `_place_of` and `_staff_shown_moment`
	# (`Actor.place_of`).
	"res://gameplay/feel/feel_cues.gd": 3,
	# Moments: `_spell_cast_moment` (`actor_of_seat`), `_winding_moment` (`team_of`).
	"res://gameplay/feel/feel_casts.gd": 2,
	# A moment: `_downed_moment` (`node_of`, `Actor.place_of`).
	"res://gameplay/feel/feel_statuses.gd": 2,
	# A moment: `_death_moment` (`Actor.place_of`).
	"res://gameplay/feel/feel_hits.gd": 1,
	# A mote source read as its node comes (`read`: `Actor.place_of`), with no table at hand: with the
	# bodies' own rows (T4-10d).
	"res://gameplay/feel/source_motes.gd": 1,
	# The HUD asks Spells for the body a seat's panel is about (`shown_of_seat`, twice): with the
	# staffs' numbers it shows (T4-10e).
	"res://hud/panels/panels.gd": 2,
	# Looks that read their own body's place from its row (`Actor.place_of`): with the bodies' own
	# rows (T4-10d). The damage numbers' is a moment's (`start_position`).
	"res://gameplay/ai/dummy_look.gd": 1,
	"res://gameplay/actor/prop_look.gd": 1,
	"res://gameplay/actor/damage_numbers.gd": 2,
}

var _api: PackedStringArray = PackedStringArray()


func test_the_views_ask_the_actor_tables_view_not_the_table() -> void:
	_api = _table_api()
	check(_api.has("node_of") and _api.has("places") and not _api.has("view"), "the table's own questions are read from %s" % ACTORS)
	var counts: Dictionary[String, int] = {}
	var found: Dictionary[String, PackedStringArray] = {}
	for folder in VIEWS:
		for path in _scripts(folder):
			_scan(path, [], counts, found)
	for folder in LOOK_FOLDERS:
		for path in _scripts(folder):
			if _in_views(path) or FRAME_FUNCTIONS.has(path):
				continue
			var text: String = FileAccess.get_file_as_string(path)
			if text.contains("const VIEW_ONLY: bool = true") or text.contains("\nextends ActorLook"):
				_scan(path, [], counts, found)
	for path: String in FRAME_FUNCTIONS:
		_scan(path, FRAME_FUNCTIONS[path], counts, found)
	var left: int = 0
	for path: String in counts:
		left += counts[path]
		var where: String = "; ".join(found[path])
		check(BUDGETS.has(path), "%s asks the actor table itself %d times with no budget: ask its view, `Actors.view` (core/actors/actors_view.gd; perf plan T4-10c): %s" % [path, counts[path], where])
		if BUDGETS.has(path):
			check(counts[path] <= BUDGETS[path], "%s asks the actor table itself %d times, over its budget of %d: ask its view, `Actors.view` (%s)" % [path, counts[path], BUDGETS[path], where])
			check(counts[path] >= BUDGETS[path], "%s asks the actor table itself %d times, under its budget of %d: lower BUDGETS[\"%s\"]" % [path, counts[path], BUDGETS[path], path])
	for path: String in BUDGETS:
		if not counts.has(path):
			check(false, "%s asks the actor table itself no more: take it out of BUDGETS" % path)
	print("VIEW READS OF THE ACTOR TABLE: %d left" % left)


static func _in_views(path: String) -> bool:
	for folder in VIEWS:
		if path.begins_with(folder + "/"):
			return true
	return false


## The table's own functions and members (but its view), by name.
func _table_api() -> PackedStringArray:
	var names := PackedStringArray()
	var member := RegEx.create_from_string("^(?:static )?(?:func|var) ([a-z_0-9]+)")
	for line in FileAccess.get_file_as_string(ACTORS).split("\n"):
		var hit: RegExMatch = member.search(line)
		if hit != null and hit.get_string(1) != "view" and not hit.get_string(1).begins_with("_init"):
			names.append(hit.get_string(1))
	return names


## Every script under `folder`.
func _scripts(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(folder)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(_scripts(folder.path_join(sub)))
	for file in dir.get_files():
		if file.ends_with(".gd"):
			out.append(folder.path_join(file))
	return out


## The table's own questions asked in `path` (in its functions `only`, or everywhere with none),
## counted into `counts` and named into `found`.
func _scan(path: String, only: Array, counts: Dictionary[String, int], found: Dictionary[String, PackedStringArray]) -> void:
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	var typed := RegEx.create_from_string("\\b([A-Za-z_0-9]+): ActorsScript\\b")
	var typed_view := RegEx.create_from_string("\\b([A-Za-z_0-9]+): ActorsView\\b")
	var func_start := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	var asked := RegEx.create_from_string("\\b([A-Za-z_0-9]+|_actor_table\\(\\))\\.([a-z_0-9]+)\\b")
	var held := RegEx.create_from_string("\\.(?:actors|_auto_actors)\\.([a-z_0-9]+)\\b")
	var places := RegEx.create_from_string("\\bActor\\.(?:local_)?place_of\\(|\\.(?:local_)?place\\(\\)|\\bspells\\.shown_of_seat\\(")
	# The names typed as the table: the script's members, then each function's own (a name typed as
	# the view in a function is the view there).
	var members: Dictionary[String, bool] = {}
	var function: String = ""
	for line in lines:
		if func_start.search(line) != null:
			function = "x"
		if function.is_empty():
			for hit in typed.search_all(line):
				members[hit.get_string(1)] = true
	function = ""
	var names: Dictionary[String, bool] = members.duplicate()
	for at in lines.size():
		var line: String = lines[at]
		var start: RegExMatch = func_start.search(line)
		if start != null:
			function = start.get_string(1)
			names = members.duplicate()
		var code: String = line.strip_edges()
		if code.begins_with("#"):
			continue
		for hit in typed.search_all(line):
			names[hit.get_string(1)] = true
		for hit in typed_view.search_all(line):
			names.erase(hit.get_string(1))
		if function.is_empty() or (not only.is_empty() and not only.has(function)):
			continue
		var here: int = 0
		for hit in asked.search_all(line):
			var who: String = hit.get_string(1)
			if (names.has(who) or who == "_actor_table()" or who == "Actors") and _api.has(hit.get_string(2)):
				here += 1
		for hit in held.search_all(line):
			if _api.has(hit.get_string(1)):
				here += 1
		here += places.search_all(line).size()
		if here > 0:
			counts[path] = int(counts.get(path, 0)) + here
			var list: PackedStringArray = found.get(path, PackedStringArray())
			list.append("%s:%d (%s)" % [path.get_file(), at + 1, function])
			found[path] = list
