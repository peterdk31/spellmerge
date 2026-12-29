extends "res://tests/support/thread_guard_games.gd"
## A late frame's ticks in a row (`TickRow`, core/sim/tick.gd, core/sim/README.md "Ticks in a row"): run one
## after the other on the tick's thread beside the drawing, forced here (`Tick.row_ahead`: no late frame
## needed).
##
## - **The game computes the same:** two scripted players' run played and recorded in rows, with a pause, a hit
##   stop and a staff rebuilt on the way, then its recording played one tick at a time on one thread: the
##   state hash equal wherever a row closed. So is a run with a possession, a hold and a fall.
## - **What stops a row** (a node to free, a body's coming, a hold, a listener of `ticked`) leaves the rest of
##   it to the next frame: no tick is lost, run twice or run early.
## - **The views** hear what every tick of a row told, once each and in order.
## - **The input:** a press is the first tick's alone, and one made meanwhile is the next frame's.

const ThreadErrors := preload("res://tests/support/thread_errors.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")

const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
## The physics steps the recorded run plays, each a row of three ticks where nothing stops it.
const STEPS: int = 260
## The most the run to a possession and a fall takes.
const LONG_STEPS: int = 1500
const PAUSE_AT: int = 90
const RESUME_AT: int = 96
const REBUILD_AT: int = 40


## Another source's frames, held on for a row's further ticks as a player's are.
class Held:
	extends FrameSource
	var inner: FrameSource

	func _init(source: FrameSource) -> void:
		inner = source

	func fill_frame(frame: InputFrame, delta: float) -> void:
		inner.fill_frame(frame, delta)

	func repeats() -> bool:
		return true


## A stand-in area: it tells each step it makes, and at `ask_at` does `ask` in the step.
class Teller:
	extends Node
	## (An object of its own sends it: the tick's thread sends no signal of a node in the tree.)
	class Voice:
		extends RefCounted
		signal told(step: int)
	var voice: Voice = Voice.new()
	var steps: int = 0
	var ask_at: int = -1
	var ask: Callable = Callable()

	func step(_delta: float) -> void:
		steps += 1
		voice.told.emit(steps)
		if steps == ask_at:
			ask.call()


func after_each() -> void:
	TickRow.on = true
	game_tick().row_ahead = 0
	await super.after_each()


## The row under way has run all it was asked for, or stopped by itself.
func _let_row_end(tick: TickScript) -> void:
	for i in 20000:
		if not tick._close_owed or not tick.row._open:
			return
		OS.delay_usec(100)
	check(false, "the row ends by itself")


## What the last run recorded in rows came to (`_play_in_rows`).
var _rows: Desync = null
var _closed_at: PackedInt32Array = PackedInt32Array()
var _replay: Replay = null


## A run of `seats` scripted players recorded in rows of three ticks, for at most `steps` physics steps, hashed
## as every `every`th step's row closed (`_rows`, at `_closed_at` ticks). `at_step(step) -> bool` acts between
## rows, as a HUD would, and says when the run has shown enough.
func _play_in_rows(seats: int, steps: int, every: int, at_step: Callable) -> void:
	replays.threaded = true
	await replays.fresh()
	var tick := game_tick()
	var frames: Node = root.get_node("Frames")
	for seat in seats:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
		frames.call("set_source", seat, Held.new(ReplayRun.Scripted.new()))
	await tree.physics_frame
	tick.settle()
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	var doors_before: int = SimDoors.found
	watch_waits()
	frames.call("record", &"play_requested", 0, SEED)
	tick.row_ahead = 2
	var from: int = tick.opened
	var ran_from: int = tick.row.ran_total
	var left_from: int = tick.row.left_total
	_rows = Desync.new()
	_closed_at = PackedInt32Array()
	var done: bool = false
	for step in steps:
		await tree.physics_frame
		_let_row_end(tick)
		tick.settle()
		var ticks: int = tick.opened - from
		if step % every == every - 1 and (_closed_at.is_empty() or _closed_at[_closed_at.size() - 1] != ticks):
			_closed_at.append(ticks)
			_rows.capture(tick.state_areas())
		if done:
			break
		done = bool(at_step.call(step))
	tick.row_ahead = 0
	tick.settle()
	waits_done()
	OS.remove_logger(errors)
	_replay = frames.call("stop_recording")
	var ran: int = tick.row.ran_total - ran_from
	print("TICKS IN A ROW: %d ticks, %d of them after a row's first, %d left to the next step" % [tick.opened - from, ran, tick.row.left_total - left_from])
	check(ran * 2 > tick.opened - from, "most ticks ran after a row's first (%d of %d)" % [ran, tick.opened - from])
	check(tick.row.left_total > left_from, "and some rows were stopped")
	check_equal(_replay.tick_count(), tick.opened - from, "every tick is recorded once")
	check_equal(errors.total(), 0, "nothing is logged: %s %s" % [errors.refused.keys(), errors.others.keys()])
	check_equal(SimDoors.found - doors_before, 0, "no door was called beside open steps")


