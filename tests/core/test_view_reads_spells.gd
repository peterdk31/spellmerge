extends "res://tests/support/suite.gd"
## The views read the spell runtime's view, never the runtime (perf plan change 4, T4-10e:
## docs/milestones/perf-plan.md). A tick on a thread of its own writes the runtime, its carriers and
## its jobs while a frame is drawn, so the frame's code (Feel, the HUD, audio, the bodies' looks)
## asks `SpellRuntime.view` (core/spells/spells_view.gd), which is the runtime's own arrays today
## and a copy handed over at the tick's end then.
##
## A static scan, as tests/core/test_view_reads_actors.gd scans for the actor table: every script of
## the view's folders, the looks in the simulation's folders (a script that says `VIEW_ONLY` or
## extends `ActorLook`) and the frame's functions of the simulation's scripts (FRAME_FUNCTIONS) are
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
## Each file is held to a budget (BUDGETS: what is left and why): over it fails, under it fails
## naming the new budget. What is left are the moments (`ViewLater.hear_at`: made in the tick's
## steps, as the event is sent, so they must read the runtime as it is then) and a telegraph lane's
## questions by spell tag, which read the caster's body and the room's walls too (T4-10f).

const SPELLS: String = "res://core/spells/spells.gd"
const VIEWS: Array[String] = ["res://gameplay/feel", "res://hud", "res://core/audio"]
## Where the looks outside the view's folders are.
const LOOK_FOLDERS: Array[String] = ["res://gameplay", "res://core"]
## The frame's functions in the simulation's scripts: the Tick's drawn frame and the bodies' looks pass.
const FRAME_FUNCTIONS: Dictionary[String, Array] = {
	"res://core/sim/tick.gd": ["_process"],
	"res://gameplay/actor/actor.gd": ["step_all_looks", "looks_due", "gd_looks_due", "step_looks_due", "_on_screen"],
}
## The runtime's members that are no read of its live state: its view, and what never changes once
## the game has started (cards and their looks, read from the registry; a staff compiled from card
## ids for the builder, which touches no caster).
const CONTENT: Array[String] = [
	"view", "has_method", "registry", "registry_node",
	"component_name", "component_icon", "component_icon_small", "component_icon_for", "component_stats", "component_description", "component_kind",
	"card_works", "compile_staff", "staff_view", "cast_tree", "_short",
	"look_of", "look_shaders", "still_mote_cards",
]
## The runtime's own questions left in the view's code, by file, each with why.
const BUDGETS: Dictionary[String, int] = {
	# A telegraph lane's questions by spell tag, as it starts (`play`: `carrier_pass`,
	# `carrier_reach`, `carrier_pass_length`, `carrier_landing`, `carrier_radius`, `carrier_lane`)
	# and its landing ring's each frame (`_place_ring`: `carrier_landing`). They read the caster's
	# body (a dash's pass is its body's width), its anchor, its move's goal and the room's walls
	# beside the spell: with the room grid (T4-10f).
	"res://gameplay/feel/lanes.gd": 7,
	# Moments: `_winding_moment` (`carrier_landing`), `_moves_along` (`profile`), `_staff_of_tag`
	# (`staff_of`), both asked by the moments of a carrier's end and a move's, and
	# `_cast_left_moment` (`leaving_cast`, `staff_of`, `aim_origin_of`, `aim_of`).
	"res://gameplay/feel/feel_casts.gd": 7,
	# Moments: `_cue_tag` (`cue_tag`, true only as the event is sent) and `_staff_shown_moment`
	# (`current_tag`, `profile`).
	"res://gameplay/feel/feel_cues.gd": 3,
}

var _api: PackedStringArray = PackedStringArray()


func test_the_views_ask_the_spell_runtimes_view_not_the_runtime() -> void:
	_api = _runtime_api()
	check(_api.has("is_winding") and _api.has("profile") and _api.has("cue_tag") and not _api.has("view"), "the runtime's own questions are read from %s" % SPELLS)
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
			# The runtime's own views (core/spells) are filled by it; they are not readers.
			if path.begins_with("res://core/spells/"):
				continue
			if text.contains("const VIEW_ONLY: bool = true") or text.contains("\nextends ActorLook"):
				_scan(path, [], counts, found)
	for path: String in FRAME_FUNCTIONS:
		_scan(path, FRAME_FUNCTIONS[path], counts, found)
	var left: int = 0
	for path: String in counts:
		left += counts[path]
		var where: String = "; ".join(found[path])
		check(BUDGETS.has(path), "%s asks the spell runtime itself %d times with no budget: ask its view, `SpellRuntime.view` (core/spells/spells_view.gd; perf plan T4-10e): %s" % [path, counts[path], where])
		if BUDGETS.has(path):
			check(counts[path] <= BUDGETS[path], "%s asks the spell runtime itself %d times, over its budget of %d: ask its view, `SpellRuntime.view` (%s)" % [path, counts[path], BUDGETS[path], where])
			check(counts[path] >= BUDGETS[path], "%s asks the spell runtime itself %d times, under its budget of %d: lower BUDGETS[\"%s\"]" % [path, counts[path], BUDGETS[path], path])
	for path: String in BUDGETS:
		if not counts.has(path):
			check(false, "%s asks the spell runtime itself no more: take it out of BUDGETS" % path)
	print("VIEW READS OF THE SPELL RUNTIME: %d left" % left)


