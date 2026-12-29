extends "res://tests/bots/broom_perfect.gd"
## Whether the Spade's fight has a way out at all times, its rows from both sides with each of its attacks over them: the
## same search (wizard_perfect.gd, its arguments too) in its own graveyard. Not run in the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/spade_perfect.gd -- --phase=1 --seconds=14
##
## `--phase=N`: 0 its first half, 1 from half its health.


func _init() -> void:
	super._init()
	boss_id = &"spade"
	hall = &"grave_dug"
