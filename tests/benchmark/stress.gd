extends SceneTree
## The stress scene, started as a script: adds the runner (stress_runner.gd, which has the
## scenarios and the rules for passing) to the root; the runner quits with 0 or 1. It
## prints `BENCH:` lines and `STRESS OK`, and takes about a minute (four scenarios; three in a web build, longer at its frame rate).
##
## godot --headless --path . --script res://tests/benchmark/stress.gd
## godot --headless --path . --script res://tests/benchmark/stress.gd -- --profile
##
## `--profile` adds the tree profile (tree_profile.gd) to each measured window and
## `--profile-signals` times the hot events' listeners too.
##
## `-- --only=desktop` runs that scenario alone (a label of the runner's SCENARIOS, or several,
## comma separated).
##
## `-- --no-native` runs the projectile manager's and the bodies' moves' (`WallSlide`) GDScript in
## place of the native module.
##
## `-- --detached` plays it with every view detached (perf plan T4-11h, tests/support/detached_views.gd):
## the views read copies the close hands over; the Tick's step profile's last two parts are the
## close's (`Tick.CLOSE_PARTS`).
##
## `test_stress.gd` runs a short version under `build.sh --quick --tests`.

const DetachedViews := preload("res://tests/support/detached_views.gd")
const RunnerScript := preload("res://bench/stress_runner.gd")


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	if OS.get_cmdline_user_args().has(DetachedViews.ARGUMENT):
		DetachedViews.on = true
		DetachedViews.apply(root)
		print("BENCH: the views detached (tests/support/detached_views.gd)")
	root.add_child(RunnerScript.new())
