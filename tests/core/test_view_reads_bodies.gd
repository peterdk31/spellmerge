extends "res://tests/support/suite.gd"
## The views read a body's view row, never the body (perf plan change 4, T4-10d:
## docs/milestones/perf-plan.md). A tick on a thread of its own writes a body's members and its
## components while a frame is drawn, so the frame's code (the looks, Feel, the HUD) asks the body's
## `BodyView` (`Actor.seen`, gameplay/actor/body_view.gd), which reads the body today and holds a
## copy written at the tick's end then.
##
## A static scan, as tests/core/test_view_reads_actors.gd scans for the table: every script of the
## view's folders, the looks in the simulation's folders (a script that says `VIEW_ONLY` or extends
## `ActorLook`) and the frame's functions of the simulation's scripts (ViewReads.FRAME_FUNCTIONS) are read for
## a member of the body's own asked of a name typed as the body (`actor: Actor`, `:= ... as Actor`,
## `(x as Actor).`, a look's own `actor`). The members are read from gameplay/actor/actor.gd: every
## `var` and `func` but its `VIEW` list and FIXED, what a view may read of the body itself. A
## component reached through the body counts once (`actor.health.health`: `health`).
##
## Each file is held to a budget (BUDGETS: what is left and why): over it fails, under it fails
## naming the new budget. A part of the body a view keeps for itself is seen too (T4-10f, third
## part): a member or a name typed as a component (every script that extends `ActorComponent`) or a
## `Possession`, or found by a component's `of`, and anything asked of it counts (`_downed.x()`,
## `possession.x()`, a local `hurtbox.offset`); keeping one and asking whether there is one do not.

const ACTOR: String = "res://gameplay/actor/actor.gd"
## The row itself: the one view script that reads the body.
const ROW: String = "res://gameplay/actor/body_view.gd"
const ViewReads := preload("res://tests/support/view_reads.gd")
## What a view may read of the body itself: who it is and what it is made of, set as it is made
## and never by a step (its id, its services, its data and its prop's, its ramp, the points of its
## art, its looks), and the row itself.
const FIXED: Array[String] = [
	"id", "actors", "events", "combat", "projectiles", "spells", "registry", "sim", "views_later",
	"data", "prop", "ramp", "hand_offset", "body_offset", "staff_reach", "seen",
	"add_look", "remove_look", "write_view", "write_views",
	# The table's guard counts these (tests/core/test_view_reads_actors.gd).
	"place", "place_of", "local_place", "local_place_of",
]
## A body's own members left in the view's code, by file, each with why.
const BUDGETS: Dictionary[String, int] = {
	# A moment (in the tick's steps): `_staff_shown_moment` (`butt_position`, `aim`, `muzzle_position`).
	"res://gameplay/feel/feel_cues.gd": 3,
	# Moments: `start_position` (the hurt shape's top, as the hit lands: the body's `hurtbox`, 1, and
	# four questions asked of it, which the scan sees since T4-10f's third part) and
	# `_damaged_moment` (the health as it was hit, 2).
	"res://gameplay/actor/damage_numbers.gd": 7,
	# Set-up, once: it hears its Caster's `cast_done` (a signal's hook, no value read).
	"res://gameplay/actor/face.gd": 3,
	# Set-up, once: it hears its Phases' `started`.
	"res://gameplay/ai/creature_look.gd": 3,
	# A boss's health told as it changes: it hooks its body's signals once (`setup`, 4) and reads
	# the health as it sends `boss_health_changed` when the boss is shown or a snapshot was restored
	# (`_tell_health`, 2). Checked with T4-10e: no drawn frame reads here. It is a sender of events,
	# run where the body's signals fire (the tick's steps and its end), so it reads the body as it
	# is then, as a moment does, and stays.
	"res://gameplay/actor/boss_presence.gd": 6,
	# Set-up, once: it hears its body's `state_triggers.entered` through `ViewLater` (a signal's
	# hook, no value read). Its state and its hurt shape's reach are its view row's.
	"res://gameplay/actor/prop_look.gd": 3,
	# Set-up, once: the dummy's full health. (Its step asks Combat's view, `health_of` and
	# `has_status`: T4-10f, tests/core/test_view_reads_sim.gd.)
	"res://gameplay/ai/dummy_look.gd": 2,
}

var _api: PackedStringArray = PackedStringArray()
var _kept: RegEx = null


func test_the_views_ask_a_bodys_view_row_not_the_body() -> void:
	_api = _body_api()
	check(_api.has("aim") and _api.has("is_downed") and _api.has("health") and not _api.has("seen") and not _api.has("_looks"), "the body's own members are read from %s" % ACTOR)
	var counts: Dictionary[String, int] = {}
	var found: Dictionary[String, PackedStringArray] = {}
	var frame: Dictionary[String, Array] = ViewReads.frame_scripts([ROW])
	for path: String in frame:
		_scan(path, frame[path], counts, found)
	var left: int = ViewReads.report(self, counts, found, BUDGETS, "reads a body's own members", "read its view row, `Actor.seen` (gameplay/actor/body_view.gd; perf plan T4-10d)")
	print("VIEW READS OF A BODY: %d left" % left)


