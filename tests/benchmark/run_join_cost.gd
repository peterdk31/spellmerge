extends SceneTree
## What a machine coming into a run under way costs, by each way it could (docs/milestones/online-runs.md):
## four bots play a run, each tick timed; at the minutes asked for, the whole state is taken, written as
## bytes, read back into a fresh game, and the two played on side by side.
##
## godot --headless --fixed-fps 60 --path . --script res://tests/benchmark/run_join_cost.gd -- --run=chambers --minutes=5,20

func _initialize() -> void:
	await process_frame
	root.add_child((load("res://tests/benchmark/run_join_cost_runner.gd") as Script).new() as Node)
