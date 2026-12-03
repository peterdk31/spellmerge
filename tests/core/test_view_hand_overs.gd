extends "res://tests/support/suite.gd"
## R3's check (perf plan T4-11h, docs/milestones/perf-t4-11.md; core/sim/sim_doors.gd `handed`,
## core/sim/README.md "The hand-over"): a view's hand-over (`SimDoors.HAND_OVERS`) writes what a drawn
## frame reads, so it is the main thread's, the tick parked. Called by the tick's thread in its steps
## it is told, with its stack; at the close, inside an `on_main`'s work, by the main thread beside a
## parked step's (the doors' business, R2, not R3's) or on one thread, it is not.
##
## The problems are taken by `SimDoors.told` (an error logged fails a test's file). Every wait is under
## a watchdog (tests/support/watchdog.gd). Where a build has no threads (the web) the thread is never
## made: the tests say so and pass.
##
## Mutation checks (each made by hand, 2026-12-03, and failing here): `TickThread.in_steps()` taken
## out of `SimDoors.handed` (every hand-over tells at the close); a hand-over's line deleted (its
## name is told missing by the scan, and its case tells nothing).

const TickScript := preload("res://core/sim/tick.gd")
const Watchdog := preload("res://tests/support/watchdog.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ViewReads := preload("res://tests/support/view_reads.gd")

const LIMIT: float = 10.0

var _tick: TickScript
var _areas: Node
var _dog: Watchdog
var _world: Fixture
var _told: Array[String] = []


func before_each() -> void:
	_areas = own(Node.new()) as Node
	root.add_child(_areas)
	_tick = own(TickScript.new()) as TickScript
	_dog = null
	_world = Fixture.new(root)
	_told = []
	SimDoors.told = _on_told


func after_each() -> void:
	if _dog != null:
		check(not _dog.stop(), "no wait ran into the time limit (%d s)" % int(LIMIT))
	_tick.end_thread()
	SimDoors.told = Callable()
	_world.free_all()


func _on_told(line: String) -> void:
	_told.append(line)


## A stand-in area of the Tick's whose step is `step`, handing its views over with `hand`.
func _steps(key: StringName, step: Callable, hand: Callable = Callable()) -> void:
	var node := Node.new()
	node.name = String(key)
	_areas.add_child(node)
	var area: SimArea = _tick.add_area(key, node).steps(key, step).fresh_because("a stand-in")
	if hand.is_valid():
		area.hands_views(hand)


## The Tick in its waited mode, its waits under the watchdog. False (said) where this build has no
## thread to make.
func _waited() -> bool:
	if not TickThread.available():
		print("NOTE: this build has no threads; the tick's thread is never made, nothing to test")
		return false
	_tick.waited = true
	check(_tick._thread_started(), "the tick's thread is made")
	_dog = Watchdog.new(LIMIT, TickThread.give_up_open)
	return true


## Every hand-over, each called once: [its name in `SimDoors.HAND_OVERS`, the call].
func _hand_overs() -> Array[Array]:
	var table: ActorsScript = _world.table
	var ids := PackedInt32Array()
	var out: Array[Array] = [
		[&"Actors.hand_view", func() -> void: table.hand_view()],
		[&"Actor.write_views", func() -> void: Actor.write_views(table, ids, table.open_ids(ids))],
		[&"Combat.hand_view", func() -> void: _world.combat.hand_view()],
		[&"SpellsView.hand", func() -> void: _world.spells.view.hand()],
		[&"ProjectileManager.hand_views", func() -> void: _world.projectiles.hand_views()],
		[&"HitTable.hand", func() -> void: _world.projectiles.hit_table.hand()],
		[&"RoomGrid.hand_view", func() -> void: _world.projectiles.grid().hand_view()],
		[&"ShotView.copy_from", func() -> void: _world.projectiles.shot_view.copy_from(_world.projectiles)],
	]
	return out


## The names of `_told`'s hand-overs, in order.
func _told_names() -> Array[StringName]:
	var out: Array[StringName] = []
	for line in _told:
		out.append(StringName(line.get_slice(" ", 1)))
	return out


func test_each_hand_over_called_by_the_ticks_thread_in_its_steps_is_told_with_its_stack() -> void:
	if not _waited():
		return
	var hand_overs: Array[Array] = _hand_overs()
	var names: Array[StringName] = []
	for hand_over: Array in hand_overs:
		names.append(hand_over[0] as StringName)
	check_equal(names.size(), SimDoors.HAND_OVERS.size(), "a case for every hand-over of SimDoors.HAND_OVERS")
	for name: StringName in SimDoors.HAND_OVERS:
		check(names.has(name), "a case for the hand-over %s" % name)
	var seen: Dictionary = {}
	_steps(&"Spells", func(_delta: float) -> void:
		seen["thread"] = OS.get_thread_caller_id()
		for hand_over: Array in hand_overs:
			var before: int = _told.size()
			(hand_over[1] as Callable).call()
			check(_told.size() > before and _told[before].begins_with("SimDoors: %s " % hand_over[0]), "%s called by the tick's thread in its steps is told" % hand_over[0]))
	var found: int = SimDoors.found
	_tick.run(TickScript.DT)
	check(seen.get("thread", OS.get_thread_caller_id()) != OS.get_thread_caller_id(), "the steps ran on the tick's thread")
	check(SimDoors.found - found >= hand_overs.size(), "each is counted")
	check(not _told.is_empty() and _told[0].contains("test_view_hand_overs.gd"), "a problem names its caller's stack: %s" % (_told[0] if not _told.is_empty() else ""))
	check(not _told.is_empty() and _told[0].contains("R3"), "and the rule")


func test_at_the_close_inside_on_main_beside_a_parked_step_and_on_one_thread_none_is_told() -> void:
	var hand_overs: Array[Array] = _hand_overs()
	var every := func() -> void:
		for hand_over: Array in hand_overs:
			(hand_over[1] as Callable).call()
	# On one thread: in the steps and at the close.
	_steps(&"Combat", func(_delta: float) -> void: every.call(), every)
	_tick.run(TickScript.DT)
	every.call()
	check_equal(_told_names(), [] as Array[StringName], "on one thread no hand-over is told")
	_tick.set_ticking(_areas.get_node(^"Combat"), false)
	if not _waited():
		return
	var seen: Dictionary = {}
	_steps(&"Spells", func(_delta: float) -> void:
		seen["watched"] = SimDoors.watched
		# Asked by the tick's thread: the main thread does it in its place.
		TreeLater.on_main(every)
		# The main thread beside a parked step: R2's to tell at the doors, not R3's.
		TickThread.park(every), every)
	_tick.run(TickScript.DT)
	check_equal(seen.get("watched"), true, "the steps were open and watched")
	check_equal(_told_names(), [] as Array[StringName], "the close, an on_main's work and the main thread beside a parked step tell no hand-over")


## The line is each hand-over's first, and a line names a hand-over of HAND_OVERS: read in the scripts.
func test_every_hand_over_has_its_line_and_every_line_is_a_hand_over() -> void:
	check_equal(_line_problems(_texts()), PackedStringArray(), "every hand-over of SimDoors.HAND_OVERS has the check as its first line, and no other function has one")
	var texts: Dictionary[String, String] = _texts()
	var path: String = "res://core/actors/actors.gd"
	texts[path] = texts[path].replace("\tassert(not SimDoors.watched or SimDoors.handed(&\"Actors.hand_view\"))\n", "")
	check(not _line_problems(texts).is_empty(), "a hand-over without its line is refused")
	texts = _texts()
	texts[path] = texts[path].replace("SimDoors.handed(&\"Actors.hand_view\")", "SimDoors.handed(&\"Actors.give_view\")")
	check_equal(_line_problems(texts).size(), 2, "a line that names no hand-over of HAND_OVERS is refused, and its hand-over is without one")
	texts = _texts()
	texts[path] = texts[path].replace("assert(not SimDoors.watched or SimDoors.handed(&\"Actors.hand_view\"))", "if SimDoors.watched:\n\t\tSimDoors.handed(&\"Actors.hand_view\")")
	check(not _line_problems(texts).is_empty(), "the check outside an assert (left in a release build) is refused")


## The hand-overs' scripts and every other script of the game that calls the check, by path.
func _texts() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for name: StringName in SimDoors.HAND_OVERS:
		out[SimDoors.HAND_OVERS[name]] = FileAccess.get_file_as_string(SimDoors.HAND_OVERS[name])
	for folder: String in ["res://core", "res://gameplay", "res://net", "res://hud", "res://content"]:
		for path in ViewReads.scripts(folder):
			if out.has(path) or path == "res://core/sim/sim_doors.gd":
				continue
			var text: String = FileAccess.get_file_as_string(path)
			if text.contains("SimDoors.handed("):
				out[path] = text
	return out


## What is wrong with the hand-overs' lines in `texts` (path to script text): a hand-over of
## HAND_OVERS whose function does not begin with its line, and a call of the check that is no
## hand-over's line.
func _line_problems(texts: Dictionary[String, String]) -> PackedStringArray:
	var out := PackedStringArray()
	var seen: Dictionary[StringName, bool] = {}
	var line_of := RegEx.create_from_string("^\\tassert\\(not SimDoors\\.watched or SimDoors\\.handed\\(&\"([A-Za-z_.0-9]+)\"\\)\\)$")
	var func_of := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	for path: String in texts:
		var lines: PackedStringArray = texts[path].split("\n")
		for at in lines.size():
			if not lines[at].contains("SimDoors.handed(") or lines[at].strip_edges().begins_with("#"):
				continue
			var hit: RegExMatch = line_of.search(lines[at])
			var name: StringName = StringName(hit.get_string(1)) if hit != null else &""
			var start: RegExMatch = func_of.search(lines[at - 1]) if at > 0 else null
			if hit == null:
				out.append("%s:%d calls SimDoors.handed outside a hand-over's line (`assert(not SimDoors.watched or SimDoors.handed(&\"Class.function\"))`): only the assert is gone from a release build" % [path, at + 1])
			elif not SimDoors.HAND_OVERS.has(name) or SimDoors.HAND_OVERS[name] != path:
				out.append("%s:%d names the hand-over %s, which SimDoors.HAND_OVERS does not name for this script" % [path, at + 1, name])
			elif start == null or start.get_string(1) != String(name).get_slice(".", 1):
				out.append("%s:%d the hand-over %s's line is not the first of its function `%s`" % [path, at + 1, name, String(name).get_slice(".", 1)])
			else:
				seen[name] = true
	for name: StringName in SimDoors.HAND_OVERS:
		if not seen.has(name):
			out.append("SimDoors.HAND_OVERS names %s, but %s has no function `%s` that begins with its line" % [name, SimDoors.HAND_OVERS[name], String(name).get_slice(".", 1)])
	return out
