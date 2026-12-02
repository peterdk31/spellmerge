extends "res://tests/support/suite.gd"
## The main thread's check at the simulation's doors (perf plan T4-11f, docs/milestones/perf-t4-11.md,
## rule R2; core/sim/sim_doors.gd, core/sim/README.md "The doors"): a door called by the main
## thread while the steps are open on the tick's own thread is told, with its stack; called inside
## an `on_main`'s work, by the tick's thread itself, or on one thread, it is not.
##
## A step is parked with T4-11c's hook (`TickThread.park`): the main thread acts while the steps
## are open. The problems are taken by `SimDoors.told` (an error logged fails a test's file).
## Every wait is under a watchdog (tests/support/watchdog.gd). Where a build has no threads (the
## web) the thread is never made: the tests say so and pass.
##
## Mutation checks (each made by hand, 2026-12-02, and failing here): `SimDoors.watch(true)` taken
## out of `TickThread.hand` (no door tells); `TreeLater.on_main_running` taken out of
## `SimDoors.called` (every door tells inside `on_main`); `TickThread.in_steps()` taken out of it
## (the step's own calls tell); a door's line deleted (its name is told missing by the scan, and
## its case tells nothing).

const TickScript := preload("res://core/sim/tick.gd")
const Watchdog := preload("res://tests/support/watchdog.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")

const LIMIT: float = 10.0
const SHADER: Shader = preload("res://gameplay/feel/telegraph.gdshader")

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
	check(not SimDoors.watched, "no door is watched once the steps are done")


func _on_told(line: String) -> void:
	_told.append(line)


## A stand-in area of the Tick's whose step is `step`.
func _steps(key: StringName, step: Callable) -> void:
	var node := Node.new()
	node.name = String(key)
	_areas.add_child(node)
	_tick.add_area(key, node).steps(key, step).fresh_because("a stand-in")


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


## Every door, each called once: [its name in `SimDoors.DOORS`, the call].
func _doors() -> Array[Array]:
	var table: ActorsScript = _world.table
	var shots: ProjectilesScript = _world.projectiles
	var bus: EventsScript = EventBus.new()
	var sim: Sim = Sim.seeded(7)
	var areas: Dictionary = {"Actors": table}
	var snapshot: Array = [Snapshot.take(areas, root)]
	var opened: Array[int] = [table.open(ActorsScript.TEAM_ENEMIES, 0)]
	var slots := PackedInt32Array()
	slots.resize(1)
	var ways := PackedVector2Array([Vector2(10.0, 0.0)])
	var body: int = shots.register_body(SHADER)
	var out: Array[Array] = [
		[&"EventBus.apply_command", func() -> void: bus.apply_command(&"no_such_command", [])],
		[&"Tick.begin_run", func() -> void: _tick.begin_run()],
		[&"SimArea.join", func() -> void: SimArea.join(_areas, &"NoArea")],
		[&"Sim.bits", func() -> void: sim.chance(&"test", 1, 2)],
		[&"Actors.open", func() -> void: opened.append(table.open(ActorsScript.TEAM_ENEMIES, 0))],
		[&"Actors.close", func() -> void: table.close(opened.pop_back() as int)],
		[&"ProjectileManager.spawn", func() -> void: shots.spawn(ActorsScript.NONE, Vector2(50.0, 50.0), Vector2(10.0, 0.0), 1.0)],
		[&"ProjectileManager.spawn_batch", func() -> void: shots.spawn_batch(ActorsScript.NONE, Vector2(50.0, 50.0), ways, 1.0, 4.0, ProjectilesScript.LAYER_ENEMY, 0, 0, slots)],
		[&"ProjectileManager.clear", func() -> void: shots.clear()],
		[&"ProjectileManager.register_body", func() -> void: shots.register_body(SHADER)],
		[&"ProjectileManager.set_body_shape", func() -> void: shots.set_body_shape(body, Vector2.ONE, Vector2.ZERO)],
		[&"ProjectileManager.set_body_ground", func() -> void: shots.set_body_ground(body, false, false)],
		[&"SpellRuntime.cast_staff", func() -> void: _world.spells.cast_staff(0, 0, Vector2(50.0, 50.0), Vector2.RIGHT, 0.0)],
		[&"Snapshot.take", func() -> void: snapshot[0] = Snapshot.take(areas, root)],
		[&"Snapshot.restore", func() -> void: (snapshot[0] as Snapshot).restore(areas, root)],
	]
	return out


## The names of `_told`'s doors, in order.
func _told_doors() -> Array[StringName]:
	var out: Array[StringName] = []
	for line in _told:
		out.append(StringName(line.get_slice(" ", 1)))
	return out


