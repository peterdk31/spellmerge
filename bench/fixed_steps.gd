extends Node
## A benchmark's fixed clock (the owner, 2026-11-21: the benchmark plays its fights from a fixed
## script, so each run is the same and the fight rows stop jumping): while in the tree, the Tick runs
## exactly one tick a drawn frame, first in the frame (before any look is stepped or drawn), instead
## of as many as the real time since the last frame calls for (`Tick._physics_process`: none on a
## quick frame, two or three on a slow one). So frame N always shows tick N, whatever the machine
## does meanwhile, and a scenario's fights (the bots decide by the game's own state, the runner's
## crowd and shots come from a seeded generator, each at a tick: `stepped`) play the same every run.
## A frame's time is then one tick's work and one frame's drawing, never a catch-up of several. Feel's
## view is on the same clock (`Feel.fixed_view_delta`: a tick's time a frame), so the camera, the
## motes and the reveals draw the same every run too, and every body is drawn at its tick
## (`DrawnPlaces.between` off: the engine's fraction is not this clock's). The engine's physics step
## no longer carries the tick: a probe's "physics" columns read about nothing and the tick's time is in the frame's
## process time.
##
## **At another tick rate** (`SessionRules.sim_rate`, the owner's trial of 2026-12-14: `--sim-rate=30`):
## a frame is still 1/60 s of game (`FRAME`, Feel's view delta too), and the Tick runs one physics
## step each time a tick's time (`Tick.DT`) has gathered: at 30, every second frame. So a scenario's
## frames are the same seconds of game at either rate, and the frames between ticks draw alone.
##
## Out of the tree the Tick runs by the real clock again. A test tool: the game never does this.

const TickScript := preload("res://core/sim/tick.gd")

## Sent once a tick, right after it ran (the runner's per-tick work: shots topped up).
signal stepped

var _tick: TickScript = null
var _feel: Node = null
## The ticks it ran.
var ticks: int = 0
## A drawn frame's game time: a tick's at 60 ticks a second.
const FRAME: float = 1.0 / float(TickScript.TUNED_RATE)
## The game time gathered toward the next tick (in frames of FRAME: exact at 60 and 30).
var _owed: int = 0
## While true, no tick runs and frames are drawn alone (the runner waits for its new world's looks
## to settle, bench/world_shown.gd): the game stands as it was, however many frames that takes, so
## a scenario starts from the same state every run.
var held: bool = false


func _init() -> void:
	name = "FixedSteps"
	# Before every other node's frame: the tick first, then the looks, as a physics step would be.
	process_priority = -1000000
	# Through the sim's own stops, as the Tick is: a stop pauses the tree and only a tick lets it go.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	_tick = get_tree().root.get_node_or_null("Tick") as TickScript
	if _tick != null:
		_tick.set_physics_process(false)
	_feel = get_tree().root.get_node_or_null("Feel")
	if _feel != null:
		_feel.set(&"fixed_view_delta", FRAME)
	DrawnPlaces.between = false


func _exit_tree() -> void:
	if _tick != null and is_instance_valid(_tick):
		_tick.set_physics_process(true)
	if _feel != null and is_instance_valid(_feel):
		_feel.set(&"fixed_view_delta", 0.0)
	DrawnPlaces.between = true


func _process(_delta: float) -> void:
	if _tick == null or held:
		return
	# One physics step a frame, as the engine's would be: the frames service's start, then the ticks
	# due (one; none while a live replay waits, which a benchmark never plays).
	# At a slower rate, a step only once a tick's frames have gathered (`_owed`, counted in frames).
	_owed += 1
	if _owed < roundi(float(TickScript.TUNED_RATE) / float(TickScript.rate)):
		return
	_owed = 0
	var ran: int = _tick.step_physics()
	ticks += ran
	for i in ran:
		stepped.emit()
