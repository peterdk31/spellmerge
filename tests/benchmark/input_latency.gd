extends SceneTree
## How long a press takes to show (the owner's trial of 2026-12-14, the tick rate: "input response
## and hit timing get coarser" at 30 ticks a second): one wizard in the hub on the game's real clock
## (the engine's physics steps, the frame capped at `--fps`, 60 by default), a seat's frame source
## presses "right" at a random moment of a frame, and the time from the press to the frame where the
## wizard's drawn place (`DrawnPlaces.at`, between its ticks) first moves is taken, and to its
## simulation place's first move. `--sim-rate=30` plays the run at 30 (`SessionRules.sim_rate`).
## Prints `BENCH: input latency` lines. Not a unit test; run it under the bench lock:
##
## godot --headless --path . --script res://tests/benchmark/input_latency.gd [-- --sim-rate=30 --presses=60 --fps=60]
##
## The runner is loaded once the tree stands, never preloaded (tests/README.md, "A runner of its own").


func _initialize() -> void:
	await process_frame
	root.add_child((load("res://tests/benchmark/input_latency_runner.gd") as GDScript).new())
