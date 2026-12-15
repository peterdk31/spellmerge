extends SceneTree
## The game's speed against real time at a throttled frame rate (the owner's question of 2026-12-15:
## "at 30 fps or below the game seems to run in slow motion"): the game's own Tick, on the engine's
## real clock (no `--fixed-fps`, never the benchmark's fixed clock), with the frame rate held by the
## frame cap (`Engine.max_fps`: the frame sleeps) and by a slow frame (`OS.delay_usec` in a drawn
## frame's pass: the frame works, as a slow GPU or a busy main thread makes it), on one thread and
## on the tick's own thread (`Tick.go_threaded`). For each it prints
## `BENCH: game speed <how> <fps>: <drawn> fps, <ticks> ticks a second (<share>% of real time)`.
##
## The game runs the ticks real time asks for, up to `max_physics_steps_per_frame` a frame (3: the
## owner's go of 2026-11-02, docs/DECISIONS.md "Three catch-up steps"), so it keeps real time down to
## 20 fps and plays slower below. It quits with 1 when a frame rate of 20 or more plays under
## FULL_SPEED of real time, else 0. Headless, no window:
##
## godot --headless --path . --script res://tests/benchmark/game_speed.gd
## (`-- --fps=30,15` for other rates; no `--fixed-fps`, which runs one physics step a frame.)

## The frame rates held, by default.
const RATES: PackedInt32Array = [60, 45, 30, 20, 15]
## The slowest frame rate at which the game must keep real time: 60 ticks a second over the catch-up's
## steps a frame.
const KEEPS_FROM: int = 20
## The share of real time a kept rate must reach (the frame cap and the clock round).
const FULL_SPEED: float = 0.95
## Drawn frames before each measure (the rate and the catch-up settle), and the seconds measured.
const SETTLE_FRAMES: int = 10
const MEASURE_SECONDS: int = 2


## A slow drawn frame: it works `usec` microseconds in its pass.
class SlowFrame extends Node:
	var usec: int = 0

	func _process(_delta: float) -> void:
		if usec > 0:
			OS.delay_usec(usec)


func _initialize() -> void:
	await process_frame
	var rates: PackedInt32Array = RATES
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fps="):
			rates = PackedInt32Array()
			for word in arg.trim_prefix("--fps=").split(","):
				rates.append(word.to_int())
	var tick: Node = root.get_node_or_null("Tick")
	if tick == null:
		print("BENCH: game speed: no Tick")
		quit(1)
		return
	print("BENCH: game speed physics %d ticks a second, %d steps a frame at most" % [Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame])
	var slow := SlowFrame.new()
	root.add_child(slow)
	var failed: int = 0
	for threaded: bool in [false, true]:
		if threaded:
			if not tick.call(&"go_threaded"):
				print("BENCH: game speed: no tick thread on this machine")
				continue
		else:
			tick.call(&"go_one_thread")
		for held_by: String in ["cap", "slow frame"]:
			for fps in rates:
				Engine.max_fps = fps if held_by == "cap" else 0
				slow.usec = 1000000 / fps if held_by == "slow frame" else 0
				for i in SETTLE_FRAMES:
					await process_frame
				var frames: int = fps * MEASURE_SECONDS
				var start_usec: int = Time.get_ticks_usec()
				var start_ticks: int = int(tick.get(&"count"))
				for i in frames:
					await process_frame
				var seconds: float = float(Time.get_ticks_usec() - start_usec) / 1000000.0
				var drawn: float = float(frames) / seconds
				var ticks: float = float(int(tick.get(&"count")) - start_ticks) / seconds
				var share: float = ticks / float(Engine.physics_ticks_per_second)
				var how: String = "%s %s" % ["threaded" if threaded else "one thread", held_by]
				print("BENCH: game speed %s %d: %.1f fps, %.1f ticks a second (%.0f%% of real time)" % [how, fps, drawn, ticks, 100.0 * share])
				# A slow frame draws under its rate (the frame's own work on top): judged by the rate drawn.
				# Half a frame's leeway: a rate held at 20 draws 19.9 or so, and is still judged.
				if drawn >= float(KEEPS_FROM) - 0.5 and share < FULL_SPEED:
					print("BENCH FAILED: game speed %s at %.1f fps: %.0f%% of real time, under %.0f%%" % [how, drawn, 100.0 * share, 100.0 * FULL_SPEED])
					failed += 1
	slow.usec = 0
	Engine.max_fps = 0
	tick.call(&"end_thread")
	print("GAME SPEED %s: %d failed" % ["FAILED" if failed > 0 else "OK", failed])
	quit(1 if failed > 0 else 0)
