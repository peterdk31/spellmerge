extends SceneTree
## The frames of a run as it is played (play_frames_runner.gd: 1 to 4 players in a generated crypt
## biome, near and far zoom, together and apart in Dynamic and Equal, no stress crowd), started as a
## script: adds the runner to the root; it quits with 0 or 1 and prints `BENCH:` lines and
## `PLAY FRAMES OK`. It needs a window: on a machine with no GPU, under `xvfb-run` (llvmpipe draws,
## slower than a GPU but its times follow the work).
##
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tests/benchmark/play_frames.gd
## ... -- --only="1p near,4p apart equal"   those scenarios alone (labels, comma separated)
## ... -- --profile                         the tree profile too (each script's time)
## ... -- --off=light,motes,hud            those parts of the picture off (the developer's view's,
##                                           core/display/dev_view.gd; or spell-light, air, fog:
##                                           Feel's settings); the performance overlay's switches
## ... -- --quality=low                     the effects at the low row (or medium; high unless told;
##                                           effects_quality.gd), told in a BENCH: line a scenario
## ... -- --quality=each                    every scenario at each row ("1p near low", ... "high")
## ... -- --lake                          a big lake beside each wizard, cycling wet, live, spent
## ... -- --picture=1280x720                 the picture drawn at that size (the world drawn finer)
## ... -- --detached                        every view detached (perf plan T4-11h,
##                                           tests/support/detached_views.gd); the Tick's step
##                                           profile's last two parts are the close's

const DetachedViews := preload("res://tests/support/detached_views.gd")
const RunnerScript := preload("res://bench/play_frames_runner.gd")


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	if OS.get_cmdline_user_args().has(DetachedViews.ARGUMENT):
		DetachedViews.on = true
		DetachedViews.apply(root)
		print("BENCH: the views detached (tests/support/detached_views.gd)")
	root.add_child(RunnerScript.new())
