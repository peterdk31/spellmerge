extends "res://tests/support/suite.gd"
## The views read the spell runtime's view, never the runtime (perf plan change 4, T4-10e:
## docs/milestones/perf-plan.md). A tick on a thread of its own writes the runtime, its carriers and
## its jobs while a frame is drawn, so the frame's code (Feel, the HUD, audio, the bodies' looks)
## asks `SpellRuntime.view` (core/spells/spells_view.gd), which is the runtime's own arrays today
## and a copy handed over at the tick's end then.
##
## A static scan, as tests/core/test_view_reads_actors.gd scans for the actor table: every script of
## the view's folders, the looks in the simulation's folders (a script that says `VIEW_ONLY` or
## extends `ActorLook`) and the frame's functions of the simulation's scripts (ViewReads.FRAME_FUNCTIONS) are
## read for a question asked of the runtime itself:
##
## - a member of the runtime's own (its functions and members, read from core/spells/spells.gd) asked
##   of a name that holds it (`spells`, `_spells`, also through `feel.` or `actor.`, and any name the
##   file types as the runtime, `runtime: SpellRuntime`, or sets from one, `var s := feel.spells`),
##   by its name
##   (`spells.is_winding(`) or through `call` or `get` (`spells.call("is_winding"`,
##   `spells.get(&"cue_tag")`); `.view` is the way through, and handing the runtime on whole is no
##   read;
## - a carrier or a job of it reached past the view: `CarrierBeam.of(`, `.carrier(&"beam")`,
##   `.poses()`, `.plow()`, `read_stand_ins(`, a carrier's `.read_view(`.
##
## CONTENT is what never changes once the game has started (a card's name, icon, numbers and look, a
## staff compiled for the builder): asked of the runtime still, with no copy to make.
##
## What may stay is a named allowance (ALLOWED: its category, file, function and exact count;
## tests/support/view_reads.gd, "The rule"): here only moments (`ViewLater.hear_at`: made in the
## tick's steps, as the event is sent, so they must read the runtime as it is then). Anything else
## is a plain frame read and fails with its file, its line and the view to ask. A telegraph lane's
## questions of its caster's body (a dash's width, a leap's landing) are the view's since T4-10g.
##
## The scan also follows a cast (`(x as SpellRuntime).is_winding`), a member named by a name it
## cannot read (`spells.call(NAME)`: counted) and a carrier a view keeps (a name typed as a carrier's
## class, `var _beams: CarrierBeam`: whatever is asked of it counts). What it does not see: a
## runtime handed on whole to a function that asks it under a name with no type (an `Object`).

