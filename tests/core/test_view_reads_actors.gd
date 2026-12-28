extends "res://tests/support/suite.gd"
## The views read the actor table's view, never the table (perf plan change 4, T4-10c:
## docs/milestones/perf-plan.md). A tick on a thread of its own writes the table while a frame is
## drawn, so the frame's code (Feel, the HUD, audio, the frame's looks pass) asks `Actors.view`
## (core/actors/actors_view.gd), which is the table's own arrays today and a copy handed over at the
## tick's end then.
##
## A static scan: every script of the view's folders, the looks in the simulation's folders (a
## script that says `VIEW_ONLY` or extends `ActorLook`) and the frame's functions of the
## simulation's scripts (ViewReads.FRAME_FUNCTIONS) are read for a question asked of the table itself:
##
## - a member of the table's own (its functions and columns, read from core/actors/actors.gd) asked
##   of a name typed as the table (`table: ActorsScript`, a member, a parameter or a local), of
##   `_actor_table()`, of the `Actors` autoload or of a table held by another (`body.actors.key_of`);
##   `.view` is the way through, and handing the table on whole is no read;
## - a body's place read from its row of the table (`Actor.place_of`, `local_place_of`, `.place()`,
##   `.local_place()`): the view's is `ActorsView.place_of`;
## - a seat's body asked of Spells (`shown_of_seat`), which asks the table.
##
## What may stay is a named allowance (ALLOWED: its category, file, function and exact count;
## tests/support/view_reads.gd, "The rule"): here only moments (`ViewLater.hear_at`: made in the
## tick's steps, as the event is sent, so they must read the table as it is then). Anything else is
## a plain frame read and fails with its file, its line and the view to ask. A body's own members
## are held by tests/core/test_view_reads_bodies.gd (T4-10d), and the spell runtime's by
## tests/core/test_view_reads_spells.gd (T4-10e: the HUD asks the runtime's view for a seat's body,
## `SpellsView.shown_of_seat`, which asks this table's view).
##
## The scan follows a name typed as the table (for its function, or its file for a member), a
## name set from one (`var t := feel._actor_table()`), a cast (`(x as ActorsScript).node_of`) and a
## member named through `call` or `get` (by a name the scan cannot read too: counted). What it does
## not see: a table held under a name with no type that is set from another such name.

const ACTORS: String = "res://core/actors/actors.gd"
const ViewReads := preload("res://tests/support/view_reads.gd")
const ASKS: String = "asks the actor table itself"
const FIX: String = "ask its view, `Actors.view` (core/actors/actors_view.gd; perf plan T4-10c)"
## The table's own questions left in the view's code: the named allowances.
const ALLOWED: Dictionary[String, Dictionary] = {
	ViewReads.MOMENT: {
		# `actor_of_seat` (the actor the seat drives as it casts) and `team_of` (whose wind-up).
		"res://gameplay/feel/feel_casts.gd": {"_spell_cast_moment": 1, "_winding_moment": 1},
		# A moment's body and where it stands (`node_of`, `Actor.place_of`: the moments' helpers),
		# and the body a staff is shown on (`Actor.place_of`).
		"res://gameplay/feel/feel_cues.gd": {"_body_of": 1, "_place_of": 1, "_staff_shown_moment": 1},
		# Who went down and where (`node_of`, `Actor.place_of`).
		"res://gameplay/feel/feel_statuses.gd": {"_downed_moment": 2},
		# Where it died (`Actor.place_of`).
		"res://gameplay/feel/feel_hits.gd": {"_death_moment": 1},
		# Where the body stands as the event is sent (`Actor.place_of`): the dummy's reaction label
		# and a damage number's start (twice).
		"res://gameplay/ai/dummy_look.gd": {"_reaction_moment": 1},
		"res://gameplay/actor/damage_numbers.gd": {"start_position": 2},
		# Where the dealer of a blow and the body stand as it lands (`node_of`, `Actor.place_of`, `.place()`).
		"res://gameplay/player/staff_look.gd": {"_damaged_moment": 3},
		# The seat whose spell a reaction or a kill is (`home_of_seat`, `seat_of`): the codex's
		# finds (meta progression MP12).
		"res://hud/panels/codex_keeper.gd": {"_seat_of": 2},
	},
}

var _api: PackedStringArray = PackedStringArray()


func before_each() -> void:
	super.before_each()
	_api = _table_api()