## The recording of the last run in rows, played a tick at a time on one thread: the same state wherever a row
## closed.
func _check_played_singly() -> void:
	replays.threaded = false
	var plain := Desync.new()
	await replays.play(_replay, 0, plain)
	# (The helper looks for its own recording's pause, at its own ticks.)
	for problem in replays.problems:
		check(problem.contains("the pause menu"), "the recording played out: %s" % problem)
	var single := Desync.new()
	for ticks in _closed_at:
		single.hashes.append(plain.hashes[ticks - 1])
	var parted: int = Desync.first_parting(single, _rows)
	check_equal(parted, -1, "the run in rows is its recording played a tick at a time (parted at tick %d: %s)" % [_closed_at[parted] if parted >= 0 else -1, Desync.members_parting(single.hashes[parted], _rows.hashes[parted]) if parted >= 0 else PackedStringArray()])


func _rebuild(cards: Array[StringName]) -> void:
	var wizard: Actor = root.get_node("Flow").call("get_wizard", 0) as Actor
	EventBus.of(root).emit_signal("staff_cards_requested", 0, 1, cards, wizard.key() if wizard != null else 0, PackedInt32Array())


func test_a_run_played_in_rows_is_its_recording_tick_by_tick() -> void:
	if not has_threads():
		return
	await _play_in_rows(2, STEPS, 1, func(step: int) -> bool:
		if step == REBUILD_AT:
			_rebuild([&"triple", &"fire", &"bolt"])
		if step == PAUSE_AT:
			EventBus.of(root).emit_signal("pause_requested", 0, 1)
		if step == RESUME_AT:
			EventBus.of(root).emit_signal("pause_requested", 0, 0)
		return false)
	await _check_played_singly()


func test_a_possession_a_hold_and_a_fall_in_rows_are_the_recordings() -> void:
	if not has_threads():
		return
	var seen: Dictionary[StringName, bool] = {}
	var possessed: Callable = func(_caster: int, _actor: int) -> void: seen[&"possession"] = true
	replays.room = ARENA
	await _play_in_rows(1, LONG_STEPS, 6, func(step: int) -> bool:
		if step == 2:
			ViewLater.hear(EventBus.of(root).possess_started, possessed)
			EventBus.of(root).emit_signal("dev_give_requested", 0, &"card", &"possess", 1)
		if step == 4:
			_rebuild([&"possess", &"bolt"])
		if seen.has(&"possession") and step % 10 == 0:
			# More foes than it lives through.
			EventBus.of(root).emit_signal("dev_spawn_requested", 0, &"ember_imp")
		var wizard: Actor = root.get_node("Flow").call("get_wizard", 0) as Actor
		if wizard != null and wizard.is_down():
			seen[&"fall"] = true
		if game_tick().sim.hold_left > 0:
			seen[&"hold"] = true
		return seen.size() == 3)
	for what: StringName in [&"possession", &"hold", &"fall"]:
		check(seen.has(what), "the run had a %s" % what)
	await _check_played_singly()


## A fresh threaded game with a teller stepped in it, `row_ahead` further ticks a step.
func _told_game(ahead: int) -> Teller:
	await replays.fresh()
	var tick := game_tick()
	check(tick.go_threaded(), "the game goes threaded")
	var teller := Teller.new()
	teller.name = "Teller"
	root.add_child(teller)
	own(teller)
	tick.add_area(&"Teller", teller).steps(&"Flow", teller.step).fresh_because("a test's stand-in, no state")
	await tree.physics_frame
	tick.settle()
	tick.row_ahead = ahead
	return teller


func _one_step(tick: TickScript) -> void:
	await tree.physics_frame
	_let_row_end(tick)
	tick.settle()


func test_the_views_hear_every_tick_of_a_row_once_in_order() -> void:
	if not has_threads():
		return
	var teller: Teller = await _told_game(2)
	var tick := game_tick()
	var heard: Array[int] = []
	ViewLater.hear(teller.voice.told, func(step: int) -> void: heard.append(step))
	var from: int = teller.steps
	tick.step_physics()
	_let_row_end(tick)
	check(heard.is_empty(), "nothing is heard beside the steps")
	tick.settle()
	check_equal(heard, [from + 1, from + 2, from + 3] as Array[int], "each tick's telling, once, in order")
	check_equal(tick.count, tick.sim.tick, "the clock")
	tick.row_ahead = 0


