extends SceneTree
## What the same fight costs in one room and in another: adds the runner (room_fight_cost_runner.gd), which
## stands four fighting bots and the same foes, none of which ever falls, in every fight room of the
## biomes named and prints the tick's and Feel's cost in each (`BENCH: room fight`), then
## `ROOM FIGHT OK`. For a new place's rooms, measured against the crypt's. Not run in the build.
##
## godot --headless --fixed-fps 60 --path . --script res://tests/benchmark/room_fight_cost.gd -- --biomes=crypt,shore

const RunnerScript := preload("res://tests/benchmark/room_fight_cost_runner.gd")


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child(RunnerScript.new())