func _names_of(doors: Array[Array]) -> Array[StringName]:
	var out: Array[StringName] = []
	for door: Array in doors:
		out.append(door[0] as StringName)
	return out


func test_each_door_called_by_the_main_thread_beside_a_parked_step_is_told_with_its_stack() -> void:
	if not _waited():
		return
	_world.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	var doors: Array[Array] = _doors()
	var names: Array[StringName] = _names_of(doors)
	check_equal(names.size(), SimDoors.DOORS.size(), "a case for every door of SimDoors.DOORS")
	for name: StringName in SimDoors.DOORS:
		check(names.has(name), "a case for the door %s" % name)
	var main: int = OS.get_thread_caller_id()
	var seen: Dictionary = {}
	_told.clear()
	_steps(&"Spells", func(_delta: float) -> void:
		seen["watched"] = SimDoors.watched
		TickThread.park(func() -> void:
			seen["thread"] = OS.get_thread_caller_id()
			for door: Array in doors:
				var before: int = _told.size()
				(door[1] as Callable).call()
				# A door's work may go through another (a restore opens ids): its own is told first.
				check(_told.size() > before and _told[before].begins_with("SimDoors: %s " % door[0]), "%s called by the main thread beside the open steps is told" % door[0])))
	var found: int = SimDoors.found
	_tick.run(TickScript.DT)
	check_equal(seen.get("watched"), true, "the doors are watched while the steps are open")
	check_equal(seen.get("thread"), main, "the parked step's work ran on the main thread")
	check(SimDoors.found - found >= doors.size(), "each is counted")
	check(not _told.is_empty() and _told[0].contains("test_sim_doors.gd"), "a problem names its caller's stack: %s" % (_told[0] if not _told.is_empty() else ""))
	check(not _told.is_empty() and _told[0].contains("R2"), "and the rule")


func test_inside_an_on_mains_work_no_door_is_told() -> void:
	if not _waited():
		return
	_world.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	var doors: Array[Array] = _doors()
	var seen: Dictionary = {}
	_told.clear()
	_steps(&"Spells", func(_delta: float) -> void:
		# Asked by the tick's thread: the main thread does it in its place.
		TreeLater.on_main(func() -> void:
			seen["asked"] = [OS.get_thread_caller_id(), SimDoors.watched]
			for door: Array in doors:
				(door[1] as Callable).call())
		# And asked by the main thread itself beside a parked step.
		TickThread.park(func() -> void:
			TreeLater.on_main(func() -> void:
				seen["parked"] = OS.get_thread_caller_id()
				for door: Array in doors:
					(door[1] as Callable).call())))
	var main: int = OS.get_thread_caller_id()
	_tick.run(TickScript.DT)
	check_equal(seen.get("asked"), [main, true], "the work ran on the main thread, the steps open and watched")
	check_equal(seen.get("parked"), main, "and the main thread's own on_main beside a parked step")
	check_equal(_told_doors(), [] as Array[StringName], "inside an on_main's work every door is the steps' own: none told")


func test_the_ticks_thread_in_its_steps_and_one_thread_are_never_told() -> void:
	_world.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	var doors: Array[Array] = _doors()
	_told.clear()
	# On one thread: in the steps, and outside them.
	var one_thread: Array[bool] = [true]
	_steps(&"Combat", func(_delta: float) -> void:
		if not one_thread[0]:
			return
		check(not SimDoors.watched, "on one thread no door is watched")
		for door: Array in doors:
			(door[1] as Callable).call())
	_tick.run(TickScript.DT)
	one_thread[0] = false
	for door: Array in doors:
		(door[1] as Callable).call()
	check_equal(_told_doors(), [] as Array[StringName], "on one thread no door is told")
	if not _waited():
		return
	var seen: Dictionary = {}
	_steps(&"Spells", func(_delta: float) -> void:
		seen["thread"] = OS.get_thread_caller_id()
		# But the three that are the main thread's by the engine's own rule (they walk the tree).
		for door: Array in doors:
			if not [&"Tick.begin_run", &"SimArea.join", &"Snapshot.take", &"Snapshot.restore"].has(door[0]):
				(door[1] as Callable).call())
	_tick.run(TickScript.DT)
	check(seen.get("thread") != OS.get_thread_caller_id(), "the steps ran on the tick's thread")
	check_equal(_told_doors(), [] as Array[StringName], "the tick's thread in its steps is told nothing")
	# Outside the steps (the open, the close, between ticks): parked, so nothing is watched.
	check(not SimDoors.watched, "between ticks no door is watched")
	for door: Array in doors:
		(door[1] as Callable).call()
	check_equal(_told_doors(), [] as Array[StringName], "the main thread between ticks is told nothing")


