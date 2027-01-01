class_name SimDoors
extends RefCounted
## The main thread's check at the simulation's doors (perf plan T4-11f, docs/milestones/perf-t4-11.md,
## rule R2: the main thread touches the simulation only while the tick's thread is parked;
## core/sim/README.md, "The doors").
##
## A **door** is a function everything that changes the simulation from outside its steps goes
## through (DOORS). Each begins with one line:
##
##     assert(not SimDoors.watched or SimDoors.called(&"Snapshot.take"))
##
## (`doors_watched`, a static of the door's own class, in the three scripts whose doors are hot:
## HOT. Testing another class's static costs ten times its own: 0.2 us against 0.02, as a call of
## `TickThread` did for the steps' flags, T4-11d.)
##
## `watched` is true only while steps are open on a tick's own thread (`TickThread.hand` to the
## wait that saw them done: `watch`, the main thread's at both ends, the tick's thread parked). On
## one thread it is never true, so a door costs one test of a static bool in a debug build, and
## nothing in a release build, where an `assert` is not compiled. `called` then asks who calls: the
## tick's thread in its steps may, and so may the main thread inside an `on_main`'s work (the
## steps' own, done in the parked asker's place: `TreeLater.on_main_running`). Anyone else is the
## main thread (or a third) in the simulation beside open steps: an error with its stack, counted
## in `found`. `called` always answers true, so the assert never fails and the door does its work
## as ever: the check tells, it changes nothing of the game.
##
## **Why an assert, not `if`:** both cost the same in a debug build (measured, the perf plan's
## T4-11f lines), and only the assert is gone from a release build; `OS.is_debug_build()` kept in
## a static would leave its test in every release call of `Sim.bits`.
##
## **Silent while the main thread waits.** In the waited mode (`Tick.waited`) the main thread is
## parked for the whole of the steps and calls nothing; only a test's `TickThread.park` acts there.
## The check has teeth from the threaded mode on (T4-11j: a frame drawn beside the steps).
##
## **A new door:** the line above as the function's first, its name in DOORS, and a case in
## tests/core/test_sim_doors.gd (which fails for a name in DOORS no script has the line for, and
## for a line whose name is not in DOORS).

## The doors by name, each with its script: where the line is.
const DOORS: Dictionary[StringName, String] = {
	&"EventBus.apply_command": "res://core/events/events.gd",
	&"Tick.begin_run": "res://core/sim/tick.gd",
	&"SimArea.join": "res://core/sim/sim_area.gd",
	&"Sim.bits": "res://core/sim/sim.gd",
	&"Sim.roll_of": "res://core/sim/sim.gd",
	&"Actors.open": "res://core/actors/actors.gd",
	&"Actors.close": "res://core/actors/actors.gd",
	&"ProjectileManager.spawn": "res://core/projectiles/projectile_manager.gd",
	&"ProjectileManager.spawn_batch": "res://core/projectiles/projectile_manager.gd",
	&"ProjectileManager.clear": "res://core/projectiles/projectile_manager.gd",
	&"ProjectileManager.register_body": "res://core/projectiles/projectile_manager.gd",
	&"ProjectileManager.set_body_shape": "res://core/projectiles/projectile_manager.gd",
	&"ProjectileManager.set_body_ground": "res://core/projectiles/projectile_manager.gd",
	&"SpellRuntime.cast_staff": "res://core/spells/spells.gd",
	&"Snapshot.take": "res://core/sim/snapshot.gd",
	&"Snapshot.restore": "res://core/sim/snapshot.gd",
}

## R3's check (perf plan T4-11h; core/sim/README.md, "The hand-over"): the hand-overs of the views by
## name, each with its script. A hand-over writes what a drawn frame reads, so it is the main
## thread's, the tick parked (the close, a run's start, a snapshot restored, `TreeLater.on_main`'s
## work); called by the tick's thread in its steps it is an error. Each begins with one line, a door's
## twin:
##
##     assert(not SimDoors.watched or SimDoors.handed(&"Actors.hand_view"))
##
## The one exception is no hand-over of this list: the view row a body writes as its id opens
## (`Actor._open_id`, `write_view`), which no frame reaches before the close.
const HAND_OVERS: Dictionary[StringName, String] = {
	&"Actors.hand_view": "res://core/actors/actors.gd",
	&"Actor.write_views": "res://gameplay/actor/actor.gd",
	&"Combat.hand_view": "res://gameplay/combat/combat.gd",
	&"SpellsView.hand": "res://core/spells/spells_view.gd",
	&"ProjectileManager.hand_views": "res://core/projectiles/projectile_manager.gd",
	&"HitTable.hand": "res://core/projectiles/hit_table.gd",
	&"RoomGrid.hand_view": "res://core/projectiles/room_grid.gd",
	&"ShotView.copy_from": "res://core/projectiles/shot_view.gd",
}

