extends "res://tests/support/suite.gd"
## The views read the simulation's small things through their views too (perf plan change 4,
## T4-10f: docs/milestones/perf-plan.md): Combat's statuses and health (`Combat.view`,
## gameplay/combat/combat_view.gd), the room grid's live answers (`RoomGrid.view`,
## core/projectiles/room_grid_view.gd), single shots (`ProjectileManager.shot_view`), and no other
## area of the simulation at all. A tick on a thread of its own writes these while a frame is drawn.
##
## A static scan of the frame's code (tests/support/view_reads.gd: the view's folders, the looks,
## the frame's functions of the simulation's scripts), as tests/core/test_view_reads_actors.gd
## scans for the actor table. Each line is read for:
##
## - `combat`: a member of Combat's own asked of a name that holds it (`combat`, `_combat`, `Combat`, also
##   through `feel.` or `actor.`, a name typed `CombatScript`), by its name or through `call` or
##   `get` (`feel.combat.call("status_left"`: Feel holds Combat untyped);
## - the room grid, a member of its own asked of a name that holds it (`grid`, `_grid`,
##   `_room_grid`, a name typed `RoomGrid`, or straight off `.grid()`), in three kinds:
##   `grid_live`, what a tick's steps change (LIVE: the seals, the sleep, the shut mouths);
##   `grid_places`, the places (PLACES: laid once a biome, as the room is built, and fixed in a
##   fight); `grid_walls`, everything else, which reads the wall grid (the room's walls and holes
##   are laid once a room, but the solid shots' counts are written in the same bytes each tick);
## - `shots`: a member of the projectile manager's own asked of a name that holds it
##   (`projectiles`, `_projectiles`, a name typed as the manager) but its views (`shot_view`,
##   `hit_view`) and its grid;
## - `writes`: the same, set (`projectiles.tail_births_cap = 0`) or a call that writes (WRITERS): the
##   frame writing what a step reads;
## - `areas`: any other area of the simulation by its autoload's name (`Flow.`, `/root/Flow`).
##
## Each kind is held to a budget by file (BUDGETS: what is left and why): over it fails, under it
## fails naming the new budget. T4-10g holds them at 0, or says what stays and why.
##
## A view also writes a node's own drawn properties, which are no member of a simulation script
## (a body's `visible`, set where nobody has seen yet: gameplay/feel/unseen_standing.gd). That is
## the frame's alone only while no step reads it back, so the other way is held too
## (`test_no_step_reads_what_a_view_shows`): outside the frame's scripts, no script of the
## simulation's folders reads a node's `visible` (SHOWN_READS: none).
##
## What the scan does not see: a function of the manager's own `VIEW` list reading the manager's
## members by their bare names (the shots' drawing: perf plan T4-10a, "left"); a grid or a manager
## kept under another name with no type; a member named through a constant (`call(NAME)`). A typed
## name holds for its whole file, and a line's trailing comment is read too: both can only count
## too much.

const ViewReads := preload("res://tests/support/view_reads.gd")
const COMBAT: String = "res://gameplay/combat/combat.gd"
const GRID: String = "res://core/projectiles/room_grid.gd"
const MANAGER: String = "res://core/projectiles/projectile_manager.gd"
## The views themselves, which read what they copy.
const VIEW_SCRIPTS: Array[String] = [
	"res://gameplay/combat/combat_view.gd",
	"res://core/projectiles/room_grid_view.gd",
	"res://core/projectiles/shot_view.gd",
]
## The grid's answers a tick's steps change.
const LIVE: Array[String] = ["is_sealed", "is_awake", "sealed_at", "is_shut_mouth"]
## The grid's places: laid as a biome is built, fixed in a fight.
const PLACES: Array[String] = ["places", "place_rect", "place_at", "whole_places", "place_origin", "place_columns", "place_rows"]
## The manager's members that are no read of its shots: its views, its grid (counted by member), its
## services.
const MANAGER_OPEN: Array[String] = ["shot_view", "hit_view", "grid", "events", "has_method"]
## The manager's functions that write what a step reads or the drawing draws by (a body numbered,
## a batch mirrored, the tails' pool).
const WRITERS: Array[String] = ["register_body", "mirror_batch", "set_tailless_pool"]
## The other areas of the simulation, by their autoloads' names: no view names one.
const AREAS: Array[String] = ["Flow", "Cover", "Items", "Rewards", "Coop", "Entities", "Run", "Difficulty"]

