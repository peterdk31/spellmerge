extends Node
## A test's frames held to one tick each, whatever paces them: while in the tree, once a drawn frame's
## physics step has opened a tick, its further physics steps run none (the Tick's physics step is
## switched off until the next drawn frame begins). So a test that acts in a drawn frame "at tick N"
## (a pad dropping in, a stall armed as a tick closes) acts at that tick on every run, as under the unit
## runner's `--fixed-fps 60`, where every frame runs exactly one, also when it is run by hand without
## that flag or on a slow machine, where one slow frame catches up with two or three ticks and the
## test would act a tick or two later (or see a stall waited out inside the frame's own steps).
##
## Counted by the ticks opened, not closed, so it holds in the Tick's threaded mode too (a physics step
## closes the last frame's tick and opens the next, whose steps run while the frame is drawn). The gate
## of tests/smoke/four_bot_runner.gd ("Reproducibility") is the same rule, for a live run's presses.
##
##     const OneTickFrames := preload("res://tests/support/one_tick_frames.gd")
##     var one := OneTickFrames.new(game_tick())
##     root.add_child(one)
##     ...the game...
##     one.free()     # before the game is made again: the Tick's physics step is on again
##
## A test tool: the game never does this. Under `--fixed-fps 60` it changes nothing.

const TickScript := preload("res://core/sim/tick.gd")

var _tick: TickScript = null
## The ticks the Tick had opened as the drawn frame began.
var _opened_at_frame: int = 0
## True while it switched the Tick's physics step off for the rest of this drawn frame.
var _shut: bool = false


func _init(tick: TickScript) -> void:
	_tick = tick


func _enter_tree() -> void:
	_opened_at_frame = _tick.opened
	get_tree().physics_frame.connect(_on_physics_step_begins)
	get_tree().process_frame.connect(_on_frame_begins)


func _exit_tree() -> void:
	get_tree().physics_frame.disconnect(_on_physics_step_begins)
	get_tree().process_frame.disconnect(_on_frame_begins)
	_open()


## A physics step begins (before any node's `_physics_process`): none of this frame's later steps
## runs a tick once one opened one.
func _on_physics_step_begins() -> void:
	if not _shut and is_instance_valid(_tick) and _tick.opened > _opened_at_frame:
		_shut = true
		_tick.set_physics_process(false)


## A drawn frame begins: the Tick may step again.
func _on_frame_begins() -> void:
	_open()
	if is_instance_valid(_tick):
		_opened_at_frame = _tick.opened


func _open() -> void:
	if _shut:
		_shut = false
		if is_instance_valid(_tick):
			_tick.set_physics_process(true)
