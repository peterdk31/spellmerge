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
## With no view box (a headless test, a frame before the first camera) or no grid, every place is
## near. View only: it reads the grid's rectangles and the views' boxes and changes nothing. Nothing
## is made a frame.

const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")

## How far past a view's box a place is still near, in world pixels (the near bodies').
const MARGIN: float = NearBodiesScript.MARGIN
## A far place is read once in this many frames.
const EVERY: int = 4

## By place: 1 near (read every frame), 0 far. Read only (`is_near`, `due`).
var near: PackedByteArray = PackedByteArray()
## Counts up whenever a place comes near or goes far (a look that draws only near places draws
## again on a change).
var changes: int = 0
## Which far places' turn it is this frame (place % EVERY).
var turn: int = 0
var _grown: Array[Rect2] = []


func _init() -> void:
	_grown.resize(ViewBoxesScript.MOST)


## Once a frame: the places of `grid` (null: none) near `seen` (null or empty: every place), and the
## next far places' turn.
func gather(grid: RoomGrid, seen: ViewBoxesScript) -> void:
	turn = (turn + 1) % EVERY
	var places: int = grid.places() if grid != null else 0
	if near.size() != places:
		near.resize(places)
		near.fill(0)
		changes += 1
	var boxes: int = 0
	if seen != null:
		for k in seen.count:
			if seen.boxes[k].has_area():
				_grown[boxes] = seen.boxes[k].grow(MARGIN)
				boxes += 1
	for place in places:
		var now: int = 1
		if boxes > 0:
			now = 0
			var rect: Rect2 = grid.place_rect(place)
			for k in boxes:
				if _grown[k].intersects(rect):
					now = 1
					break
		if near[place] != now:
			near[place] = now
			changes += 1


## Whether place `place` is near (one it does not know, before the first gather: near).
func is_near(place: int) -> bool:
	return place < 0 or place >= near.size() or near[place] != 0


## Whether a look reads place `place` this frame: near, or a far place on its turn.
func due(place: int) -> bool:
	return is_near(place) or place % EVERY == turn