## What is left in the frame's code, by kind and file, each with why.
const BUDGETS: Dictionary[String, Dictionary] = {
	"combat": {
		# A moment: `_downed_moment` (`home_actor_of`, `downed_note_of`). (`_status_moment` hands
		# Combat itself to `_status_of`, which the frame's poll hands the view.)
		"res://gameplay/feel/feel_statuses.gd": 2,
	},
	# The seals, the sleep and the shut mouths are asked of the grid's view (`RoomGrid.view`).
	"grid_live": {
	},
	"grid_walls": {
		# The mouths of a room, found once as the places are laid (`has_mouths`, `is_mouth`).
		"res://gameplay/feel/mouth_looks.gd": 4,
		# A place's floor on the map, drawn once a place (`cell_at`, `is_hole`).
		"res://gameplay/feel/party_map_view.gd": 2,
		# The floor marks' walls, once a room (`wall_image`).
		"res://gameplay/feel/spectacle.gd": 1,
		# Where the void's edge shows (`cell_at`), asked for the motes given off each frame.
		"res://gameplay/feel/void_edges.gd": 1,
	},
	# The places: how many, their rectangles, the place of a point and the squares (PLACES). Laid as
	# a biome is built and fixed in a fight; `whole_places` is worked out at the tick's end
	# (`RoomGrid.hand_view`) where it is due, so the frame that asks writes nothing.
	"grid_places": {
		"res://gameplay/feel/air_motes.gd": 1,
		"res://gameplay/feel/feel.gd": 1,
		"res://gameplay/feel/foe_markers.gd": 3,
		"res://gameplay/feel/kind_air.gd": 2,
		"res://gameplay/feel/marks.gd": 8,
		"res://gameplay/feel/mote_regions.gd": 10,
		"res://gameplay/feel/mouth_looks.gd": 3,
		"res://gameplay/feel/mouth_symbols.gd": 4,
		"res://gameplay/feel/party_map_view.gd": 4,
		"res://gameplay/feel/room_hearing.gd": 5,
		"res://gameplay/feel/room_tints.gd": 2,
		"res://gameplay/feel/spectacle.gd": 1,
		"res://gameplay/feel/unseen_dark.gd": 2,
		"res://gameplay/feel/unseen_rooms.gd": 2,
		"res://gameplay/feel/void_backdrop.gd": 1,
		"res://core/projectiles/draw_regions.gd": 10,
	},
	"shots": {
		# `_read_hit_rows` (`hand_hits`): the rows written outside a tick handed to the view's table
		# before it is read (a manager no Tick steps, a test's rows written by hand, Combat's rows
		# of a test's own stepping). In the game the Tick has handed them all at the tick's end and
		# this does nothing; a thread must not call it from the frame (perf plan T4-11).
		"res://gameplay/feel/feel.gd": 1,
		# A moment's `anchor_of` (a cue's or an ended carrier's caster, as its event is sent).
		"res://gameplay/feel/feel_cues.gd": 1,
		# Moments, each read as its event is sent (`_told`, `_impact_moment`, `_expired_moment`,
		# `_deflected_moment`, `_blocked_moment`, `_death_moment`: the tick's hit table's `told`, the
		# `impact_*` of the hit being told, and the shot's own numbers).
		"res://gameplay/feel/feel_hits.gd": 22,
		# A moment: `_reaction_moment` (the shot's tag and look).
		"res://gameplay/feel/feel_statuses.gd": 2,
		# A moment (`_wall_moment`: `sim_time`).
		"res://gameplay/feel/spectacle.gd": 1,
	},
	# The frame writes the manager nowhere: its switches of the drawing are the view's own
	# (`ShotView`: `spark_motes`, `light_rows_wanted`, `texture`, `watch_body`).
	"writes": {
	},
	# Feel, the HUD and the audio reach no other area: they hear events.
	"areas": {
	},
}
## The simulation's folders (AGENTS.md, "The simulation is state by default": every script under
## `gameplay` but Feel's is simulation; `test_no_step_reads_what_a_view_shows`), and the reads of a node's
## `visible` left in their scripts outside the frame's, by file: none.
const SIM_FOLDERS: Array[String] = ["res://core/actors", "res://core/projectiles", "res://core/spells", "res://core/sim", "res://gameplay"]
const SHOWN_READS: Dictionary[String, int] = {
}
## What each kind is called in a failure, and the way to read instead.
const WORDS: Dictionary[String, Array] = {
	"combat": ["asks Combat itself", "ask its view, `Combat.view` (gameplay/combat/combat_view.gd; perf plan T4-10f)"],
	"grid_live": ["asks the room grid's live answers", "ask its view, `RoomGrid.view` (core/projectiles/room_grid_view.gd; perf plan T4-10f)"],
	"grid_walls": ["reads the room grid's walls", "left for T4-10g (the wall grid is not copied a tick; perf plan T4-10f)"],
	"grid_places": ["asks the room grid's places", "left for T4-10g (fixed in a fight; perf plan T4-10f)"],
	"shots": ["asks the projectile manager itself", "ask its view, `shot_view` (core/projectiles/shot_view.gd; perf plan T4-10f)"],
	"writes": ["writes the projectile manager", "left for T4-10g (a look's switch is this machine's, never a command; perf plan T4-10f)"],
	"areas": ["names an area of the simulation", "hear its events (`ViewLater`), or give it a view (perf plan T4-10)"],
}

