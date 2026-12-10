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
##   frame has spent less than `BUDGET_USEC` on them, so the pieces far off are drawn over the frames
##   after the start, long before a wizard can walk to them.
##
## With no picture (no camera yet, or a test with none) nothing can be told apart, so every job is
## done at once. A new world (`room_built` of the first room) drops the last world's jobs: their
## pieces are gone. Heard before the parts that hand it jobs (Feel adds it first).
##
## View only: a job draws, it never changes what the simulation reads, and it runs on Feel's own
## frames, never in the tick (AGENTS.md, "One clock": drawing may use its own frames).

const EventsScript := preload("res://core/events/events.gd")

## How far past the picture, as a share of its size each way, a piece is drawn at once.
const READY_MARGIN: float = 0.5
## The time a frame spends on far pieces past the first job (µs).
const BUDGET_USEC: int = 6000

## The bus (Feel's; null in a test that hands jobs itself).
var events: EventsScript = null
## Whether jobs wait for `step` (off: each is done as it is handed over, as before; for tests).
var deferred: bool = true
## How many jobs were done, and how many of those after the frame they were handed over in.
var done: int = 0
var done_later: int = 0

## The jobs waiting, in the order handed over, and each one's piece's box in the world.
var _jobs: Array[Callable] = []
var _boxes: Array[Rect2] = []


func _ready() -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)


## A new world: the last world's jobs go with its pieces.
func _on_room_built(_room_id: StringName, number: int, _layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		drop_all()


## Do `job` for a piece whose box in the world is `box`: at once when nothing waits for a frame
## (`deferred` off), else at the next `step` that reaches it.
func want(box: Rect2, job: Callable) -> void:
	if not deferred:
		_run(job)
		return
	_jobs.append(job)
	_boxes.append(box)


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


## Once a drawn frame, `picture` the world shown (empty: none): the jobs it reaches, then the nearest
## others within the budget (the class doc). How many were done.
func step(picture: Rect2) -> int:
	if _jobs.is_empty():
		return 0
	if not picture.has_area():
		return finish()
	var began: int = Time.get_ticks_usec()
	var ready: Rect2 = picture.grow_individual(picture.size.x * READY_MARGIN, picture.size.y * READY_MARGIN, picture.size.x * READY_MARGIN, picture.size.y * READY_MARGIN)
	var count: int = 0
	var at: int = 0
	while at < _jobs.size():
		if _boxes[at].intersects(ready, true):
			_take(at)
			count += 1
		else:
			at += 1
	var middle: Vector2 = picture.get_center()
	while not _jobs.is_empty() and (count == 0 or Time.get_ticks_usec() - began < BUDGET_USEC):
		_take(_nearest(middle))
		count += 1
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


## Every waiting job dropped (a new world).
func drop_all() -> void:
	_jobs.clear()
	_boxes.clear()


## The waiting job whose piece's box is nearest `point` (the first handed over among equals).
func _nearest(point: Vector2) -> int:
	var best: int = 0
	var best_distance: float = INF
	for at in _boxes.size():
		var box: Rect2 = _boxes[at]
		var distance: float = (point.clamp(box.position, box.end) - point).length_squared()
		if distance < best_distance:
			best_distance = distance
			best = at
	return best


func _take(at: int) -> void:
	var job: Callable = _jobs[at]
	_jobs.remove_at(at)
	_boxes.remove_at(at)
	_run(job)


func _run(job: Callable) -> void:
	if job.is_valid():
		job.call()
	done += 1
