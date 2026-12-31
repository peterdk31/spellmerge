extends "res://tests/support/thread_guard_games.gd"
## Long work the steps ask of the main thread, done over several drawn frames (`TreeLater.on_main_in_slices`,
## `Tick._settle_a_slice`; core/sim/README.md, "The tick's thread"): a run's start from the stone.
##
## - Frames are drawn between the slices, the tree paused, and the steps go on only once all are done.
## - Whoever settles the tick meanwhile gets all that is left done at once.
## - **The game computes the same:** the party's way from the hub into a run, its world made over many drawn
##   frames, has the state hash of the one-thread game (made at once) at every tick.

const ThreadErrors := preload("res://tests/support/thread_errors.gd")
const OneTickFrames := preload("res://tests/support/one_tick_frames.gd")

const RUN_SEED: int = 11
## Ticks in the hub before the party leaves, and hashed after the run's first.
const HUB_TICKS: int = 20
const RUN_TICKS: int = 30
## A picture moves over the start's first frames, as the journey does (`TreeLater.Picture`): these, and up to which all of it does then.
const MOVING_FRAMES: int = 40
const SWEPT_FRAMES: int = 50


## A stand-in area whose step, once armed, asks for work of PARTS slices, each longer than a frame's share.
class Asker:
	extends Node
	const PARTS: int = 4
	var armed: bool = false
	var order: Array[String] = []
	## The drawn frame each slice was done in, and whether the tree was paused.
	var in_frame := PackedInt32Array()
	var _repeats: int = 0

	func step(_delta: float) -> void:
		if not armed:
			return
		armed = false
		var parts: Array[Callable] = []
		parts.append(_first.bind(parts))
		parts.append(_again)
		TreeLater.on_main_in_slices(parts)
		order.append("steps go on")

	func _first(parts: Array[Callable]) -> void:
		parts.append(_did.bind("added"))
		_did("first")

	## Asked for again until it answers false: two slices.
	func _again() -> bool:
		_did("again")
		_repeats += 1
		return _repeats < PARTS - 2

	func _did(what: String) -> void:
		OS.delay_usec(TickScript.SLICE_USEC + 1000)
		order.append(what)
		in_frame.append(Engine.get_process_frames())


## What a slice's listeners add (`TreeLater.add_slice`) comes next after it, in their order, before what
## was to follow; added by a slice of an inner work it stays in that one; with none under way it is done at once.
func test_an_added_slice_comes_next() -> void:
	var order: Array[String] = []
	var say: Callable = func(what: String) -> void: order.append(what)
	var adds: Callable = func() -> void:
		order.append("one")
		TreeLater.add_slice(say.bind("one's first"))
		TreeLater.add_slice(say.bind("one's second"))
	var inner: Callable = func() -> void:
		order.append("two")
		TreeLater.do_slices([func() -> void: TreeLater.add_slice(say.bind("inner's own")), say.bind("inner's last")] as Array[Callable])
		order.append("two ends")
	TreeLater.do_slices([adds, inner, say.bind("three")] as Array[Callable])
	check_equal(order, ["one", "one's first", "one's second", "two", "inner's own", "inner's last", "two ends", "three"] as Array[String], "in order")
	order.clear()
	TreeLater.add_slice(say.bind("now"))
	check_equal(order, ["now"] as Array[String], "no slice under way: at once")


## What a slice that is asked again adds comes before it is.
func test_a_slice_asked_again_waits_for_what_it_added() -> void:
	var order: Array[String] = []
	var add: Callable = func(what: String) -> void: order.append(what)
	var twice: Callable = func() -> bool:
		order.append("asked")
		TreeLater.add_slice(add.bind("added %d" % order.size()))
		return order.size() < 3
	TreeLater.do_slices([twice, add.bind("last")] as Array[Callable])
	check_equal(order, ["asked", "added 1", "asked", "added 3", "last"] as Array[String], "in order")


## A picture over the work (`TreeLater.Picture`): moving, it holds back what is heavy; all of it moving, everything;
## and nothing where the work is waited for at once.
func test_the_work_gives_way_to_the_picture_over_it() -> void:
	var order: Array[String] = []
	var say: Callable = func(what: String) -> void: order.append(what)
	var work := TreeLater.Sliced.new()
	work.slices = [say.bind("light"), TreeLater.heavy(say.bind("heavy")), say.bind("after")] as Array[Callable]
	TreeLater.slice_over = func() -> bool: return false
	TreeLater.picture = TreeLater.Picture.SWEEPS
	check(not work.do_some(true) and order.is_empty(), "swept: nothing is done")
	TreeLater.picture = TreeLater.Picture.MOVES
	check(not work.do_some(true), "moving: not all")
	check_equal(order, ["light"] as Array[String], "but what is light")
	TreeLater.picture = TreeLater.Picture.STANDS
	check(work.do_some(true), "standing: the rest")
	check_equal(order, ["light", "heavy", "after"] as Array[String], "in order")
	TreeLater.picture = TreeLater.Picture.SWEEPS
	TreeLater.slice_over = Callable()
	work.slices = [TreeLater.heavy(say.bind("at once"))] as Array[Callable]
	work._at = 0
	check(work.do_some(true) and order.back() == "at once", "waited for whole, it waits for no picture")
	TreeLater.picture = TreeLater.Picture.STANDS


const IN_ORDER: Array[String] = ["first", "again", "again", "added", "steps go on"]


func _asker() -> Asker:
	var asker := Asker.new()
	asker.name = "Asker"
	root.add_child(asker)
	game_tick().add_area(&"Asker", asker).steps(&"Coop", asker.step).fresh_because("a test's stand-in, no state")
	return asker


