extends SceneTree
## What the host's picture feels as a friend's machine comes into its run (docs/milestones/online-runs.md, step 4):
## adds the runner (offer_cost_runner.gd). Not run in the build; needs a display (or xvfb) for the drawing to count.
##
## godot --path . --script res://tests/benchmark/offer_cost.gd -- [--run=crypt] [--minutes=5] [--players=4] [--seed=11]


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	var runner: Node = (load("res://tests/benchmark/offer_cost_runner.gd") as GDScript).new()
	runner.connect(&"done", quit)
	root.add_child(runner)
