extends "res://tests/support/suite.gd"
## What the two files of the tick's thread guard share (perf plan T4-11c:
## tests/core/test_tick_thread_guard.gd, in the unit suite, and tests/core/tick_thread_refused.gd, run
## by hand): the two games played in the Tick's waited mode, the watchdog over their waits, and a
## budget of names. No test of its own.

const ReplayRun := preload("res://tests/support/replay_run.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RunnerScript := preload("res://tests/smoke/four_bot_runner.gd")
const Watchdog := preload("res://tests/support/watchdog.gd")

## The recorded run, as tests/core/test_tick_nodes_game.gd plays it.
const TICKS: int = 300
const SEED: int = 11
## Seconds one waited game may take before the watchdog gives the open wait up (`watch_waits`; the
## games take about 20 s each): a hung thread fails the test, it never hangs the runner.
const LIMIT: float = 240.0

const GAME: String = "the recorded run"
const SMOKE: String = "the four-bot run"

var replays: ReplayRun
var _dog: Watchdog
var _smoke_done: bool = false
## The last four-bot run's verdict (empty: the bots won, nothing logged).
var smoke_failures: Array[String] = []
var _smoke_hashes: Desync = null


func before_each() -> void:
	replays = ReplayRun.new(tree)
	replays.ticks = TICKS
	replays.run_seed = SEED
	_dog = null


func after_each() -> void:
	waits_done()
	# Before the game is made fresh: its last ticks are plain ones.
	game_tick().waited = false
	game_tick().waited_checked = false
	replays.waited = false
	replays.waited_checked = false
	await replays.fresh()


## A waited game starts: its waits are under the watchdog until `waits_done`.
func watch_waits() -> void:
	waits_done()
	_dog = Watchdog.new(LIMIT, TickThread.give_up_open)


## The waited game is over: its watchdog is stopped, and must not have fired.
func waits_done() -> void:
	if _dog != null:
		check(not _dog.stop(), "no wait for the tick's thread ran into the time limit (%d s a waited game): a deadlock, or a step that never returns" % int(LIMIT))
		_dog = null


## The game's Tick.
func game_tick() -> TickScript:
	return root.get_node("Tick") as TickScript


## False (said) where this build has no thread to make.
func has_threads() -> bool:
	if not TickThread.available():
		print("NOTE: this build has no threads; the tick's thread is never made, nothing to guard")
	return TickThread.available()


## The four-bot smoke run (tests/smoke/four_bot_runner.gd) on a fresh game, the Tick `waited` (and
## `checked`): to its end (`frames` below 0; `smoke_failures` its verdict), or for `frames` physics
## frames. Each tick's hashes go to `into` (null: none). The run is stopped and its node freed.
func play_smoke(waited: bool, checked: bool, frames: int, into: Desync) -> void:
	await replays.fresh()
	var tick: TickScript = game_tick()
	tick.waited = waited
	tick.waited_checked = checked
	_smoke_done = false
	smoke_failures = []
	_smoke_hashes = into
	if into != null:
		tick.ticked.connect(_on_smoke_ticked)
	var runner: Node = RunnerScript.new()
	runner.set("standalone", false)
	runner.connect("finished", _on_smoke_finished)
	root.add_child(runner)
	if waited:
		watch_waits()
	if frames < 0:
		while not _smoke_done and not (tick.thread != null and tick.thread.is_lost()):
			await process_frame
	else:
		for i in frames:
			await physics_frame
	if into != null:
		tick.ticked.disconnect(_on_smoke_ticked)
	waits_done()
	tick.waited = false
	tick.waited_checked = false
	runner.call("stop")
	runner.queue_free()
	await process_frame


func _on_smoke_ticked() -> void:
	if not _smoke_done:
		_smoke_hashes.capture(game_tick().state_areas())


func _on_smoke_finished(failures: Array[String], _replay_seed: int, _run_seed: int) -> void:
	smoke_failures = failures.duplicate()
	_smoke_done = true


## `counts` (by name) held to `budget` (names): every name counted must be in it, and every name in
## it must be counted. Printed either way, each name as its budget's line with its count.
func hold(what: String, game: String, counts: Dictionary, budget: Array, traces: Dictionary = {}) -> void:
	var names: Array = counts.keys()
	names.sort()
	var total: int = 0
	var lines: PackedStringArray = PackedStringArray()
	for name: String in names:
		total += int(counts[name])
		lines.append("\t\t\"%s\",  # %d" % [name, counts[name]])
	print("TICK THREAD GUARD: %s, %s: %d names, %d in all\n%s" % [game, what, names.size(), total, "\n".join(lines)])
	for name: String in names:
		check(budget.has(name), "%s, %s: `%s` (%d times) is not in the budget: keep it out of the tick's steps (perf plan T4-11e)%s" % [game, what, name, counts[name], ("\n" + String(traces[name])) if traces.has(name) else ""])
	for name: String in budget:
		check(counts.has(name), "%s, %s: `%s` is gone: delete its line from the budget" % [game, what, name])
