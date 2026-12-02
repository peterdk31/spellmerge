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
## naming the new budget. It does not see a component a view keeps for itself (the staff look's
## `_downed`, the possession ring's `possession`): those are named in the perf plan.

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
	# Moments: `start_position` (the hurt shape's top) and `_damaged_moment` (the health as it was hit).
	"res://gameplay/actor/damage_numbers.gd": 3,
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
	# A prop's states: it hears `state_triggers.entered` (set-up, 3), reads the state after a restore
	# (`sync`, 2) and the hurt shape's size for a state's cue (`show_state`, 2). Left: a prop is still,
	# so its row is written only at the hand-over, and its state is told, not polled.
	"res://gameplay/actor/prop_look.gd": 7,
	# Set-up, once: the dummy's full health. Its step reads Combat (`health_of`, `has_status`), which
	# this scan does not count: with Combat's statuses (T4-10f).
	"res://gameplay/ai/dummy_look.gd": 2,
	# A prop's footprint: its box (`rect_at`) and whether it is solid, of a body with no Mover. The
	# box is fixed; `solid` changes with a prop's state. Left: with the grid's seals (T4-10f).
	"res://gameplay/feel/light_blockers.gd": 3,
	# A spawning body's hurt shape, measured once a size for its top (`size_top`): fixed between
	# `set_size` calls. Left.
	"res://gameplay/feel/spawn_motions/spawn_motion.gd": 3,
}

var _api: PackedStringArray = PackedStringArray()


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
	var text: String = FileAccess.get_file_as_string(path)
	var lines: PackedStringArray = text.split("\n")
	var typed := RegEx.create_from_string("\\b([A-Za-z_0-9]+)(?:: Actor\\b(?!\\.)| := [^#]* as Actor\\b)")
	var func_start := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	var asked := RegEx.create_from_string("(?<![A-Za-z_0-9])([A-Za-z_0-9]+)\\.([A-Za-z_0-9]+)\\b")
	var cast := RegEx.create_from_string("as Actor\\)\\.([A-Za-z_0-9]+)\\b")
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
		if function.is_empty() or (not only.is_empty() and not only.has(function)):
			continue
		var here: PackedStringArray = PackedStringArray()
		for hit in asked.search_all(line):
			if names.has(hit.get_string(1)) and _api.has(hit.get_string(2)):
				here.append(hit.get_string(2))
		for hit in cast.search_all(line):
			if _api.has(hit.get_string(1)):
				here.append(hit.get_string(1))
		if not here.is_empty():
			counts[path] = int(counts.get(path, 0)) + here.size()
			var list: PackedStringArray = found.get(path, PackedStringArray())
			list.append("%s:%d (%s: %s)" % [path.get_file(), at + 1, function, ", ".join(here)])
			found[path] = list
