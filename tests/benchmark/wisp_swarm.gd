extends SceneTree
## The wisp swarm's cost (wisp_swarm_runner.gd, which has the scenarios and what it prints) as a
## script: adds the runner to the root; it quits with 0 or 1. It needs a window (a GPU, or `xvfb-run`,
## where llvmpipe draws), so the draw is in its frames.
##
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tests/benchmark/wisp_swarm.gd
## ... -- --only="4p wisps"      one scenario (its label)

const RunnerScript := preload("res://tests/benchmark/wisp_swarm_runner.gd")


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child(RunnerScript.new())
