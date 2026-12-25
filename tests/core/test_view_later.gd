extends "res://tests/support/suite.gd"
## ViewLater (core/sim/view_later.gd, perf plan T4-9): a view's handler of an event sent in the tick
## is called after its steps, in the order sent, with what was sent; outside a tick at once. The
## Tick's own run keeps and lets them go, and the main thread's work (`TreeLater.on_main`) hears
## what was kept first, then its own at once.

const EventsScript := preload("res://core/events/events.gd")
const TickScript := preload("res://core/sim/tick.gd")


class Ear:
	extends RefCounted
	var heard: Array = []

	func on_room(room_id: StringName, room: int) -> void:
		heard.append([&"room", room_id, room])

	func on_rewards(left: PackedByteArray, again: bool) -> void:
		heard.append([&"rewards", left, again])

	func on_waiting(player: int, offers: Array[Dictionary]) -> void:
		heard.append([&"waiting", player, offers])

	func on_waiting_room(room_id: StringName, room: int) -> void:
		heard.append([&"left room", room_id, room])

	func on_room_then(room_id: StringName, room: int, then: int, seen: Array) -> void:
		heard.append([&"then", room_id, room, then, seen])


## A view whose listener is a lambda of its own (the panels' `altar_changed` was).
class LambdaEar:
	extends Node
	var heard: int = 0

	func listener() -> Callable:
		return func(_room_id: StringName, _room: int) -> void: heard += 1

	func listener_left() -> Callable:
		return func(_room: int) -> void: heard += 1


## A stand-in for the simulation a moment reads: what is true only as an event is sent.
class World:
	extends RefCounted
	var now: int = 0
	var seen: Array = []
	var asked: Array = []

	func moment(args: Array) -> Array:
		asked.append(args.duplicate())
		return [now, seen]


var _bus: EventsScript
var _ear: Ear


func before_each() -> void:
	_bus = EventsScript.new()
	_ear = Ear.new()
	ViewLater.hear(_bus.room_entered, _ear.on_room)
	ViewLater.hear(_bus.rooms_rewards_left, _ear.on_rewards)
	ViewLater.hear(_bus.rewards_waiting_changed, _ear.on_waiting)


func after_each() -> void:
	ViewLater.run()
	TreeLater.run()


func test_outside_a_tick_a_view_hears_at_once() -> void:
	_bus.room_entered.emit(&"a", 2)
	check_equal(_ear.heard, [[&"room", &"a", 2]], "heard as it was sent")
	check_equal(ViewLater.waiting(), 0, "nothing kept")


func test_in_a_tick_a_view_hears_after_the_steps_in_order() -> void:
	ViewLater.holding = true
	_bus.room_entered.emit(&"a", 1)
	_bus.rooms_rewards_left.emit(PackedByteArray([1]), false)
	_bus.room_entered.emit(&"b", 2)
	check_equal(_ear.heard.size(), 0, "nothing heard in the steps")
	check_equal(ViewLater.waiting(), 3, "three calls kept")
	ViewLater.run()
	check_equal(_ear.heard, [[&"room", &"a", 1], [&"rewards", PackedByteArray([1]), false], [&"room", &"b", 2]], "heard after them, in the order sent")
	check(not ViewLater.holding, "the steps' end lets the views hear at once again")


func test_a_kept_call_has_what_was_sent_not_a_later_change() -> void:
	var offers: Array[Dictionary] = [{&"offer": 1}]
	ViewLater.holding = true
	_bus.rewards_waiting_changed.emit(0, offers)
	offers.append({&"offer": 2})
	ViewLater.run()
	check_equal((_ear.heard[0][2] as Array).size(), 1, "the array as it was sent")
	check((_ear.heard[0][2] as Array).is_typed(), "still typed")


func test_a_kept_packed_array_is_what_was_sent_when_the_sender_clears_its_own() -> void:
	# As Cover's rooms send `cover_changed` and clear their arrays after (a regression: the view saw
	# them empty).
	var left := PackedByteArray([1, 0, 1])
	ViewLater.holding = true
	_bus.rooms_rewards_left.emit(left, false)
	left.resize(0)
	ViewLater.run()
	check_equal(_ear.heard[0][1], PackedByteArray([1, 0, 1]), "the packed array as it was sent")


