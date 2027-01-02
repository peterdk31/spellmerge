extends "res://tests/support/thread_guard_games.gd"
## The Tick's threaded mode (perf plan T4-11j, docs/milestones/perf-t4-11.md; core/sim/tick.gd,
## core/sim/README.md "The tick's thread"): each physics step closes the tick whose steps ran beside
## the last drawn frame, opens the next and hands its steps to the tick's own thread, which runs them
## while the frame is drawn; the engine's checks stay on for that thread, and the views read copies.
##
## - **The game computes the same.** The recorded run of tests/core/test_tick_nodes_game.gd (two
##   fighter bots, seed 11), recorded on one thread and played threaded three times, and the
##   four-bot run's recording played threaded twice: the state hash equals the one-thread game's at
##   every tick (hashed at each tick's close, the steps parked), nothing is logged and R2's check at
##   the simulation's doors finds nothing (`SimDoors.found`). The four bots play it live threaded
##   too, and win the same game (its `SMOKE OK` line and its hash at every tick).
## - **The frames ran beside the steps:** most drawn frames began with a tick's steps open
##   (`Tick.frames_beside`), so the proofs above are of two threads at work, not of a wait.
## - **The main thread waits only through the one wait:** a request the HUD sends in a drawn frame
##   that is no command (`hub_requested`: Flow's, `Tick.settle`) waits for the steps beside it.
## - **Seats join and leave in a drawn frame:** a pad dropping in mid-run and a seat leaving (the input
##   manager's device events, the frames service's `seat_joined` and `seat_left`, which Coop and Flow
##   hear as sent) wait for the steps beside the frame first (`Frames.settle_tick`): the game is the
##   one-thread game at every tick, and no door is called beside open steps.
## - **Quitting** while the steps are open, and while they ask the main thread for work
##   (`TreeLater.on_main`), as the window's close does it (`NOTIFICATION_WM_CLOSE_REQUEST`,
##   `Tick.end_thread`), and then the game taken down in the engine's order (the last node first):
##   no hang (a watchdog), no error, the work done on the main thread.
##
## The seat and quitting tests act in a drawn frame at a tick they count, so their frames are held to
## one tick each (tests/support/one_tick_frames.gd): the same under the unit runner's `--fixed-fps 60`
## and run by hand without it, where a slow frame catches up with several ticks.
##
## Where a build has no threads (the web) the thread is never made: the tests say so and pass.
# A long file, in processes of its own (tests/README.md): 613 s in one on a quiet machine (2026-12-23),
# too near the runner's 900 s with other tests beside it.
# unit-test-shards: 4

const ThreadErrors := preload("res://tests/support/thread_errors.gd")
const FreshGame := preload("res://tests/support/fresh_game.gd")
const OneTickFrames := preload("res://tests/support/one_tick_frames.gd")

## Plays of the recorded run threaded, each against the one-thread recording.
const PLAYS: int = 3
## Plays of the four-bot recording threaded.
const SMOKE_PLAYS: int = 2

## A stand-in area for the quitting tests: its step, on the tick's thread, waits a little or asks
## the main thread for work, once it is armed.
class Stall:
	extends Node
	## 0: nothing; 1: the next step sleeps STALL_MSEC; 2: the next step asks `TreeLater.on_main`.
	var armed: int = 0
	## Set by the step as it begins its stall (read by the main thread: a plain bool).
	var stalling: bool = false
	var stalled_out: bool = false
	var work_thread: int = -1
	var steps_thread: int = -1
	const STALL_MSEC: int = 600

	func step(_delta: float) -> void:
		var how: int = armed
		if how == 0:
			return
		armed = 0
		steps_thread = OS.get_thread_caller_id()
		stalling = true
		if how == 1:
			OS.delay_msec(STALL_MSEC)
		else:
			# Long enough that the main thread is asked while it draws, then waits in its quit.
			OS.delay_msec(50)
			TreeLater.on_main(_work)
		stalled_out = true

	func _work() -> void:
		work_thread = OS.get_thread_caller_id()


