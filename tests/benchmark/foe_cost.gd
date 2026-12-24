extends SceneTree
## What a crowd of one set of foes costs beside another's (BJ3): adds the runner
## (foe_cost_runner.gd). Not run in the build; under a minute.
##
## godot --headless --path . --script res://tests/benchmark/foe_cost.gd


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child((load("res://tests/benchmark/foe_cost_runner.gd") as GDScript).new())