func test_hearing_twice_is_once_and_unhear_lets_go() -> void:
	ViewLater.hear(_bus.room_entered, _ear.on_room)
	check(ViewLater.hears(_bus.room_entered, _ear.on_room), "heard")
	_bus.room_entered.emit(&"a", 1)
	check_equal(_ear.heard.size(), 1, "heard once")
	ViewLater.unhear(_bus.room_entered, _ear.on_room)
	check(not ViewLater.hears(_bus.room_entered, _ear.on_room), "not heard")
	_bus.room_entered.emit(&"a", 1)
	check_equal(_ear.heard.size(), 1, "heard no more")


func test_a_listener_gone_before_the_steps_end_is_dropped() -> void:
	var node := Node.new()
	var heard: Array[int] = []
	var listen := func(_room_id: StringName, room: int) -> void: heard.append(room)
	node.set_meta(&"n", 0)
	ViewLater.hear(_bus.room_entered, node.set_meta.bind(&"n", 1).unbind(2))
	ViewLater.holding = true
	_bus.room_entered.emit(&"a", 1)
	node.free()
	ViewLater.run()
	check_equal(ViewLater.waiting(), 0, "dropped, nothing called on a freed listener")
	# A new hearing lets go of the connection whose listener is gone.
	ViewLater.hear(_bus.room_entered, listen)
	var relayed: int = 0
	for connection: Dictionary in _bus.room_entered.get_connections():
		if ViewLater.is_relayed(connection[&"callable"]):
			relayed += 1
	check_equal(relayed, 2, "the ear's and the new one's, not the freed node's")


func test_a_relay_whose_listener_is_gone_lets_go_as_it_is_sent() -> void:
	var node := Node.new()
	ViewLater.hear(_bus.room_left, node.set_meta.bind(&"n", 1).unbind(1))
	node.free()
	_bus.room_left.emit(1)
	for connection: Dictionary in _bus.room_left.get_connections():
		check(not ViewLater.is_relayed(connection[&"callable"]), "no relay left on the signal")


## A lambda whose object is gone answers from freed memory (found 2026-12-04: a test's freed HUD made
## the next HUD's hearing read a bad object slot, now and then): its relay is never asked once the
## object it was heard for is gone. Its kept call is dropped, a new hearing lets it go unasked, and
## an event sent lets it go too.
func test_a_lambda_listeners_relay_is_never_asked_once_its_object_is_gone() -> void:
	var ear := LambdaEar.new()
	var listen: Callable = ear.listener()
	ViewLater.hear(_bus.room_entered, listen)
	var relay: ViewLater = null
	for connection: Dictionary in _bus.room_entered.get_connections():
		var made: Callable = connection[&"callable"]
		if ViewLater.is_relayed(made) and ViewLater.listener_of(made) == listen:
			relay = made.get_object() as ViewLater
	check(relay != null and relay.owner == ear.get_instance_id(), "its relay knows the object it was heard for")
	_bus.room_entered.emit(&"a", 1)
	check_equal(ear.heard, 1, "heard while its object stands")
	ViewLater.holding = true
	var waiting: int = ViewLater.waiting()
	_bus.room_entered.emit(&"b", 2)
	check_equal(ViewLater.waiting(), waiting + 2, "kept in the tick (the ear's and the lambda's)")
	ear.free()
	ViewLater.run()
	check_equal(ViewLater.waiting(), 0, "its kept call is dropped with its object (nothing called on it)")
	check(not ViewLater.hears(_bus.room_entered, listen), "a hearing lets its relay go")
	var other := LambdaEar.new()
	ViewLater.hear(_bus.room_left, other.listener_left())
	other.free()
	_bus.room_left.emit(1)
	for connection: Dictionary in _bus.room_left.get_connections():
		check(not ViewLater.is_relayed(connection[&"callable"]), "an event sent lets a gone lambda's relay go")


func test_a_kept_call_that_runs_the_main_threads_work_keeps_the_order() -> void:
	ViewLater.holding = true
	_bus.room_entered.emit(&"first", 1)
	_bus.room_entered.emit(&"second", 2)
	var work_room: Array[bool] = [false]
	var nested := func(_room_id: StringName, room: int) -> void:
		if room == 1 and not work_room[0]:
			work_room[0] = true
			TreeLater.on_main(func() -> void: _bus.room_entered.emit(&"work", 0))
	ViewLater.unhear(_bus.room_entered, _ear.on_room)
	ViewLater.hear(_bus.room_entered, nested)
	ViewLater.hear(_bus.room_entered, _ear.on_room)
	ViewLater.holding = true
	_bus.room_entered.emit(&"third", 1)
	ViewLater.run()
	check(not ViewLater.holding, "not holding after")
	check_equal(ViewLater.waiting(), 0, "every call made")
	check_equal(_ear.heard, [[&"room", &"first", 1], [&"room", &"second", 2], [&"room", &"third", 1], [&"room", &"work", 0]], "each once, in the order sent: the kept ones before the work's own")