func test_a_frame_is_drawn_between_two_slices() -> void:
	if not has_threads():
		return
	await replays.fresh()
	var tick := game_tick()
	check(tick.go_threaded(), "the game goes threaded")
	var asker := _asker()
	watch_waits()
	asker.armed = true
	var paused_between: int = 0
	var opened_at: int = -1
	for i in 60:
		await process_frame
		if asker.in_frame.size() > 0 and asker.in_frame.size() < Asker.PARTS:
			paused_between += 1 if paused else 0
			if opened_at < 0:
				opened_at = tick.opened
			check_equal(tick.opened, opened_at, "no tick is opened between two slices")
		if asker.order.has("steps go on") and not paused:
			break
	check_equal(asker.order, IN_ORDER, "every slice in order, then the steps")
	var frames: Dictionary = {}
	for frame: int in asker.in_frame:
		frames[frame] = true
	check_equal(frames.size(), Asker.PARTS, "each slice in a drawn frame of its own")
	check(paused_between >= Asker.PARTS - 1, "the tree is paused between them (%d frames)" % paused_between)
	check(not paused, "and goes on after")
	tick.settle()
	waits_done()
	root.remove_child(asker)
	asker.free()


## The pause menu's own pause (a replay's picture stood still) asked between two slices holds once they are done.
func test_a_pause_asked_between_two_slices_holds_after_them() -> void:
	if not has_threads():
		return
	await replays.fresh()
	var tick := game_tick()
	check(tick.go_threaded(), "the game goes threaded")
	var asker := _asker()
	watch_waits()
	asker.armed = true
	for i in 60:
		await process_frame
		if asker.in_frame.size() > 0:
			break
	tick.pause_tree(true)
	for i in 60:
		await process_frame
		if asker.order.has("steps go on"):
			break
	check_equal(asker.order, IN_ORDER, "the slices go on through it")
	tick.settle()
	await process_frame
	check(paused, "and the tree stays paused after them")
	tick.pause_tree(false)
	check(not paused, "till it is taken back")
	waits_done()
	root.remove_child(asker)
	asker.free()


func test_a_settle_between_two_slices_does_the_rest() -> void:
	if not has_threads():
		return
	await replays.fresh()
	var tick := game_tick()
	check(tick.go_threaded(), "the game goes threaded")
	var asker := _asker()
	watch_waits()
	asker.armed = true
	for i in 60:
		await process_frame
		if asker.in_frame.size() > 0:
			break
	check(asker.in_frame.size() < Asker.PARTS and paused, "between two slices")
	tick.settle()
	check_equal(asker.order, IN_ORDER, "all that was left is done at once")
	check(not paused, "the tree goes on")
	waits_done()
	root.remove_child(asker)
	asker.free()


func test_a_run_started_in_slices_is_the_one_thread_game() -> void:
	if not has_threads():
		return
	var plain := Desync.new()
	var stood: int = await _start_game(false, plain)
	check_equal(stood, 0, "on one thread the world is made in one frame")
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	var doors_before: int = SimDoors.found
	watch_waits()
	var threaded := Desync.new()
	var drawn: int = await _start_game(true, threaded)
	waits_done()
	OS.remove_logger(errors)
	print("TICK SLICES: the run's world made over %d drawn frames" % drawn)
	check(drawn >= 10, "frames are drawn while the run's world is made (%d)" % drawn)
	check(plain.hashes.size() > HUB_TICKS + RUN_TICKS, "the games were hashed tick by tick (%d)" % plain.hashes.size())
	# The last frame of one may have ended a tick later than the other's.
	var both: int = mini(plain.hashes.size(), threaded.hashes.size())
	plain.hashes.resize(both)
	threaded.hashes.resize(both)
	check_equal(Desync.compare(plain, threaded), "", "the state hash equals the one-thread game's at every tick both played")
	check_equal(SimDoors.found - doors_before, 0, "no door was called beside open steps (SimDoors.found)")
	check_equal(errors.total(), 0, "nothing is logged: %s %s" % [errors.refused.keys(), errors.others.keys()])


## The hub, then the party's departure into a run, RUN_TICKS of it hashed too (`into`). Returns the frames
## drawn between two slices.
func _start_game(threaded: bool, into: Desync) -> int:
	await replays.fresh()
	var tick := game_tick()
	var one := OneTickFrames.new(tick)
	root.add_child(one)
	if threaded:
		check(tick.go_threaded(), "the game goes threaded")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	await physics_frame
	var frames: Node = root.get_node("Frames")
	var flow: Node = root.get_node("Flow")
	frames.call("record", &"hub_requested", 0, RUN_SEED)
	var from: int = tick.opened
	var at_close: Callable = func() -> void: into.capture(tick.state_areas())
	tick.ticked.connect(at_close)
	var left: bool = false
	var run_from: int = -1
	var between: int = 0
	for frame in 3000:
		await process_frame
		if tick._sliced:
			between += 1
			TreeLater.picture = TreeLater.Picture.MOVES if between < MOVING_FRAMES else (TreeLater.Picture.SWEEPS if between < SWEPT_FRAMES else TreeLater.Picture.STANDS)
			continue
		if not left and tick.opened - from >= HUB_TICKS:
			left = true
			tick.settle()
			(flow.get(&"departure") as Departure).begin(0, Departure.To.RUN)
			flow.call(&"_tell_departure")
		if left and run_from < 0 and flow.get(&"mode") == flow.get(&"MODE_RUN"):
			run_from = tick.opened
		if run_from >= 0 and tick.opened - run_from >= RUN_TICKS:
			break
	TreeLater.picture = TreeLater.Picture.STANDS
	tick.settle()
	tick.ticked.disconnect(at_close)
	one.free()
	check(run_from >= 0, "the party went into the run")
	frames.call("stop_recording")
	return between