var _combat: PackedStringArray = PackedStringArray()
var _grid: PackedStringArray = PackedStringArray()
var _manager: PackedStringArray = PackedStringArray()


func before_each() -> void:
	super.before_each()
	_combat = ViewReads.api_of(COMBAT, ["view", "has_method"])
	_grid = ViewReads.api_of(GRID, ["view"])
	_manager = ViewReads.api_of(MANAGER, MANAGER_OPEN)


func test_the_views_ask_the_simulations_views() -> void:
	check(_combat.has("status_left") and _combat.has("health_of") and not _combat.has("view"), "Combat's own questions are read from %s" % COMBAT)
	check(_grid.has("is_sealed") and _grid.has("cell_at") and _grid.has("place_at") and not _grid.has("view"), "the grid's own questions are read from %s" % GRID)
	check(_manager.has("get_shield_of") and _manager.has("tail_births_cap") and not _manager.has("spark_motes") and not _manager.has("shot_view"), "the manager's own questions are read from %s" % MANAGER)
	var counts: Dictionary[String, Dictionary] = {}
	var found: Dictionary[String, Dictionary] = {}
	for kind: String in BUDGETS:
		counts[kind] = {} as Dictionary[String, int]
		found[kind] = {} as Dictionary[String, PackedStringArray]
	var frame: Dictionary[String, Array] = ViewReads.frame_scripts(VIEW_SCRIPTS)
	for path: String in frame:
		var names: Dictionary[String, String] = _holders(FileAccess.get_file_as_string(path).split("\n"))
		for row: Array in ViewReads.lines_of(path, frame[path]):
			var here: Dictionary[String, int] = _asked(row[2] as String, names)
			for kind: String in here:
				ViewReads.note(path, row[0] as int, row[1] as String, here[kind], counts[kind], found[kind])
	var words: PackedStringArray = PackedStringArray()
	for kind: String in BUDGETS:
		var left: int = ViewReads.report(self, counts[kind], found[kind], BUDGETS[kind], WORDS[kind][0] as String, WORDS[kind][1] as String, "BUDGETS[\"%s\"]" % kind)
		words.append("%s %d" % [kind, left])
	print("VIEW READS OF THE SIMULATION LEFT: %s" % ", ".join(words))


