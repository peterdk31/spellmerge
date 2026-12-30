extends "res://tests/support/suite.gd"
## What the tick still does to nodes, area by area (perf plan change 4, the tick on its own thread:
## docs/milestones/perf-plan.md, "What change 4 still needs"). Godot's scene tree is not
## thread-safe, so a tick on a thread of its own may touch no node. Each simulation area's scripts are
## counted for four kinds of node work, outside the functions that run as a node is made, enters or
## leaves the tree (LIFECYCLE) and outside its looks (`VIEW_ONLY`, an `ActorLook`):
## - **tree**: the scene tree changed (a child added, removed, freed, moved);
## - **lookups**: nodes found (`get_node`, `find_children`, `get_children`, `get_parent`, `get_tree`);
## - **props**: a node's drawn property set (`visible`, `modulate`, `scale`, `rotation`, `z_index`,
##   `texture`, `frame`, `top_level`);
## - **transforms**: a node's place in the world read (`global_position`, `global_transform`,
##   `to_global`, `to_local`).
## Each area has a budget of each (BUDGETS, what it does today). A count over its budget fails (no
## area does more than it did); one under fails too, naming the new budget, so each change-4 PR
## lowers its area's budgets to what it left, 0 when the area is done, and this test keeps them there.
## tests/core/test_tick_nodes_game.gd counts the tree's changes a real game's steps make.

