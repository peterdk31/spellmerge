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
## What may stay of each kind is a named allowance (ALLOWED: its category, file, function and exact
## count; tests/support/view_reads.gd, "The rule"): a moment, a set-up read of a room's walls, the
## grid's places (fixed content). (The one frame's read of the walls that could not be moved, the
## void's edge, reads the void's own grid through the grid's view since T4-11i.)
## Anything else is a plain frame read and fails with its file, its line and the view to ask.
##
## A view also writes a node's own drawn properties, which are no member of a simulation script
## (a body's `visible`, set where nobody has seen yet: gameplay/feel/unseen_standing.gd). That is
## the frame's alone only while no step reads it back, so the other way is held too
## (`test_no_step_reads_what_a_view_shows`): outside the frame's scripts, no script of the
## simulation's folders reads a node's `visible` (SHOWN_READS: none).
##
## The scan also follows a name set from a holder (`var m = feel.projectiles`), a cast
## (`(x as RoomGrid).cell_at`), a member named by a name it cannot read (`combat.call(NAME)`:
## counted), Combat handed on whole to a function (`_status_of(target, feel.combat)`: counted where
## it is handed, since what is asked of it there is asked under a name with no type), the drawing's
## own reads of its manager (`pm.` anywhere in core/projectiles/projectile_draw.gd, but the
## members of the manager's `VIEW` list, which are the drawing's, and DRAW_OPEN) and the manager's
## own members read by their bare names in its frame's functions.
##
## What the scan does not see: a grid or a manager handed on whole to a function that asks it
## under a name with no type; a holder kept in a container. A typed name holds for its whole file,
## and a line's trailing comment is read too: both can only count too much.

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
const PLACES: Array[String] = ["places", "place_rect", "place_at", "whole_places", "place_origin", "place_columns", "place_rows", "places_laid"]
## The manager's members that are no read of its shots: its views, its grid (counted by member), its
## services.
const MANAGER_OPEN: Array[String] = ["shot_view", "hit_view", "grid", "events", "has_method"]
## The manager's functions that write what a step reads or the drawing draws by (a body numbered,
## a batch mirrored, the tails' pool).
const WRITERS: Array[String] = ["register_body", "mirror_batch", "set_tailless_pool"]
## The other areas of the simulation, by their autoloads' names: no view names one.
const AREAS: Array[String] = ["Flow", "Cover", "Items", "Rewards", "Coop", "Entities", "Run", "Difficulty"]

## The drawing's script: a job of the manager's, which it names `pm`.
const DRAW: String = "res://core/projectiles/projectile_draw.gd"
## The manager's members the drawing may read beside the manager's `VIEW` list: its services (the
## native kernel, the batches' nodes: neither is a shot's state).
const DRAW_OPEN: Array[String] = ["_kernel", "_batch_nodes"]
## The manager's members its own frame's functions may name: the drawing and the view.
const MANAGER_FRAME_OPEN: Array[String] = ["_job_draw", "shot_view", "update_draw", "_give_off_sparks", "_give_off_spark", "_process"]

