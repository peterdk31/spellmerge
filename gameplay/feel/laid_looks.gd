extends Node
## The slow looks of a laid piece, drawn nearest the picture first (open world OW10, "No hitch",
## docs/milestones/open-world.md): a biome lays all its pieces at a run's start, and drawing each
## one's ground again mirrored (`ground/ground_layout.gd`) and its own mist (`spectacle.gd`) as it is
## heard took most of the start (the owner, 2026-12-10: 4.2 s at 20 to 28 rooms). So a part hands
## that work here as a job, with the piece's box in the world (`want`), and Feel's step (`step`,
## once a drawn frame, after the camera is placed and before anything draws) does it:
##
## - **every job whose piece touches the picture** (grown by `READY_MARGIN` of its size each way),
##   at once, so a piece is drawn before any of it can be shown: nothing pops in (Smooth,
##   docs/STYLE.md: nothing changes its look in one jump);
## - **then the rest, nearest the picture's middle first**, at least one a frame and more while the
##   frame has spent less than `budget_usec` on them (`BUDGET_USEC`; more while a new world settles
##   behind the loading screen, `world_settle.gd`), so the pieces far off are drawn over the frames
##   after the start, long before a wizard can walk to them.
##
## **A job a job hands over waits for the next frame** (the room-load hitches of 2026-12-14): a piece's
## floor drawn in one frame and baked in the next (`ground/ground_layout.gd`), so the two never land in
## one frame (on the web 3 to 7 ms and 2 to 14 ms of the game's thread). `finish` does them all.
##
## A job may say when it is ready (`want`'s `ready`): one that is not (its piece's ground still being
## drawn on a worker thread, `ground/ground_drawings.gd`) waits in the second pass, which then does
## none of it rather than draw it on the game's thread; in the first it waits too while its piece is
## only in the margin round the picture (its drawing comes a few frames later, long before the picture
## can get there: drawing it on the game's thread there cost a crossing's frame 50 ms, the crossing
## task of 2026-12-11), and is done at once all the same when its piece touches the picture itself.
##
## **Looked at ahead** (the crossing task of 2026-12-11): a part names each piece of the world once
## with what prepares its looks (`ahead`: the ground's drawing started on a worker thread), and every
## frame (`look_ahead`) a piece that comes within `AHEAD_REACH` of a wizard (Flow's laying distance,
## `LAY_REACH`, and `AHEAD` more) is prepared, once until it goes out past `AHEAD_REACH` +
## `AHEAD_LEAVE` again. So its looks are mostly ready before the simulation lays it. Only a speed-up:
## a piece laid before (a teleport, a join) is drawn as above, at once where it can be seen. The
## wizards' places are read from the actor table's view, never written; nothing goes back to Flow.
##
## With no picture (no camera yet, or a test with none) nothing can be told apart, so every job is
## done at once. A new world (`room_built` of the first room) drops the last world's jobs and the
## pieces looked at ahead: they are gone. Heard before the parts that hand it jobs (Feel adds it first).
##
## View only: a job draws, it never changes what the simulation reads, and it runs on Feel's own
## frames, never in the tick (AGENTS.md, "One clock": drawing may use its own frames).

const EventsScript := preload("res://core/events/events.gd")
const RectBuckets := preload("res://core/base/rect_buckets.gd")

## How far past the picture, as a share of its size each way, a piece is drawn at once.
const READY_MARGIN: float = 0.5
## The time a frame spends on far pieces past the first job (µs).
const BUDGET_USEC: int = 6000
## Flow's laying distance on its longer side (`PieceLaying.LAY_DISTANCE`, world px; Feel names no other area, so it is
## written here and tests/gameplay/feel/test_laid_looks.gd holds the two the same), how much farther a
## piece's looks are prepared (about a second of a wizard's dash), and how much farther still it goes
## before it may be prepared again.
const LAY_REACH: float = 1344.0
const AHEAD: float = 1024.0
const AHEAD_REACH: float = LAY_REACH + AHEAD
const AHEAD_LEAVE: float = 512.0
## How far (px) a wizard goes before the pieces ahead are looked over again.
const AHEAD_STEP: float = 32.0