func test_what_needs_the_main_thread_stops_a_row_and_loses_no_tick() -> void:
	if not has_threads():
		return
	var teller: Teller = await _told_game(2)
	var tick := game_tick()
	var body := Node.new()
	root.add_child(body)
	var asks: Dictionary[String, Callable] = {
		"a node to free": func() -> void: TreeLater.free_node(body),
		"a hold": func() -> void: tick.sim.hold_left = 2,
		"a laying": func() -> void: TreeLater.lay(func() -> void: pass),
		"work of the main thread's": func() -> void: TreeLater.on_main(func() -> void: pass),
	}
	for what: String in asks:
		var from: int = teller.steps
		var clock: int = tick.sim.tick
		teller.ask_at = from + 1
		teller.ask = asks[what]
		tick.step_physics()
		if what == "work of the main thread's":
			# Served as the main thread's one wait does, with nothing taken back.
			tick.thread.wait()
		else:
			_let_row_end(tick)
		tick.settle()
		check_equal(teller.steps - from, 1, "%s: the row stops after that tick" % what)
		check_equal(tick.sim.tick - clock, 1, "%s: the clock with it" % what)
		tick.row_ahead = 0
		for i in 4:
			tick.step_physics()
			tick.settle()
		# The two asked for and left, then these four; two of them stood in a hold.
		check_equal(tick.sim.tick - clock, 7, "%s: the ticks left ran next" % what)
		check_equal(teller.steps - from, 5 if what == "a hold" else 7, "%s: each once" % what)
		tick.row_ahead = 2
	check(not is_instance_valid(body), "the node was freed at the row's close")
	tick.row_ahead = 0


func test_no_row_while_the_game_is_followed_tick_by_tick_or_switched_off() -> void:
	if not has_threads():
		return
	var teller: Teller = await _told_game(2)
	var tick := game_tick()
	var closes: Array[int] = [0]
	var listener: Callable = func() -> void: closes[0] += 1
	var from: int = teller.steps
	tick.ticked.connect(listener)
	tick.step_physics()
	_let_row_end(tick)
	tick.settle()
	check_equal([teller.steps - from, closes[0]], [1, 1], "a listener of `ticked` hears each tick")
	tick.ticked.disconnect(listener)
	var follows: Array[bool] = [true]
	tick.follow(listener, func() -> bool: return follows[0])
	tick.step_physics()
	_let_row_end(tick)
	tick.settle()
	check_equal([teller.steps - from, closes[0]], [2, 2], "a follower too, while it follows")
	follows[0] = false
	tick.step_physics()
	_let_row_end(tick)
	tick.settle()
	check_equal([teller.steps - from, closes[0]], [5, 3], "and rows run when it does not")
	TickRow.on = false
	tick.step_physics()
	_let_row_end(tick)
	tick.settle()
	check_equal(teller.steps - from, 6, "switched off: one tick")
	TickRow.on = true
	tick.ticked.disconnect(listener)
	tick.ticked.connect(func() -> void: pass, CONNECT_ONE_SHOT)
	from = teller.steps
	tick.step_physics()
	_let_row_end(tick)
	tick.settle()
	check_equal(teller.steps - from, 1, "a follower gone does not stand for another listener")
	tick.row_ahead = 0


## A late frame's three physics steps as the engine makes them, the first tick stopping its row before the third:
## its ask, taken back, is not counted twice against the frame's most.
func test_a_late_frames_three_steps_are_three_ticks_when_the_first_stops_its_row() -> void:
	if not has_threads():
		return
	var teller: Teller = await _told_game(0)
	var tick := game_tick()
	var body := Node.new()
	root.add_child(body)
	teller.ask_at = teller.steps + 1
	teller.ask = func() -> void:
		OS.delay_msec(60)
		TreeLater.free_node(body)
	var from: int = teller.steps
	tick._in_physics = true
	tick.step_physics()
	tick.step_physics()
	check_equal(tick.row._asked, 1, "the second step asks the row under way")
	_let_row_end(tick)
	tick.step_physics()
	_let_row_end(tick)
	tick._in_physics = false
	tick.settle()
	check_equal(teller.steps - from, 3, "three steps, three ticks")
	# Past what a frame may run, a step's tick is dropped.
	tick._count_frame = -1
	from = teller.steps
	tick._in_physics = true
	for i in Engine.max_physics_steps_per_frame + 2:
		tick.step_physics()
	tick._in_physics = false
	_let_row_end(tick)
	tick.settle()
	check_equal(teller.steps - from, Engine.max_physics_steps_per_frame, "no more ticks than a frame may run")


