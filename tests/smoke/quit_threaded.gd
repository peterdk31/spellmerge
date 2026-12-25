extends SceneTree
## A real quit of the game in the Tick's threaded mode (perf plan T4-11j; core/sim/tick.gd,
## `end_thread`), while a tick's steps are open on the tick's own thread: a stand-in area's step
## stalls there (`--quit-while=steps`, the default) or asks the main thread for work
## (`--quit-while=on_main`, `TreeLater.on_main`), and the window's close comes meanwhile, as the
## engine sends it (the root's `NOTIFICATION_WM_CLOSE_REQUEST`, then `quit`). The engine then takes
## the tree down, its last node first. A process of its own, since the unit host cannot quit in the
## middle of a file; run by hand (under a time limit: a hang is the failure it looks for):
##
##     timeout -k 10 120 godot --headless --path . --script res://tests/smoke/quit_threaded.gd -- --sim-thread --quit-while=on_main
##
## It prints `QUIT SMOKE OK: ...` and quits 0, or `QUIT SMOKE FAILED: ...` and quits 1. Its log after
## that line must hold no `ERROR` (the teardown's); nothing here reads it.

const TickScript := preload("res://core/sim/tick.gd")

## Stall a step on the tick's thread, or ask the main thread for work from it.
const WHILE_ARGUMENT: String = "--quit-while="
## Frames of the game before the stall is armed.
const WARM_FRAMES: int = 30
## Frames given for the stall to begin.
const MOST_FRAMES: int = 60


class Stall:
	extends Node
	var armed: bool = false
	var asks: bool = false
	var stalling: bool = false
	var stalled_out: bool = false
	var work_thread: int = -1

	func step(_delta: float) -> void:
		if not armed:
			return
		armed = false
		stalling = true
		OS.delay_msec(50)
		if asks:
			TreeLater.on_main(func() -> void: work_thread = OS.get_thread_caller_id())
		else:
			OS.delay_msec(250)
		stalled_out = true


func _initialize() -> void:
	await process_frame
	var asks: bool = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(WHILE_ARGUMENT):
			asks = arg.trim_prefix(WHILE_ARGUMENT) == "on_main"
	var tick := root.get_node_or_null(^"Tick") as TickScript
	if tick == null:
		_done("no Tick autoload")
		return
	for i in WARM_FRAMES:
		await process_frame
	if not tick.threaded:
		_done("the game is not threaded (start it with -- --sim-thread)")
		return
	var stall := Stall.new()
	stall.name = "QuitStall"
	stall.asks = asks
	root.add_child(stall)
	tick.add_area(&"QuitStall", stall).steps(&"Coop", stall.step).fresh_because("a smoke's stand-in, no state")
	var arm := func() -> void: stall.armed = true
	tick.ticked.connect(arm, CONNECT_ONE_SHOT)
	for frame in MOST_FRAMES:
		await process_frame
		if not stall.armed and not stall.stalling:
			continue
		for i in 250:
			if stall.stalling:
				break
			OS.delay_msec(1)
		if stall.stalling and not stall.stalled_out:
			break
		if stall.stalled_out:
			# A frame of two physics steps waited for the stall before this frame saw it: again.
			stall.stalling = false
			stall.stalled_out = false
			tick.ticked.connect(arm, CONNECT_ONE_SHOT)
	if not stall.stalling or stall.stalled_out:
		_done("the stall never began on the tick's thread, or ended before the close")
		return
	print("QUIT SMOKE: the window closes while the steps are open on the tick's thread (%s)" % ("asking the main thread" if asks else "stalled"))
	# As the engine does at the window's close: every node told, then the quit.
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var main_thread: int = OS.get_thread_caller_id()
	if not stall.stalled_out:
		_done("the close did not wait for the steps in hand")
	elif tick.thread != null or tick.threaded:
		_done("the tick's thread was not ended")
	elif asks and stall.work_thread != main_thread:
		_done("the work the steps asked for was not done on the main thread")
	else:
		_done("")


func _done(failure: String) -> void:
	if failure.is_empty():
		print("QUIT SMOKE OK: the steps finished inside the close's wait, the thread joined, then the quit")
		quit(0)
	else:
		printerr("QUIT SMOKE FAILED: " + failure)
		quit(1)