const SPELLS: String = "res://core/spells/spells.gd"
const ViewReads := preload("res://tests/support/view_reads.gd")
## The runtime's members that are no read of its live state: its view, and what never changes once
## the game has started (cards and their looks, read from the registry; a staff compiled from card
## ids for the builder, which touches no caster).
const CONTENT: Array[String] = [
	"view", "has_method", "registry", "registry_node",
	"component_name", "component_icon", "component_icon_small", "component_icon_for", "component_stats", "component_level_line", "component_description", "component_kind",
	"card_works", "compile_staff", "staff_view", "cast_tree", "_short",
	"look_of", "look_shaders", "still_mote_cards", "hole_cards", "glow_cards",
]
const ASKS: String = "asks the spell runtime itself"
const FIX: String = "ask its view, `SpellRuntime.view` (core/spells/spells_view.gd; perf plan T4-10e)"
## The carriers' classes that are no carrier (their numbers and tags: content).
const NO_CARRIER: Array[String] = ["CarrierCard", "CarrierTraits", "CarrierNumbers"]
## The runtime's own questions left in the view's code: the named allowances.
const ALLOWED: Dictionary[String, Dictionary] = {
	ViewReads.MOMENT: {
		# `_winding_moment` (`carrier_landing` and, since T4-11f, `carrier_pass`, as the wind-up is sent), `_moves_along` (`profile`)
		# and `_staff_of_tag` (`staff_of`), the helpers of the moments of a carrier shown and a
		# move ended, `_cast_left_moment` (`leaving_cast`, `staff_of`, `leaving_origin`, `leaving_aim`), `_left_behind_moment`
		# (`staff_of`: the staff whose ghost stays, as its caster holds it when it is sent), and
		# `_interrupted_moment` (`aim_origin_of`, `aim_of`: where a broken wind-up's staff was), and
		# `_spell_cast_moment` (`leaving_colours`: the colours of a seat's cast leaving).
		"res://gameplay/feel/feel_casts.gd": {"_winding_moment": 2, "_moves_along": 1, "_staff_of_tag": 1, "_cast_left_moment": 4, "_left_behind_moment": 1, "_interrupted_moment": 2, "_spell_cast_moment": 1},
		# `_cue_tag` (`cue_tag`, true only as the event is sent: the moments' helper) and
		# `_staff_shown_moment` (`current_tag`, `profile`).
		"res://gameplay/feel/feel_cues.gd": {"_cue_tag": 1, "_staff_shown_moment": 2},
		# How heavy the cast is that leaves and its tint (`leaving_cast`, `leaving_colours`), and whether it leaves a spot its
		# body has left (`leaves_a_spot`, true only as the event is sent): the staff in the hand does not kick then.
		"res://gameplay/player/staff_look.gd": {"_cast_left_moment": 3},
		# `_winding_moment` (`carrier_ways`, `carrier_pace`, `carrier_ease`, `flower_beds`: where the rows of a cast that winds up will
		# fly, how fast, and the beds in their way), and `_shown_moment` (`flower_beds`, as its boss is announced).
		"res://gameplay/ai/furrow_look.gd": {"_winding_moment": 4, "_shown_moment": 1},
		# `_swept_moment` (`carrier_ways`, `carrier_pace`, `carrier_ease`: where the shots of a row that winds up will fly, and how fast).
		"res://gameplay/ai/swept_look.gd": {"_swept_moment": 3},
		# `_winding_moment` (`is_standing`, `profile`, `carrier_reach`: how many beams a planted staff winds up, and how long).
		"res://gameplay/actor/stand_beams.gd": {"_winding_moment": 3},
	},
}

var _api: PackedStringArray = PackedStringArray()


func before_each() -> void:
	super.before_each()
	_api = _runtime_api()


func test_the_views_ask_the_spell_runtimes_view_not_the_runtime() -> void:
	check(_api.has("is_winding") and _api.has("profile") and _api.has("cue_tag") and not _api.has("view"), "the runtime's own questions are read from %s" % SPELLS)
	var reads: Array[Array] = []
	var frame: Dictionary[String, Array] = ViewReads.frame_scripts(["res://core/spells/"])
	for path: String in frame:
		reads.append_array(_reads_of(path, FileAccess.get_file_as_string(path), frame[path]))
	ViewReads.hold(self, reads, ALLOWED, "VIEW READS OF THE SPELL RUNTIME", ASKS, FIX)
	for problem in ViewReads.moment_problems(ALLOWED):
		check(false, problem)


## The mutation check: a scratch frame read of each kind is caught, each a failure with its file,
## its line and the view to ask, and the view's own way passes.
func test_a_scratch_frame_read_of_each_kind_is_caught() -> void:
	var text: String = "\n".join([
		"extends Node2D",
		"var _rings: CarrierPulse = null",
		"func step(delta: float) -> void:",
		"\tvar left: float = spells.cooldown_left(actor, staff)",
		"\tvar wide: float = float(spells.call(\"carrier_pass\", tag, caster))",
		"\tvar unread: Variant = feel.spells.call(NAME, caster)",
		"\tvar s := feel.spells",
		"\tif s.is_winding(caster, staff):",
		"\t\tvar at: Vector3 = (spells as SpellRuntime).carrier_landing(tag, caster)",
		"\tvar beams: CarrierBeam = CarrierBeam.of(spells)",
		"\tvar count: int = _rings.ring_count() + beams.beam_slots()",
		"\t_spells.read_stand_ins(_view)",
		"func fine() -> void:",
		"\tvar seen: SpellsView = spells.view",
		"\tvar wide: float = seen.carrier_pass(tag, caster) + float(_seen.call(\"carrier_pass\", tag, caster))",
		"\tvar icon: Texture2D = spells.component_icon_for(id, side)",
		"\t_lanes.spells = spells",
		"\tvar look: int = Carrier.LOOK_PORTAL",
	])
	var reads: Array[Array] = _reads_of("res://gameplay/feel/scratch.gd", text, [])
	var lines: Array[int] = []
	for found: Array in reads:
		lines.append(found[1] as int)
	check_equal(lines, [4, 5, 6, 8, 9, 10, 11, 11, 12] as Array[int], "each scratch read is found at its line, and the view's own way is none (%s)" % [reads])
	var problems: PackedStringArray = ViewReads.problems(reads, {}, ASKS, FIX)
	check_equal(problems.size(), reads.size(), "each is a failure: no allowance names it")
	for at in problems.size():
		check(problems[at].contains("scratch.gd:%d" % lines[at]) and problems[at].contains("plain frame read") and problems[at].contains("SpellRuntime.view"), "the failure names the file, the line and the view to ask: %s" % problems[at])