func test_steps_given_up_leave_no_door_watched() -> void:
	if not TickThread.available():
		return
	var thread := TickThread.new()
	check(thread.start(), "a thread of its own")
	var gate := Semaphore.new()
	var dog := Watchdog.new(0.2, thread.give_up)
	check(not thread.run(func() -> void: gate.wait()), "steps that never return are given up")
	dog.stop()
	check(not SimDoors.watched, "lost steps are open for no one: no door is watched")
	# The hung steps are let go, so their thread runs out and is joined after all.
	gate.post()
	for i in 2000:
		if not thread._thread.is_alive():
			break
		OS.delay_msec(1)
	thread.end()


## The line is each door's first, and a line names a door of DOORS: read in the scripts.
func test_every_door_has_its_line_and_every_line_is_a_door() -> void:
	check_equal(_line_problems(_texts()), PackedStringArray(), "every door of SimDoors.DOORS has the check as its first line, and no other function has one")
	# The scan fails for a door whose line is gone, and for a line of no door.
	var texts: Dictionary[String, String] = _texts()
	var sim: String = "res://core/sim/sim.gd"
	texts[sim] = texts[sim].replace("\tassert(not doors_watched or SimDoors.called(&\"Sim.bits\"))\n", "")
	check(not _line_problems(texts).is_empty(), "a door without its line is refused")
	texts = _texts()
	texts[sim] = texts[sim].replace("SimDoors.called(&\"Sim.bits\")", "SimDoors.called(&\"Sim.dice\")")
	check_equal(_line_problems(texts).size(), 2, "a line that names no door of DOORS is refused, and its door is without one")
	texts = _texts()
	texts[sim] = texts[sim].replace("assert(not doors_watched or SimDoors.called(&\"Sim.bits\"))", "if doors_watched:\n\t\tSimDoors.called(&\"Sim.bits\")")
	check(not _line_problems(texts).is_empty(), "the check outside an assert (left in a release build) is refused")


## The doors' scripts and every other simulation script that calls the check, by path.
func _texts() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for name: StringName in SimDoors.DOORS:
		out[SimDoors.DOORS[name]] = FileAccess.get_file_as_string(SimDoors.DOORS[name])
	for folder: String in ["res://core", "res://gameplay", "res://net", "res://hud", "res://content"]:
		for path in ViewReads.scripts(folder):
			if out.has(path) or path == "res://core/sim/sim_doors.gd":
				continue
			var text: String = FileAccess.get_file_as_string(path)
			if text.contains("SimDoors.called("):
				out[path] = text
	return out


const ViewReads := preload("res://tests/support/view_reads.gd")


## What is wrong with the doors' lines in `texts` (path to script text): a door of DOORS whose
## function does not begin with its line, and a call of the check that is no door's line.
func _line_problems(texts: Dictionary[String, String]) -> PackedStringArray:
	var out := PackedStringArray()
	var seen: Dictionary[StringName, bool] = {}
	var line_of := RegEx.create_from_string("^\\tassert\\(not (?:SimDoors\\.watched|doors_watched) or SimDoors\\.called\\(&\"([A-Za-z_.0-9]+)\"\\)\\)$")
	var func_of := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	for path: String in texts:
		var lines: PackedStringArray = texts[path].split("\n")
		for at in lines.size():
			if not lines[at].contains("SimDoors.called(") or lines[at].strip_edges().begins_with("#"):
				continue
			var hit: RegExMatch = line_of.search(lines[at])
			var name: StringName = StringName(hit.get_string(1)) if hit != null else &""
			var start: RegExMatch = func_of.search(lines[at - 1]) if at > 0 else null
			if hit == null:
				out.append("%s:%d calls SimDoors.called outside a door's line (`assert(not SimDoors.watched or SimDoors.called(&\"Class.function\"))`): only the assert is gone from a release build" % [path, at + 1])
			elif not SimDoors.DOORS.has(name) or SimDoors.DOORS[name] != path:
				out.append("%s:%d names the door %s, which SimDoors.DOORS does not name for this script" % [path, at + 1, name])
			elif start == null or start.get_string(1) != String(name).get_slice(".", 1):
				out.append("%s:%d the door %s's line is not the first of its function `%s`" % [path, at + 1, name, String(name).get_slice(".", 1)])
			else:
				seen[name] = true
	for name: StringName in SimDoors.DOORS:
		if not seen.has(name):
			out.append("SimDoors.DOORS names %s, but %s has no function `%s` that begins with its line" % [name, SimDoors.DOORS[name], String(name).get_slice(".", 1)])
	return out