## The bus (Feel's; null in a test that hands jobs itself).
var events: EventsScript = null
## Whether jobs wait for `step` (off: each is done as it is handed over, as before; for tests).
var deferred: bool = true
## True while the picture is drawn dark (a far move's fade, Feel's `ViewFades.hides`): a job in it that
## is not ready waits for its worker too, as one in the margin does, rather than be drawn on the game's
## thread; nothing of it is seen meanwhile (Feel's, set before each `step`).
var hidden: bool = false
## True while a new world settles behind the loading screen (`WorldSettle`): nothing of the picture is seen, so
## its jobs too wait for their workers and keep to the frame's budget, and the loading screen goes on moving.
var paced: bool = false
## The time a frame spends on far pieces past the first job (µs): BUDGET_USEC, more while a new
## world settles behind the loading screen (`world_settle.gd`, Feel's).
var budget_usec: int = BUDGET_USEC
## How many jobs were done, and how many of those after the frame they were handed over in.
var done: int = 0
var done_later: int = 0
## How many pieces' looks were prepared ahead (`look_ahead`).
var prepared: int = 0

## The jobs waiting, in the order handed over, and each one's piece's box in the world.
var _jobs: Array[Callable] = []
var _boxes: Array[Rect2] = []
## Each job's readiness (an empty Callable: always ready), by the same index.
var _ready_of: Array[Callable] = []
## By the same index: 1 for a job handed over during this frame's `step` (by a job it did), which waits
## for the next.
var _held: PackedByteArray = PackedByteArray()
## True while `step` does its jobs.
var _stepping: bool = false
## The pieces looked at ahead, by their number (`ahead`): an index into the arrays below.
var _ahead_at: Dictionary = {}
var _ahead_boxes: Array[Rect2] = []
var _ahead_prepare: Array[Callable] = []
## By the same index: 1 once prepared, until it goes out of reach again.
var _ahead_done: PackedByteArray = PackedByteArray()
## `look_ahead`'s pieces to prepare this frame (distance squared, index), and their order (`_closer`),
## kept so a frame allocates nothing.
var _starting: Array[Vector2] = []
## The pieces prepared (`_ahead_done` 1), by index: a frame checks only these for going out of reach,
## and for coming in only the pieces whose box grown by AHEAD_REACH meets a wizard's square of the
## world (`_ahead_buckets`, worked out again when a piece is named), never every piece of the world
## (the performance pass of 2026-12-13).
var _done_list: PackedInt32Array = PackedInt32Array()
var _ahead_buckets: RectBuckets = RectBuckets.new()
var _buckets_for: int = -1
var _found: PackedInt32Array = PackedInt32Array()
## The wizards' places as `look_ahead` last read them (`distance_squared`), and how many.
var _points: PackedVector2Array = PackedVector2Array()
## The wizards' places as the pieces ahead were last looked over, and for how many pieces (-1: never).
var _looked_from: PackedVector2Array = PackedVector2Array()
var _looked_over: int = -1
var _point_count: int = 0
var _nearer: Callable = _closer


func _ready() -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)