## A view shows and hides nodes by their own `visible` (a body where nobody has seen yet,
## unseen_standing.gd): the frame's write of a node a step also holds. No step may read it back, or
## the game would follow this machine's picture: outside the frame's scripts, no script of the
## simulation's folders reads `visible`, `is_visible()` or `is_visible_in_tree()`.
func test_no_step_reads_what_a_view_shows() -> void:
	var frame: Dictionary[String, Array] = ViewReads.frame_scripts()
	var counts: Dictionary[String, int] = {}
	var found: Dictionary[String, PackedStringArray] = {}
	for folder in SIM_FOLDERS:
		for path in ViewReads.scripts(folder):
			if frame.has(path) and (frame[path] as Array).is_empty():
				continue
			var number: int = 0
			for line: String in FileAccess.get_file_as_string(path).split("\n"):
				number += 1
				var reads: int = _shown_reads(line)
				if reads > 0:
					ViewReads.note(path, number, "", reads, counts, found)
	ViewReads.report(self, counts, found, SHOWN_READS, "reads a node's `visible`", "a step never reads what a view shows or hides: keep what the game needs as state", "SHOWN_READS")
	for line: String in ["	if body.visible:", "	var shown: bool = not node.is_visible_in_tree() or visible", "	return sprite.is_visible() == on"]:
		check(_shown_reads(line) > 0, "a read: %s" % line.strip_edges())
	for line: String in ["	body.visible = false", "	visible = amount > 0.0", "	staff.visible = visible_now", "	# hidden while not visible", "	multimesh.visible_instance_count = 0"]:
		check_equal(_shown_reads(line), 0, "no read: %s" % line.strip_edges())


## How many times the line `line` reads a node's `visible` (a write, `visible = `, is none).
func _shown_reads(line: String) -> int:
	var code: String = line.get_slice("#", 0)
	return RegEx.create_from_string("(?<![A-Za-z_0-9])(?:visible\\b(?!\\s*=(?!=))|is_visible(?:_in_tree)?\\()").search_all(code).size()


## The scan finds each way a view asks, and passes the views' own.
func test_the_scan_knows_each_way_of_asking() -> void:
	var names: Dictionary[String, String] = _holders(PackedStringArray([
		"func lay(outside: RoomGrid, manager: ProjectileManagerScript) -> void:",
		"	var held: CombatScript = null",
		"	var here := projectiles.grid()",
	]))
	check_equal(names, {"outside": "grid", "manager": "shots", "held": "combat", "here": "grid"}, "a name typed as the grid, the manager or Combat holds it")
	var cases: Dictionary[String, String] = {
		"		if (feel.combat.call(\"status_left\", enemy, id) as float) > 0.0:": "combat",
		"			if actor.combat.has_status(actor, status):": "combat",
		"	var health: float = held.health_of(actor)": "combat",
		"	var note: String = combat.downed_note_of(actor) as String": "combat",
		"				if not grid.is_sealed(place) or _has_place(view, place):": "grid_live",
		"		var shut: bool = grid != null and grid.is_shut_mouth(middle)": "grid_live",
		"	return _grid.is_awake(place)": "grid_live",
		"	var cell: int = outside.cell_at(at)": "grid_walls",
		"	if projectiles.grid().is_hole(at):": "grid_walls",
		"	marks.enter_places(bounds, grid.wall_image(true), 8.0, grid)": "grid_walls",
		"	var free: bool = _room_grid.line_clear(a, b)": "grid_walls",
		"		var place: int = grid.place_at(body.global_position)": "grid_places",
		"		_whole = grid.whole_places().duplicate()": "grid_places",
		"		var charges: int = projectiles.get_shield_of(slot)": "shots",
		"	return feel.projectiles.get_anchor(actor) if feel.projectiles != null else Vector2.INF": "shots",
		"	var at: Vector2 = manager.get_position_of(slot)": "shots",
		"	var half: float = _projectiles.call(&\"get_solid_half_of\", slot)": "shots",
		"		projectiles.tail_births_cap = 0": "writes",
		"	if projectiles.tail_births_cap == 0:": "shots",
		"		_projectiles.work_per_step = 4": "writes",
		"	stirs.step(now, projectiles.spark_births, count, view)": "shots",
		"		projectiles.register_body(look.shader, mesh)": "writes",
		"	var left: float = Combat.status_left(enemy, id)": "combat",
		"	var at: Vector2 = Projectiles.get_anchor(caster)": "shots",
		"	if here.is_sealed(place):": "grid_live",
		"	return room_grid.is_sealed(place)": "grid_live",
		"	var room: int = Flow.current_room()": "areas",
		"	var cover: Node = get_node_or_null(^\"/root/Cover\")": "areas",
	}
	for line: String in cases:
		check_equal(_asked(line, names), {cases[line]: 1}, "a read (%s): %s" % [cases[line], line.strip_edges()])
	for line: String in [
		"	var seen: CombatView = CombatView.of(feel.combat)",
		"	if combat == null or not combat.has_method(\"home_actor_of\"):",
		"				if not grid.view.is_sealed(place) or _has_place(view, place):",
		"	var view: ShotView = projectiles.shot_view",
		"	var charges: int = projectiles.shot_view.get_shield_of(slot)",
		"		projectiles.shot_view.spark_motes = on",
		"		_projectiles.shot_view.light_rows_wanted = true",
		"		projectiles.shot_view.watch_body(body, true)",
		"		projectiles.shot_view.texture = preset.bolt_texture",
		"	var grid: RoomGrid = projectiles.grid() if projectiles != null else null",
		"	if projectiles != null and projectiles.events == events:",
		"	kind_air.lay(grid)",
		"	_lanes.projectiles = projectiles",
		"	var cover: float = Cover.FRAMES",
	]:
		check_equal(_asked(line, names), {}, "no read: %s" % line.strip_edges())
	for path: String in ViewReads.FRAME_FUNCTIONS:
		var text: String = FileAccess.get_file_as_string(path)
		for function: String in ViewReads.FRAME_FUNCTIONS[path]:
			check(text.contains("func %s(" % function), "%s still has the frame's function %s (ViewReads.FRAME_FUNCTIONS; renamed?)" % [path, function])
	for path in VIEW_SCRIPTS:
		check(FileAccess.file_exists(path), "the view script %s is there (VIEW_SCRIPTS; renamed?)" % path)


