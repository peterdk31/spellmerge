extends "res://tests/support/screenshot.gd"
## A friend's machine comes into a run under way (docs/milestones/online-runs.md, step 4): the run on the host's screen
## (`into_run_host`), the same tick of it on the friend's screen once it is there (`into_run_there`), and the friend's
## loading screen on the way (`into_run_way`). Both machines are this one, one after the other
## (tests/support/into_run.gd).

const IntoRun := preload("res://tests/support/into_run.gd")


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Frames", "Tick"]):
		return
	var run := IntoRun.new(self)
	await run.fresh()
	run.seat(2)
	EventBus.of(root).play_requested.emit(0)
	for i in 100:
		run.play(3)
		await process_frame
	run.offer_run(60)
	if not run.problems.is_empty():
		fail(run.problems[0])
		return
	await _held("into_run_host")
	var why: String = await run.come_in(func() -> void: pass)
	if why != "":
		fail(why)
		return
	await _held("into_run_there")
	EventBus.of(root).online_coming_in_changed.emit(true, 0.6)
	for i in 90:
		await process_frame
	await shot("into_run_way")


## The shot `name` with the game standing at its tick, the camera and the effects come to rest on it.
func _held(name: String) -> void:
	for i in 90:
		await process_frame
	await shot(name)