func test_the_recorded_game_threaded_computes_the_same_every_play() -> void:
	if not has_threads():
		return
	var plain := Desync.new()
	var replay: Replay = await replays.record(&"play_requested", 2, 0, plain)
	check(replay != null, "recorded on one thread")
	check(not game_tick().threaded, "the recording was made on one thread")
	for play in PLAYS:
		var errors := ThreadErrors.new()
		OS.add_logger(errors)
		var doors_before: int = SimDoors.found
		replays.threaded = true
		var threaded := Desync.new()
		watch_waits()
		await replays.play(replay, 2, threaded)
		waits_done()
		OS.remove_logger(errors)
		var tick := game_tick()
		var thread: TickThread = tick.thread
		check(tick.threaded and thread != null and thread.handed >= TICKS and not thread.is_lost(), "play %d: the steps ran on the tick's thread (%d handed)" % [play + 1, thread.handed if thread != null else 0])
		check(tick.frames_beside >= TICKS / 2, "play %d: the drawn frames ran beside open steps (%d frames)" % [play + 1, tick.frames_beside])
		check_equal(threaded.hashes.size(), plain.hashes.size(), "play %d: every tick hashed" % [play + 1])
		check_equal(Desync.first_parting(plain, threaded), -1, "play %d: the threaded run's state hash equals the one-thread run's at every tick (the first tick that parts)" % [play + 1])
		check_equal(errors.total(), 0, "play %d: nothing is logged: %s %s" % [play + 1, errors.refused.keys(), errors.others.keys()])
		check_equal(SimDoors.found - doors_before, 0, "play %d: the main thread called no door of the simulation beside open steps (SimDoors.found)" % [play + 1])
		check(replays.problems.is_empty(), "play %d: the replay played out: %s" % [play + 1, ", ".join(replays.problems)])
		print("TICK THREADED: the recorded run, play %d: %d ticks handed, %d drawn frames beside open steps, %d asks served" % [play + 1, thread.handed if thread != null else 0, tick.frames_beside, thread.asked if thread != null else 0])


func test_the_four_bot_recording_threaded_computes_the_same() -> void:
	if not has_threads():
		return
	var recording: Replay = await smoke_live()
	check(smoke_live_failures().is_empty(), "the four bots win on one thread: %s" % "; ".join(smoke_live_failures()))
	for play in SMOKE_PLAYS:
		var doors_before: int = SimDoors.found
		var asks_before: int = Actor.play_parent_asks
		smoke_threaded = true
		var threaded := Desync.new()
		await play_smoke(false, false, -1, threaded, recording)
		check(smoke_failures.is_empty(), "play %d: the four bots win the recording played threaded, nothing logged: %s" % [play + 1, "; ".join(smoke_failures)])
		var thread: TickThread = game_tick().thread
		check(game_tick().threaded and thread != null and thread.handed > 600 and not thread.is_lost(), "play %d: its steps ran on the tick's thread" % [play + 1])
		check(game_tick().frames_beside > 600, "play %d: the drawn frames ran beside open steps (%d)" % [play + 1, game_tick().frames_beside])
		check(smoke_whole(threaded), "play %d: both runs were hashed tick by tick to the end (%d and %d ticks)" % [play + 1, smoke_live_hashes().hashes.size(), threaded.hashes.size()])
		check_equal(smoke_parting(threaded), -1, "play %d: the threaded run's state hash equals the one-thread run's at every tick both played (the first tick that parts)" % [play + 1])
		check_equal(SimDoors.found - doors_before, 0, "play %d: SimDoors.found" % [play + 1])
		# The bodies stood in the steps (the rooms' waves) join the world, whose transform is kept as it
		# is put in place (`Actor.keep_play_parent`): none asks the main thread and parks the steps a
		# frame (found 2026-12-14: six asks in a fight room's first wave).
		check_equal(Actor.play_parent_asks - asks_before, 0, "play %d: no body stood in the steps asked the main thread for its parent" % [play + 1])
		var flow: Node = root.get_node_or_null(^"Flow")
		var shown: Node2D = flow.get(&"world") as Node2D if flow != null else null
		if shown != null and Actor._play_parent_xforms.has(shown):
			check_equal(Actor._play_parent_xforms[shown], shown.get_global_transform(), "play %d: the world's kept transform is its own" % [play + 1])
		if thread != null:
			print("TICK THREADED: the four-bot recording, play %d: %d ticks handed, %d drawn frames beside open steps, %d asks served" % [play + 1, thread.handed, game_tick().frames_beside, thread.asked])


## The bots play live threaded (the frames held to one tick each by the runner, which counts the
## ticks opened: tests/smoke/four_bot_runner.gd, "Reproducibility"): the game a live one-thread run
## plays, tick by tick, and the same `SMOKE OK` line.
func test_the_four_bot_run_live_threaded_is_the_one_thread_game() -> void:
	if not has_threads():
		return
	await smoke_live()
	check(smoke_live_failures().is_empty(), "the four bots win on one thread: %s" % "; ".join(smoke_live_failures()))
	var doors_before: int = SimDoors.found
	smoke_threaded = true
	var threaded := Desync.new()
	await play_smoke(false, false, -1, threaded)
	check(smoke_failures.is_empty(), "the four bots win live threaded, nothing logged: %s" % "; ".join(smoke_failures))
	check(game_tick().threaded and game_tick().frames_beside > 600, "the live run's frames ran beside open steps (%d)" % game_tick().frames_beside)
	check_equal(smoke_summary, smoke_live_summary(), "the live threaded run's SMOKE line is the one-thread run's")
	check(smoke_whole(threaded), "both live runs were hashed tick by tick to the end (%d and %d ticks)" % [smoke_live_hashes().hashes.size(), threaded.hashes.size()])
	check_equal(smoke_parting(threaded), -1, "the live threaded run's state hash equals the live one-thread run's at every tick (the first tick that parts)")
	check_equal(SimDoors.found - doors_before, 0, "SimDoors.found")


