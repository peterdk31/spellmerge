extends "res://tests/support/thread_guard_games.gd"
## The four-bot run played live is the same game at any frame rate (tests/smoke/four_bot_runner.gd,
## "Reproducibility"). Regression: the exported builds' `--four-bot` run plays at a real frame rate
## while the unit run is `--fixed-fps 60`, and the bots press A and B through the HUD, which reads
## the presses once a drawn frame (`Panels.poll`): in a frame that ran two or three ticks a bot's
## command landed a tick or two later, and the game was another (found 2026-12-02:
## docs/milestones/perf-t4-11.md, T4-11k "the four-bot game and the frames"; before the fix both
## shaken plays below parted, at ticks 142 and 153). Now the runner lets a live run's drawn frame
## run one tick at most, and counts its own time and settle in ticks.
##
## The live run with one tick a frame (the unit runner's) is played first; then live again with the
## frames shaken (tests/support/shaken_frames.gd: none, two or three of the engine's physics steps
## asked a frame): no frame runs more than one tick, and the state hash at every tick, the run's
## length and its `SMOKE OK` line are the first run's. The runner gives the Tick's physics step back
## on however it ends.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

## Two machines: the frames each asks of the engine, round and round (bursts of two and three ticks
## among frames of none).
const PATTERNS: Array[PackedInt32Array] = [
	[0, 2, 1, 0, 3, 1, 0, 0, 2, 1],
	[3, 0, 0, 2, 0, 1, 3, 0],
]
## Ticks a plain start plays before it is ended from inside a tick (`test_the_tick_steps_again_*`).
const TICKS_BEFORE_END: int = 20

var _runner: Node = null
var _ticks_heard: int = 0
var _end_by_free: bool = false
## The Tick's physics step just before the listener ended the runner: switched off by its gate.
var _shut_when_ended: bool = false
## The Tick's physics step right after the runner was ended (stopped, or freed).
var _steps_after_end: bool = false


func test_the_live_run_plays_the_same_whatever_the_frames_do() -> void:
	await smoke_live()
	check(smoke_live_failures().is_empty(), "the four bots win with one tick a frame: %s" % "; ".join(smoke_live_failures()))
	var live: Desync = smoke_live_hashes()
	for pattern: PackedInt32Array in PATTERNS:
		var frames: String = "frames %s" % str(pattern)
		var shaken := Desync.new()
		await play_smoke(false, false, -1, shaken, null, pattern)
		check(smoke_failures.is_empty(), "%s: the four bots win: %s" % [frames, "; ".join(smoke_failures)])
		check(smoke_empty > 100, "%s: the frames were shaken (%d ran no tick)" % [frames, smoke_empty])
		check_equal(smoke_bursts, 0, frames + ": no drawn frame ran two or more ticks in the live run")
		check_equal(shaken.hashes.size(), live.hashes.size(), frames + ": the run is as many ticks long")
		check_equal(smoke_parting(shaken), -1, frames + ": the state hash equals the one-tick-a-frame run's at every tick (the first tick that parts)")
		check_equal(smoke_summary, smoke_live_summary(), frames + ": the same SMOKE OK line")
		check(game_tick().is_physics_processing(), frames + ": the Tick steps again after the run")


func test_the_tick_steps_again_after_a_stop_in_a_tick() -> void:
	await _end_inside_a_tick(false)


func test_the_tick_steps_again_after_a_free_in_a_tick() -> void:
	await _end_inside_a_tick(true)


## A plain start (no shaken frames) ended from a `ticked` listener heard after the runner's, while
## its gate holds the Tick's step off for the frame: stopped, or freed without a stop.
func _end_inside_a_tick(by_free: bool) -> void:
	await replays.fresh()
	var tick: TickScript = game_tick()
	_runner = RunnerScript.new()
	_runner.set("standalone", false)
	_ticks_heard = 0
	_end_by_free = by_free
	_shut_when_ended = false
	_steps_after_end = false
	root.add_child(_runner)
	tick.ticked.connect(_on_ticked_end)
	for _frame in TICKS_BEFORE_END * 2:
		if _runner == null:
			break
		await physics_frame
	tick.ticked.disconnect(_on_ticked_end)
	var how: String = "freed" if by_free else "stopped"
	check(_runner == null, "the runner was %s inside a tick" % how)
	check(_shut_when_ended, "the runner's gate held the Tick's step off when it was %s" % how)
	check(_steps_after_end, "the Tick steps again once the runner was %s inside a tick" % how)
	check(tick.is_physics_processing(), "the Tick still steps after the frames that followed")
	if _runner != null:
		_runner.call("stop")
		_runner.free()
		_runner = null
	var flow: Node = root.get_node_or_null(^"Flow")
	if flow != null:
		flow.call("stop_run")


func _on_ticked_end() -> void:
	_ticks_heard += 1
	if _runner == null or _ticks_heard < TICKS_BEFORE_END:
		return
	_shut_when_ended = not game_tick().is_physics_processing()
	if not _end_by_free:
		_runner.call("stop")
		_steps_after_end = game_tick().is_physics_processing()
	_runner.free()
	if _end_by_free:
		_steps_after_end = game_tick().is_physics_processing()
	_runner = null
