extends "res://tests/support/suite.gd"
## The screenshot scripts' clock check (tests/support/screenshot.gd, `fixed_frames`): a shot is the
## same every run only when each frame is exactly a tick's time (`--fixed-fps 60`, as
## ci/build/build.sh runs them), so the game's ticks, the animations and the shaders move by frame
## counts. Frames timed by the real clock (a script started without the flag) are refused, so such
## a run fails at once instead of saving pictures that differ from run to run.
const ScreenshotScript := preload("res://tests/support/screenshot.gd")
const TickScript := preload("res://core/sim/tick.gd")


func test_frames_of_exactly_a_tick_are_fixed() -> void:
	check(ScreenshotScript.fixed_frames(PackedFloat64Array([TickScript.DT, TickScript.DT])), "every frame a tick's time")
	check(ScreenshotScript.fixed_frames(PackedFloat64Array([1.0 / 60.0])), "the time --fixed-fps 60 gives a frame")


func test_frames_of_the_real_clock_are_refused() -> void:
	# A busy machine's frames, and a quick one's: near a tick's time, never exactly it.
	check(not ScreenshotScript.fixed_frames(PackedFloat64Array([0.0167, 0.0161])), "frames near a tick's time")
	check(not ScreenshotScript.fixed_frames(PackedFloat64Array([0.002, 0.004])), "quick frames")
	check(not ScreenshotScript.fixed_frames(PackedFloat64Array([TickScript.DT, 0.034])), "one slow frame among fixed ones")
	check(not ScreenshotScript.fixed_frames(PackedFloat64Array([TickScript.DT * 2.0, TickScript.DT * 2.0])), "frames of another fixed rate")


func test_no_frames_is_no_proof() -> void:
	check(not ScreenshotScript.fixed_frames(PackedFloat64Array()), "nothing sampled")
