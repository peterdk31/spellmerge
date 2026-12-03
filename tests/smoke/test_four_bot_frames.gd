extends "res://tests/support/thread_guard_games.gd"
## The four-bot run played live is the same game at any frame rate (tests/smoke/four_bot_runner.gd,
## "Reproducibility"). Regression: the exported builds' `--four-bot` run plays at a real frame rate
## while the unit run is `--fixed-fps 60`, and the bots press A and B through the HUD, which reads
## the presses once a drawn frame (`Panels.poll`): in a frame that ran two or three ticks a bot's
## command landed a tick or two later, and the game was another (found 2026-12-02:
## docs/milestones/perf-t4-11.md, T4-11k "the four-bot game and the frames"). Now the runner holds a
## live run to at most one tick a drawn frame, and counts its own time and settle in ticks.
##
## The live run with one tick a frame (the unit runner's) is played first; then live again with the
## frames shaken (tests/support/shaken_frames.gd: none, two or three of the engine's physics steps
## asked a frame): no frame runs more than one tick, and the state hash at every tick, the run's
## length and its `SMOKE OK` line are the first run's. Neither run's end leaves the engine's step
## count changed (tests/core/test_physics_settings.gd).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

## Two machines: the frames each asks of the engine, round and round (bursts of two and three ticks
## among frames of none).
const PATTERNS: Array[PackedInt32Array] = [
	[0, 2, 1, 0, 3, 1, 0, 0, 2, 1],
	[3, 0, 0, 2, 0, 1, 3, 0],
]


func test_the_live_run_plays_the_same_whatever_the_frames_do() -> void:
	var steps: int = Engine.max_physics_steps_per_frame
	await smoke_live()
	check(smoke_live_failures().is_empty(), "the four bots win with one tick a frame: %s" % "; ".join(smoke_live_failures()))
	check_equal(Engine.max_physics_steps_per_frame, steps, "the engine's steps a frame are back after the run")
	var live: Desync = smoke_live_hashes()
	for pattern in PATTERNS:
		var frames: String = "frames %s" % str(pattern)
		var shaken := Desync.new()
		await play_smoke(false, false, -1, shaken, null, pattern)
		check(smoke_failures.is_empty(), "%s: the four bots win: %s" % [frames, "; ".join(smoke_failures)])
		check(smoke_empty > 100, "%s: the frames were shaken (%d ran no tick)" % [frames, smoke_empty])
		check_equal(smoke_bursts, 0, frames + ": no drawn frame ran two or more ticks in the live run")
		check_equal(shaken.hashes.size(), live.hashes.size(), frames + ": the run is as many ticks long")
		check_equal(smoke_parting(shaken), -1, frames + ": the state hash equals the one-tick-a-frame run's at every tick (the first tick that parts)")
		check_equal(smoke_summary, smoke_live_summary(), frames + ": the same SMOKE OK line")
		check_equal(Engine.max_physics_steps_per_frame, steps, frames + ": the engine's steps a frame are back after the run")
