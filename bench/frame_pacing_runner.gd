extends "res://bench/play_frames_runner.gd"
## How evenly the picture moves (the owner, 2026-12-14: "I feel like maybe the 'frame pacing' is
## making the game feel laggy"): the play frames' hub and run rows on the real clock (the engine's
## physics step carries the tick, as the game runs, never the benchmark's fixed clock), with the
## one wizard walking (`Walker`: right, then left, WALK_TICKS each, through its seat's input frames),
## the frame rate held at `--max-fps=N` (vsync off; 0 or none: as fast as it draws).
##
## For each row it prints:
##  - `BENCH: pacing <label> frames`: the drawn frame's ms (mean, p50, p95, p99, worst) and the share
##    of frames longer than 20 and 33 ms;
##  - `BENCH: pacing <label> ticks a frame`: how many frames ran 0, 1, 2, 3 or more ticks;
##  - `BENCH: pacing <label> game speed`: the ticks run a second of real time (the game's own pace is
##    the tick rate, 60), and whether the tick ran threaded;
##  - `BENCH: pacing <label> motion`: over the frames the wizard walked (not the turns), its drawn
##    place's travel a frame against its walk (the speed a frame, `travel / frame seconds`): the mean,
##    the spread (the coefficient of variation: 0 is perfectly even), the share of frames it stood
##    still on screen, the share it jumped more than 1.5 frames' worth; in the world and on the screen
##    (the world's place through the canvas transform: the camera's ease included).
##
## The drawn place is the body's place as it is drawn (`DrawnPlaces`: between its last two ticks;
## `--between=off` draws it at its last tick, as before 2026-12-14). `--jitter-fix=F` sets the engine's
## `physics_jitter_fix` (0.5 by default) for the run. Started by `tests/benchmark/frame_pacing.gd`.

## A turn every this many ticks.
const WALK_TICKS: int = 45
## Frames skipped at each turn (the wizard slows and turns there; its walk is not even).
const TURN_SKIP: int = 12
## The rows measured: a run's (the wizard in a fight room, no foe) and the hub's, at the web's settings.
const LABELS: PackedStringArray = ["1p near web", "1p hub web"]
## The frame rate asked (`--max-fps=`; 0: as fast as it draws).
var max_fps: int = 0

var _walker: Walker = null
var _walk_seat: int = -1
var _dt: PackedFloat32Array = PackedFloat32Array()
var _ticks: PackedInt32Array = PackedInt32Array()
var _world: PackedVector2Array = PackedVector2Array()
var _screen: PackedVector2Array = PackedVector2Array()
var _turning: PackedByteArray = PackedByteArray()
var _pace_usec: int = 0
var _pace_ticks: int = 0
## Canvas items `DrawnPlaces.put` put over the frames measured (the last frame's, read at the next).
var _put: int = 0


## Fills its seat's frame: a full walk right, then left, WALK_TICKS ticks each.
class Walker extends FrameSource:
	var ticks: int = 0

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		ticks += 1
		frame.move = Vector2i(InputFrame.MOVE_MAX if (ticks / WALK_TICKS) % 2 == 0 else -InputFrame.MOVE_MAX, 0)

	## True for the ticks round a turn.
	func turning() -> bool:
		var into: int = ticks % WALK_TICKS
		return into < TURN_SKIP or into > WALK_TICKS - 2


func _init() -> void:
	super()
	var args: PackedStringArray = OS.get_cmdline_user_args() + OS.get_cmdline_args()
	fixed_frames = false
	for arg in args:
		if arg.begins_with("--max-fps="):
			max_fps = arg.trim_prefix("--max-fps=").to_int()
		elif arg == "--between=off":
			DrawnPlaces.between = false
		elif arg.begins_with("--jitter-fix="):
			Engine.physics_jitter_fix = arg.trim_prefix("--jitter-fix=").to_float()
	var kept: Array[Dictionary] = []
	for row in rows:
		if LABELS.has(String(row["label"])):
			kept.append(row)
	rows = kept
	scenarios = []
	for index in rows.size():
		scenarios.append(index)
	warm_up = 3.0
	measure = 8.0
	result_word = "FRAME PACING"


func _ready() -> void:
	super()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps
	print("BENCH: pacing max fps %d (vsync off), physics %d ticks a second, %d steps a frame at most, renderer %s, bodies drawn %s, jitter fix %.2f" % [max_fps, Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame, RenderingServer.get_current_rendering_method(), "between ticks" if DrawnPlaces.between else "at their last tick", Engine.physics_jitter_fix])


## No extra timing passes: they would land a long frame every PARTS_EVERY frames.
func _time_parts() -> void:
	pass


func _measuring_started() -> void:
	super()
	_dt.clear()
	_put = 0
	_ticks.clear()
	_world.clear()
	_screen.clear()
	_turning.clear()
	_pace_usec = Time.get_ticks_usec()
	_pace_ticks = _tick.count if _tick != null else 0
	_walker = Walker.new()
	_walk_seat = _bots[0].player if not _bots.is_empty() else 0
	_frames_service = get_tree().root.get_node_or_null("Frames")
	if _frames_service != null:
		_frames_service.call(&"set_source", _walk_seat, _walker)