## The scan finds each way a view asks the runtime, and passes the view's own.
func test_the_scan_knows_each_way_of_asking() -> void:
	for line: String in [
		"	var left: float = spells.cooldown_left(actor, staff)",
		"	if bool(spells.call(\"is_winding\", caster, staff)):",
		"	var way: Vector2 = feel.spells.call(&\"aim_of\", caster)",
		"	var tag: Variant = feel.spells.get(&\"cue_tag\")",
		"	var beams: Object = spells.call(&\"carrier\", &\"beam\")",
		"	var rings: CarrierPulse = CarrierPulse.of(spells as SpellRuntime)",
		"	_poses = actor.spells.poses()",
		"	_spells.read_stand_ins(_view)",
		"	portals.read_view(_portal_view)",
		"	var staff: StaffBase = runtime.staff_of(caster, 0)",
	]:
		check_equal(_asked(line, {"runtime": true}), 1, "a read of the runtime: %s" % line.strip_edges())
	for line: String in [
		"	var seen: SpellsView = spells.view",
		"	_poses = actor.spells.view.poses",
		"	var left: float = seen.cooldown_left(actor, staff)",
		"	if spells == null or not spells.has_method(&\"look_of\"):",
		"	var look: CardLook = spells.call(&\"look_of\", carrier_card, drawer) as CardLook",
		"	var icon: Texture2D = _spells.component_icon_for(id, side)",
		"	_lanes.spells = spells",
		"	var seen: Object = SpellsView.seen_of(feel.spells)",
	]:
		check_equal(_asked(line), 0, "no read of the runtime: %s" % line.strip_edges())


## A name set from the runtime is followed, and the frame's functions the scan names are there.
func test_the_scan_follows_a_name_set_from_the_runtime() -> void:
	var names: Dictionary[String, bool] = _holders(PackedStringArray([
		"	var s: Node = feel.spells",
		"	_held_runtime = spells",
		"	var runtime: SpellRuntime = null",
		"	var seen: Object = SpellsView.seen_of(feel.spells)",
		"	var view: SpellsView = spells.view",
		"	_lanes.spells = spells",
	]))
	check(names.has("s") and names.has("_held_runtime") and names.has("runtime"), "a local, a member and a typed name hold the runtime: %s" % [names.keys()])
	check(not names.has("seen") and not names.has("view"), "a name set from the view holds none")
	check_equal(_asked("	if s.is_winding(caster, staff):", names), 1, "a question asked of the alias is a read of the runtime")
	check_equal(_asked("	if seen.is_winding(caster, staff):", names), 0, "and one asked of the view is none")
	for path: String in ViewReads.FRAME_FUNCTIONS:
		var text: String = FileAccess.get_file_as_string(path)
		for function: String in ViewReads.FRAME_FUNCTIONS[path]:
			check(text.contains("func %s(" % function), "%s still has the frame's function %s (ViewReads.FRAME_FUNCTIONS; renamed?)" % [path, function])


## The runtime's own functions and members (but its view and CONTENT), by name.
func _runtime_api() -> PackedStringArray:
	return ViewReads.api_of(SPELLS, CONTENT)


## How many questions the line `line` asks of the runtime itself (`_whats`).
func _asked(line: String, names: Dictionary[String, bool] = {}) -> int:
	return _whats(line, names).size()