## The scan finds each way a view asks the runtime, and passes the view's own.
func test_the_scan_knows_each_way_of_asking() -> void:
	_api = _runtime_api()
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
	_api = _runtime_api()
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
	for path: String in FRAME_FUNCTIONS:
		var text: String = FileAccess.get_file_as_string(path)
		for function: String in FRAME_FUNCTIONS[path]:
			check(text.contains("func %s(" % function), "%s still has the frame's function %s (FRAME_FUNCTIONS; renamed?)" % [path, function])


static func _in_views(path: String) -> bool:
	for folder in VIEWS:
		if path.begins_with(folder + "/"):
			return true
	return false


## The runtime's own functions and members (but its view and CONTENT), by name.
func _runtime_api() -> PackedStringArray:
	var names := PackedStringArray()
	var member := RegEx.create_from_string("^(?:static )?(?:func|var) ([a-z_0-9]+)")
	for line in FileAccess.get_file_as_string(SPELLS).split("\n"):
		var hit: RegExMatch = member.search(line)
		if hit != null and not CONTENT.has(hit.get_string(1)) and not hit.get_string(1).begins_with("_init"):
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


## How many questions the line `line` asks of the runtime itself; `names` are the names that hold
## it there beside `spells` and `_spells`.
func _asked(line: String, names: Dictionary[String, bool] = {}) -> int:
	var who: String = "_?spells"
	for name: String in names:
		who += "|" + name
	var direct := RegEx.create_from_string("\\b(?:%s)\\.([a-z_0-9]+)\\b" % who)
	var named := RegEx.create_from_string("\\b(?:%s)\\.(?:call|get)\\(&?\"([a-z_0-9]+)\"" % who)
	var past := RegEx.create_from_string("\\bCarrier[A-Z][A-Za-z]*\\.of\\(|\\.read_view\\(")
	var here: int = 0
	for ask: RegEx in [direct, named]:
		for hit in ask.search_all(line):
			if _api.has(hit.get_string(1)):
				here += 1
	here += past.search_all(line).size()
	return here


## The names that hold the runtime in `lines` beside `spells` and `_spells`: one typed as it (a
## member, a parameter or a local: `runtime: SpellRuntime`) and one set from a holder
## (`var s: Node = feel.spells`, `_seen = spells`). A name set from the view (`spells.view`,
## `SpellsView.seen_of(spells)`) holds no runtime.
func _holders(lines: PackedStringArray) -> Dictionary[String, bool]:
	var typed := RegEx.create_from_string("\\b([A-Za-z_0-9]+): (?:SpellRuntime|SpellsScript)\\b")
	var set_from := RegEx.create_from_string("^\\s*(?:var )?([A-Za-z_0-9]+)(?:: [A-Za-z_0-9]+)? :?= (?:[a-z_]+\\.)?_?spells(?: as [A-Za-z]+)?\\s*$")
	var names: Dictionary[String, bool] = {}
	for line in lines:
		for hit in typed.search_all(line):
			names[hit.get_string(1)] = true
		var alias: RegExMatch = set_from.search(line)
		if alias != null and alias.get_string(1) != "spells" and alias.get_string(1) != "_spells":
			names[alias.get_string(1)] = true
	return names


## The runtime's own questions asked in `path` (in its functions `only`, or everywhere with none),
## counted into `counts` and named into `found`.
func _scan(path: String, only: Array, counts: Dictionary[String, int], found: Dictionary[String, PackedStringArray]) -> void:
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	var func_start := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	var names: Dictionary[String, bool] = _holders(lines)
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
		var here: int = _asked(line, names)
		if here > 0:
			counts[path] = int(counts.get(path, 0)) + here
			var list: PackedStringArray = found.get(path, PackedStringArray())
			list.append("%s:%d (%s)" % [path.get_file(), at + 1, function])
			found[path] = list