## A run requested in a drawn frame, as the main menu's Play sends it (no command: Flow hears it
## as sent), while a tick's steps run beside the frame: Flow waits for them first (`Tick.settle`), so
## the hub starts between ticks and no door is called beside open steps.
func test_a_request_sent_beside_open_steps_waits_for_them() -> void:
	if not has_threads():
		return
	await replays.fresh()
	var tick := game_tick()
	check(tick.go_threaded(), "the game goes threaded")
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	var doors_before: int = SimDoors.found
	watch_waits()
	var beside: bool = false
	for i in 30:
		await process_frame
		beside = tick._close_owed and not tick._steps_waited
		if beside:
			break
	check(beside, "a drawn frame began with a tick's steps open")
	EventBus.of(root).hub_requested.emit(0)
	check(not tick._close_owed, "the request waited for the open steps and closed their tick")
	for i in 30:
		await physics_frame
	tick.settle()
	waits_done()
	OS.remove_logger(errors)
	check_equal(String(root.get_node("Flow").get(&"mode")), "hub", "the hub started")
	check_equal(SimDoors.found - doors_before, 0, "no door was called beside open steps (SimDoors.found)")
	check_equal(errors.total(), 0, "nothing is logged: %s %s" % [errors.refused.keys(), errors.others.keys()])


## Ticks into the run a second seat drops in, and leaves.
const JOIN_AT: int = 60
const LEAVE_AT: int = 150
const SEAT_TICKS: int = 220


func test_a_seat_joins_and_leaves_mid_run_threaded_as_on_one_thread() -> void:
	if not has_threads():
		return
	var plain := Desync.new()
	await _seat_game(false, plain)
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	var doors_before: int = SimDoors.found
	watch_waits()
	var threaded := Desync.new()
	await _seat_game(true, threaded)
	waits_done()
	OS.remove_logger(errors)
	check(game_tick().threaded and game_tick().frames_beside > SEAT_TICKS / 2, "the threaded game's frames ran beside open steps (%d)" % game_tick().frames_beside)
	check(plain.hashes.size() >= SEAT_TICKS and threaded.hashes.size() >= SEAT_TICKS, "both games were hashed tick by tick (%d and %d)" % [plain.hashes.size(), threaded.hashes.size()])
	check_equal(Desync.first_parting(plain, threaded), -1, "the threaded game's state hash equals the one-thread game's at every tick both played (the first tick that parts)")
	check_equal(SimDoors.found - doors_before, 0, "no door was called beside open steps (SimDoors.found)")
	check_equal(errors.total(), 0, "nothing is logged: %s %s" % [errors.refused.keys(), errors.others.keys()])


## A run of seat 0 recorded from a fresh game (one thread, or `threaded`), a second pad dropping in
## JOIN_AT ticks in and leaving at LEAVE_AT, as a person's would: in a drawn frame, by the ticks the
## Tick opened (the same tick on both: each frame opens at most one, `OneTickFrames`). Each tick hashed
## at its close.
func _seat_game(threaded: bool, into: Desync) -> void:
	await replays.fresh()
	var tick := game_tick()
	var one := OneTickFrames.new(tick)
	root.add_child(one)
	if threaded:
		check(tick.go_threaded(), "the game goes threaded")
	var input: Node = root.get_node("PlayerInput")
	var frames: Node = root.get_node("Frames")
	input.call("add_virtual_device", 0)
	await physics_frame
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	frames.call("record", &"play_requested", 0, SEED)
	var from: int = tick.opened
	var at_close: Callable = func() -> void: into.capture(tick.state_areas())
	tick.ticked.connect(at_close)
	var joined: bool = false
	var left: bool = false
	for frame in SEAT_TICKS * 3:
		await process_frame
		var opened: int = tick.opened - from
		if not joined and opened >= JOIN_AT:
			joined = true
			check(input.call("add_virtual_device", 1) >= 0, "a second pad drops in")
		if joined and not left and opened >= LEAVE_AT:
			left = true
			check(bool(input.call("leave", 1)), "the second seat leaves")
		if opened >= SEAT_TICKS:
			break
	tick.settle()
	tick.ticked.disconnect(at_close)
	one.free()
	check(joined and left, "the seat joined and left in the run")
	check_equal(tick.opened - from, SEAT_TICKS, "one tick a drawn frame: the run ended at the tick counted")
	frames.call("stop_recording")
	check(root.get_node("Flow").call("get_wizard", 1) == null, "the second seat's wizard is gone after it left")