## The questions the line `line` asks of the runtime itself, each by what it asks; `names` are the
## names that hold the runtime there beside `spells` and `_spells` (true), and those that hold a
## carrier (false: whatever is asked of one counts).
func _whats(line: String, names: Dictionary[String, bool] = {}) -> PackedStringArray:
	var who: String = "_?spells"
	var kept: String = ""
	for name: String in names:
		if names[name]:
			who += "|" + name
		else:
			kept += ("|" if not kept.is_empty() else "") + name
	var direct := RegEx.create_from_string("(?<![A-Za-z_0-9])(?:%s)\\.([a-z_0-9]+)\\b" % who)
	var cast := RegEx.create_from_string("as (?:SpellRuntime|SpellsScript)\\)\\.([a-z_0-9]+)\\b")
	var past := RegEx.create_from_string("\\bCarrier[A-Z][A-Za-z]*\\.of\\(|\\.read_view\\(")
	var out := PackedStringArray()
	for hit in direct.search_all(line):
		var member: String = hit.get_string(1)
		if member == "call" or member == "get":
			# Named through `call` or `get`: by its name, or by one the scan cannot read.
			var named: String = ViewReads.named_at(line, hit.get_end())
			if named == "?":
				out.append("%s(a name the scan cannot read)" % member)
			elif _api.has(named):
				out.append(named)
		elif _api.has(member):
			out.append(member)
	for hit in cast.search_all(line):
		if _api.has(hit.get_string(1)):
			out.append(hit.get_string(1))
	for hit in past.search_all(line):
		out.append(hit.get_string(0))
	if not kept.is_empty():
		for hit in RegEx.create_from_string("(?<![A-Za-z_0-9.])(%s)\\.([a-z_0-9]+)\\b" % kept).search_all(line):
			if hit.get_string(2) != "read_view":
				out.append("%s.%s (a carrier kept)" % [hit.get_string(1), hit.get_string(2)])
	return out


## The names that hold the runtime in `lines` beside `spells` and `_spells` (true): one typed as it
## (a member, a parameter or a local: `runtime: SpellRuntime`) and one set from a holder
## (`var s: Node = feel.spells`, `var s := feel.spells`, `_seen = spells`). A name set from the
## view (`spells.view`, `SpellsView.seen_of(spells)`) holds no runtime. And the names that hold a
## carrier (false): one typed as a carrier's class.
func _holders(lines: PackedStringArray) -> Dictionary[String, bool]:
	var typed := RegEx.create_from_string("\\b([A-Za-z_0-9]+): (?:SpellRuntime|SpellsScript)\\b")
	var carrier := RegEx.create_from_string("\\b([A-Za-z_0-9]+)(?:: (Carriers?(?:[A-Z][A-Za-z]*)?)\\b(?!\\.)| := (Carrier[A-Z][A-Za-z]*)\\.of\\()")
	var set_from := RegEx.create_from_string("^\\s*(?:var )?([A-Za-z_0-9]+)(?:: [A-Za-z_0-9]+)? :?= (?:[a-z_]+\\.)?_?spells(?: as [A-Za-z]+)?\\s*$")
	var names: Dictionary[String, bool] = {}
	for line in lines:
		if line.strip_edges().begins_with("#"):
			continue
		for hit in carrier.search_all(line):
			var type: String = hit.get_string(2) if not hit.get_string(2).is_empty() else hit.get_string(3)
			if not NO_CARRIER.has(type):
				names[hit.get_string(1)] = false
		for hit in typed.search_all(line):
			names[hit.get_string(1)] = true
		var alias: RegExMatch = set_from.search(line)
		if alias != null and alias.get_string(1) != "spells" and alias.get_string(1) != "_spells":
			names[alias.get_string(1)] = true
	return names


## The runtime's own questions asked in the script `text` at `path` (in its functions `only`, or
## everywhere with none), each a `ViewReads.read`.
func _reads_of(path: String, text: String, only: Array) -> Array[Array]:
	var out: Array[Array] = []
	var names: Dictionary[String, bool] = _holders(text.split("\n"))
	for row: Array in ViewReads.lines_of_text(text, only):
		for what in _whats(row[2] as String, names):
			out.append(ViewReads.read(path, row[0] as int, row[1] as String, what))
	return out