func test_the_views_ask_the_actor_tables_view_not_the_table() -> void:
	check(_api.has("node_of") and _api.has("places") and not _api.has("view"), "the table's own questions are read from %s" % ACTORS)
	var reads: Array[Array] = []
	var frame: Dictionary[String, Array] = ViewReads.frame_scripts([])
	for path: String in frame:
		reads.append_array(_reads_of(path, FileAccess.get_file_as_string(path), frame[path]))
	ViewReads.hold(self, reads, ALLOWED, "VIEW READS OF THE ACTOR TABLE", ASKS, FIX)
	for problem in ViewReads.moment_problems(ALLOWED):
		check(false, problem)


## The mutation check: a scratch frame read of each kind is caught, each a failure with its file,
## its line and the view to ask, and the view's own way passes.
func test_a_scratch_frame_read_of_each_kind_is_caught() -> void:
	var text: String = "\n".join([
		"extends Node",
		"var table: ActorsScript = null",
		"func _process(_delta: float) -> void:",
		"\tvar body: Node = table.node_of(3)",
		"\tvar at: Vector2 = Actor.place_of(body)",
		"\tvar held := feel._actor_table()",
		"\tvar team: int = held.team_of(3)",
		"\tvar seat: int = (feel.actors as ActorsScript).seat_of(3)",
		"\tvar other: int = body.actors.key_of(body)",
		"\tvar named: int = table.call(\"ramp_of\", 3)",
		"\tvar unread: Variant = table.call(NAME, 3)",
		"\tvar wizard: int = spells.shown_of_seat(0)",
		"\tvar here: Vector2 = body.place()",
		"func fine(seen: ActorsView) -> void:",
		"\tvar view: ActorsView = table.view",
		"\tvar team: int = seen.team_of(3) + view.ramp_of(3)",
		"\tother.actors = table",
		"\tvar at: Vector2 = seen.place_of(body)",
	])
	var reads: Array[Array] = _reads_of("res://gameplay/feel/scratch.gd", text, [])
	var lines: Array[int] = []
	for found: Array in reads:
		lines.append(found[1] as int)
	check_equal(lines, [4, 5, 7, 8, 9, 10, 11, 12, 13] as Array[int], "each scratch read is found at its line, and the view's own way is none (%s)" % [reads])
	var problems: PackedStringArray = ViewReads.problems(reads, {}, ASKS, FIX)
	check_equal(problems.size(), reads.size(), "each is a failure: no allowance names it")
	for at in problems.size():
		check(problems[at].contains("scratch.gd:%d" % lines[at]) and problems[at].contains("plain frame read") and problems[at].contains("Actors.view"), "the failure names the file, the line and the view to ask: %s" % problems[at])
	# The rule holds an allowance to its exact count, and to its function.
	var allowed: Dictionary = {ViewReads.MOMENT: {"res://gameplay/feel/scratch.gd": {"_process": 8}}}
	check(ViewReads.problems(reads, allowed, ASKS, FIX)[0].contains("over the 8"), "a ninth read of an allowance of 8 fails")
	allowed[ViewReads.MOMENT]["res://gameplay/feel/scratch.gd"]["_process"] = 10
	check(ViewReads.problems(reads, allowed, ASKS, FIX)[0].contains("lower ALLOWED"), "and so does one fewer, naming the allowance to lower")
	allowed[ViewReads.MOMENT]["res://gameplay/feel/scratch.gd"] = {"_process": 9, "gone": 1}
	check(ViewReads.problems(reads, allowed, ASKS, FIX)[0].contains("take ALLOWED"), "and an allowance with nothing left")
	check(not ViewReads.moment_problems(allowed).is_empty(), "a moment's allowance for a function no view hears a moment with is refused")
	for problem in ViewReads.helper_problems():
		check(false, problem)


## The moments' rule (perf plan T4-11f; `ViewReads.moment_rule_problems`): a moment, a moments'
## helper and the statics they call read of their view only its services, write none of its
## members, call none of its functions but helpers and statics, and call no node built-in.
func test_the_moments_read_their_views_services_only_and_call_no_node() -> void:
	for problem in ViewReads.moment_rule_problems():
		check(false, problem)


## A moment heard with a value bound to it (`SweptLook`'s, its cue) is held to the rule like any.
func test_a_moment_with_a_bound_value_is_known() -> void:
	check(ViewReads.moment_functions().has("_swept_moment"), "swept_look.gd's moment is found")