const ViewReads := preload("res://tests/support/view_reads.gd")
## The simulation's areas (core/sim/state_walk.gd's FOLDERS, by folder; Feel is the view).
const AREAS: Array[String] = [
	"res://core/actors", "res://core/items", "res://core/projectiles", "res://core/spells",
	"res://gameplay/actor", "res://gameplay/ai", "res://gameplay/combat", "res://gameplay/coop",
	"res://gameplay/cover", "res://gameplay/tide", "res://gameplay/difficulty", "res://gameplay/flow", "res://gameplay/items",
	"res://gameplay/player", "res://gameplay/progression", "res://gameplay/rewards", "res://gameplay/run",
]
## Functions that run as a node is made or enters or leaves the tree, or draw: not the tick's steps.
## `find_services`: an area's services found as it is ready or bound (Spells'), never in the steps.
## `rebuild_derived`: a snapshot's restore (core/sim/snapshot.gd), made between ticks, never in them.
const LIFECYCLE: Array[String] = ["_ready", "_enter_tree", "_exit_tree", "_init", "_notification", "setup", "attach", "detach", "_draw", "_process", "_physics_process", "find_services", "rebuild_derived"]
## Functions that work only on a body being made, not yet in the tree, by script: a node out of the
## tree is no part of the scene tree, so a thread may build it (perf plan change 4).
const OFF_TREE: Dictionary[String, Array] = {
	"res://gameplay/player/player.gd": ["seat_wizard", "seat_loadout", "_among_children", "_inventory_among_children"],
	"res://gameplay/player/downed.gd": ["_among_children"],
	# A wizard being made for the hub, lent the hub's bag before it enters play (`HubBag.inventory_of`).
	"res://gameplay/flow/hub_bag.gd": ["_inventory_among_children"],
	# A totem, a lure or a soul built out of the tree (it enters play with `Actor.enter_play`).
	"res://gameplay/ai/entities.gd": ["_make_body", "_make_lure"],
	# A ghost built out of the tree from its foe's own scene, and its mind found there before it enters play.
	"res://gameplay/ai/risen.gd": ["make", "mind_of"],
	# A body entering play in the steps tells its controllers, its children, out of the tree.
	"res://gameplay/actor/actor.gd": ["_tell_controllers_entering", "_join_out_of_tree"],
	# A prop's body filled from its data as it is made (`PropBody.make`, its one caller), before it
	# is added anywhere; and the state it starts in, told there too (`RoomContents._stand`, its one caller).
	"res://gameplay/actor/prop_body.gd": ["fill", "start_in"],
}
## Functions a real game never runs, by script: a body's place read from a node no actor is (a plain
## body, tests' stand-ins). tests/core/test_tick_nodes_game.gd checks a game reads none
## (`Actors.node_places_read`).
const STAND_INS: Dictionary[String, Array] = {
	"res://core/actors/actors.gd": ["node_place"],
}
## Functions that build, show or take down a whole world, by script: they run only outside the tick's
## steps or on the main thread with the steps waiting (`TreeLater.on_main`, Flow's `_swap_world`, the
## one call: `test_the_main_thread_is_asked_in_one_place`), and say so at run time (an error from
## `_world_only_outside` or BiomeWorld's own check). tests/core/test_world_swaps.gd plays them in steps.
const ON_MAIN: Dictionary[String, Array] = {
	"res://gameplay/flow/flow.gd": ["start_run", "stop_run", "_clear_run", "_finish_intro", "_lay_out", "_set_walls", "_add_camera_over", "_show_world", "_keep_world_xf", "_detach", "_is_wizard_scene", "_load_then", "_begin_world", "_begin_showing"],
	"res://gameplay/flow/biome_world.gd": ["clear", "_lay_now", "_begin_whole", "_place"],
	"res://gameplay/flow/room_contents.gd": ["make_body", "stand_changed"],
	"res://gameplay/flow/far_props.gd": ["stand", "rebuild", "_free_bodies", "drop"],
}
## Functions that lay or free part of a world in play, by script (open-world OW10a, a biome's pieces
## round the players): they run only at a tick's boundary (`TreeLater.lay`'s work, made at the close
## on the main thread; the works asked are named in LAID: `test_pieces_are_laid_at_a_boundary_only`)
## or between ticks (a restore), and say so at run time (BiomeWorld's own check).
const AT_BOUNDARY: Dictionary[String, Array] = {
	# The laying and its helpers, called only by it and by the world's `clear` and `_lay_now` (ON_MAIN):
	# a layout built ahead or told and freed, one let go out of the world, the ones let go freed, one
	# placed in the world.
	"res://gameplay/flow/biome_world.gd": ["lay_pieces", "_drop_ahead", "_drop_told", "_let_go", "_drop_leaving", "_add_layout"],
	# A body resting out of the tree and put back in its place among its parent's children (dormant
	# pieces): `rest` only at a laying (Flow's `_rest_bodies`, `follow_rest`); `_take_join_place` at
	# once outside the steps, else at the close (`TreeLater.lay`, below); `rest_parent` read by a
	# snapshot (between ticks).
	"res://gameplay/actor/actor.gd": ["rest", "_take_join_place", "rest_parent"],
	# The hub's islets (meta progression MP7): their grounds laid under the hub's layout, at the hub's
	# start and its restore (ON_MAIN) or at a laying (Flow's `_lay_pieces`, the hub's islets).
	"res://gameplay/flow/hub_islets.gd": ["lay"],
	"res://gameplay/flow/flow.gd": ["_lay_islets"],
}
## The works asked of `TreeLater.lay`, by script: Flow's laying of the pieces and of its far props (those
## that take an actor id or give one back, `FarProps`), the holes of a floor that gave way (`FloorBreaks`: no body's
## step may find the grid half changed), and a body back from
## resting in the steps put back in its place once it has joined the tree at the close (`Actor.unrest`).
const LAID: Dictionary[String, Array] = {
	"res://gameplay/flow/flow.gd": ["TreeLater.lay(_lay_pieces)", "TreeLater.lay(_lay_far_props)", "TreeLater.lay(_lay_far_props_for_moves)", "TreeLater.lay(_lay_fallen_floor)"],
	"res://gameplay/actor/actor.gd": ["TreeLater.lay(_take_join_place)"],
}
const KINDS: Array[String] = ["tree", "lookups", "props", "transforms"]
const PATTERNS: Dictionary[String, String] = {
	"tree": "\\badd_child\\(|\\bremove_child\\(|\\bqueue_free\\(\\)|\\.free\\(\\)|\\breparent\\(|\\bmove_child\\(|\\badd_sibling\\(",
	"lookups": "\\bget_node\\(|\\bget_node_or_null\\(|\\bfind_children\\(|\\bfind_child\\(|\\bget_children\\(\\)|\\bget_parent\\(\\)|\\bget_tree\\(\\)",
	"props": "\\.(visible|modulate|self_modulate|scale|rotation|z_index|texture|frame|top_level)\\s*=[^=]",
	"transforms": "global_position|global_transform|get_global_transform|to_global\\(|to_local\\(",
}
## Each area's budget of each kind, as of change 4's start (2026-11-29): [tree, lookups, props,
## transforms]. Lower it with the PR that lowers the count; never raise it.
const BUDGETS: Dictionary[String, Array] = {
	"res://core/actors": [0, 0, 0, 0],
	"res://core/items": [0, 0, 0, 0],
	"res://core/projectiles": [0, 0, 0, 0],
	"res://core/spells": [0, 0, 0, 0],
	"res://gameplay/actor": [7, 12, 0, 25],
	"res://gameplay/ai": [0, 0, 0, 0],
	"res://gameplay/combat": [0, 0, 0, 0],
	"res://gameplay/coop": [0, 0, 0, 0],
	"res://gameplay/cover": [0, 0, 0, 0],
	"res://gameplay/tide": [0, 0, 0, 0],
	"res://gameplay/difficulty": [0, 0, 0, 0],
	"res://gameplay/flow": [0, 0, 1, 0],
	"res://gameplay/items": [0, 0, 0, 0],
	"res://gameplay/player": [0, 0, 0, 0],
	"res://gameplay/progression": [0, 0, 0, 0],
	"res://gameplay/rewards": [0, 0, 0, 0],
	"res://gameplay/run": [0, 0, 0, 0],
}
## The scripts that are view only as a whole (`ViewReads.looks`).
var _looks: Dictionary[String, bool] = ViewReads.looks()


