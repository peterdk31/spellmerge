extends SceneTree
## 4-bot smoke test, started as a script: adds the runner (four_bot_runner.gd, which
## has the checks and the rules for passing) to the root; the runner quits with 0 or
## 1. `test_four_bot_smoke.gd` runs it under `build.sh --quick --tests`.
##
## godot --headless --path . --script res://tests/smoke/four_bot_smoke.gd



func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	# Loaded now, never preloaded: a main script's preloads compile before the autoloads, and the
	# bot's scripts compiled then are never freed (tests/README.md, "A runner of its own").
	root.add_child((load("res://tests/smoke/four_bot_runner.gd") as Script).new() as Node)