## The laying rule's check (perf plan T4-11i; core/sim/README.md, "Laying"): **a laying runs on the
## main thread with the tick parked** (a world swapped, inside `TreeLater.on_main`'s work; a run begun
## at the open; a snapshot restored; between ticks). The room grid's laying functions by name, each
## with its script. A laying writes what the frame reads directly (the walls' marks, the void's grid,
## the holes, the places: never copied a tick), so it is stricter than a door: the tick's thread in
## its steps may not lay either (it asks `TreeLater.on_main`). Each begins with one line, a door's
## twin:
##
##     assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.add_wall"))
##
## Silent on one thread, as a door is (`watched`): there a laying in a step is caught by its
## callers' own checks (`BiomeWorld._lay_now`, `clear`: `TreeLater.held()`).
const LAYINGS: Dictionary[StringName, String] = {
	&"RoomGrid.size_to": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.clear_walls": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.clear_layers": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.open_relay": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.close_relay": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.add_wall": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.add_mouth": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.cut": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.wall_outside": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.build_unlaid": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.add_hole": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.lay_rects": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.set_holes": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.set_holes_outside": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.add_place": "res://core/projectiles/room_grid.gd",
	&"RoomGrid.clear_places": "res://core/projectiles/room_grid.gd",
}

## The scripts whose doors test a static of their own (`doors_watched`): thousands of calls a tick
## at the caps (a roll, an id opened, a shot spawned).
const HOT: Array[Script] = [preload("res://core/sim/sim.gd"), preload("res://core/actors/actors.gd"), preload("res://core/projectiles/projectile_manager.gd")]

## True while steps are open on a tick's own thread: the one word a door tests. Written by `watch`
## alone (the main thread's, the tick's thread parked), read by any thread.
static var watched: bool = false
## A test's: called with each problem's line in place of the error (an error logged fails a test's
## file). Invalid in the game.
static var told: Callable = Callable()
## How many calls the check found wrong since the game began.
static var found: int = 0


## The steps are open on a tick's own thread from now (`on`), or no more: `TickThread`'s, at a
## hand-over's two ends.
static func watch(on: bool) -> void:
	watched = on
	for script in HOT:
		script.set(&"doors_watched", on)


## The door `door` is called while steps are open on a tick's own thread: an error with its stack
## unless the caller is that thread or the main thread inside an `on_main`'s work. Always true (see
## the class doc): written inside a door's `assert`, never called another way.
static func called(door: StringName) -> bool:
	if not TickThread.steps_open() or TickThread.in_steps() or TreeLater.on_main_running:
		return true
	found += 1
	var line: String = "SimDoors: %s was called by another thread than the tick's while its steps are open, and not inside TreeLater.on_main's work (R2, core/sim/README.md \"The doors\"): do it at the open or the close, or ask through TreeLater.on_main\n%s" % [door, _stack()]
	if told.is_valid():
		told.call(line)
	else:
		push_error(line)
	return true


## True while the tick's thread writes the views' back buffers at its steps' end (perf plan T4-11l,
## `Tick._write_back_rows`): no frame reads a back buffer, so a hand-over into one is not R3's.
static var writing_back: bool = false


## The hand-over `hand_over` (HAND_OVERS) is called while steps are open on a tick's own thread: an
## error with its stack when the caller is that thread in its steps (R3: the views are handed over by
## the main thread alone). Always true, as `called`: written inside a hand-over's `assert`.
static func handed(hand_over: StringName) -> bool:
	if not TickThread.in_steps() or writing_back:
		return true
	found += 1
	var line: String = "SimDoors: %s was called by the tick's thread in its steps (R3, core/sim/README.md \"The hand-over\"): a view is handed over by the main thread, at the close\n%s" % [hand_over, _stack()]
	if told.is_valid():
		told.call(line)
	else:
		push_error(line)
	return true


## The laying `laying` (LAYINGS) is called while steps are open on a tick's own thread: an error with
## its stack unless the caller is the main thread inside an `on_main`'s work (the tick's thread itself
## in its steps is told too: a laying is the main thread's). Always true, as `called`: written inside
## a laying's `assert`.
static func laid(laying: StringName) -> bool:
	if not TickThread.steps_open() or (TreeLater.on_main_running and not TickThread.in_steps()):
		return true
	found += 1
	var line: String = "SimDoors: %s was laid while the tick's steps are open, outside TreeLater.on_main's work (the laying rule, core/sim/README.md \"Laying\"): lay on the main thread with the tick parked (inside TreeLater.on_main, at the open, or between ticks)\n%s" % [laying, _stack()]
	if told.is_valid():
		told.call(line)
	else:
		push_error(line)
	return true


## The caller's script stack, a line a frame (empty where the build tracks none).
static func _stack() -> String:
	var lines := PackedStringArray()
	for trace: ScriptBacktrace in Engine.capture_script_backtraces(false):
		# From the door itself: `called` and this are the first two.
		for frame in range(2, trace.get_frame_count()):
			lines.append("    at %s (%s:%d)" % [trace.get_frame_function(frame), trace.get_frame_file(frame), trace.get_frame_line(frame)])
	return "\n".join(lines)