## The names typed in `lines` as the grid ("grid"), the manager ("shots") or Combat ("combat"),
## beside the usual ones (`_asked`).
func _holders(lines: PackedStringArray) -> Dictionary[String, String]:
	var typed := RegEx.create_from_string("\\b([A-Za-z_0-9]+): (RoomGrid|ProjectileManagerScript|ProjectilesScript|CombatScript)\\b")
	var from_grid := RegEx.create_from_string("\\b([A-Za-z_0-9]+) := [^#]*\\.grid\\(\\)")
	var names: Dictionary[String, String] = {}
	for line in lines:
		for hit in from_grid.search_all(line):
			names[hit.get_string(1)] = "grid"
		for hit in typed.search_all(line):
			var kind: String = "grid" if hit.get_string(2) == "RoomGrid" else ("combat" if hit.get_string(2) == "CombatScript" else "shots")
			names[hit.get_string(1)] = kind
	return names


## The reads the line `line` makes, by kind; `names` are the typed names of its file (`_holders`).
func _asked(line: String, names: Dictionary[String, String]) -> Dictionary[String, int]:
	var who: Dictionary[String, String] = {"combat": "_?combat|Combat", "grid": "_?grid|_?room_grid|grid\\(\\)", "shots": "_?projectiles|Projectiles"}
	for name: String in names:
		who[names[name]] += "|" + name
	var here: Dictionary[String, int] = {}
	for holder: String in who:
		var asks: Array[RegExMatch] = RegEx.create_from_string("(?<![A-Za-z_0-9])(?:%s)\\.([a-z_0-9]+)\\b(\\s*[-+*/]?=(?!=))?" % who[holder]).search_all(line)
		asks.append_array(RegEx.create_from_string("(?<![A-Za-z_0-9])(?:%s)\\.(?:call|get)\\(&?\"([a-z_0-9]+)\"" % who[holder]).search_all(line))
		for hit in asks:
			var member: String = hit.get_string(1)
			var kind: String = ""
			match holder:
				"combat":
					kind = "combat" if _combat.has(member) else ""
				"grid":
					if _grid.has(member):
						kind = "grid_live" if LIVE.has(member) else ("grid_places" if PLACES.has(member) else "grid_walls")
				"shots":
					if _manager.has(member):
						kind = "writes" if WRITERS.has(member) or (hit.get_group_count() > 1 and not hit.get_string(2).is_empty()) else "shots"
			if not kind.is_empty():
				here[kind] = int(here.get(kind, 0)) + 1
	var areas: int = RegEx.create_from_string("(?<![A-Za-z_0-9.])(?:%s)\\.[a-z_]|/root/(?:%s)\\b" % ["|".join(AREAS), "|".join(AREAS)]).search_all(line).size()
	if areas > 0:
		here["areas"] = areas
	return here
