extends "res://tests/support/suite.gd"
## The steps' flags by thread (perf plan T4-11d, docs/milestones/perf-t4-11.md; core/sim/README.md,
## "The steps' flags"): `ViewLater.holding`, `TreeLater.holding` and `Actor.views_later` are the
## Tick's word, and with its steps on the tick's own thread they hold for that thread alone. A step
## parked (`TickThread.park`, T4-11c's hook) lets the main thread act while the steps are open:
## the event it sends is heard at once, the node it frees, adds or removes is changed at once, the
## body it moves has its node set at once, and the tick's kept lists are whole, made in order at
## the close. On one thread the flags hold for whoever asks, as ever.
##
## Every wait is under a watchdog (tests/support/watchdog.gd). Where a build has no threads (the
## web) the thread is never made: the tests say so and pass.

const TickScript := preload("res://core/sim/tick.gd")
const Watchdog := preload("res://tests/support/watchdog.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")

const LIMIT: float = 10.0

## What sends the event (no Node: any thread may send it).
class Teller:
	extends RefCounted
	signal told(what: String)


var _tick: TickScript
var _areas: Node
var _dog: Watchdog
var _teller: Teller
var _heard: Array[String] = []
var _world: Fixture


func before_each() -> void:
	_areas = own(Node.new()) as Node
	root.add_child(_areas)
	_tick = own(TickScript.new()) as TickScript
	_teller = Teller.new()
	_heard = []
	ViewLater.hear(_teller.told, _on_told)
	_dog = null
	_world = null


func after_each() -> void:
	if _dog != null:
		check(not _dog.stop(), "no wait ran into the time limit (%d s)" % int(LIMIT))
	_tick.end_thread()
	ViewLater.unhear(_teller.told, _on_told)
	if _world != null:
		_world.free_all()
	# Whatever a failed test left of the steps' words: as no steps.
	ViewLater.holding_for = ViewLater.ANYONE
	TreeLater.holding_for = TreeLater.ANYONE
	Actor.views_later_for = Actor.ANYONE
	TreeLater.flags_to = Callable()


func _on_told(what: String) -> void:
	_heard.append(what)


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


func test_what_the_main_thread_sends_and_frees_beside_the_steps_is_made_at_once() -> void:
	if not _waited():
		return
	var main: int = OS.get_thread_caller_id()
	var kept_node := own(Node.new()) as Node
	var freed := Node.new()
	var parent := own(Node.new()) as Node
	var added := Node.new()
	var removed := Node.new()
	root.add_child(kept_node)
	root.add_child(freed)
	root.add_child(parent)
	parent.add_child(removed)
	# What the main thread saw as it acted, and what the tick's thread saw after it.
	var seen: Dictionary = {}
	_steps(&"Spells", func(_delta: float) -> void:
		# The tick's own: kept.
		_teller.told.emit("the step's first")
		TreeLater.free_node(kept_node)
		seen["step"] = [ViewLater.held(), TreeLater.held(), ViewLater.waiting(), TreeLater.waiting()]
		TickThread.park(func() -> void:
			_teller.told.emit("the main thread's")
			TreeLater.free_node(freed)
			TreeLater.add(parent, added)
			TreeLater.remove(removed)
			seen["main"] = [OS.get_thread_caller_id(), ViewLater.holding, TreeLater.holding, ViewLater.held(), TreeLater.held(), _heard.duplicate(), freed.is_queued_for_deletion(), added.get_parent() == parent, removed.get_parent() == null, ViewLater.waiting(), TreeLater.waiting(), TreeLater.in_play(added)])
		_teller.told.emit("the step's second")
		seen["after"] = [ViewLater.held(), TreeLater.held(), ViewLater.waiting(), TreeLater.waiting(), _heard.duplicate()])
	_tick.run(TickScript.DT)
	check_equal(seen.get("step"), [true, true, 1, 1], "in the step, on the tick's thread: both hold, its event and its node kept")
	var heard_then: Array[String] = ["the main thread's"]
	check_equal(seen.get("main"), [main, true, true, false, false, heard_then, true, true, true, 1, 1, true], "parked: the Tick's words stand, but not for the main thread: its event heard at once, its node freed, added and removed at once, the tick's lists as they were")
	check_equal(seen.get("after"), [true, true, 2, 1, heard_then], "the step went on: its next event kept behind its first, the lists whole")
	var heard_all: Array[String] = ["the main thread's", "the step's first", "the step's second"]
	check_equal(_heard, heard_all, "the close made the tick's kept calls, in order")
	check(not is_instance_valid(kept_node), "and the tick's kept change (a node freed in the steps is gone at the close)")
	check_equal(ViewLater.waiting() + TreeLater.waiting(), 0, "nothing left waiting")
	removed.free()


