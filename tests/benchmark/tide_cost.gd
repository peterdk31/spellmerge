extends SceneTree
## What a tide costs (BJ1, docs/milestones/third-place.md): adds the runner (tide_cost_runner.gd), which
## plays the beach's trial room with 24 foes in it with its tide and again without one, and prints the
## tick's and Feel's cost in each part of a wave (`BENCH: tide`), then `TIDE COST OK`. Not run in the
## build; under a minute.
##
## godot --headless --path . --script res://tests/benchmark/tide_cost.gd

const RunnerScript := preload("res://tests/benchmark/tide_cost_runner.gd")


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child(RunnerScript.new())
