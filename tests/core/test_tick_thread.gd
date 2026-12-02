extends "res://tests/support/suite.gd"
## The tick's own thread, the one wait and the Tick's waited mode (perf plan T4-11c:
## core/sim/tick_thread.gd, docs/milestones/perf-t4-11.md). Stand-in areas join a Tick of the
## test's own and record which thread stepped them; every wait is under a watchdog
## (tests/support/watchdog.gd), so a deadlock fails the test in seconds and hangs nothing.
##
## Where a build has no threads (the web) the thread is never made: the tests say so and pass.

const TickScript := preload("res://core/sim/tick.gd")
const Watchdog := preload("res://tests/support/watchdog.gd")

## Seconds a test's waits may take before its watchdog gives them up.
const LIMIT: float = 10.0

## An area: records each step with the thread that ran it.
class Area:
	extends Node
	var calls: Array = []

	func _init(area_name: String, into: Array) -> void:
		name = area_name
		calls = into

	func step(_delta: float) -> void:
		calls.append([String(name), OS.get_thread_caller_id()])


var _tick: TickScript
var _areas: Node
var _dog: Watchdog
## Every step of this test: [area, thread id].
var calls: Array = []


func before_each() -> void:
	calls = []
	_areas = own(Node.new()) as Node
	root.add_child(_areas)
	_tick = own(TickScript.new()) as TickScript
	for area_name: String in ["Projectiles", "Spells", "Combat"]:
		_join(area_name).steps(StringName(area_name), _stand_in(area_name).step).fresh_because("a stand-in")
	_dog = null


func after_each() -> void:
	if _dog != null:
		check(not _dog.stop(), "no wait ran into the time limit (%d s)" % int(LIMIT))
	_tick.end_thread()


func _stand_in(area_name: String) -> Area:
	var found: Area = _areas.get_node_or_null(NodePath(area_name)) as Area
	if found == null:
		found = Area.new(area_name, calls)
		_areas.add_child(found)
	return found


func _join(area_name: String) -> SimArea:
	return _tick.add_area(StringName(area_name), _stand_in(area_name))


## The Tick in its waited mode, its thread made, its waits under the watchdog. False (said) where
## this build has no thread to make.
func _waited() -> bool:
	if not TickThread.available():
		print("NOTE: this build has no threads; the tick's thread is never made, nothing to test")
		return false
	_tick.waited = true
	check(_tick._thread_started(), "the tick's thread is made")
	# Whichever thread has steps open: a test's second Tick is under it too.
	_dog = Watchdog.new(LIMIT, TickThread.give_up_open)
	return true


func _names() -> Array[String]:
	var out: Array[String] = []
	for call: Array in calls:
		out.append(call[0])
	return out


func test_without_the_waited_mode_no_thread_is_made() -> void:
	var main: int = OS.get_thread_caller_id()
	_tick.run(TickScript.DT)
	check_equal(_names(), ["Projectiles", "Spells", "Combat"] as Array[String], "the steps in order")
	for call: Array in calls:
		check_equal(call[1], main, "%s stepped on the caller's thread" % call[0])
	check(_tick.thread == null, "no thread was made")
	check(not TickThread.in_steps(), "and nothing is a tick's thread")


func test_a_build_without_threads_steps_on_the_callers_thread() -> void:
	if TickThread.available():
		check(OS.has_feature("threads") and not OS.has_feature("web"), "a thread only on a desktop build with threads")
		return
	_tick.waited = true
	_tick.run(TickScript.DT)
	check_equal(_names(), ["Projectiles", "Spells", "Combat"] as Array[String], "the waited mode without threads steps as ever")
	check(_tick.thread == null or not _tick.thread.is_started(), "and starts no thread")


func test_the_waited_mode_runs_the_steps_on_the_ticks_thread_in_order() -> void:
	if not _waited():
		return
	var main: int = OS.get_thread_caller_id()
	var seen: Array[bool] = []
	_join("Entities").steps(&"Entities", func(_delta: float) -> void: seen.append(TickThread.in_steps())).fresh_because("a stand-in")
	var ticked: Array[int] = []
	_tick.ticked.connect(func() -> void: ticked.append(OS.get_thread_caller_id()))
	_tick.run(TickScript.DT)
	_tick.run(TickScript.DT)
	check_equal(_names(), ["Projectiles", "Spells", "Combat", "Projectiles", "Spells", "Combat"] as Array[String], "the steps in order, tick after tick")
	var thread_id: int = calls[0][1]
	check(thread_id != main, "the steps ran on another thread than the main one")
	for call: Array in calls:
		check_equal(call[1], thread_id, "%s stepped on the tick's one thread" % call[0])
	check_equal(seen, [true, true] as Array[bool], "a step is on the tick's thread, in its steps")
	check(not TickThread.in_steps(), "the main thread is not")
	check_equal(ticked, [main, main] as Array[int], "the close, and `ticked`, are the main thread's")
	check_equal(_tick.thread.handed, 2, "one hand-over a tick")
	check_equal(_tick.count, 2, "the clock moved on")
	check(not _tick.thread.is_open(), "no steps are open after a tick")
	check(not TreeLater.holding and not ViewLater.holding and Sim.stepping == null and not Actor.views_later, "the steps' flags ended with them")


