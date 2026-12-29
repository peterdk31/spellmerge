extends "res://tests/bots/broom_perfect.gd"
## Whether the Castaway's fight has a way out at all times, its layers over each other and its waves with them: the same
## search (wizard_perfect.gd, its arguments too) in his own hall. Not run in the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/castaway_perfect.gd -- --phase=2 --seconds=14
##
## `--phase=N`: 0 Low Tide, 1 the jungle, 2 High Tide.


func _init() -> void:
	super._init()
	boss_id = &"castaway"
	hall = &"boss_castaway"
