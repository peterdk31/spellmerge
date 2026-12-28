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
## What may stay is a named allowance (ALLOWED: its category, file, function and exact count;
## tests/support/view_reads.gd, "The rule"): a moment, a set-up hook, and one sender of events.
## Anything else is a plain frame read and fails with its file, its line and the row to read. A
## part of the body a view keeps for itself is seen too (T4-10f, third part): a member or a name
## typed as a component (every script that extends `ActorComponent`) or a `Possession`, or found by
## a component's `of`, and anything asked of it counts (`_downed.x()`, `possession.x()`, a local
## `hurtbox.offset`, a cast `(x as Health).health`); keeping one and asking whether there is one
## do not. A member named through `call` or `get` counts too (by a name the scan cannot read as
## well). What it does not see: a body held under a name with no type (a `Node` from the table).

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
	# Its face among its looks (the hub's dark lifts its eyes over the dark: hub awakening HA5).
	"face",
	# The table's guard counts these (tests/core/test_view_reads_actors.gd).
	"place", "place_of", "local_place", "local_place_of",
]
const ASKS: String = "reads a body's own members"
const FIX: String = "read its view row, `Actor.seen` (gameplay/actor/body_view.gd; perf plan T4-10d)"
## A body's own members left in the view's code: the named allowances.
const ALLOWED: Dictionary[String, Dictionary] = {
	ViewReads.MOMENT: {
		# The way a cast leaves (`aim`).
		"res://gameplay/player/staff_look.gd": {"_cast_left_moment": 1},
		# The staff as it is shown (`butt_position`, `aim`, `muzzle_position`).
		"res://gameplay/feel/feel_cues.gd": {"_staff_shown_moment": 3},
		# `start_position`, the moments' helper (the hurt shape's top as the hit lands: the body's
		# `hurtbox`, and four questions asked of it; and its size), the health as it was hit, and what its
		# Stats say of that hit (`told_times`: a weak spot's or a resisted one).
		"res://gameplay/actor/damage_numbers.gd": {"start_position": 6, "_damaged_moment": 5},
		# The same Stats' word on the elements a boss was struck by (`told_elements`).
		"res://gameplay/actor/boss_presence.gd": {"_damaged_moment": 3},
	},
	ViewReads.SETUP: {
		# It hears its Caster's `cast_done` through `ViewLater` (a signal's hook, no value read), and
		# its Phases' `started` the same way (one read more: perf plan T4-11e, a phase restyles the
		# face after the steps, where `Phases` set it in its step; whether it has phases is its row's).
		"res://gameplay/actor/face.gd": {"setup": 4},
		# It hears its Phases' `started`, and with a manner its Caster's `cast_done` (its recoil).
		"res://gameplay/ai/creature_look.gd": {"setup": 6},
		# It hears its body's `state_triggers.entered`. Its state and its hurt shape's reach are
		# its view row's.
		"res://gameplay/actor/prop_look.gd": {"setup": 3},
		# The dummy's full health, once. (Its step asks Combat's view.)
		"res://gameplay/ai/dummy_look.gd": {"setup": 2},
		# It hooks its body's Health's `changed` and `waits_changed` (a signal's hook, no value read), directly and not
		# through `ViewLater`: it is a sender that runs in the tick (see OTHER below).
		"res://gameplay/actor/boss_presence.gd": {"setup": 6},
	},
	ViewReads.OTHER: {
		# What a boss resists (`boss_elements_told`), its health told as `boss_health_changed`, and whether it waits as `boss_health_waits`, when the boss is shown or a snapshot was
		# restored. No drawn frame reads here: it is a sender of events, run where its body's
		# signals fire (the tick's steps and its end), and a look only by its script. It reads the
		# body as it is then, as a moment does, and stays. Shown and hidden as its body enters and
		# leaves the tree (at the tick's close, or between ticks), it asks whether the body only rests
		# (`is_resting`, dormant pieces: a rest and a wake tell nothing), which no row holds yet then; and whether it is still coming in (`is_spawning`,
		# `BossEntrance`): told as it lands, in the tick, or as a snapshot is restored, before its row says so.
		"res://gameplay/actor/boss_presence.gd": {"_tell_health": 4, "_tell_elements": 2, "show_boss": 2, "hide_boss": 1, "sync": 1},
	},
}

var _api: PackedStringArray = PackedStringArray()
var _kept: RegEx = null
## `(x as Health).y`: a part of the body cast in place.
var _kept_cast: RegEx = null


func before_each() -> void:
	super.before_each()
	_api = _body_api()


func test_the_views_ask_a_bodys_view_row_not_the_body() -> void:
	check(_api.has("aim") and _api.has("is_downed") and _api.has("health") and not _api.has("seen") and not _api.has("_looks"), "the body's own members are read from %s" % ACTOR)
	var reads: Array[Array] = []
	var frame: Dictionary[String, Array] = ViewReads.frame_scripts([ROW])
	for path: String in frame:
		reads.append_array(_reads_of(path, FileAccess.get_file_as_string(path), frame[path]))
	ViewReads.hold(self, reads, ALLOWED, "VIEW READS OF A BODY", ASKS, FIX)
	for problem in ViewReads.moment_problems(ALLOWED):
		check(false, problem)


