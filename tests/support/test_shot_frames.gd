extends "res://tests/support/suite.gd"
## The screenshot scripts' clock check (tests/support/screenshot.gd, `fixed_frames`): a shot is the
## same every run only when each frame is exactly a tick's time (`--fixed-fps 60`, as
## ci/build/build.sh runs them), so the game's ticks, the animations and the shaders move by frame
## counts. Frames timed by the real clock (a script started without the flag) are refused, so such
## a run fails at once instead of saving pictures that differ from run to run.
const ScreenshotScript := preload("res://tests/support/screenshot.gd")
const GlowFieldScript := preload("res://gameplay/feel/glow_field.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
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


func test_a_shots_light_is_its_own_frames() -> void:
	# On a worker the spells' light is handed over only if it is done in time, so a picture hung on how busy the
	# machine was (2026-12-27: the crypt's and the graveyard's fights came out in two states).
	var feel: Node = root.get_node("Feel")
	var jobs: FeelJobsScript = (feel.get("_spectacle") as Object).get("jobs") as FeelJobsScript
	var was: bool = jobs.threaded
	jobs.threaded = true
	ScreenshotScript.work_in_frame(feel)
	check(not jobs.threaded, "a shot's effects are worked out on the calling thread")
	var field := GlowFieldScript.new()
	field.fit(PackedVector4Array([Vector4(0.0, 0.0, 640.0, 360.0)]))
	var rows := PackedFloat32Array()
	rows.resize(64 * GlowFieldScript.GlowScript.ROW)
	field.begin(rows, 64, 0.0, jobs)
	check(field.begun() and not field.busy(), "the light begun in a frame is done in it")
	check(field.hand_over() and not field.begun(), "and handed over before it is drawn")
	jobs.threaded = was
	field.fit(PackedVector4Array())
	field.work(PackedFloat32Array(), 0, 0.0)


func test_the_shots_and_the_clips_ask_for_it() -> void:
	# Both are main loops of their own, which no test can start: that they ask is read in their text.
	for path: String in ["res://tests/support/screenshot.gd", "res://tests/clips/record.gd"]:
		var asked: bool = false
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			asked = asked or (line.begins_with("\t") and line.contains("work_in_frame("))
		check(asked, "%s has the effects worked out in their frame" % path)