## The mutation check of the moments' rule: a scratch view whose moment breaks each clause, each
## found at its line, and the rule's own way passes.
func test_a_scratch_moment_that_breaks_each_clause_is_caught() -> void:
	var scratch: String = "res://gameplay/feel/feel_casts.gd"
	var feel: String = "res://gameplay/feel/feel.gd"
	var fine: String = "\n".join([
		"extends Object",
		"const FeelScript := preload(\"res://gameplay/feel/feel.gd\")",
		"var feel: FeelScript = null",
		"var _job_cues: FeelCues = null",
		"var _seen: int = 0",
		"func link(owner: FeelScript) -> void:",
		"\tfeel = owner",
		"func _winding_moment(args: Array) -> Array:",
		"\tvar spells: Node = feel.spells",
		"\tvar table: Object = feel._moment_table()",
		"\tvar position: Vector2 = Vector2.ZERO",
		"\treturn [spells, table, _staff_of_tag(args[0] as int), FeelScript._pure(3), position, \"feel._clock = 3 # get_node()\"]",
		"func _staff_of_tag(tag: int) -> int:",
		"\treturn tag if feel.projectiles != null else 0",
		"func _frame() -> void:",
		"\t_seen += 1",
	])
	var feel_text: String = "\n".join([
		"extends Node",
		"var spells: Node = null",
		"var projectiles: Node = null",
		"var actors: Node = null",
		"var _moment_actors: Node = null",
		"var events: Object = null",
		"var registry: Object = null",
		"var combat: Node = null",
		"var preset: Resource = null",
		"var _job_hits: Object = null",
		"var _job_cues: Object = null",
		"var _job_casts: Object = null",
		"var _clock: float = 0.0",
		"func _ready() -> void:",
		"\tspells = get_node(\"/root/Spells\")",
		"\t_moment_actors = get_node(\"/root/Actors\")",
		"func _moment_table() -> Node:",
		"\treturn actors if actors != null else _moment_actors",
		"static func _pure(n: int) -> int:",
		"\treturn n + 1",
		"func _actor_table() -> Node:",
		"\treturn actors",
	])
	var moments := PackedStringArray(["_winding_moment"])
	var none: Dictionary[String, int] = {}
	check_equal(_rule(scratch, fine, feel, feel_text, moments, none), PackedStringArray(), "a moment that reads its services, calls helpers and statics, and names a node built-in only in a string, a comment or a local is none")
	# Each clause, broken in one line.
	var broken: Dictionary[String, Array] = {
		"reads the view's member `_seen`, which is no service": ["\tvar spells: Node = feel.spells", "\tvar spells: Node = feel.spells if _seen > 0 else null"],
		"reads the view's member `feel._clock`, which is no service": ["\tvar spells: Node = feel.spells", "\tvar spells: Node = feel.spells if feel._clock > 0.0 else null"],
		"writes the view's member `_seen`": ["\tvar position: Vector2 = Vector2.ZERO", "\tvar position: Vector2 = Vector2.ZERO\n\t_seen = 3"],
		"writes the view's member `feel._clock`": ["\tvar position: Vector2 = Vector2.ZERO", "\tvar position: Vector2 = Vector2.ZERO\n\tfeel._clock += 1.0"],
		"calls `_actor_table`, a function of the view that is no moments' helper": ["feel._moment_table()", "feel._actor_table()"],
		"calls `_frame`, a function of the view that is no moments' helper": ["\tvar position: Vector2 = Vector2.ZERO", "\tvar position: Vector2 = Vector2.ZERO\n\t_frame()"],
		"calls the node built-in `is_inside_tree`": ["\tvar spells: Node = feel.spells", "\tvar spells: Node = feel.spells if feel.is_inside_tree() else null"],
		"calls the node built-in `global_position`": ["Vector2.ZERO", "(args[1] as Node2D).global_position"],
		"calls the node built-in `get_node`": ["\treturn tag if feel.projectiles != null else 0", "\treturn tag if get_node(\"x\") != null else 0"],
	}
	for what: String in broken:
		var text: String = fine.replace(broken[what][0] as String, broken[what][1] as String)
		var problems: PackedStringArray = _rule(scratch, text, feel, feel_text, moments, none)
		check(not problems.is_empty() and problems[0].contains(what) and problems[0].contains("feel_casts.gd:"), "a moment that %s is refused, with its file and line (%s)" % [what, problems])
	# A static a moment calls is held too; one only the frame calls is not.
	var static_reads: String = feel_text.replace("\treturn n + 1", "\treturn n + int(Engine.get_main_loop().root.get_child_count())")
	check(not _rule(scratch, fine, feel, static_reads, moments, none).is_empty(), "a static function a moment calls is held to the rule")
	check_equal(_rule(scratch, fine.replace("FeelScript._pure(3)", "3"), feel, static_reads, moments, none), PackedStringArray(), "and is the frame's own when no moment calls it")
	# A service is set only where its line says.
	var set_late: String = feel_text.replace("func _actor_table() -> Node:", "func _actor_table() -> Node:\n\t_moment_actors = null")
	var late: PackedStringArray = _rule(scratch, fine, feel, set_late, moments, none)
	check(late.size() == 1 and late[0].contains("sets the service `_moment_actors`"), "a service set outside its set-up is refused (%s)" % [late])
	var through: PackedStringArray = _rule(scratch, fine.replace("\t_seen += 1", "\tfeel.spells = null"), feel, feel_text, moments, none)
	check(through.size() == 1 and through[0].contains("sets the service `spells`"), "and one set through a link by another frame's script (%s)" % [through])
	# An allowance is an exact count.
	var one: String = fine.replace("\tvar spells: Node = feel.spells", "\tvar spells: Node = feel.spells if feel.is_inside_tree() else null")
	var key: String = "feel_casts.gd|_winding_moment|calls the node built-in `is_inside_tree`"
	var allowed: Dictionary[String, int] = {key: 1}
	check_equal(_rule(scratch, one, feel, feel_text, moments, allowed), PackedStringArray(), "a problem its allowance names is none")
	allowed[key] = 2
	check(_rule(scratch, one, feel, feel_text, moments, allowed)[0].contains("lower it"), "an allowance of more than there are fails")
	check(_rule(scratch, fine, feel, feel_text, moments, allowed)[0].contains("take it out"), "and one with nothing left")


