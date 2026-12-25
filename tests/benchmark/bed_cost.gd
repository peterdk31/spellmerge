extends SceneTree
## What flower beds cost (CG1, docs/milestones/castle-gardens.md): adds the runner (bed_cost_runner.gd),
## which holds shots, beams and swings in the gardens' trial room with 24 foes, with its beds and without,
## and prints the tick's cost of each (`BENCH: beds`), then `BED COST OK`. Not run in the build; two minutes
## for all of it.
##
## godot --headless --path . --script res://tests/benchmark/bed_cost.gd
## ... -- --only="bolt 600"   one load alone (bed_cost_runner.gd, LOADS)

const RunnerScript := preload("res://tests/benchmark/bed_cost_runner.gd")


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child(RunnerScript.new())
