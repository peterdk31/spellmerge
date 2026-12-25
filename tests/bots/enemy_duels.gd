extends SceneTree
## What an enemy is worth beside others of its cost, by bots (BJ3): adds the runner
## (enemy_duels_runner.gd). Not run in the build; under three minutes.
##
## godot --headless --fixed-fps 60 --path . --script res://tests/bots/enemy_duels.gd


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child((load("res://tests/bots/enemy_duels_runner.gd") as GDScript).new())