func test_the_flags_are_the_ticks_thread_alone_while_its_steps_run_on_it() -> void:
	if not _waited():
		return
	var seen: Array = []
	_steps(&"Spells", func(_delta: float) -> void:
		var me: int = OS.get_thread_caller_id()
		seen.append([ViewLater.holding_for == me, TreeLater.holding_for == me, Actor.views_later_for == me, Sim.stepping == _tick.sim]))
	var main: int = OS.get_thread_caller_id()
	_tick.run(TickScript.DT)
	check_equal(seen, [[true, true, true, true]], "in waited steps each flag is the tick's thread's")
	check_equal([ViewLater.holding_for, TreeLater.holding_for, Actor.views_later_for], [ViewLater.ANYONE, TreeLater.ANYONE, Actor.ANYONE], "and anyone's again after them")
	# On one thread: anyone's, so the steps hold for their caller (the main thread).
	_tick.waited = false
	seen.clear()
	_steps(&"Combat", func(_delta: float) -> void:
		seen.append([OS.get_thread_caller_id() == main, ViewLater.holding_for, TreeLater.holding_for, Actor.views_later_for, ViewLater.held(), TreeLater.held()]))
	_tick.run(TickScript.DT)
	check_equal(seen.back(), [true, ViewLater.ANYONE, TreeLater.ANYONE, Actor.ANYONE, true, true], "on one thread the flags hold for whoever asks")


func test_a_body_moved_beside_the_steps_has_its_node_set_at_once() -> void:
	if not _waited():
		return
	_world = Fixture.new(root)
	_world.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	_tick.actors = _world.table
	var kinds: Array[StringName] = [&"health", &"mover"]
	var stepped: Actor = _world.actor(Vector2(100.0, 100.0), kinds)
	var beside: Actor = _world.actor(Vector2(100.0, 140.0), kinds)
	var to := Vector2(150.25, 90.5)
	var seen: Dictionary = {}
	_steps(&"Spells", func(_delta: float) -> void:
		stepped.set_place(to)
		seen["step"] = [_world.table.places[stepped.id], _world.table.shown[stepped.id]]
		TickThread.park(func() -> void:
			beside.set_place(to + Vector2(0.0, 40.0))
			seen["main"] = [beside.global_position, _world.table.places[beside.id], _world.table.shown[beside.id], stepped.global_position]))
	_tick.run(TickScript.DT)
	check_equal(seen.get("step"), [to, Vector2(100.0, 100.0)], "the tick's thread's move writes the row alone")
	check_equal(seen.get("main"), [to + Vector2(0.0, 40.0), to + Vector2(0.0, 40.0), to + Vector2(0.0, 40.0), Vector2(100.0, 100.0)], "the main thread's move beside the steps sets its node and its row at once; the stepped body's node waits")
	check_equal(stepped.global_position, to, "the close shows the stepped body's row")
	check_equal(beside.global_position, to + Vector2(0.0, 40.0), "and leaves the other where the main thread put it")


## `TreeLater.on_main`'s work is the steps' own, done by the main thread in the parked asker's
## place: the steps' flags are the main thread's for its length, so it computes what it does on one
## thread (a move writes the row alone), and they are the tick's thread's again after it.
func test_on_mains_work_keeps_the_steps_words_in_the_ticks_place() -> void:
	if not _waited():
		return
	_world = Fixture.new(root)
	_world.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	_tick.actors = _world.table
	var kinds: Array[StringName] = [&"health", &"mover"]
	var body: Actor = _world.actor(Vector2(100.0, 100.0), kinds)
	var to := Vector2(150.25, 90.5)
	var main: int = OS.get_thread_caller_id()
	var seen: Dictionary = {}
	_steps(&"Spells", func(_delta: float) -> void:
		var me: int = OS.get_thread_caller_id()
		TreeLater.on_main(func() -> void:
			body.set_place(to)
			seen["work"] = [OS.get_thread_caller_id() == main, Actor.views_later_for == main, TreeLater.held(), ViewLater.held(), _world.table.places[body.id], body.global_position])
		seen["after"] = [Actor.views_later_for == me, TreeLater.holding_for == me, ViewLater.holding_for == me, TreeLater.held(), ViewLater.held()])
	_tick.run(TickScript.DT)
	check_equal(seen.get("work"), [true, true, false, false, to, Vector2(100.0, 100.0)], "the work, on the main thread: the tree's and the views' holding lifted, a move still the row's alone")
	check_equal(seen.get("after"), [true, true, true, true, true], "after it the flags are the tick's thread's again, and hold")
	check_equal(body.global_position, to, "the close shows the row")
	check(not TreeLater.flags_to.is_valid(), "the Tick's hook is gone with its steps")


## Steps lost (a step that never returns, its wait given up) never reach their end: the Tick puts
## the flags back to anyone's, so they stand as they did before T4-11d (for whoever asks) and the
## close and the next open are not told a dead thread holds them.
func test_steps_given_up_leave_the_flags_anyones() -> void:
	if not _waited():
		return
	_dog.stop()
	_dog = null
	var hung := Semaphore.new()
	_steps(&"Spells", func(_delta: float) -> void: hung.wait())
	var thread: TickThread = _tick.thread
	var short := Watchdog.new(0.2, thread.give_up)
	Engine.print_error_messages = false
	_tick.run(TickScript.DT)
	Engine.print_error_messages = true
	check(short.stop(), "the watchdog fired")
	check_equal([ViewLater.holding_for, TreeLater.holding_for, Actor.views_later_for, TreeLater.flags_to.is_valid()], [ViewLater.ANYONE, TreeLater.ANYONE, Actor.ANYONE, false], "the lost steps' flags are anyone's, the Tick's hook gone")
	_tick.end_thread()
	# The lost steps never ended, so their own words stand: put back as their end would.
	Actor.views_later = false
	TreeLater.after_main = Callable()
	Sim.stepping = null
	TreeLater.run()
	# The hung step is let go, so its thread runs out and is joined after all.
	hung.post()
	for i in 2000:
		if not thread._thread.is_alive():
			break
		OS.delay_msec(1)
	thread.end()
