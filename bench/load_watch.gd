extends RefCounted
## One load on the real game, watched as a player sees it: how long it takes from the ask until the loading screen starts
## up, the longest frame meanwhile (the picture stood still that long), then the frames after it. The shipped benchmark's "hub to run" line
## (benchmark.gd) and the tests' load frames (tests/benchmark/load_frames_runner.gd) are measured by it.

## Frames a load may take to put its screen up and down at most (it gives up past this).
const MOST: int = 1800

var _tree: SceneTree = null
var _veil: Node = null


func _init(tree: SceneTree) -> void:
	_tree = tree
	var hud: Node = tree.root.get_node_or_null("Hud")
	_veil = hud.find_child("Loading", true, false) if hud != null else null


## The run told while the party stands in the hub, so its world is made ahead (as the hub tells it, of seed `run_seed`).
static func foresee_run(flow: Node, frames: Node, run_seed: int) -> void:
	flow.call(&"_settle_tick")
	frames.set(&"_seed_ahead", run_seed)
	flow.call(&"_foresee_run")


## The party's departure from the hub for its run, as a lit stone's A starts it; the run of seed `run_seed` (under 0: a
## random one). `ahead`: its world is made while the party rises, as in play.
static func depart_for_run(flow: Node, frames: Node, run_seed: int = -1, ahead: bool = true) -> void:
	flow.call(&"_settle_tick")
	if run_seed >= 0:
		frames.set(&"_seed_ahead", run_seed)
	(flow.get(&"departure") as Departure).begin(0, Departure.To.RUN)
	if ahead:
		flow.call(&"_foresee_run")
	flow.call(&"_tell_departure")


## Start a load with `start` and wait for its screen to come down and start up again: `longest_ms`, the longest frame till
## then, and `covered_s`, the time from the ask. Empty when the screen never came and went.
func cover(start: Callable) -> Dictionary:
	if _veil == null:
		return {}
	var asked: int = Time.get_ticks_usec()
	start.call()
	var longest: int = 0
	var was: int = asked
	var frames: int = 0
	for up: bool in [false, true]:
		while bool(_veil.call(&"is_up")) == up and frames < MOST:
			await _tree.process_frame
			var now: int = Time.get_ticks_usec()
			longest = maxi(longest, now - was)
			was = now
			frames += 1
	if frames >= MOST:
		return {}
	return {"longest_ms": float(longest) / 1000.0, "covered_s": float(was - asked) / 1000000.0}


## Every frame's milliseconds for `seconds` from now; `each` (optional) is called after each frame.
func follow(seconds: float, each: Callable = Callable()) -> PackedFloat32Array:
	var ms := PackedFloat32Array()
	var began: int = Time.get_ticks_usec()
	var last: int = began
	while float(last - began) / 1000000.0 < seconds:
		await _tree.process_frame
		var now: int = Time.get_ticks_usec()
		ms.append(float(now - last) / 1000.0)
		last = now
		if each.is_valid():
			each.call()
	return ms


## Whether the loading screen shows at all (it fades as it goes).
func is_shown() -> bool:
	return _veil != null and (_veil as CanvasItem).visible
