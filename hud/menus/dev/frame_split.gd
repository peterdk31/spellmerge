extends RefCounted
## Where each drawn frame's time went on the main thread (the owner, 2026-12-23: a low frame rate on a
## machine nobody else has): the last FRAMES frames, each split into the ticks (its physics steps), the
## scripts (every `_process`), the drawing (the renderer's part on the main thread) and the rest, in
## which the main thread waits: for the display, the browser, or a GPU that is behind.
##
## The performance overlay feeds it (`perf_overlay.gd`) from the engine's own signals, in a frame's
## order: `ticks_begin` (`SceneTree.physics_frame`), `scripts_begin` (`process_frame`), `draw_begin` and
## `draw_end` (`RenderingServer.frame_pre_draw`, `frame_post_draw`), each with a clock's microseconds.
## Pure: no clock and no engine call of its own. It allocates nothing a frame.

## Frames kept (10 s at 120 a second).
const FRAMES: int = 1200
const PARTS: Array[StringName] = [&"frame", &"busy", &"ticks", &"scripts", &"drawing", &"waiting"]
## A frame longer than this many times the window's median, and than HITCH_LEAST ms, is a hitch.
const HITCH_TIMES: float = 2.0
const HITCH_LEAST: float = 25.0
## The longest a frame may be (ms) to end up under each heading of `spread`; longer goes in the last.
const SPREAD_MS: PackedFloat32Array = [9.0, 17.5, 26.0, 34.5, 51.0]
## Frames of at most this many ms are quick enough: 60 a second, and a little.
const QUICK_MS: float = 17.5
## `slow_side` judges the newest this many frames, at least JUDGED_LEAST of them, none longer than PAUSE_MS.
const JUDGED: int = 120
const JUDGED_LEAST: int = 30
const PAUSE_MS: float = 250.0
## The share of a frame from which the simulation's thread is as good as always busy.
const TICK_BUSY: float = 0.8
## What `slow_side` answers.
enum Slow { UNKNOWN, NONE, TICK, GAME, BOTH, GRAPHICS }

## The frames held.
var held: int = 0

var _next: int = 0
var _by_part: Dictionary[StringName, PackedFloat32Array] = {}
## The frame under way: when its work began (-1: not yet), its scripts and its drawing; and when the
## frame before it began (-1: none).
var _began: int = -1
var _scripts_at: int = -1
var _draw_at: int = -1
var _before: int = -1
## The frame just worked, kept until the next begins (its whole length is known only then).
var _ticks_ms: float = 0.0
var _scripts_ms: float = 0.0
var _drawing_ms: float = 0.0
var _worked: bool = false


func _init() -> void:
	for part in PARTS:
		var column := PackedFloat32Array()
		column.resize(FRAMES)
		_by_part[part] = column


func clear() -> void:
	held = 0
	_next = 0
	_began = -1
	_scripts_at = -1
	_draw_at = -1
	_before = -1
	_worked = false


## A physics step begins at `usec` (a frame may run none, or several: the first opens the frame).
func ticks_begin(usec: int) -> void:
	_begin(usec)


## The process scripts begin at `usec`.
func scripts_begin(usec: int) -> void:
	_begin(usec)
	_scripts_at = usec


## The renderer begins the frame's drawing at `usec`.
func draw_begin(usec: int) -> void:
	_draw_at = usec


## The frame's drawing is handed over at `usec`: its work on the main thread is done.
func draw_end(usec: int) -> void:
	if _began < 0 or _scripts_at < _began or _draw_at < _scripts_at:
		# The first frame, begun before this was fed: not whole.
		_began = -1
		return
	_ticks_ms = float(_scripts_at - _began) / 1000.0
	_scripts_ms = float(_draw_at - _scripts_at) / 1000.0
	_drawing_ms = float(usec - _draw_at) / 1000.0
	_worked = true
	_before = _began
	_began = -1


func _begin(usec: int) -> void:
	if _began >= 0:
		return
	_began = usec
	if not _worked:
		return
	_worked = false
	var frame: float = float(usec - _before) / 1000.0
	var busy: float = _ticks_ms + _scripts_ms + _drawing_ms
	_by_part[&"frame"][_next] = frame
	_by_part[&"busy"][_next] = busy
	_by_part[&"ticks"][_next] = _ticks_ms
	_by_part[&"scripts"][_next] = _scripts_ms
	_by_part[&"drawing"][_next] = _drawing_ms
	_by_part[&"waiting"][_next] = maxf(frame - busy, 0.0)
	_next = (_next + 1) % FRAMES
	held = mini(held + 1, FRAMES)


## The held frames' ms of `part`, shortest first.
func sorted(part: StringName) -> PackedFloat32Array:
	var out: PackedFloat32Array = _by_part[part].slice(0, held)
	out.sort()
	return out


## The value `share` of the way through `column` (sorted; 0.5: the median); 0 when it is empty.
static func at_share(column: PackedFloat32Array, share: float) -> float:
	if column.is_empty():
		return 0.0
	return column[clampi(int(share * float(column.size())), 0, column.size() - 1)]


static func mean(column: PackedFloat32Array) -> float:
	var sum: float = 0.0
	for ms in column:
		sum += ms
	return sum / float(maxi(column.size(), 1))


## How many of the held frames took at most each of SPREAD_MS (and more than the one before it), then
## how many took longer.
func spread() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(SPREAD_MS.size() + 1)
	for ms in _by_part[&"frame"].slice(0, held):
		var at: int = 0
		while at < SPREAD_MS.size() and ms > SPREAD_MS[at]:
			at += 1
		out[at] += 1
	return out


## Which side holds the newest frames back; `tick_ms`: the simulation's own time a frame, which a tick on
## its own thread mostly spends beside the main thread's work. A tick busy nearly all the frame is the
## game's. Else work on the main thread that misses the display's next picture is at least half of the
## frame, whatever the display's rate (the frame ends at the first picture after it): the game's own
## (ticks and scripts), the drawing, or only the two together. Less than half: the frame waited, for the
## GPU, the browser or the display.
func slow_side(tick_ms: float = 0.0) -> Slow:
	var of: Vector3 = judged()
	if of.x <= 0.0:
		return Slow.UNKNOWN
	if of.x <= QUICK_MS:
		return Slow.NONE
	if tick_ms >= of.x * TICK_BUSY:
		return Slow.TICK
	var half: float = of.x * 0.5
	if of.y >= half:
		return Slow.GAME
	return Slow.BOTH if of.y + of.z >= half and of.z < half else Slow.GRAPHICS


## The newest JUDGED frames' mean ms: the frame, the game's own work on the main thread (ticks and
## scripts), the drawing there. A pause (a hidden tab, a load) is no frame; ZERO with too few to say.
func judged() -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	var count: int = 0
	for back in mini(held, JUDGED):
		var at: int = posmod(_next - 1 - back, FRAMES)
		var frame: float = _by_part[&"frame"][at]
		if frame > PAUSE_MS:
			continue
		sum += Vector3(frame, _by_part[&"ticks"][at] + _by_part[&"scripts"][at], _by_part[&"drawing"][at])
		count += 1
	return sum / float(count) if count >= JUDGED_LEAST else Vector3.ZERO


## The held frames that stand out as hitches.
func hitches() -> int:
	var frames: PackedFloat32Array = sorted(&"frame")
	var over: float = maxf(at_share(frames, 0.5) * HITCH_TIMES, HITCH_LEAST)
	var count: int = 0
	for ms in frames:
		if ms > over:
			count += 1
	return count