func test_on_main_asked_from_waited_steps_is_served_by_the_main_thread() -> void:
	if not _waited():
		return
	var main: int = OS.get_thread_caller_id()
	var served: Array = []
	var swap := func(_delta: float) -> void:
		var asker: int = OS.get_thread_caller_id()
		var answer: Variant = TreeLater.on_main(func() -> int:
			# The work, on the main thread, the asker parked: the tree may be changed in place.
			_stand_in("Combat").process_mode = Node.PROCESS_MODE_DISABLED
			served.append([OS.get_thread_caller_id(), TreeLater.on_main_running, TreeLater.holding, _tick.thread.is_open()])
			return 7)
		served.append([asker, answer, TreeLater.holding])
	_join("Swapper").steps(&"Spells", swap).fresh_because("a stand-in")
	var calls_before: int = TreeLater.on_main_calls
	_tick.run(TickScript.DT)
	check_equal(served.size(), 2, "the work ran, and the step went on after it")
	if served.size() == 2:
		check_equal(served[0], [main, true, false, true], "the work ran on the main thread, the holding lifted, the steps still open")
		check(served[1][0] != main, "asked from the tick's thread")
		check_equal(served[1][1], 7, "which took the work's answer")
		check(served[1][2], "and went on with the steps' holding back")
	check_equal(TreeLater.on_main_calls - calls_before, 1, "one on_main")
	check_equal(_tick.thread.asked, 1, "served inside the one wait")
	check_equal(_names(), ["Projectiles", "Spells"] as Array[String], "Combat, turned off by the work, is not stepped: the list was worked out again on the main thread")


func test_a_parked_step_lets_the_main_thread_act_while_the_steps_are_open() -> void:
	if not _waited():
		return
	var main: int = OS.get_thread_caller_id()
	var acted: Array = []
	_join("Parker").steps(&"Spells", func(_delta: float) -> void:
		TickThread.park(func() -> void:
			acted.append([OS.get_thread_caller_id(), _tick.thread.is_open(), TickThread.in_steps(), TreeLater.holding, _names()]))).fresh_because("a stand-in")
	_tick.run(TickScript.DT)
	check_equal(acted, [[main, true, false, true, ["Projectiles", "Spells"] as Array[String]]], "the main thread acted mid-steps: the steps open, their holding on, Combat not yet stepped")
	check_equal(_names(), ["Projectiles", "Spells", "Combat"] as Array[String], "and the steps went on")
	# On one thread the hook calls at once.
	var at_once: Array[int] = []
	TickThread.park(func() -> void: at_once.append(OS.get_thread_caller_id()))
	check_equal(at_once, [main] as Array[int], "asked outside a tick's thread, the work is called at once")


func test_the_thread_by_hand_hands_waits_and_ends() -> void:
	if not TickThread.available():
		print("NOTE: this build has no threads; nothing to test")
		return
	var thread := TickThread.new()
	check(thread.wait(), "a wait with no steps open returns at once")
	check(thread.start() and thread.start(), "started, once")
	_dog = Watchdog.new(LIMIT, thread.give_up)
	var ran: Array[int] = []
	thread.hand(func() -> void: ran.append(int(TickThread.ask_main(func() -> int: return 3))))
	check(thread.is_open(), "the steps are open from the hand-over")
	# Ended with steps open: they are waited for through the one wait (their ask served), then joined.
	thread.end()
	check_equal(ran, [3] as Array[int], "the steps in hand finished, their ask served, before the thread ended")
	check(not thread.is_started() and not thread.is_open(), "ended")


func test_a_tick_that_goes_ends_its_thread() -> void:
	if not _waited():
		return
	_tick.run(TickScript.DT)
	var thread: TickThread = _tick.thread
	# As the game quits: the Tick leaves the tree with its thread parked (its `_exit_tree`, called by
	# hand: in the tree a second Tick would hear the game's commands).
	_tick._exit_tree()
	check(_tick.thread == null and not thread.is_started(), "a Tick leaving the tree ends and joins its thread")
	# A Tick freed out of the tree (a test's own) ends it too.
	var other := TickScript.new()
	other.waited = true
	other.add_area(&"Combat", _stand_in("Combat")).steps(&"Combat", _stand_in("Combat").step).fresh_because("a stand-in")
	other.run(TickScript.DT)
	var others: TickThread = other.thread
	check(others != null and others.is_started(), "another Tick's thread")
	other.free()
	check(not others.is_started(), "a Tick freed ends and joins its thread")


func test_a_step_that_never_returns_is_given_up_not_waited_for() -> void:
	if not _waited():
		return
	_dog.stop()
	_dog = null
	# A step hung on a semaphore of the test's own, and a short watchdog.
	var hung := Semaphore.new()
	_join("Hanger").steps(&"Spells", func(_delta: float) -> void: hung.wait()).fresh_because("a stand-in")
	var thread: TickThread = _tick.thread
	var short := Watchdog.new(0.2, thread.give_up)
	Engine.print_error_messages = false
	_tick.run(TickScript.DT)
	Engine.print_error_messages = true
	check(short.stop(), "the watchdog fired")
	check(thread.is_lost() and not thread.is_started(), "the wait was given up: the thread is lost")
	check(not thread.wait(), "a wait of a lost thread returns at once, false")
	check(not TickThread.in_steps(), "no steps are open for anyone")
	# Quitting with the thread still hung returns at once (it is left behind, never joined).
	_tick.end_thread()
	check(_tick.thread == null, "the Tick let go of it")
	# The next tick steps on the caller's thread: a lost thread hands nothing more.
	calls.clear()
	_tick.set_ticking(_stand_in("Hanger"), false)
	_tick.waited = false
	# The lost steps never ended, so their flags stand: put back as their end would.
	Actor.views_later = false
	TreeLater.after_main = Callable()
	Sim.stepping = null
	TreeLater.run()
	_tick.run(TickScript.DT)
	check_equal(_names(), ["Projectiles", "Spells", "Combat"] as Array[String], "the Tick steps on, on one thread")
	# The hung step is let go, so its thread runs out and is joined after all.
	hung.post()
	for i in 2000:
		if not thread._thread.is_alive():
			break
		OS.delay_msec(1)
	thread.end()
	check(thread._thread == null, "a lost thread whose steps returned after all is joined")