func test_each_area_does_no_more_node_work_than_its_budget() -> void:
	var patterns: Array[RegEx] = []
	for kind in KINDS:
		patterns.append(RegEx.create_from_string(PATTERNS[kind]))
	var func_line := RegEx.create_from_string("^(static )?func ([A-Za-z_0-9]+)")
	check_equal(AREAS.size(), BUDGETS.size(), "every area has a budget")
	for area: String in AREAS:
		var counts: Array[int] = [0, 0, 0, 0]
		var where: Array[PackedStringArray] = [PackedStringArray(), PackedStringArray(), PackedStringArray(), PackedStringArray()]
		var scripts: Array[String] = []
		_collect(area, scripts)
		for path: String in scripts:
			var off_tree: Array = OFF_TREE.get(path, []) + STAND_INS.get(path, []) + ON_MAIN.get(path, []) + AT_BOUNDARY.get(path, [])
			var in_func: String = ""
			var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
			for at in lines.size():
				var line: String = lines[at]
				var found: RegExMatch = func_line.search(line)
				if found != null:
					in_func = found.get_string(2)
					continue
				if not line.is_empty() and not line.begins_with("\t") and not line.begins_with("#"):
					in_func = ""
				if in_func.is_empty() or LIFECYCLE.has(in_func) or off_tree.has(in_func):
					continue
				var comment: int = line.find("#")
				if comment >= 0:
					line = line.substr(0, comment)
				for k in KINDS.size():
					var hits: int = patterns[k].search_all(line).size()
					if hits > 0:
						counts[k] += hits
						where[k].append("%s:%d (%s)" % [path.trim_prefix(area + "/"), at + 1, in_func])
		var budget: Array = BUDGETS.get(area, [0, 0, 0, 0])
		for k in KINDS.size():
			var limit: int = int(budget[k])
			check(counts[k] <= limit, "%s: %d %s, over its budget of %d: the tick may touch no node (perf plan change 4). New: %s" % [area, counts[k], KINDS[k], limit, ", ".join(where[k])])
			check(counts[k] >= limit, "%s: %d %s, under its budget of %d: lower BUDGETS[\"%s\"] to keep it there" % [area, counts[k], KINDS[k], limit, area])


## Every simulation script under `folder`, its looks (`VIEW_ONLY`, an `ActorLook`) and tests left out.
func _collect(folder: String, out: Array[String]) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		var path: String = folder.path_join(file_name)
		if not file_name.ends_with(".gd") or file_name.begins_with("test_"):
			continue
		if not _looks.has(path):
			out.append(path)
	for sub: String in DirAccess.get_directories_at(folder):
		_collect(folder.path_join(sub), out)


## The main thread is asked for by Flow's world swaps only (`TreeLater.on_main`, `_swap_world`; for a run's
## start `on_main_in_slices`, `_swap_world_in_parts`): the one way a step changes the tree in place.
func test_the_main_thread_is_asked_in_one_place() -> void:
	var calls: PackedStringArray = PackedStringArray()
	for area: String in AREAS:
		var scripts: Array[String] = []
		_collect(area, scripts)
		for path: String in scripts:
			var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
			for at in lines.size():
				var code: String = lines[at].get_slice("#", 0)
				if code.contains("TreeLater.on_main(") or code.contains("TreeLater.on_main_in_slices("):
					calls.append("%s:%d" % [path, at + 1])
	check_equal(calls.size(), 2, "one call of each: %s" % ", ".join(calls))
	for call: String in calls:
		check(call.begins_with("res://gameplay/flow/flow.gd:"), "Flow's _swap_world or _swap_world_in_parts: %s" % call)


## A biome's pieces are laid and freed at a tick's boundary only (open-world OW10a): the one work
## asked of `TreeLater.lay` is Flow's `_lay_pieces` (and, beside it, a resting body's place: `LAID`), and a laying asked while a tick is under way
## waits for its close (made once however often it was asked), one asked between ticks at once.
func test_pieces_are_laid_at_a_boundary_only() -> void:
	var calls := PackedStringArray()
	var scripts: Array[String] = []
	for area: String in AREAS:
		_collect(area, scripts)
	for path: String in scripts:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for at in lines.size():
			if lines[at].contains("TreeLater.lay("):
				calls.append("%s:%d" % [path, at + 1])
				check(LAID.get(path, []).any(func(work: String) -> bool: return lines[at].contains(work)), "only Flow's _lay_pieces, its far props' share and a resting body's _take_join_place are laid at the boundary: %s:%d" % [path, at + 1])
	check(Array(calls).any(func(call: String) -> bool: return call.begins_with("res://gameplay/flow/flow.gd:")), "Flow lays its pieces through TreeLater.lay")
	var made: Array[int] = [0]
	var work: Callable = func() -> void: made[0] += 1
	var was: bool = TreeLater.ticking
	TreeLater.ticking = true
	TreeLater.lay(work)
	TreeLater.lay(work)
	check_equal(made[0], 0, "asked in a tick, it waits for the close")
	check(TreeLater.layings_waiting(), "it waits")
	TreeLater.ticking = false
	TreeLater.run_layings()
	check_equal(made[0], 1, "made once at the close, however often asked")
	check(not TreeLater.layings_waiting(), "nothing waits after the close")
	TreeLater.lay(work)
	check_equal(made[0], 2, "asked between ticks, at once")
	TreeLater.ticking = was

