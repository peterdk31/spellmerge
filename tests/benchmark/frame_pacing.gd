extends SceneTree
## How evenly the picture moves on the real clock (bench/frame_pacing_runner.gd: the hub and a run's
## fight room, the wizard walking, `BENCH: pacing` lines), started as a script; it quits with 0 or 1.
## It needs a window: on a machine with no GPU, under `xvfb-run` (llvmpipe draws).
##
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method mobile --script res://tests/benchmark/frame_pacing.gd -- --max-fps=60

const RunnerScript := preload("res://bench/frame_pacing_runner.gd")


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child(RunnerScript.new())