func test_the_main_threads_work_hears_what_was_kept_first() -> void:
	ViewLater.holding = true
	TreeLater.holding = true
	_bus.room_entered.emit(&"old", 1)
	TreeLater.on_main(func() -> void:
		check_equal(_ear.heard.size(), 1, "what the steps told is heard before the work")
		_bus.room_entered.emit(&"new", 0)
		check_equal(_ear.heard.size(), 2, "the work's own heard at once"))
	check(ViewLater.holding and TreeLater.holding, "the steps hold again after the work")
	_bus.room_entered.emit(&"after", 2)
	TreeLater.run()
	ViewLater.run()
	check_equal(_ear.heard, [[&"room", &"old", 1], [&"room", &"new", 0], [&"room", &"after", 2]], "in the order sent")


func test_the_ticks_run_keeps_its_calls_until_its_steps_end() -> void:
	var tick: TickScript = TickScript.new()
	tick.events = _bus
	var area_node := Node.new()
	root.add_child(area_node)
	tick.add_area(&"Flow", area_node).steps(&"Flow", _step_tells)
	tick.run(TickScript.DT)
	check_equal(_ear.heard, [[&"room", &"in a step", 0], [&"room", &"held", 1]], "both heard by the tick's end, in order")
	check(not ViewLater.holding, "not holding after the tick")
	area_node.free()
	tick.free()


func _step_tells(_delta: float) -> void:
	_bus.room_entered.emit(&"in a step", 0)
	check(ViewLater.holding and _ear.heard.is_empty(), "kept in the step")
	_bus.room_entered.emit(&"held", 1)


func test_a_moment_that_returns_null_leaves_the_event() -> void:
	# T4-9b: an event shown another way (a hit the hit table tells as a row), or not its listener's,
	# is left as it is sent: no call, and nothing kept until the steps end.
	var leave: Array[bool] = [true]
	var moment := func(_args: Array) -> Variant:
		return null if leave[0] else ViewLater.NOTHING
	ViewLater.hear_at(_bus.room_entered, _ear.on_waiting_room, moment)
	_ear.heard.clear()
	_bus.room_entered.emit(&"a", 1)
	check_equal(_ear.heard, [[&"room", &"a", 1]], "outside a tick, left by its listener (the other hears it)")
	ViewLater.holding = true
	var kept: int = ViewLater.kept_total
	_bus.room_entered.emit(&"b", 2)
	check_equal(ViewLater.kept_total, kept + 1, "in a tick, no call kept for it (only the other's)")
	leave[0] = false
	_bus.room_entered.emit(&"c", 3)
	leave[0] = true
	check_equal(ViewLater.kept_total, kept + 3, "one the moment takes is kept")
	ViewLater.run()
	check_equal(_ear.heard, [[&"room", &"a", 1], [&"room", &"b", 2], [&"room", &"c", 3], [&"left room", &"c", 3]], "and heard after the steps, with nothing more than its arguments")
	check_equal(ViewLater.NOTHING, [], "NOTHING is left as it was")


func test_a_moment_is_read_as_the_event_is_sent_and_heard_after_the_steps() -> void:
	# T4-9b: what a view reads as an event is sent (the cast leaving, where a body stands) follows
	# its arguments into the kept call, as it was then, however the steps go on.
	var world := World.new()
	world.seen = [1]
	ViewLater.hear_at(_bus.room_cleared, _ear.on_room_then, world.moment)
	ViewLater.holding = true
	world.now = 5
	_bus.room_cleared.emit(&"a", 3)
	world.now = 9
	world.seen.append(2)
	check_equal(world.asked, [[&"a", 3]], "the moment was read with the event's arguments, as it was sent")
	check_equal(_ear.heard.size(), 0, "nothing heard in the steps")
	ViewLater.run()
	check_equal(_ear.heard, [[&"then", &"a", 3, 5, [1]]], "heard after them with what the moment read then (its Array copied)")
	_ear.heard.clear()
	_bus.room_cleared.emit(&"b", 4)
	check_equal(_ear.heard, [[&"then", &"b", 4, 9, [1, 2]]], "outside a tick, heard at once with its moment")
	check(ViewLater.hears(_bus.room_cleared, _ear.on_room_then), "a moment's listener is heard as any")
	ViewLater.unhear(_bus.room_cleared, _ear.on_room_then)
	check(not ViewLater.hears(_bus.room_cleared, _ear.on_room_then), "and let go as any")