## The scan sees a question asked of a part of the body a view keeps for itself (a member or a
## name typed as a component or a `Possession`, or found by a component's `of`), and passes the
## keeping itself and a look at whether there is one.
func test_the_scan_sees_a_kept_part_of_the_body() -> void:
	_api = _body_api()
	var text: String = "\n".join([
		"extends ActorLook",
		"var _downed: Downed = null",
		"var possession: Possession = null",
		"func setup(owner_actor: Actor) -> void:",
		"\t_downed = Downed.of(actor)",
		"\tif possession == null or _downed != null:",
		"\t\treturn",
		"func _draw() -> void:",
		"\tvar progress: float = _downed.revive_progress() if _downed != null else 0.0",
		"\tvar ramp: int = possession.driver_ramp()",
		"\tvar life := Health.of(actor)",
		"\tvar most: float = life.max_health + seen.health",
		"\tvar caster: Caster = found",
		"\tcaster.cast_done.connect(_on_cast)",
	])
	var counts: Dictionary[String, int] = {}
	var found: Dictionary[String, PackedStringArray] = {}
	_scan_text("x.gd", text, [], counts, found)
	check_equal(counts.get("x.gd", 0), 4, "the four questions asked of a kept part, and nothing else (%s)" % found.get("x.gd", PackedStringArray()))


## The names typed as a part of the body in a line: a component's class (every script that extends
## `ActorComponent` under gameplay) or a `Possession`, as a type, a cast or a component's `of`.
func _kept_pattern() -> RegEx:
	if _kept == null:
		var types := PackedStringArray(["ActorComponent", "Possession"])
		var named := RegEx.create_from_string("(?m)^class_name ([A-Za-z_0-9]+)")
		var extends_part := RegEx.create_from_string("(?m)^extends ActorComponent\\s*$")
		for path in ViewReads.scripts("res://gameplay"):
			var text: String = FileAccess.get_file_as_string(path)
			var hit: RegExMatch = named.search(text)
			if hit != null and extends_part.search(text) != null:
				types.append(hit.get_string(1))
		var any: String = "(?:%s)" % "|".join(types)
		_kept = RegEx.create_from_string("\\b([A-Za-z_0-9]+)(?:: %s\\b(?!\\.)| := [^#]* as %s\\b| :?= %s\\.of\\()" % [any, any, any])
		check(types.has("Downed") and types.has("Health") and types.has("Mover"), "the components are found by their scripts (%s)" % types)
	return _kept


## The body's own members and functions (but its VIEW list and FIXED), by name.
func _body_api() -> PackedStringArray:
	var names := PackedStringArray()
	var text: String = FileAccess.get_file_as_string(ACTOR)
	var view: PackedStringArray = PackedStringArray()
	var view_line := RegEx.create_from_string("(?m)^const VIEW: Array\\[StringName\\] = \\[(.*)\\]")
	var listed: RegExMatch = view_line.search(text)
	if listed != null:
		for hit in RegEx.create_from_string("&\"([A-Za-z_0-9]+)\"").search_all(listed.get_string(1)):
			view.append(hit.get_string(1))
	var member := RegEx.create_from_string("^(?:@export[^\n]*? )?(?:static )?(?:func|var) ([A-Za-z_0-9]+)")
	for line in text.split("\n"):
		var hit: RegExMatch = member.search(line)
		if hit == null:
			continue
		var name: String = hit.get_string(1)
		if not view.has(name) and not FIXED.has(name) and not names.has(name) and not name.begins_with("_init"):
			names.append(name)
	return names


## The body's own members read in `path` (in its functions `only`, or everywhere with none),
## counted into `counts` and named into `found`.
func _scan(path: String, only: Array, counts: Dictionary[String, int], found: Dictionary[String, PackedStringArray]) -> void:
	_scan_text(path, FileAccess.get_file_as_string(path), only, counts, found)


## `_scan` of the script `text` (named `path`).
func _scan_text(path: String, text: String, only: Array, counts: Dictionary[String, int], found: Dictionary[String, PackedStringArray]) -> void:
	var lines: PackedStringArray = text.split("\n")
	var typed := RegEx.create_from_string("\\b([A-Za-z_0-9]+)(?:: Actor\\b(?!\\.)| := [^#]* as Actor\\b)")
	var func_start := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	var asked := RegEx.create_from_string("(?<![A-Za-z_0-9])([A-Za-z_0-9]+)\\.([A-Za-z_0-9]+)\\b")
	var cast := RegEx.create_from_string("as Actor\\)\\.([A-Za-z_0-9]+)\\b")
	var kept := _kept_pattern()
	# The names typed as the body: the script's members (a look's `actor` is its base's), then each
	# function's own.
	var members: Dictionary[String, bool] = {}
	if text.contains("\nextends ActorLook"):
		members["actor"] = true
	var function: String = ""
	for line in lines:
		if func_start.search(line) != null:
			function = "x"
		if function.is_empty():
			for hit in typed.search_all(line):
				members[hit.get_string(1)] = true
			for hit in kept.search_all(line):
				members[hit.get_string(1)] = false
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
		for hit in kept.search_all(line):
			names[hit.get_string(1)] = false
		if function.is_empty() or (not only.is_empty() and not only.has(function)):
			continue
		var here: PackedStringArray = PackedStringArray()
		for hit in asked.search_all(line):
			if not names.has(hit.get_string(1)):
				continue
			if not names[hit.get_string(1)]:
				# Asked of a part of the body the view keeps: whatever it asks is the body's.
				here.append("%s.%s" % [hit.get_string(1), hit.get_string(2)])
			elif _api.has(hit.get_string(2)):
				here.append(hit.get_string(2))
		for hit in cast.search_all(line):
			if _api.has(hit.get_string(1)):
				here.append(hit.get_string(1))
		if not here.is_empty():
			counts[path] = int(counts.get(path, 0)) + here.size()
			var list: PackedStringArray = found.get(path, PackedStringArray())
			list.append("%s:%d (%s: %s)" % [path.get_file(), at + 1, function, ", ".join(here)])
			found[path] = list
