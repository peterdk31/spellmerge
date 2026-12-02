extends "res://tests/support/thread_guard_games.gd"
## The guard of the tick's own thread (perf plan T4-11c, docs/milestones/perf-t4-11.md). Two real
## games are played in the Tick's waited mode (core/sim/tick.gd: the steps on the tick's own thread,
## the main thread waiting, the engine's checks of a node's calls off for it): the recorded run of
## tests/core/test_tick_nodes_game.gd (two fighter bots, seed 11) and the four-bot smoke run
## (tests/smoke/four_bot_runner.gd). Each is played on one thread first, then waited:
##
## - **The game computes the same.** The waited run's state hash equals the one-thread run's at
##   every tick, the four bots win, and nothing is logged.
## - **(b) The outside listeners are counted:** every listener a simulation signal runs on the
##   tick's thread whose script is neither the simulation's nor a view's that
##   test_view_listeners.gd holds (tests/support/thread_listeners.gd), held to LISTENERS by name.
##   Each line is a listener T4-11e moves to `ViewLater.hear`; one that is gone fails the test
##   until its line is deleted, and a new one fails it: hear it through `ViewLater`, never add a
##   line. The counts beside the names are these runs' ("at least": thread_listeners.gd).
##
## **(a) The calls the engine refuses** on the tick's thread with its checks on are counted by
## tests/core/tick_thread_refused.gd, by hand: each refusal is an engine error in the log, and the
## unit runner fails a file whose log has one, so that count cannot be in the unit suite before it is 0
## (T4-11e).
##
## The one-thread run comes first for a second reason: a creature's look reads its texture's pixels
## at set-up (`TexturePage.regions_of`), and that read never returns on the tick's thread while the
## main thread waits (the RenderingServer's answer is the main thread's). The pages are kept for
## the game's length, so the one-thread run makes them and the waited run reads none
## (docs/milestones/perf-t4-11.md, T4-11c "built").
##
## Where a build has no threads (the web) the tick's thread is never made (`TickThread.available`):
## the tests say so and pass.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const ThreadErrors := preload("res://tests/support/thread_errors.gd")
const ThreadListeners := preload("res://tests/support/thread_listeners.gd")

## (b) The outside listeners run on the tick's thread, by game: "signal -> script.gd.method".
const LISTENERS: Dictionary[String, Array] = {
	GAME: [
		"room_entered -> input_manager.gd._on_room_entered",  # 1
	],
	SMOKE: [
		"rewards_waiting_changed -> bot.gd._on_rewards_waiting_changed",  # 4
		"room_cleared -> four_bot_runner.gd._on_room_cleared",  # 1
		"room_entered -> four_bot_runner.gd._on_room_entered",  # 1
		"room_entered -> input_manager.gd._on_room_entered",  # 1
		"spell_cast -> four_bot_runner.gd._on_spell_cast",  # 56
	],
}


func test_the_recorded_game_waited_computes_the_same() -> void:
	if not has_threads():
		return
	var plain := Desync.new()
	var replay: Replay = await replays.record(&"play_requested", 2, 0, plain)
	check(replay != null, "recorded on one thread")
	check(game_tick().thread == null, "the one-thread run made no thread")
	var errors := ThreadErrors.new()
	var listeners := ThreadListeners.new()
	OS.add_logger(errors)
	replays.waited = true
	var waited := Desync.new()
	# Watched from the game made fresh for the replay: its autoloads are new nodes.
	replays.at_fresh = func() -> void: listeners.watch(tree)
	watch_waits()
	await replays.play(replay, 2, waited)
	waits_done()
	replays.at_fresh = Callable()
	listeners.stop()
	OS.remove_logger(errors)
	var thread: TickThread = game_tick().thread
	check(thread != null and thread.handed >= TICKS and not thread.is_lost(), "the waited run's steps ran on the tick's thread")
	check_equal(Desync.first_parting(plain, waited), -1, "the waited run's state hash equals the one-thread run's at every tick (the first tick that parts)")
	check_equal(errors.total(), 0, "nothing is logged in the waited run: %s %s" % [errors.refused.keys(), errors.others.keys()])
	check(replays.problems.is_empty(), "the replay played out: %s" % ", ".join(replays.problems))
	hold("listeners run on the tick's thread", GAME, listeners.runs(), LISTENERS[GAME])


func test_the_four_bot_run_waited_computes_the_same_and_is_won() -> void:
	if not has_threads():
		return
	var plain := Desync.new()
	await play_smoke(false, false, -1, plain)
	check(smoke_failures.is_empty(), "the four bots win on one thread: %s" % "; ".join(smoke_failures))
	var listeners := ThreadListeners.new()
	var waited := Desync.new()
	# After the game is made fresh inside `play_smoke`: its autoloads are new nodes.
	replays.at_fresh = func() -> void: listeners.watch(tree)
	await play_smoke(true, false, -1, waited)
	replays.at_fresh = Callable()
	listeners.stop()
	check(smoke_failures.is_empty(), "the four bots win the waited run, nothing logged: %s" % "; ".join(smoke_failures))
	var thread: TickThread = game_tick().thread
	check(thread != null and thread.handed > 0 and not thread.is_lost(), "its steps ran on the tick's thread")
	if thread != null:
		print("TICK THREAD GUARD: %s waited: %d ticks handed, %d on_main served" % [SMOKE, thread.handed, thread.asked])
		check(thread.asked > 0, "the run's world swap was served by the main thread inside the one wait")
	# The run's length is the runner's (drawn frames to its settle), a tick more or less without
	# `--fixed-fps`: every tick both runs played is compared.
	var both: int = mini(plain.hashes.size(), waited.hashes.size())
	var parting: int = Desync.first_parting(plain, waited)
	check(both > 600, "both runs were hashed tick by tick (%d and %d ticks)" % [plain.hashes.size(), waited.hashes.size()])
	check(parting == -1 or parting == both, "the waited run's state hash equals the one-thread run's at every tick both played (it parts at tick %d of %d)" % [parting, both])
	hold("listeners run on the tick's thread", SMOKE, listeners.runs(), LISTENERS[SMOKE])