func _process(delta: float) -> void:
	super(delta)
	if _walker == null or not _counting or _wizards.is_empty() or not is_instance_valid(_wizards[0]):
		return
	var now: int = Time.get_ticks_usec()
	var count: int = _tick.count if _tick != null else 0
	var at: Vector2 = drawn_place(_wizards[0])
	_dt.append(float(now - _pace_usec) / 1000000.0)
	_ticks.append(count - _pace_ticks)
	_world.append(at)
	_screen.append(get_viewport().get_canvas_transform() * at)
	_turning.append(1 if _walker.turning() else 0)
	_put += _tick.actors.view.drawn.moved if _tick != null and _tick.actors != null else 0
	_pace_usec = now
	_pace_ticks = count


## The body's place as drawn this frame: where the actor table's view draws it (`ActorsView.place_of`,
## between its last two ticks), its node's place with no table.
func drawn_place(body: Actor) -> Vector2:
	var table: TickScript.ActorsScript = _tick.actors if _tick != null else null
	return table.view.place_of(body) if table != null and table.view != null else body.global_position


func _report_more(label: String) -> void:
	super(label)
	if _walker != null and _frames_service != null:
		_frames_service.call(&"set_source", _walk_seat, _bots[0] if not _bots.is_empty() else null)
	_walker = null
	var n: int = _dt.size()
	if n < 10:
		print("BENCH: pacing %s: too few frames (%d)" % [label, n])
		return
	var ms := PackedFloat32Array()
	var by_ticks: PackedInt32Array = [0, 0, 0, 0]
	var long20: int = 0
	var long33: int = 0
	for i in n:
		ms.append(_dt[i] * 1000.0)
		by_ticks[mini(_ticks[i], 3)] += 1
		long20 += 1 if _dt[i] * 1000.0 > 20.0 else 0
		long33 += 1 if _dt[i] * 1000.0 > 33.4 else 0
	var mean: float = 0.0
	for v in ms:
		mean += v
	mean /= float(n)
	ms.sort()
	print("BENCH: pacing %s frames: %d, mean %.2f ms (%.1f fps), p50 %.2f, p95 %.2f, p99 %.2f, worst %.2f; longer than 20 ms %.1f%%, than 33 ms %.1f%%" % [label, n, mean, 1000.0 / mean, ms[n / 2], ms[int(float(n - 1) * 0.95)], ms[int(float(n - 1) * 0.99)], ms[n - 1], 100.0 * long20 / n, 100.0 * long33 / n])
	print("BENCH: pacing %s canvas items put: %.2f a frame (DrawnPlaces.put)" % [label, float(_put) / n])
	print("BENCH: pacing %s ticks a frame: 0: %.1f%%, 1: %.1f%%, 2: %.1f%%, 3+: %.1f%%" % [label, 100.0 * by_ticks[0] / n, 100.0 * by_ticks[1] / n, 100.0 * by_ticks[2] / n, 100.0 * by_ticks[3] / n])
	var ticks: int = 0
	var seconds: float = 0.0
	for i in n:
		ticks += _ticks[i]
		seconds += _dt[i]
	print("BENCH: pacing %s game speed: %.1f ticks a second (%.0f%% of %d), %s" % [label, ticks / seconds, 100.0 * ticks / seconds / TickScript.rate, TickScript.rate, "threaded" if _tick != null and _tick.threaded else "one thread"])
	var walk: float = _mean_travel(_world)
	print("BENCH: pacing %s motion world: %s" % [label, _motion(_world, walk)])
	print("BENCH: pacing %s motion screen: %s" % [label, _motion(_screen, walk)])


## The travel a frame over the frames walked (the turns left out): its mean in px a frame and px a
## second, the jitter (the mean change of the travel from one frame to the next, against the travel a
## frame of the walk in the world, `walk`: 0 is perfectly even, 1 is a whole frame's walk gained or
## lost each frame), the share of frames it stood still and the share it jumped (more than 1.5 times the mean).
func _motion(places: PackedVector2Array, walk: float) -> String:
	var travels := PackedFloat32Array()
	var changes: float = 0.0
	var changed: int = 0
	var seconds: float = 0.0
	for i in range(1, places.size()):
		if _turning[i] != 0 or _turning[i - 1] != 0 or _dt[i] <= 0.0:
			continue
		var travel: float = places[i].x - places[i - 1].x
		if not travels.is_empty() and i >= 2 and _turning[i - 2] == 0:
			changes += absf(absf(travel) - absf(travels[travels.size() - 1]))
			changed += 1
		travels.append(travel)
		seconds += _dt[i]
	var m: int = travels.size()
	if m < 5:
		return "too few walked frames (%d)" % m
	var mean: float = 0.0
	for t in travels:
		mean += absf(t)
	var per_second: float = mean / maxf(seconds, 0.0001)
	mean /= float(m)
	var still: int = 0
	var jumped: int = 0
	for t in travels:
		still += 1 if absf(t) < 0.01 else 0
		jumped += 1 if absf(t) > mean * 1.5 else 0
	var jitter: float = changes / float(maxi(changed, 1))
	return "%d frames, %.1f px/s, %.2f px a frame, jitter %.3f px a frame (%.2f of the walk's), stood %.1f%%, jumped %.1f%%" % [m, per_second, mean, jitter, jitter / maxf(walk, 0.0001), 100.0 * still / m, 100.0 * jumped / m]


## The mean travel a frame of `places` over the frames walked.
func _mean_travel(places: PackedVector2Array) -> float:
	var sum: float = 0.0
	var m: int = 0
	for i in range(1, places.size()):
		if _turning[i] == 0 and _turning[i - 1] == 0:
			sum += absf(places[i].x - places[i - 1].x)
			m += 1
	return sum / float(maxi(m, 1))