func test_quitting_while_the_steps_are_open() -> void:
	await _quit_while(1)


func test_quitting_while_the_steps_ask_the_main_thread() -> void:
	await _quit_while(2)


## The game threaded, a stand-in area's step stalled (`how` 1) or asking the main thread for work
## (2) while a frame is drawn; then the window's close (the Tick's `NOTIFICATION_WM_CLOSE_REQUEST`)
## and the game taken down as the engine takes it at a quit, the last node first: the steps end,
## the work is done on the main thread, nothing hangs and nothing is logged.
func _quit_while(how: int) -> void:
	if not has_threads():
		return
	await replays.fresh()
	var tick := game_tick()
	check(tick.go_threaded(), "the game goes threaded")
	var stall := Stall.new()
	stall.name = "QuitStall"
	root.add_child(stall)
	tick.add_area(&"QuitStall", stall).steps(&"Coop", stall.step).fresh_because("a test's stand-in, no state")
	# One tick a drawn frame: the stalled tick's steps run beside the frame that opened it, never
	# waited out by a later physics step of that frame catching up.
	var one := OneTickFrames.new(tick)
	root.add_child(one)
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	watch_waits()
	# Armed as a tick closes, in the physics step that opens the next: those steps stall, and the
	# frame drawn beside them finds it (a few milliseconds in, after the areas stepped before it).
	tick.ticked.connect(func() -> void: stall.armed = how, CONNECT_ONE_SHOT)
	# (The first threaded physics step closes nothing: the arming waits for the next.)
	for frame in 30:
		await process_frame
		if stall.armed == 0 and not stall.stalling:
			continue
		for i in 250:
			if stall.stalling:
				break
			OS.delay_msec(1)
		if stall.stalling and not stall.stalled_out:
			break
		if stall.stalled_out:
			# The stall was waited out before this frame saw it (unreachable with `OneTickFrames`;
			# kept as a guard): again.
			stall.stalling = false
			stall.stalled_out = false
			tick.ticked.connect(func() -> void: stall.armed = how, CONNECT_ONE_SHOT)
	check(stall.stalling, "the stand-in's step began its stall on the tick's thread")
	check(not stall.stalled_out and tick._close_owed and not tick._steps_waited, "the steps are still open as the window closes")
	var main_thread: int = OS.get_thread_caller_id()
	tick.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check(stall.stalled_out, "the window's close waited for the steps in hand")
	check(tick.thread == null and not tick.threaded, "the tick's thread is ended and joined; the game is on one thread from here")
	check(stall.steps_thread != main_thread, "the stall ran on the tick's own thread")
	if how == 2:
		check_equal(stall.work_thread, main_thread, "the work the steps asked for was done on the main thread, inside the close's wait")
	# The rest as the engine does it at a quit: every autoload freed, the last first, while the game
	# stands; then made again for the next test.
	one.free()
	root.remove_child(stall)
	stall.free()
	await replays.fresh()
	waits_done()
	OS.remove_logger(errors)
	check_equal(errors.total(), 0, "nothing is logged: %s %s" % [errors.refused.keys(), errors.others.keys()])


## The play parents' kept transforms (`Actor.keep_play_parent`, `keep_play_parents`): taken again at a
## close as the node has it then; a parent freed is forgotten; one out of the tree kept as it was.
func test_the_play_parents_are_kept_and_taken_again_at_the_close() -> void:
	var parent := Node2D.new()
	parent.position = Vector2(10.0, 20.0)
	Actor.keep_play_parent(parent)
	check(not Actor._play_parent_xforms.has(parent), "out of the tree, nothing is kept (a body under it asks)")
	root.add_child(parent)
	Actor.keep_play_parent(parent)
	check_equal(Actor._play_parent_xforms[parent], parent.get_global_transform(), "kept as it stands")
	parent.position = Vector2(30.0, 40.0)
	Actor.keep_play_parents()
	check_equal(Actor._play_parent_xforms[parent].origin, Vector2(30.0, 40.0), "taken again at the close")
	root.remove_child(parent)
	Actor.keep_play_parents()
	check(Actor._play_parent_xforms.has(parent), "out of the tree, kept as it was")
	parent.free()
	Actor.keep_play_parents()
	for key: Variant in Actor._play_parent_xforms.keys():
		check(is_instance_valid(key), "a freed parent is forgotten")
