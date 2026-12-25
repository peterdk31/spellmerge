extends SceneTree
## What the hit stop costs (the owner, 2026-12-14: "How much does the Feel hit stop impact
## performance?"): fighter bots play the run's first fight (seed 11, as the room balance probe's),
## the run's "Pause on big hits" rule on and off in turn (`SessionRules.hit_stop`), and it prints `BENCH: hit
## stop` lines: HitStop's own CPU time (Combat's hit stop swapped for a timed one), Combat's step and
## the whole simulation's a tick, and how often bodies are held and the whole game stops. The rounds
## alternate on and off so a busy machine weighs on both alike. Not a unit test; run it under the
## bench lock:
##
## godot --headless --fixed-fps 60 --path . --script res://tests/benchmark/hit_stop_cost.gd [-- --rounds=3 --seconds=40 --players=1,4]
##
## The runner is loaded once the tree stands, never preloaded (tests/README.md, "A runner of its own").


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child((load("res://tests/benchmark/hit_stop_cost_runner.gd") as GDScript).new())