## The mutation check: a scratch frame read of each kind is caught, each a failure with its file,
## its line and the row to read, and the row's own way passes.
func test_a_scratch_frame_read_of_each_kind_is_caught() -> void:
	var text: String = "\n".join([
		"extends ActorLook",
		"var _mover: Mover = null",
		"func step_look(delta: float) -> void:",
		"\tvar way: Vector2 = actor.aim",
		"\tvar life: float = actor.health.health",
		"\tvar other: Actor = found as Actor",
		"\tif other.is_downed():",
		"\t\tvar speed: float = _mover.speed",
		"\tvar most: float = (part as Health).max_health",
		"\tvar tip: Vector2 = (node as Actor).muzzle_position()",
		"\tvar named: Variant = actor.get(\"aim\")",
		"\tvar unread: Variant = other.call(NAME)",
		"func fine() -> void:",
		"\tvar way: Vector2 = seen.aim + actor.seen.aim",
		"\tvar id: int = actor.id",
		"\tif _mover != null and actor.data != null:",
		"\t\tactor.add_look(self)",
	])
	var reads: Array[Array] = _reads_of("res://gameplay/actor/scratch.gd", text, [])
	var lines: Array[int] = []
	for found: Array in reads:
		lines.append(found[1] as int)
	check_equal(lines, [4, 5, 7, 8, 9, 10, 11, 12] as Array[int], "each scratch read is found at its line, and the row's own way is none (%s)" % [reads])
	var problems: PackedStringArray = ViewReads.problems(reads, {}, ASKS, FIX)
	check_equal(problems.size(), reads.size(), "each is a failure: no allowance names it")
	for at in problems.size():
		check(problems[at].contains("scratch.gd:%d" % lines[at]) and problems[at].contains("plain frame read") and problems[at].contains("Actor.seen"), "the failure names the file, the line and the row to read: %s" % problems[at])


## The scan sees a question asked of a part of the body a view keeps for itself (a member or a
## name typed as a component or a `Possession`, or found by a component's `of`), and passes the
## keeping itself and a look at whether there is one.
func test_the_scan_sees_a_kept_part_of_the_body() -> void:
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
	var reads: Array[Array] = _reads_of("x.gd", text, [])
	check_equal(reads.size(), 4, "the four questions asked of a kept part, and nothing else (%s)" % [reads])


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
		_kept_cast = RegEx.create_from_string("as (%s)\\)\\.([A-Za-z_0-9]+)\\b" % any)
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
	# A property that hands one of the body's own signals is no member (`StateWalk.handed_signals`): a
	# view hears it through `ViewLater`, as before the signals were an object's of their own.
	var handed: PackedStringArray = StateWalk.handed_signals(load(ACTOR) as Script)
	check(handed.has("damaged"), "the body's own signals are found: %s" % [handed])
	var member := RegEx.create_from_string("^(?:@export[^\n]*? )?(?:static )?(?:func|var) ([A-Za-z_0-9]+)")
	for line in text.split("\n"):
		var hit: RegExMatch = member.search(line)
		if hit == null:
			continue
		var name: String = hit.get_string(1)
		if not view.has(name) and not FIXED.has(name) and not handed.has(name) and not names.has(name) and not name.begins_with("_init"):
			names.append(name)
	return names


## The body's own members read in the script `text` at `path` (in its functions `only`, or
## everywhere with none), each a `ViewReads.read`.
func _reads_of(path: String, text: String, only: Array) -> Array[Array]:
	var out: Array[Array] = []
	var lines: PackedStringArray = text.split("\n")
	var typed := RegEx.create_from_string("\\b([A-Za-z_0-9]+)(?:: Actor\\b(?!\\.)| := [^#]* as Actor\\b)")
	var func_start := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	var asked := RegEx.create_from_string("(?<![A-Za-z_0-9])([A-Za-z_0-9]+)\\.([A-Za-z_0-9]+)\\b")
	var cast := RegEx.create_from_string("as Actor\\)\\.([A-Za-z_0-9]+)\\b")
	var kept := _kept_pattern()
	# The names typed as the body: the script's members (a look's `actor` is its base's), then each
	# function's own.
	var members: Dictionary[String, bool] = {}
	if text.contains("\nextends ActorLook") or text.begins_with("extends ActorLook"):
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
			var member: String = hit.get_string(2)
			if not names[hit.get_string(1)]:
				# Asked of a part of the body the view keeps: whatever it asks is the body's.
				here.append("%s.%s" % [hit.get_string(1), member])
			elif member == "call" or member == "get":
				# Named through `call` or `get`: by its name, or by one the scan cannot read.
				var named: String = ViewReads.named_at(line, hit.get_end())
				if named == "?":
					here.append("%s(a name the scan cannot read)" % member)
				elif _api.has(named):
					here.append(named)
			elif _api.has(member):
				here.append(member)
		for hit in cast.search_all(line):
			if _api.has(hit.get_string(1)):
				here.append(hit.get_string(1))
		for hit in _kept_cast.search_all(line):
			here.append("(as %s).%s" % [hit.get_string(1), hit.get_string(2)])
		for what in here:
			out.append(ViewReads.read(path, at + 1, function, what))
	return out
