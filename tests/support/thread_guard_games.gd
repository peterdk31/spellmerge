extends "res://tests/support/suite.gd"
## What the two files of the tick's thread guard share (perf plan T4-11c:
## tests/core/test_tick_thread_guard.gd, in the unit suite, and tests/core/tick_thread_refused.gd, run
## by hand): the two games played in the Tick's waited mode, the watchdog over their waits, and a
## budget of names. No test of its own (tests/smoke/test_four_bot_frames.gd plays its four-bot runs
## too).
##
## **The four-bot run is compared as a recording.** The bots press A and B through the HUD, as a
## person does (the cheat code and the premade staff's hand, the stone's start, the idler's builder), and the HUD reads
## its presses once a drawn frame (`Panels.poll`), so the tick a bot's command lands on is the
## frame's: two live games play the same only where no frame runs two ticks, which the runner sees
## to for a live run since 2026-12-03 (four_bot_runner.gd, "Reproducibility";
## tests/smoke/test_four_bot_frames.gd). What the frames service recorded of a live game is the
## game's whole input, and that replayed (`play_smoke`'s `played`, the bots watching) is the same
## game at any frame rate, whatever the runner does (found 2026-12-02:
## docs/milestones/perf-t4-11.md, T4-11k "the four-bot game and the frames").

