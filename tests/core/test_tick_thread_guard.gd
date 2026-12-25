extends "res://tests/support/thread_guard_games.gd"
## The guard of the tick's own thread (perf plan T4-11c, docs/milestones/perf-t4-11.md). Two real
## games are played in the Tick's waited mode (core/sim/tick.gd: the steps on the tick's own thread,
## the main thread waiting, the engine's checks of a node's calls off for it): the recorded run of
## tests/core/test_tick_nodes_game.gd (two fighter bots, seed 11) and the four-bot smoke run
## (tests/smoke/four_bot_runner.gd). Each is played on one thread first, recorded, and its
## recording is played waited (the four bots watching theirs: a recording is the same game whatever
## the frames do, tests/support/thread_guard_games.gd's header):
##
## - **The game computes the same.** The waited run's state hash equals the one-thread run's at
##   every tick, the four bots win, and nothing is logged.
## - **Whatever the frames do.** The four-bot recording played with shaken frames (no tick in one
##   drawn frame, three in the next) has the live run's state hash at every tick.
## - **(b) The outside listeners are counted:** every listener a simulation signal runs on the
##   tick's thread whose script is neither the simulation's nor a view's that
##   test_view_listeners.gd holds (tests/support/thread_listeners.gd), held to LISTENERS by name.
##   The game's own are gone (T4-11e: the input manager's and `net/`'s hear through
##   `ViewLater`), and so are the four-bot runner's (T4-11j: it hears what it counts at the close,
##   as a view). A bot's own listeners may be named (a bot is a controller, the simulation's
##   side: its listener writes its own members, which its `think` reads in the bodies' step): the
##   four-bot run's Armory pick and shelf buys (RL9b) are listed. Its `rewards_waiting_changed` is
##   not: since RL3b (#1112) a fight room offers nothing (its foes' drops are its reward), so these
##   runs never run it. A new line fails:
##   a listener outside the simulation hears through `ViewLater`, never on the tick's thread. The
##   counts beside the names are these runs' ("at least": thread_listeners.gd).
##
## **(a) The calls the engine refuses** on the tick's thread with its checks on are
## tests/core/test_tick_thread_refused.gd's: none, held by that test (R1), and the checked game is
## the one-thread game at every tick. tests/core/test_tick_thread_scenes.gd plays the scenes these
## two games miss the same way.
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

## The ticks a drawn frame runs, round and round, asked of the engine in the shaken play of the four-bot recording: ten
## ticks in ten frames, so the runner's limits (drawn frames) hold.
const SHAKEN: PackedInt32Array = [0, 2, 1, 0, 3, 1, 0, 0, 2, 1]

## (b) The outside listeners run on the tick's thread, by game: "signal -> script.gd.method".
const LISTENERS: Dictionary[String, Array] = {
	GAME: [
	],
	SMOKE: [
		# The bots' own (RL9b, #1143: they pick at the Armory and buy at a shelf), each writing only
		# its bot's members, which its `think` reads in the bodies' step.
		"armory_near_changed -> bot.gd._on_armory_near_changed",  # 4
		"armory_shown -> bot.gd._on_armory_shown",  # 1
		"shelf_near_changed -> bot_shop.gd._on_shelf_near_changed",  # 4
		"starter_picked -> bot.gd._on_starter_picked",  # 4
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
	var recording: Replay = await smoke_live()
	check(smoke_live_failures().is_empty(), "the four bots win on one thread: %s" % "; ".join(smoke_live_failures()))
	var listeners := ThreadListeners.new()
	var waited := Desync.new()
	# After the game is made fresh inside `play_smoke`: its autoloads are new nodes.
	replays.at_fresh = func() -> void: listeners.watch(tree)
	await play_smoke(true, false, -1, waited, recording)
	replays.at_fresh = Callable()
	listeners.stop()
	check(smoke_failures.is_empty(), "the four bots win the waited run, nothing logged: %s" % "; ".join(smoke_failures))
	var thread: TickThread = game_tick().thread
	check(thread != null and thread.handed > 0 and not thread.is_lost(), "its steps ran on the tick's thread")
	if thread != null:
		print("TICK THREAD GUARD: %s waited: %d ticks handed, %d on_main served" % [SMOKE, thread.handed, thread.asked])
		check(thread.asked > 0, "the run's world swap was served by the main thread inside the one wait")
	check(smoke_whole(waited), "both runs were hashed tick by tick to the end (%d and %d ticks)" % [smoke_live_hashes().hashes.size(), waited.hashes.size()])
	check_equal(smoke_parting(waited), -1, "the waited run's state hash equals the one-thread run's at every tick both played (the first tick that parts)")
	hold("listeners run on the tick's thread", SMOKE, listeners.runs(), LISTENERS[SMOKE])


## The four-bot run's recording played with the frames shaken (tests/support/shaken_frames.gd: no
## tick in one drawn frame, three in the next, where the live run had one a frame under the unit
## runner): the same game at every tick. The simulation takes nothing from the frame; the bots'
## own presses do (the HUD's poll), which is why the run is compared as a recording
## (tests/support/thread_guard_games.gd's header).
func test_the_four_bot_recording_plays_the_same_whatever_the_frames_do() -> void:
	var recording: Replay = await smoke_live()
	check(recording != null and recording.tick_count() > 600, "the live run was recorded")
	var shaken := Desync.new()
	await play_smoke(false, false, -1, shaken, recording, SHAKEN)
	check(smoke_failures.is_empty(), "the four bots win the recording played with shaken frames: %s" % "; ".join(smoke_failures))
	check(smoke_bursts > 100 and smoke_empty > 100, "the frames were shaken: %d ran two or more ticks, %d none" % [smoke_bursts, smoke_empty])
	check(smoke_whole(shaken), "both runs were hashed tick by tick to the end (%d and %d ticks)" % [smoke_live_hashes().hashes.size(), shaken.hashes.size()])
	check_equal(smoke_parting(shaken), -1, "with shaken frames (%d of two or more ticks, %d of none) the state hash equals the live run's at every tick both played (the first tick that parts)" % [smoke_bursts, smoke_empty])
