extends RefCounted
## The places (a world's rooms and bridges, `RoomGrid.place_rect`) near what this machine shows,
## worked out once a frame, and which far places' turn it is (the owner, 2026-12-13: "Yes, throttle
## them"). A run's world of many biomes is ~120 places and ~240 bridge mouths, and the per-place looks
## (the mouths' shimmer and seals, `mouth_looks.gd`; their signs, `mouth_symbols.gd`; what the rooms
## out of view switch off, `unseen_rooms.gd`) read every one of them a frame.
##
## A place is **near** while its rectangle meets a view's box (`ViewBoxes`) grown by MARGIN (the
## near bodies' own, `near_bodies.gd`: far past what any look reaches beyond a view). A look reads a
## near place every frame, exactly as before. A **far** place is read only on its turn, once in EVERY
## frames, round-robin by place number (`due`); what changes there meanwhile may still be animating
## when it comes into view (the cost the owner accepted). A place that comes near is near, so it is
## read that very frame: its look starts from what it last drew toward what it wants now, stepping
## as any change does (docs/STYLE.md, "Smooth"), never jumping. MARGIN is past a frame's move of any
## camera, so a place far last frame is still out of every view when it is read again.
##
## **The far places' round** (the performance pass of 2026-12-13: "Far away rooms should not impact
## performance"): `far_list` lists FAR_A_FRAME far places a frame, round-robin from where the last
## frame's stopped, so a look reading far places by it (the mouths and their signs) reads as many a
## frame whatever the world's size: a far place is read once in about (far places / FAR_A_FRAME)
## frames instead of EVERY. The dark keeps its turn (`due`: its far pace is a stage a turn).
##
## With no view box (a headless test, a frame before the first camera) or no grid, every place is
## near. View only: it reads the grid's rectangles and the views' boxes and changes nothing. Nothing
## is made a frame.

const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const RectBuckets := preload("res://core/base/rect_buckets.gd")

## How far past a view's box a place is still near, in world pixels (the near bodies').
const MARGIN: float = NearBodiesScript.MARGIN
## A far place is read once in this many frames.
const EVERY: int = 4
## How many far places a frame's round lists (`far_list`): a look that reads far places by the round
## reads this many a frame whatever the world's size (the performance pass of 2026-12-13).
const FAR_A_FRAME: int = 12

## By place: 1 near (read every frame), 0 far. Read only (`is_near`, `due`).
var near: PackedByteArray = PackedByteArray()
## The near places, lowest first: the first `near_count` of it (a look that walks the near places
## alone walks these, never every place). Read only.
var near_list: PackedInt32Array = PackedInt32Array()
var near_count: int = 0
## The places that went far in the last gather: the first `left_count` of it (a look that switches a
## far place off walks these and the near ones, never every place). Read only.
var left_list: PackedInt32Array = PackedInt32Array()
var left_count: int = 0
## This frame's round of far places (`FAR_A_FRAME` at most, round-robin by place number from where
## the last round stopped): the first `far_count` of it. A look that reads the far places by the round
## reads every far place once in about (far places / FAR_A_FRAME) frames, never every place. Read only.
var far_list: PackedInt32Array = PackedInt32Array()
var far_count: int = 0
var _far_cursor: int = 0
## Counts up whenever a place comes near or goes far (a look that draws only near places draws
## again on a change).
var changes: int = 0
## Which far places' turn it is this frame (place % EVERY).
var turn: int = 0
## Counts the gathers (a look that follows `left_list` knows it missed none: one more than it saw).
var gathers: int = 0
var _grown: Array[Rect2] = []
## The places' rectangles by square of the world (`RectBuckets`), for the grid and its places as they
## were laid (`RoomGrid.places_laid`): a gather asks the places a view's box may meet, never every one.
var _buckets: RectBuckets = RectBuckets.new()
var _bucket_grid: RoomGrid = null
var _bucket_laid: int = -1
## Scratch of a gather: the places a box may meet, the places near now, and which are listed.
var _found: PackedInt32Array = PackedInt32Array()
var _now: PackedInt32Array = PackedInt32Array()
var _listed: PackedByteArray = PackedByteArray()