const ReplayRun := preload("res://tests/support/replay_run.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RunnerScript := preload("res://tests/smoke/four_bot_runner.gd")
const Watchdog := preload("res://tests/support/watchdog.gd")
const ShakenFrames := preload("res://tests/support/shaken_frames.gd")

## The recorded run, as tests/core/test_tick_nodes_game.gd plays it.
const TICKS: int = 300
const SEED: int = 11
## Seconds one waited game may take before the watchdog gives the open wait up (`watch_waits`; the
## games take about 20 s each): a hung thread fails the test, it never hangs the runner.
const LIMIT: float = 240.0

## The most ticks one four-bot run may be longer than another of the same game: the runner ends it
## by ticks (its settle), checked in the drawn frame after them, and a frame of a played recording
## runs up to three (shaken frames; a live run is held to one).
const SMOKE_SLACK: int = 2

const GAME: String = "the recorded run"
const SMOKE: String = "the four-bot run"

var replays: ReplayRun
var _dog: Watchdog
var _smoke_done: bool = false
## The last four-bot run's verdict (empty: the bots won, nothing logged), and what it came to (the
## runner's `summary`, its `SMOKE OK` line).
var smoke_failures: Array[String] = []
var smoke_summary: String = ""
var _smoke_hashes: Desync = null
## The last four-bot run's input: the recording a live run made, or the one it played.
var smoke_recording: Replay = null
## True while the four-bot run under way plays a recording: its ticks are hashed while it lasts.
var _smoke_replayed: bool = false
## The last four-bot run's drawn frames that ran two or more ticks, and none (`play_smoke`'s `shaken`).
var smoke_bursts: int = 0
var smoke_empty: int = 0
## The four-bot run played live once for the file (`smoke_live`): its recording, hashes and verdict.
## The four-bot runs in the Tick's threaded mode (perf plan T4-11j; `Tick.go_threaded` once the game
## is fresh): their ticks are hashed at their close (`ticked`) either way.
var smoke_threaded: bool = false
## The shaken frames of the four-bot run under way (null: none), freed with it or by `after_each`.
var _shaker: ShakenFrames = null
var _live_recording: Replay = null
var _live_hashes: Desync = null
var _live_failures: Array[String] = []
var _live_summary: String = ""


func before_each() -> void:
	replays = ReplayRun.new(tree)
	replays.ticks = TICKS
	replays.run_seed = SEED
	replays.run_id = RunKinds.WORLD
	_dog = null


func after_each() -> void:
	waits_done()
	_unshake()
	# Before the game is made fresh: its last ticks are plain ones.
	game_tick().waited = false
	game_tick().waited_checked = false
	smoke_threaded = false
	replays.threaded = false
	replays.waited = false
	replays.waited_checked = false
	await replays.fresh()


## The shaken frames end, if any: the engine's steps and the Tick's are as before.
func _unshake() -> void:
	if _shaker != null and is_instance_valid(_shaker):
		_shaker.free()
	_shaker = null


## Every look's texture pages forgotten (perf plan T4-11i): the next game's creatures put their art on
## pages made afresh (`TexturePage`, `Face.shared_sheets`), which reads the textures' pixels
## (`Texture2D.get_image()`, which never returns on the tick's thread while the main thread waits).
## A checked game played after it proves no look is set up in a step: one that were would hang
## there (the watchdog fails it). Returns how many pages were known, for the test to see the next
## game make them again (`pages_made`).
func fresh_looks() -> int:
	var known: int = TexturePage._made.size()
	TexturePage._made.clear()
	TexturePage._source.clear()
	TexturePage._images.clear()
	Face._shared.clear()
	Face._shared_page = null
	return known


## How many texture pages are made now (see `fresh_looks`).
func pages_made() -> int:
	return TexturePage._made.size()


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
## frames. Each tick's hashes go to `into` (null: none). The bots play it live, recorded
## (`smoke_recording`), or, with `played`, they watch that recording played (its ticks alone are
## hashed). `shaken`: the ticks each drawn frame runs (tests/support/shaken_frames.gd; empty: the
## engine's own). The run is stopped and its node freed.
func play_smoke(waited: bool, checked: bool, frames: int, into: Desync, played: Replay = null, shaken: PackedInt32Array = PackedInt32Array()) -> void:
	await replays.fresh()
	var tick: TickScript = game_tick()
	tick.waited = waited
	tick.waited_checked = checked
	if smoke_threaded:
		tick.go_threaded()
	_smoke_done = false
	smoke_failures = []
	_smoke_hashes = into
	_smoke_replayed = played != null
	if into != null:
		tick.ticked.connect(_on_smoke_ticked)
	if not shaken.is_empty():
		_shaker = ShakenFrames.new()
		_shaker.pattern = shaken
		root.add_child(_shaker)
	var runner: Node = RunnerScript.new()
	runner.set("standalone", false)
	runner.set("played", played)
	runner.connect("finished", _on_smoke_finished)
	root.add_child(runner)
	smoke_recording = played if played != null else root.get_node("Frames").call("recorded") as Replay
	if waited or smoke_threaded:
		watch_waits()
	if frames < 0:
		while not _smoke_done and not (tick.thread != null and tick.thread.is_lost()):
			await process_frame
	else:
		for i in frames:
			await physics_frame
	# The runner's end waited for the steps beside its last frame (`stop`); any left are closed here.
	tick.settle()
	if into != null:
		tick.ticked.disconnect(_on_smoke_ticked)
	waits_done()
	tick.waited = false
	tick.waited_checked = false
	runner.call("stop")
	smoke_summary = str(runner.call("summary"))
	runner.queue_free()
	smoke_bursts = _shaker.bursts if _shaker != null else 0
	smoke_empty = _shaker.empty if _shaker != null else 0
	_unshake()
	await process_frame


## The four-bot run played live to its end, once for the file: on one thread, the engine's own
## frames, every tick hashed. Returns its recording (`smoke_live_hashes`, `smoke_live_failures`: its
## hashes and verdict). The file's first four-bot run, so the looks' texture pages are made on one
## thread (tests/core/test_tick_thread_guard.gd's header).
func smoke_live() -> Replay:
	if _live_recording == null:
		_live_hashes = Desync.new()
		await play_smoke(false, false, -1, _live_hashes)
		_live_recording = smoke_recording
		_live_failures = smoke_failures.duplicate()
		_live_summary = smoke_summary
	return _live_recording


func smoke_live_hashes() -> Desync:
	return _live_hashes


func smoke_live_failures() -> Array[String]:
	return _live_failures


func smoke_live_summary() -> String:
	return _live_summary


## The first tick at which a four-bot run's hashes `played` part from the live run's, or -1: over
## the ticks both played (a run's length is the runner's, drawn frames to its settle, so one ends a
## few ticks before the other).
func smoke_parting(other: Desync) -> int:
	var parting: int = Desync.first_parting(_live_hashes, other)
	return -1 if parting == mini(_live_hashes.hashes.size(), other.hashes.size()) else parting


## True when a four-bot run's hashes `other` and the live run's are both a whole game's: the fight
## reached (more than 600 ticks), and one no more than SMOKE_SLACK ticks longer than the other.
func smoke_whole(other: Desync) -> bool:
	var live: int = _live_hashes.hashes.size()
	return live > 600 and other.hashes.size() > 600 and absi(live - other.hashes.size()) <= SMOKE_SLACK


func _on_smoke_ticked() -> void:
	if _smoke_done:
		return
	# A recording played out: the ticks after it are the watching bots' own, another game.
	if _smoke_replayed and not bool(root.get_node("Frames").call("is_playing")):
		return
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
