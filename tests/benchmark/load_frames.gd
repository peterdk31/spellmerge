extends SceneTree
## The frames after each load on the real game (load_frames_runner.gd), started as a script: adds the
## runner to the root, which quits at its end. Desktop: headless times the game's thread alone (the
## container's software renderer takes 450 ms a frame at 1280 x 720); on a GPU under a window. Run it
## under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --path . \
##         --script res://tests/benchmark/load_frames.gd [-- --each]

const RunnerScript := preload("res://tests/benchmark/load_frames_runner.gd")


func _initialize() -> void:
	await process_frame
	# The game's loads, as a player's: a script as the main loop turns them off.
	root.get_node("Flow").set(&"loading_enabled", true)
	root.add_child(RunnerScript.new())