## What is left in the frame's code: the named allowances, by kind.
const ALLOWED: Dictionary[String, Dictionary] = {
	"combat": {
		ViewReads.MOMENT: {
			# `_downed_moment` (`home_actor_of`, `downed_note_of`), and `_status_moment`, which hands
			# Combat itself to `_status_of` (the frame's poll hands it the view).
			"res://gameplay/feel/feel_statuses.gd": {"_downed_moment": 2, "_status_moment": 1},
			# Which way a hit knocks its body: the push it gave, as it lands.
			"res://gameplay/ai/creature_look.gd": {"_damaged_moment": 1},
		},
	},
	# The seals, the sleep and the shut mouths are asked of the grid's view (`RoomGrid.view`).
	"grid_live": {
	},
	# The wall grid is megabytes and is not copied a tick (decided 2026-12-02): a reader reads it
	# once as its room is set up, after the walls are laid.
	"grid_walls": {
		ViewReads.SETUP: {
			# The mouths of a biome, found once after its places are laid (`has_mouths`, `is_mouth`).
			"res://gameplay/feel/mouth_looks.gd": {"_find": 1, "_find_in": 1},
			# (The floor a heavy blow's cracks may lie on, read once as it lands.)
			"res://gameplay/actor/strike_scar.gd": {"_floor_round": 1},
			# A place's floor on the map, read once a place after a laying (`floor_mask`: its places,
			# walls and holes in one ask, 2026-12-11).
			"res://gameplay/feel/party_map_view.gd": {"floor_of": 1},
			# The floor marks' walls, once a room (`wall_image`).
			"res://gameplay/feel/spectacle.gd": {"_read_mark_walls": 1},
		},
		# (Where the void's edge shows, which void_edges.gd asked of the wall grid every frame, is
		# asked of the grid's view now: `RoomGridView.is_void_wall`, the void's own grid, which only
		# a laying writes; perf plan T4-11i.)
	},
	# (mouth_looks.gd and party_map_view.gd one more each since T4-11i: `laid`, the laying's event.)
	# The places: how many, their rectangles, the place of a point and the squares (PLACES). Laid as
	# a biome is built and fixed in a fight; `whole_places` is worked out at the tick's end
	# (`RoomGrid.hand_view`) where it is due, so the frame that asks writes nothing. They may stay
	# direct on the rule that places are laid only when no frame draws (decided 2026-12-02; perf
	# plan, "For T4-11").
	"grid_places": {
		ViewReads.PLACES: {
			# The place a body's look is set up in, once, for its shared texture page (`page_place`).
			"res://gameplay/actor/actor_look.gd": {ViewReads.ANY: 1},
			# (Once a wind-up: the room a planted staff stands in; once a blow: the one it struck in.)
			"res://gameplay/actor/stand_beams.gd": {ViewReads.ANY: 2},
			"res://gameplay/actor/strike_scar.gd": {ViewReads.ANY: 1},
			# (Once a wind-up whose shots will call a strike: the room they fly in.)
			"res://gameplay/actor/strike_rings.gd": {ViewReads.ANY: 2},
			"res://gameplay/feel/air_motes.gd": {ViewReads.ANY: 1},
			"res://gameplay/feel/feel.gd": {ViewReads.ANY: 1},
			"res://gameplay/feel/bed_aim.gd": {ViewReads.ANY: 2},
			"res://gameplay/feel/foe_markers.gd": {ViewReads.ANY: 3},
			"res://gameplay/feel/kind_air.gd": {ViewReads.ANY: 2},
			"res://gameplay/feel/marks.gd": {ViewReads.ANY: 8},
			"res://gameplay/feel/mote_regions.gd": {ViewReads.ANY: 10},
			"res://gameplay/feel/mouth_looks.gd": {ViewReads.ANY: 4},
			"res://gameplay/feel/mouth_symbols.gd": {ViewReads.ANY: 5},
			"res://gameplay/feel/near_places.gd": {ViewReads.ANY: 4},
			# (One more since the last gate: the place an open portal home is in, once a telling: `_read_home`.)
			"res://gameplay/feel/party_map_view.gd": {ViewReads.ANY: 5},
			"res://gameplay/feel/room_hearing.gd": {ViewReads.ANY: 5},
			"res://gameplay/feel/dark_halls.gd": {ViewReads.ANY: 2},
			# The room each candle stands in, four times a second.
			"res://gameplay/feel/hall_candles.gd": {ViewReads.ANY: 1},
			"res://gameplay/feel/room_lights.gd": {ViewReads.ANY: 2},
			"res://gameplay/feel/room_tints.gd": {ViewReads.ANY: 2},
			# The floor a strike lights: its room's, once a strike.
			"res://gameplay/feel/sky_strikes.gd": {ViewReads.ANY: 3},
			"res://gameplay/feel/spectacle.gd": {ViewReads.ANY: 1},
			"res://gameplay/feel/unseen_dark.gd": {ViewReads.ANY: 2},
			"res://gameplay/feel/unseen_rooms.gd": {ViewReads.ANY: 2},
			"res://gameplay/feel/void_backdrop.gd": {ViewReads.ANY: 1},
			"res://core/projectiles/draw_regions.gd": {ViewReads.ANY: 10},
		},
	},
	"shots": {
		ViewReads.MOMENT: {
			# The moments' helper `anchor_of` (a cue's or an ended carrier's caster, as its event is
			# sent).
			"res://gameplay/feel/feel_cues.gd": {"anchor_of": 1},
			# Each read as its event is sent: the tick's hit table's `told` (the moments' helper
			# `_told`), the `impact_*` of the hit being told, and the shot's own numbers.
			"res://gameplay/feel/feel_hits.gd": {"_told": 1, "_impact_moment": 4, "_expired_moment": 7, "_deflected_moment": 1, "_blocked_moment": 4, "_death_moment": 6},
			# The shot's tag and look.
			"res://gameplay/feel/feel_statuses.gd": {"_reaction_moment": 2},
			# `sim_time`.
			"res://gameplay/feel/spectacle.gd": {"_wall_moment": 1},
		},
	},
	# The frame writes the manager nowhere: its switches of the drawing are the view's own
	# (`ShotView`: `spark_motes`, `texture`, `watch_body`).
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
const SHOWN_READS: Dictionary[String, Dictionary] = {
}
## The types a holder is cast to in place (`(x as RoomGrid).cell_at`).
const CASTS: Dictionary[String, String] = {"combat": "CombatScript", "grid": "RoomGrid", "shots": "ProjectileManagerScript|ProjectilesScript"}
## What each kind is called in a failure, and the way to read instead.
const WORDS: Dictionary[String, Array] = {
	"combat": ["asks Combat itself", "ask its view, `Combat.view` (gameplay/combat/combat_view.gd; perf plan T4-10f)"],
	"grid_live": ["asks the room grid's live answers", "ask its view, `RoomGrid.view` (core/projectiles/room_grid_view.gd; perf plan T4-10f)"],
	"grid_walls": ["reads the room grid's walls", "read them once as the room is set up (a set-up allowance), or ask `RoomGrid.view` for what a tick changes: the wall grid is not copied a tick (perf plan T4-10g)"],
	"grid_places": ["asks the room grid's places", "name it under ALLOWED[\"grid_places\"] (the places are fixed content: perf plan T4-10g)"],
	"shots": ["asks the projectile manager itself", "ask its view, `shot_view` (core/projectiles/shot_view.gd; perf plan T4-10f)"],
	"writes": ["writes the projectile manager", "set the view's own switch, `shot_view` (a look's switch is this machine's, never a command; perf plan T4-10f)"],
	"areas": ["names an area of the simulation", "hear its events (`ViewLater`), or give it a view (perf plan T4-10)"],
}

var _combat: PackedStringArray = PackedStringArray()
var _grid: PackedStringArray = PackedStringArray()
var _manager: PackedStringArray = PackedStringArray()
## Every member of the manager's, and its `VIEW` list (the drawing's own).
var _manager_all: PackedStringArray = PackedStringArray()
var _manager_view: PackedStringArray = PackedStringArray()


func before_each() -> void:
	super.before_each()
	_combat = ViewReads.api_of(COMBAT, ["view", "has_method"])
	_grid = ViewReads.api_of(GRID, ["view"])
	_manager = ViewReads.api_of(MANAGER, MANAGER_OPEN)
	_manager_all = ViewReads.api_of(MANAGER)
	_manager_view = PackedStringArray()
	var listed: RegExMatch = RegEx.create_from_string("(?m)^const VIEW: Array\\[StringName\\] = \\[(.*)\\]").search(FileAccess.get_file_as_string(MANAGER))
	if listed != null:
		for hit in RegEx.create_from_string("&\"([A-Za-z_0-9]+)\"").search_all(listed.get_string(1)):
			_manager_view.append(hit.get_string(1))


func test_the_views_ask_the_simulations_views() -> void:
	check(_combat.has("status_left") and _combat.has("health_of") and not _combat.has("view"), "Combat's own questions are read from %s" % COMBAT)
	check(_grid.has("is_sealed") and _grid.has("cell_at") and _grid.has("place_at") and not _grid.has("view"), "the grid's own questions are read from %s" % GRID)
	check(_manager.has("get_shield_of") and _manager.has("tail_births_cap") and not _manager.has("spark_motes") and not _manager.has("shot_view"), "the manager's own questions are read from %s" % MANAGER)
	check(_manager_view.has("tail_births_cap") and _manager_view.has("drawn") and not _manager_view.has("_pos"), "the drawing's own members are read from the manager's VIEW list")
	var reads: Dictionary[String, Array] = {}
	for kind: String in ALLOWED:
		reads[kind] = [] as Array[Array]
	var frame: Dictionary[String, Array] = ViewReads.frame_scripts(VIEW_SCRIPTS)
	for path: String in frame:
		_reads_of(path, FileAccess.get_file_as_string(path), frame[path], reads)
	print("VIEW READS OF THE SIMULATION, by kind:")
	for kind: String in ALLOWED:
		ViewReads.hold(self, reads[kind] as Array[Array], ALLOWED[kind], "  %s" % kind, WORDS[kind][0] as String, WORDS[kind][1] as String, "ALLOWED[\"%s\"]" % kind)
		for problem in ViewReads.moment_problems(ALLOWED[kind], "ALLOWED[\"%s\"]" % kind):
			check(false, problem)


## The reads of the script `text` at `path` (in its functions `only`, or everywhere with none),
## each a `ViewReads.read`, into `reads` by kind: what each line asks (`_asked`), and, for the
## drawing's script and the manager's own, what they read of the manager (`_draw_asked`,
## `_bare_asked`).
func _reads_of(path: String, text: String, only: Array, reads: Dictionary[String, Array]) -> void:
	var names: Dictionary[String, String] = _holders(text.split("\n"))
	for row: Array in ViewReads.lines_of_text(text, only):
		var here: Dictionary[String, int] = _asked(row[2] as String, names)
		if path == MANAGER:
			_add(here, _bare_asked(row[2] as String))
		for kind: String in here:
			for n in here[kind]:
				(reads[kind] as Array).append(ViewReads.read(path, row[0] as int, row[1] as String, (row[2] as String).strip_edges()))
	if path == DRAW:
		# Every function of the drawing's: its helpers run in the frame too.
		for row: Array in ViewReads.lines_of_text(text, []):
			var here: Dictionary[String, int] = _draw_asked(row[2] as String)
			for kind: String in here:
				for n in here[kind]:
					(reads[kind] as Array).append(ViewReads.read(path, row[0] as int, row[1] as String, (row[2] as String).strip_edges()))


## `more` counted into `into`, by kind.
func _add(into: Dictionary[String, int], more: Dictionary[String, int]) -> void:
	for kind: String in more:
		into[kind] = int(into.get(kind, 0)) + more[kind]


## What the line `line` of the drawing's script reads of its manager (`pm.`), by kind: a member
## that is not the drawing's own (the manager's `VIEW` list) nor a service (DRAW_OPEN) is a shot's
## state read ("shots"), or written ("writes").
func _draw_asked(line: String) -> Dictionary[String, int]:
	var here: Dictionary[String, int] = {}
	for hit in RegEx.create_from_string("(?<![A-Za-z_0-9])pm\\.([a-z_0-9]+)\\b(?:\\[[^\\]]*\\])?(\\s*[-+*/]?=(?!=))?").search_all(line):
		var member: String = hit.get_string(1)
		if not _manager_all.has(member) or _manager_view.has(member) or DRAW_OPEN.has(member):
			continue
		var kind: String = "writes" if not hit.get_string(2).is_empty() else "shots"
		here[kind] = int(here.get(kind, 0)) + 1
	return here


## What the line `line` of the manager's own frame's functions reads of the manager by a bare
## name: a member that is not the drawing's own (its `VIEW` list) nor MANAGER_FRAME_OPEN.
func _bare_asked(line: String) -> Dictionary[String, int]:
	var here: Dictionary[String, int] = {}
	var code: String = line.get_slice("#", 0)
	for hit in RegEx.create_from_string("(?<![A-Za-z_0-9.\"])([a-z_][a-z_0-9]*)\\b").search_all(code):
		var member: String = hit.get_string(1)
		if _manager_all.has(member) and not _manager_view.has(member) and not MANAGER_FRAME_OPEN.has(member):
			here["shots"] = int(here.get("shots", 0)) + 1
	return here


## The mutation check: a scratch frame read of each kind is caught, each a failure with its file,
## its line and the view to ask, and the views' own way passes.
func test_a_scratch_frame_read_of_each_kind_is_caught() -> void:
	var text: String = "\n".join([
		"extends Node2D",
		"func _process(_delta: float) -> void:",
		"\tvar left: float = combat.status_left(enemy, id)",
		"\tvar shown: StringName = _status_of(enemy, feel.combat)",
		"\tif grid.is_sealed(place):",
		"\t\tvar cell: int = grid.cell_at(at)",
		"\tvar place: int = grid.place_at(at)",
		"\tvar charges: int = projectiles.get_shield_of(slot)",
		"\tprojectiles.tail_births_cap = 0",
		"\tprojectiles.merged_turns[slot] = 0",
		"\tvar room: int = Flow.current_room()",
		"\tvar m = feel.projectiles",
		"\tvar at: Vector2 = m.get_position_of(slot)",
		"\tvar hole: bool = (found as RoomGrid).is_hole(at)",
		"\tvar unread: Variant = feel.combat.call(NAME, enemy)",
		"func fine() -> void:",
		"\tvar seen: CombatView = CombatView.of(feel.combat)",
		"\tvar sealed: bool = grid.view.is_sealed(place)",
		"\tvar charges: int = projectiles.shot_view.get_shield_of(slot)",
		"\tkind_air.lay(grid)",
	])
	var kinds: Array[String] = ["combat", "combat", "grid_live", "grid_walls", "grid_places", "shots", "writes", "writes", "areas", "shots", "grid_walls", "combat"]
	var lines: Array[int] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14, 15]
	var reads: Dictionary[String, Array] = {}
	for kind: String in ALLOWED:
		reads[kind] = [] as Array[Array]
	_reads_of("res://gameplay/feel/scratch.gd", text, [], reads)
	var got: Dictionary[int, String] = {}
	var total: int = 0
	for kind: String in reads:
		for found: Array in reads[kind]:
			got[found[1] as int] = kind
			total += 1
		var problems: PackedStringArray = ViewReads.problems(reads[kind] as Array[Array], {}, WORDS[kind][0] as String, WORDS[kind][1] as String)
		check_equal(problems.size(), (reads[kind] as Array).size(), "each %s read is a failure: no allowance names it" % kind)
		for problem in problems:
			check(problem.contains("scratch.gd:") and problem.contains("plain frame read") and problem.contains(WORDS[kind][1] as String), "the failure names the file, the line and the fix: %s" % problem)
	check_equal(total, lines.size(), "each scratch read is found once, and the views' own way is none (%s)" % [reads])
	for at in lines.size():
		check_equal(got.get(lines[at], ""), kinds[at], "line %d is a read of kind %s" % [lines[at], kinds[at]])
	check_equal(_asked("	var unread: Variant = projectiles.call(&NAME, slot)", {}), {"shots": 1}, "a member named by a StringName the scan cannot read is counted")
	# An allowance for a whole file (the places) takes its reads wherever they are, to its count.
	var places: Array[Array] = reads["grid_places"]
	var whole: Dictionary = {ViewReads.PLACES: {"res://gameplay/feel/scratch.gd": {ViewReads.ANY: 1}}}
	check(ViewReads.problems(places, whole, "asks", "fix").is_empty(), "a file's allowance for any function takes its read")
	places.append(ViewReads.read("res://gameplay/feel/scratch.gd", 20, "other", "grid.places()"))
	check(ViewReads.problems(places, whole, "asks", "fix")[0].contains("over the 1"), "and one more, in any function, is over it")
	# The drawing's reads of its manager, and the manager's own by a bare name.
	check_equal(_draw_asked("	var at: Vector2 = pm._pos[slot]"), {"shots": 1}, "the drawing reading a shot's state off its manager is a read")
	check_equal(_draw_asked("	pm._life[slot] = 0.0"), {"writes": 1}, "and writing it a write")
	check_equal(_draw_asked("	pm.drawn = shots_out + pm.spark_birth_count + int(pm._kernel != null)"), {}, "the drawing's own members (the manager's VIEW list) and its services are none")
	check_equal(_bare_asked("	var at: Vector2 = _pos[slot] # of _vel"), {"shots": 1}, "the manager's frame naming a shot's state by its bare name is a read")
	check_equal(_bare_asked("	_job_draw.update_draw(fraction)"), {}, "handing the frame to the drawing is none")


