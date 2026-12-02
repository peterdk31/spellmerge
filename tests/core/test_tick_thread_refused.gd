extends "res://tests/support/thread_guard_games.gd"
## R1 held by a test (perf plan T4-11c and T4-11e, docs/milestones/perf-t4-11.md): **the tick's
## thread calls nothing of a node but its script's members.** The two games of
## tests/core/test_tick_thread_guard.gd are played waited **with the engine's checks on**
## (`Tick.waited_checked`): Godot then refuses each call of a node in the tree made from the tick's
## thread, with an error, and the call is not made (an event of a Node is not sent, a node looked up
## is null, a place read is zero). Each game is played on one thread first and then checked:
##
## - **Nothing is refused, and nothing is logged.** A refused call fails the test, named as
##   `engine function < script.gd:function` with its backtrace (tests/support/thread_errors.gd), and
##   so does any other error of the checked game. There is no budget: T4-11e emptied it.
## - **The checked game is the one-thread game:** its state hash is equal at every tick, and the four
##   bots win. A game with a refused call goes another way, so this is also the proof that the two
##   games above are whole games.
##
## **Reading a failure.** The line names the engine's call and the script function that made it in
## a step. Keep the call out of the steps; never widen the test. The ways used so far
## (core/sim/README.md, "The tick's thread", has the allowed and the refused calls in one place):
## a reference kept at set-up (`Tick.of`); a row of the body table or the body's view row read in
## place of the node; what is drawn written at the tick's end (`SimArea.hands_views`); a view told
## through `ViewLater.hear`; a mark the frame's looks pass plays (`Actor._play_stops`); an array of
## an engine type for bodies a step gathers (`Array[Node2D]`, never `Array[Actor]`); the main thread
## asked through the one wait (`TickThread.ask_main`) for the little that only it can read.
##
## **What it does not see:** a call these two games never make. tests/core/test_tick_thread_scenes.gd
## plays the scenes they miss (a decoy, a local stop, a boss's phase, a possession's end) the same
## way; a new kind of thing a step does to a node needs its scene there.
##
## The one-thread game comes first for a second reason: a creature's look reads its texture's
## pixels at set-up, and that read never returns on the tick's thread while the main thread waits
## (test_tick_thread_guard.gd's header). Where a build has no threads (the web) the tests say so
## and pass.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const ThreadErrors := preload("res://tests/support/thread_errors.gd")


func test_the_recorded_game_checked_refuses_nothing_and_computes_the_same() -> void:
	if not has_threads():
		return
	var plain := Desync.new()
	var replay: Replay = await replays.record(&"play_requested", 2, 0, plain)
	check(replay != null, "recorded on one thread")
	var errors := ThreadErrors.new()
	replays.waited = true
	replays.waited_checked = true
	var checked := Desync.new()
	OS.add_logger(errors)
	watch_waits()
	await replays.play(replay, 2, checked)
	waits_done()
	OS.remove_logger(errors)
	var thread: TickThread = game_tick().thread
	check(thread != null and thread.handed >= TICKS and thread.checked and not thread.is_lost(), "the checked run's steps ran on the tick's thread, the engine's checks on")
	_nothing_refused(GAME, errors)
	check_equal(Desync.first_parting(plain, checked), -1, "the checked run's state hash equals the one-thread run's at every tick (the first tick that parts)")
	check(replays.problems.is_empty(), "the replay played out: %s" % ", ".join(replays.problems))


func test_the_four_bot_run_checked_refuses_nothing_computes_the_same_and_is_won() -> void:
	if not has_threads():
		return
	# On one thread first: the looks' texture pages are made (the header).
	var plain := Desync.new()
	await play_smoke(false, false, -1, plain)
	check(smoke_failures.is_empty(), "the four bots win on one thread: %s" % "; ".join(smoke_failures))
	var errors := ThreadErrors.new()
	var checked := Desync.new()
	OS.add_logger(errors)
	await play_smoke(true, true, -1, checked)
	OS.remove_logger(errors)
	check(smoke_failures.is_empty(), "the four bots win the checked run, nothing logged: %s" % "; ".join(smoke_failures))
	var thread: TickThread = game_tick().thread
	check(thread != null and thread.handed > 0 and thread.checked and not thread.is_lost(), "its steps ran on the tick's thread, the engine's checks on")
	_nothing_refused(SMOKE, errors)
	# The run's length is the runner's (drawn frames to its settle): every tick both played.
	var both: int = mini(plain.hashes.size(), checked.hashes.size())
	var parting: int = Desync.first_parting(plain, checked)
	check(both > 600, "both runs were hashed tick by tick, past the hub (%d and %d ticks)" % [plain.hashes.size(), checked.hashes.size()])
	check(parting == -1 or parting == both, "the checked run's state hash equals the one-thread run's at every tick both played (it parts at tick %d of %d)" % [parting, both])


## Nothing the engine refused on the tick's thread in `game`, and no other error: each named, a
## refused call with its backtrace.
func _nothing_refused(game: String, errors: ThreadErrors) -> void:
	var names: Array = errors.refused.keys()
	names.sort()
	for name: String in names:
		check(false, "%s: `%s` was refused on the tick's thread (%d times): keep the call out of the tick's steps (the header, \"Reading a failure\")\n%s" % [game, name, errors.refused[name], errors.traces.get(name, "")])
	var others: Array = errors.others.keys()
	others.sort()
	for name: String in others:
		check(false, "%s: an error in the checked game (%d times): %s" % [game, errors.others[name], name])
	check_equal(errors.total(), 0, "%s: nothing is logged with the engine's checks on" % game)