func test_a_node_a_command_frees_steps_in_no_further_tick() -> void:
	if not has_threads():
		return
	var teller: Teller = await _told_game(2)
	var tick := game_tick()
	var events: EventBus = EventBus.of(root)
	var body := Node.new()
	root.add_child(body)
	var free_it: Callable = func(_seat: int) -> void: TreeLater.free_node(body)
	events.listen(&"waking_told_requested", free_it)
	events.waking_told_requested.emit(0)
	var from: int = teller.steps
	tick.step_physics()
	_let_row_end(tick)
	tick.settle()
	check(not is_instance_valid(body), "the node is gone at the close")
	check_equal(teller.steps - from, 1, "after the one tick")
	tick.row_ahead = 0


func test_a_press_is_the_first_ticks_alone_and_a_later_one_the_next_frames() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var input := own(InputManagerScript.new()) as InputManagerScript
	input.events = bus
	var frames := own(FramesScript.new()) as FramesScript
	frames.events = bus
	frames.input = input
	root.add_child(input)
	root.add_child(frames)
	var dt: float = 1.0 / 60.0
	input.add_virtual_device(0)
	frames.tick(dt)
	input.send_virtual(0, &"staff_1", 1.0)
	frames.tick(dt)
	var frame: InputFrame = frames.frame_of(0)
	check(frame.is_pressed(0) and frame.held_bits == 1, "the first tick has the press")
	frames.repeat_tick(dt)
	check(not frame.is_pressed(0) and frame.held_bits == 1, "the second holds the button, no second press")
	input.send_virtual(0, &"staff_1", 0.0)
	input.send_virtual(0, &"staff_2", 1.0)
	input.send_virtual(0, &"staff_2", 0.0)
	frames.repeat_tick(dt)
	check(frame.pressed_bits == 0 and frame.held_bits == 1, "what is pressed meanwhile waits")
	frames.tick(dt)
	check(frame.pressed_bits == 2 and frame.held_bits == 0, "a tap made in the row is the next tick's, once")
	frames.tick(dt)
	check_equal(frame.pressed_bits, 0, "and only once")


func test_a_press_while_rows_are_not_allowed() -> void:
	var frames := own(FramesScript.new()) as FramesScript
	check(frames.may_repeat(), "a player's frames may be held on")
	frames.set_source(1, FrameSource.new())
	check(not frames.may_repeat(), "a source asked tick by tick may not")
	frames.set_source(1, Held.new(FrameSource.new()))
	check(frames.may_repeat(), "one that says so may")
	frames.auto_tick = false
	check(not frames.may_repeat(), "nor frames ticked by hand")


func test_a_body_is_drawn_between_a_rows_last_two_ticks() -> void:
	var table := own(ActorsScript.new()) as ActorsScript
	var id: int = table.open(0, 0)
	check(id != ActorsScript.NONE, "an actor id")
	var ids := PackedInt32Array([id])
	table.places[id] = Vector2(10.0, 0.0)
	table.view.drawn.turn(table.view, ids, 1)
	var before := table.places.duplicate()
	before[id] = Vector2(12.0, 0.0)
	table.places[id] = Vector2(14.0, 0.0)
	table.view.drawn.turn_to(table.view, ids, 1, before)
	table.view.drawn.turn(table.view, ids, 1)
	table.view.drawn.follow(table.view, ids, 1, 0.5)
	check_equal(table.view.drawn.at[id], Vector2(13.0, 0.0), "half way from the last tick but one to the last")


func test_the_count_the_two_threads_share() -> void:
	var row := TickRow.new()
	check(not row.ask(), "no row begun: nothing taken")
	row.begin()
	check(row.ask() and row.ask(), "two more")
	check(row.goes_on(true), "the second tick begins")
	row.take_back()
	check(not row.goes_on(true), "none after it is taken back")
	check_equal([row.ran, row.take_left(2), row.take_left(2)], [1, 1, 0], "one ran, one is left, once")
	row.begin()
	row.ask()
	check(not row.goes_on(false), "stopped")
	check(not row.ask(), "a stopped row takes no more")
	row.take_back()
	check_equal(row.take_left(0), 0, "past what the frame may run it is dropped")
	check_equal(row.take_left(2), 0, "and not kept")