func _init() -> void:
	_grown.resize(ViewBoxesScript.MOST)


## Once a frame: the places of `grid` (null: none) near `seen` (null or empty: every place), and the
## next far places' turn. With a view box it walks the places near it and those near before, never
## every place of the world.
func gather(grid: RoomGrid, seen: ViewBoxesScript) -> void:
	turn = (turn + 1) % EVERY
	gathers += 1
	left_count = 0
	far_count = 0
	var places: int = grid.places() if grid != null else 0
	if near.size() != places:
		near.resize(places)
		near.fill(0)
		near_list.resize(places)
		left_list.resize(places)
		_now.resize(places)
		_listed.resize(places)
		_listed.fill(0)
		near_count = 0
		changes += 1
		# The places near before are not listed as gone far: a follower of `left_list` misses a gather,
		# so it walks every place once (`gathers`).
		gathers += 1
	var boxes: int = 0
	if seen != null:
		for k in seen.count:
			if seen.boxes[k].has_area():
				_grown[boxes] = seen.boxes[k].grow(MARGIN)
				boxes += 1
	if boxes == 0:
		_all_near(places)
		return
	if places == 0:
		return
	var laid: int = grid.places_laid
	if grid != _bucket_grid or laid != _bucket_laid:
		_lay_buckets(grid, places, laid)
	var count: int = 0
	for k in boxes:
		var found: int = _buckets.find(_grown[k], _found)
		for n in found:
			var place: int = _found[n]
			if _listed[place] == 0 and _grown[k].intersects(grid.place_rect(place)):
				_listed[place] = 1
				_now[count] = place
				count += 1
	# The places near before and far now go far; the rest of the world was far and stays so.
	for at in near_count:
		var place: int = near_list[at]
		if place < places and _listed[place] == 0 and near[place] != 0:
			near[place] = 0
			changes += 1
			left_list[left_count] = place
			left_count += 1
	RectBuckets.sort_first(_now, count)
	for at in count:
		var place: int = _now[at]
		_listed[place] = 0
		near_list[at] = place
		if near[place] == 0:
			near[place] = 1
			changes += 1
	near_count = count
	_far_round(places)


## The next FAR_A_FRAME far places from the cursor into `far_list` (it looks at no more than those and
## the near ones it passes, never every place).
func _far_round(places: int) -> void:
	if far_list.size() < FAR_A_FRAME:
		far_list.resize(FAR_A_FRAME)
	var looked: int = 0
	while far_count < FAR_A_FRAME and looked < places:
		var place: int = (_far_cursor + looked) % places
		looked += 1
		if near[place] == 0:
			far_list[far_count] = place
			far_count += 1
	_far_cursor = (_far_cursor + looked) % maxi(places, 1)


## Whether place `place` is in this frame's round of far places (`far_list`; for tests).
func far_listed(place: int) -> bool:
	for at in far_count:
		if far_list[at] == place:
			return true
	return false


## Every place near (no view box: a headless test, a frame before the first camera).
func _all_near(places: int) -> void:
	for place in places:
		if near[place] == 0:
			near[place] = 1
			changes += 1
		near_list[place] = place
	near_count = places


## The places' squares worked out again from `grid`'s rectangles (its `places` places, as laid when
## its count of layings was `laid`).
func _lay_buckets(grid: RoomGrid, places: int, laid: int) -> void:
	_bucket_grid = grid
	_bucket_laid = laid
	var rects: Array[Rect2] = []
	rects.resize(places)
	for place in places:
		rects[place] = grid.place_rect(place)
	_buckets.build(rects)


## Whether place `place` is near (one it does not know, before the first gather: near).
func is_near(place: int) -> bool:
	return place < 0 or place >= near.size() or near[place] != 0


## Whether a look reads place `place` this frame: near, or a far place on its turn.
func due(place: int) -> bool:
	return is_near(place) or place % EVERY == turn
