extends Node
## A test's shaken frames: while in the tree, each drawn frame runs the ticks `pattern` says (round
## and round: none in one frame, three in the next), instead of exactly one a frame (the unit
## runner's `--fixed-fps 60`). So a test plays a game as a real machine paces it, where a quick frame
## has no tick and a slow one catches up with several, and two patterns are two machines: a game
## that takes nothing from the frame computes the same under both (docs/milestones/perf-t4-11.md,
## T4-11k "the four-bot game and the frames").
##
## The ticks stay the engine's own physics steps, as in a real game: a frame of `n` ticks is the
## engine's physics rate times `n` for that frame (each step ends as the engine ends one: its
## deferred calls made, the nodes freed in it deleted), and a frame of none is the Tick's physics
## step switched off for it. Never several `Tick.step_physics` in one call: each physics step ends
## as the engine ends one (its deferred calls, its timers), and the game would not be the one a
## machine plays. (A body that dies is gone at its tick's close, not at the engine's deletion, so
## several ticks in one physics step, as a live replay's catch-up runs, play the same game:
## tests/core/test_dead_body_leaves.gd.)
##
##     const ShakenFrames := preload("res://tests/support/shaken_frames.gd")
##     var shaken := ShakenFrames.new()
##     shaken.pattern = PackedInt32Array([0, 2, 1, 0, 3])
##     root.add_child(shaken)
##     ...the game...
##     shaken.free()     # shaken.bursts, shaken.empty: what the frames really were
##
## The pattern is asked of the engine, which keeps its own count of the time (a frame asked three
## steps may run two and the next one more): `bursts` and `empty` say what came of it. Out of the tree the engine's rate and the Tick's step are as before. A test
## tool: the game never does this.

const TickScript := preload("res://core/sim/tick.gd")

## Ticks a drawn frame, repeated (each 0 to 8, the engine's most steps a frame); empty: one a frame.
var pattern: PackedInt32Array = PackedInt32Array()
## The drawn frames it saw, those among them that ran two or more ticks, and those that ran none.
var frames: int = 0
var bursts: int = 0
var empty: int = 0

var _tick: TickScript = null
var _ticks: int = 0
var _rate: int = 0
var _jitter_fix: float = 0.0


func _init() -> void:
	name = "ShakenFrames"
	# Through the sim's own stops, as the Tick is.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	_rate = Engine.physics_ticks_per_second
	_jitter_fix = Engine.physics_jitter_fix
	# The engine's smoothing of its step count would even the pattern out.
	Engine.physics_jitter_fix = 0.0
	_tick = get_tree().root.get_node_or_null("Tick") as TickScript
	if _tick != null:
		_tick.ticked.connect(_on_ticked)
	else:
		push_error("ShakenFrames: no Tick to shake the frames of (tests/support/shaken_frames.gd)")


func _exit_tree() -> void:
	Engine.physics_ticks_per_second = _rate
	Engine.physics_jitter_fix = _jitter_fix
	if _tick != null and is_instance_valid(_tick):
		_tick.ticked.disconnect(_on_ticked)
		_tick.set_physics_process(true)
	_tick = null


func _on_ticked() -> void:
	_ticks += 1


## A drawn frame, after its physics steps: what it ran is counted, and the next frame's are set.
func _process(_delta: float) -> void:
	if _tick == null:
		return
	if frames > 0:
		if _ticks >= 2:
			bursts += 1
		elif _ticks == 0:
			empty += 1
	_ticks = 0
	var next: int = pattern[frames % pattern.size()] if not pattern.is_empty() else 1
	frames += 1
	_tick.set_physics_process(next > 0)
	if next > 0:
		Engine.physics_ticks_per_second = _rate * next