## `ViewReads.moment_rule_problems_of` for two scratch scripts at the paths of two of Feel's.
func _rule(path: String, text: String, other: String, other_text: String, moments: PackedStringArray, allowed: Dictionary[String, int]) -> PackedStringArray:
	var texts: Dictionary[String, String] = {path: text, other: other_text}
	return ViewReads.moment_rule_problems_of(texts, moments, allowed)


## The table's own functions and members (but its view), by name.
func _table_api() -> PackedStringArray:
	return ViewReads.api_of(ACTORS, ["view"])


## The table's own questions asked in the script `text` at `path` (in its functions `only`, or
## everywhere with none), each a `ViewReads.read`.
func _reads_of(path: String, text: String, only: Array) -> Array[Array]:
	var out: Array[Array] = []
	var lines: PackedStringArray = text.split("\n")
	var typed := RegEx.create_from_string("\\b([A-Za-z_0-9]+): ActorsScript\\b")
	var typed_view := RegEx.create_from_string("\\b([A-Za-z_0-9]+): ActorsView\\b")
	# A name set from the table (not from its view).
	var set_from := RegEx.create_from_string("^\\s*(?:var )?([A-Za-z_0-9]+)(?:: [A-Za-z_0-9]+)? :?= (?:[A-Za-z_0-9.]+\\.)?(?:_actor_table\\(\\)|_?actors|_auto_actors|Actors)(?: as [A-Za-z]+)?\\s*$")
	var func_start := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	var asked := RegEx.create_from_string("\\b([A-Za-z_0-9]+|_actor_table\\(\\))\\.([a-z_0-9]+)\\b")
	var held := RegEx.create_from_string("\\.(?:actors|_auto_actors)\\.([a-z_0-9]+)\\b")
	var cast := RegEx.create_from_string("as ActorsScript\\)\\.([a-z_0-9]+)\\b")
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
		var alias: RegExMatch = set_from.search(line)
		if alias != null and not function.is_empty() and not ["actors", "_auto_actors"].has(alias.get_string(1)):
			names[alias.get_string(1)] = true
		if function.is_empty() or (not only.is_empty() and not only.has(function)):
			continue
		for hit in asked.search_all(line):
			var who: String = hit.get_string(1)
			if not (names.has(who) or who == "_actor_table()" or who == "Actors"):
				continue
			var member: String = hit.get_string(2)
			if member == "call" or member == "get":
				# Named through `call` or `get`: by its name, or by one the scan cannot read.
				var named: String = ViewReads.named_at(line, hit.get_end())
				if named == "?" or _api.has(named):
					out.append(ViewReads.read(path, at + 1, function, "%s.%s(%s)" % [who, member, named if named != "?" else "a name the scan cannot read"]))
			elif _api.has(member):
				out.append(ViewReads.read(path, at + 1, function, "%s.%s" % [who, member]))
		for hit in held.search_all(line):
			if _api.has(hit.get_string(1)):
				out.append(ViewReads.read(path, at + 1, function, "actors.%s" % hit.get_string(1)))
		for hit in cast.search_all(line):
			if _api.has(hit.get_string(1)):
				out.append(ViewReads.read(path, at + 1, function, "(as ActorsScript).%s" % hit.get_string(1)))
		for hit in places.search_all(line):
			out.append(ViewReads.read(path, at + 1, function, hit.get_string(0)))
	return out