## A new world: the last world's jobs go with its pieces.
func _on_room_built(_room_id: StringName, number: int, _layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		drop_all()


## Do `job` for a piece whose box in the world is `box`: at once when nothing waits for a frame
## (`deferred` off), else at the next `step` that reaches it. `ready` (if given) says whether it may be
## done in the second pass (the class doc).
func want(box: Rect2, job: Callable, ready: Callable = Callable()) -> void:
	if not deferred:
		_run(job)
		return
	_jobs.append(job)
	_boxes.append(box)
	_ready_of.append(ready)
	_held.append(1 if _stepping else 0)


## Piece `number` of this world, whose box in the world is `box`, has its looks prepared by `prepare`
## when it comes near a wizard (`look_ahead`). A piece named again keeps its first naming (a piece
## laid again is the same piece).
func ahead(number: int, box: Rect2, prepare: Callable) -> void:
	if _ahead_at.has(number):
		return
	_ahead_at[number] = _ahead_boxes.size()
	_ahead_boxes.append(box)
	_ahead_prepare.append(prepare)
	_ahead_done.append(0)


## How many pieces are looked at ahead.
func ahead_count() -> int:
	return _ahead_boxes.size()


## Once a drawn frame, before `step`: every piece within AHEAD_REACH of the first `count` of `points`
## (the wizards' places) not yet prepared is prepared, and one gone past AHEAD_REACH + AHEAD_LEAVE of
## them all may be again. How many were prepared. Those of one frame are prepared nearest first (a
## preparing is queued for a few workers: at a world's start, the piece a picture reaches next is not
## left behind the far ones, the crossing task of 2026-12-11). Looked over again once a wizard has gone
## AHEAD_STEP or a piece is named, never while they stand.
func look_ahead(points: PackedVector2Array, count: int) -> int:
	_starting.clear()
	var wizards: int = mini(count, points.size())
	# Copied, never shared: the caller writes its points again every frame.
	if _points.size() < wizards:
		_points.resize(wizards)
	for k in wizards:
		_points[k] = points[k]
	_point_count = wizards
	if _looked_over == _ahead_boxes.size() and _stand(points, wizards):
		return 0
	_looked_over = _ahead_boxes.size()
	_looked_from.resize(wizards)
	for k in wizards:
		_looked_from[k] = points[k]
	# The pieces prepared that went out past AHEAD_REACH + AHEAD_LEAVE of every wizard may be again.
	var leave: float = (AHEAD_REACH + AHEAD_LEAVE) * (AHEAD_REACH + AHEAD_LEAVE)
	var kept: int = 0
	for at in _done_list.size():
		var piece: int = _done_list[at]
		var box: Rect2 = _ahead_boxes[piece]
		var gone: bool = true
		for k in wizards:
			var point: Vector2 = points[k]
			if (point.clamp(box.position, box.end) - point).length_squared() <= leave:
				gone = false
				break
		if gone:
			_ahead_done[piece] = 0
		else:
			_done_list[kept] = piece
			kept += 1
	_done_list.resize(kept)
	# The pieces not prepared within AHEAD_REACH of a wizard: those whose box grown by it holds the
	# wizard's square of the world.
	if _buckets_for != _ahead_boxes.size():
		_buckets_for = _ahead_boxes.size()
		var grown: Array[Rect2] = []
		grown.resize(_ahead_boxes.size())
		for at in _ahead_boxes.size():
			grown[at] = _ahead_boxes[at].grow(AHEAD_REACH)
		_ahead_buckets.build(grown)
	for k in wizards:
		var found: int = _ahead_buckets.find(Rect2(points[k], Vector2.ZERO), _found)
		for n in found:
			var at: int = _found[n]
			if _ahead_done[at] != 0:
				continue
			var nearest: float = _nearest_of(_ahead_boxes[at], points, wizards)
			if nearest <= AHEAD_REACH * AHEAD_REACH:
				_ahead_done[at] = 1
				_done_list.append(at)
				_starting.append(Vector2(nearest, float(at)))
	if _starting.size() > 1:
		_starting.sort_custom(_nearer)
	for each: Vector2 in _starting:
		var prepare: Callable = _ahead_prepare[int(each.y)]
		if prepare.is_valid():
			prepare.call()
	prepared += _starting.size()
	return _starting.size()


## Whether the first `wizards` of `points` are where the pieces ahead were last looked over from, within AHEAD_STEP.
func _stand(points: PackedVector2Array, wizards: int) -> bool:
	if _looked_from.size() != wizards:
		return false
	for k in wizards:
		if points[k].distance_squared_to(_looked_from[k]) > AHEAD_STEP * AHEAD_STEP:
			return false
	return true


## The distance squared from `box` to the nearest wizard as `look_ahead` last read them (INF: none
## yet). A part ranks its own work by it (`GroundLayout._rank_of`).
func distance_squared(box: Rect2) -> float:
	return _nearest_of(box, _points, _point_count)


## The distance squared from `box` to the nearest of the first `count` of `points` (INF: none).
static func _nearest_of(box: Rect2, points: PackedVector2Array, count: int) -> float:
	var nearest: float = INF
	for k in count:
		var point: Vector2 = points[k]
		nearest = minf(nearest, (point.clamp(box.position, box.end) - point).length_squared())
	return nearest


## True when `a` (distance squared, index: `_starting`) is nearer than `b`, or as near and named first.
static func _closer(a: Vector2, b: Vector2) -> bool:
	return a.x < b.x or (a.x == b.x and a.y < b.y)


## How many jobs wait.
func waiting() -> int:
	return _jobs.size()


## How many jobs wait for pieces `box` touches (a test's and the screenshots' check).
func waiting_in(box: Rect2) -> int:
	var count: int = 0
	for each: Rect2 in _boxes:
		if each.intersects(box, true):
			count += 1
	return count


## How many waiting jobs may be done now (ready: not waiting for a worker's drawing or a load).
func ready_waiting() -> int:
	var count: int = 0
	for at in _jobs.size():
		if _is_ready(at):
			count += 1
	return count


## The picture `picture` grown by READY_MARGIN each way: a job whose piece touches it is done at once.
static func ready_box(picture: Rect2) -> Rect2:
	return picture.grow_individual(picture.size.x * READY_MARGIN, picture.size.y * READY_MARGIN, picture.size.x * READY_MARGIN, picture.size.y * READY_MARGIN)


## True when a job waits for a piece `picture` (the world shown) touches.
func waiting_shown(picture: Rect2) -> bool:
	for each: Rect2 in _boxes:
		if each.intersects(picture, true):
			return true
	return false


## Once a drawn frame, `picture` the world shown (empty: none): the jobs it reaches, then the nearest
## others within the budget (the class doc). How many were done.
func step(picture: Rect2) -> int:
	if _jobs.is_empty():
		return 0
	if not picture.has_area():
		return finish()
	var began: int = Time.get_ticks_usec()
	_held.fill(0)
	_stepping = true
	var ready: Rect2 = ready_box(picture)
	var count: int = 0
	var at: int = 0
	while at < _jobs.size():
		if paced and count > 0 and Time.get_ticks_usec() - began >= budget_usec:
			break
		if _held[at] == 0 and _boxes[at].intersects(ready, true) and ((not hidden and not paced and _boxes[at].intersects(picture, true)) or _is_ready(at)):
			_take(at)
			count += 1
		else:
			at += 1
	var middle: Vector2 = picture.get_center()
	while not _jobs.is_empty() and (count == 0 or Time.get_ticks_usec() - began < budget_usec):
		var next: int = _nearest(middle)
		if next < 0:
			break
		_take(next)
		count += 1
	_stepping = false
	done_later += count
	return count


## Every job done now (a test's, a screenshot's, or a frame with no picture). How many.
func finish() -> int:
	var count: int = 0
	while not _jobs.is_empty():
		_take(0)
		count += 1
	done_later += count
	return count


## Every waiting job and every piece looked at ahead dropped (a new world).
func drop_all() -> void:
	_jobs.clear()
	_boxes.clear()
	_ready_of.clear()
	_held.resize(0)
	_ahead_at.clear()
	_ahead_boxes.clear()
	_ahead_prepare.clear()
	_ahead_done.resize(0)
	_done_list.resize(0)
	_buckets_for = -1
	_looked_over = -1
	_starting.clear()
	_point_count = 0


## The ready waiting job whose piece's box is nearest `point` (the first handed over among equals; none
## handed over in this step); -1 when none is ready.
func _nearest(point: Vector2) -> int:
	var best: int = -1
	var best_distance: float = INF
	for at in _boxes.size():
		var box: Rect2 = _boxes[at]
		var distance: float = (point.clamp(box.position, box.end) - point).length_squared()
		if distance < best_distance and _held[at] == 0 and _is_ready(at):
			best_distance = distance
			best = at
	return best


## True when job `at` may be done in the second pass.
func _is_ready(at: int) -> bool:
	var ready: Callable = _ready_of[at]
	return not ready.is_valid() or bool(ready.call())


func _take(at: int) -> void:
	var job: Callable = _jobs[at]
	_jobs.remove_at(at)
	_boxes.remove_at(at)
	_ready_of.remove_at(at)
	_held.remove_at(at)
	_run(job)


func _run(job: Callable) -> void:
	if job.is_valid():
		job.call()
	done += 1