## A view shows and hides nodes by their own `visible` (a body where nobody has seen yet,
## unseen_standing.gd): the frame's write of a node a step also holds. No step may read it back, or
## the game would follow this machine's picture: outside the frame's scripts, no script of the
## simulation's folders reads `visible`, `is_visible()` or `is_visible_in_tree()`.
func test_no_step_reads_what_a_view_shows() -> void:
	var frame: Dictionary[String, Array] = ViewReads.frame_scripts()
	var reads: Array[Array] = []
	for folder in SIM_FOLDERS:
		for path in ViewReads.scripts(folder):
			if frame.has(path) and (frame[path] as Array).is_empty():
				continue
			var number: int = 0
			for line: String in FileAccess.get_file_as_string(path).split("\n"):
				number += 1
				for n in _shown_reads(line):
					reads.append(ViewReads.read(path, number, "", line.strip_edges()))
	for problem in ViewReads.problems(reads, SHOWN_READS, "reads a node's `visible`", "a step never reads what a view shows or hides: keep what the game needs as state", "SHOWN_READS"):
		check(false, problem)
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
	var set_from := RegEx.create_from_string("^\\s*(?:var )?([A-Za-z_0-9]+)(?:: [A-Za-z_0-9]+)? :?= (?:[a-z_]+\\.)?(_?combat|_?grid|_?room_grid|_?projectiles)(?: as [A-Za-z]+)?\\s*$")
	var usual := RegEx.create_from_string("^(?:_?combat|_?grid|_?room_grid|_?projectiles)$")
	var names: Dictionary[String, String] = {}
	for line in lines:
		var alias: RegExMatch = set_from.search(line)
		if alias != null and usual.search(alias.get_string(1)) == null:
			var from: String = alias.get_string(2).trim_prefix("_")
			names[alias.get_string(1)] = "combat" if from == "combat" else ("shots" if from == "projectiles" else "grid")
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
		var asks: Array[RegExMatch] = RegEx.create_from_string("(?<![A-Za-z_0-9])(?:%s)\\.([a-z_0-9]+)\\b(?:\\[[^\\]]*\\])?(\\s*[-+*/]?=(?!=))?" % who[holder]).search_all(line)
		asks.append_array(RegEx.create_from_string("(?<![A-Za-z_0-9])(?:%s)\\.(?:call|get)\\(&?\"([a-z_0-9]+)\"" % who[holder]).search_all(line))
		for hit in RegEx.create_from_string("(?<![A-Za-z_0-9])(?:%s)\\.(?:call|get)\\(\\s*(?:&(?!\")|[^\"&)\\s])" % who[holder]).search_all(line):
			# Named by a name the scan cannot read: counted as the holder's.
			var unread: String = "grid_walls" if holder == "grid" else holder
			here[unread] = int(here.get(unread, 0)) + 1
		asks.append_array(RegEx.create_from_string("as (?:%s)\\)\\.([a-z_0-9]+)\\b(\\s*[-+*/]?=(?!=))?" % CASTS[holder]).search_all(line))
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
	# Combat handed on whole to a function (but to its view's `of`): what is asked of it there is
	# asked under a name with no type.
	for hit in RegEx.create_from_string("([A-Za-z_0-9.]*)\\((?:[^()]*,)?\\s*(?:[a-z_]+\\.)?(?:%s)\\s*[,)]" % who["combat"]).search_all(line):
		if not hit.get_string(1).ends_with("View.of") and not hit.get_string(1).ends_with("seen_of") and not hit.get_string(1).is_empty():
			here["combat"] = int(here.get("combat", 0)) + 1
	var areas: int = RegEx.create_from_string("(?<![A-Za-z_0-9.])(?:%s)\\.[a-z_]|/root/(?:%s)\\b" % ["|".join(AREAS), "|".join(AREAS)]).search_all(line).size()
	if areas > 0:
		here["areas"] = areas
	return here
