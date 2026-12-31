extends CanvasLayer
## The signs of a chamber run's doors (docs/milestones/chamber-runs.md, CH3): for each lit door, on
## every view, a dark board with the icon of the room behind it (`kind_icon.gd`; the owner, 2026-12-29:
## "No words. The icons have to do it alone."), in its corner two crossed staffs where a fight comes first and
## the icon does not show it, a lamp under it for each wizard at
## the door in its hat colour, and the vote's count running round its edge. It hangs in its door's
## doorway where the view shows that whole and clear; where it does not (a door at the picture's edge,
## under a corner panel, or out of the view of a party spread out) it stands at the nearest place that
## is, with a tip pointing at its door: beside the floor its voters stand on, never over it. No sign
## lies over a wizard: one walking under it moves it aside. So every open door can be read, and which is winning, from
## wherever a player stands.
##
## **Which door leads** is told by shape as well as light: its board stands larger with a bright line round it,
## the count fills its rim from the middle of its top, and the other doors' icons go darker. A
## count held by a revive turns to the fire's shades and breaks into dashes.
##
## **Smooth** (docs/STYLE.md): what a sign looks like is its door's look (`chamber_door_looks.gd` runs
## every change over frames); a board rises from its foot as its door lights, and folds back down as its
## view darkens for the move. It is moved out of its doorway by an offset that eases (EASE), so it
## follows the picture at once and never jumps. As the screen splits, a new view's sign starts where the
## door's nearest one stands; as it merges, the sign of the view that went folds down where it is.
##
## A canvas layer of its own (LAYER), over the world and a view's fade and under the held map, the HUD
## and its menus, in layout pixels (core/display/picture_grid.gd): the same size whatever a view's
## zoom, and crisp. View only: it reads the doors as drawn, this machine's views and the HUD's
## panels (`SeatPanels`), and nothing in the game reads it.

const DoorLooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const FrameScript := preload("res://gameplay/feel/chamber_door_frame.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const KindIconScript := preload("res://gameplay/feel/kind_icon.gd")

## Over the views' fades (6), under the held Y map (9).
const LAYER: int = 8
## The board's edge round the icon, in layout pixels, and its rim (the count's track).
const PAD: float = 4.0
const RIM: float = 2.0
## How much further the leading door's rim reaches out.
const LEAD: float = 2.0
## The board's side.
const BOARD: float = KindIconScript.SIDE + PAD * 2.0
## How far the fight mark stands in from the board's upper left corner, inside its rim, so the count and the tip
## go round it.
const MARK_IN: float = 1.0
## A lamp's side, the step from a seat's lamp to the next, and how far under the board they hang.
const LAMP: float = 5.0
const LAMP_STEP: float = 8.0
const LAMP_DROP: float = 8.0
## The tip's length and half its width, how far from its doorway a sign begins to grow one, and over how
## much further it is whole.
const TIP: float = 9.0
const TIP_HALF: float = 7.0
const TIP_FROM: float = 20.0
const TIP_OVER: float = 12.0
## A sign moved this far out of its doorway stands aside, clear of the doors' voting floors too, until it
## would lie within the other of it again.
const ASIDE_FROM: float = 6.0
const ASIDE_UNTIL: float = 2.0
## How much nearer another place must be before a sign standing aside leaves one that is still clear.
const STAY: float = 32.0
## How many frames a sign standing aside, its place still clear, goes between looks for a nearer one.
const SEARCH_EVERY: int = 8
## A wizard's body round its place, in world pixels.
const WIZARD: Rect2 = Rect2(-14.0, -38.0, 28.0, 48.0)
## The room a sign needs round its middle: the board, its rim and the lamps; and how far its middle lies
## under the board's (the lamps' half). With a tip, its length more all round.
const HALF: Vector2 = Vector2(BOARD * 0.5 + RIM + LEAD + 2.0, BOARD * 0.5 + RIM + LEAD + 5.0)
const UNDER: float = 3.0
## What a sign's icon is dimmed by while another door leads.
const DIMMED: Color = Color(0.6, 0.6, 0.66)
## What a way out that ends on something else costs more (over any way on the screen).
const BLOCKED: float = 10000.0
## How fast a sign goes over to its place (the share of the way left a second).
const EASE: float = 10.0
## The most it goes so, in layout pixels a second.
const SPEED: float = 720.0
## How long the sign of a view that went takes to fold down, in seconds.
const FOLD_SECONDS: float = 0.25
## A held count's dash and the gap that opens after it.
const DASH: float = 7.0
const DASH_GAP: float = 3.0
## The ways round the rim from its upper left, by side.
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]

## The doors as drawn (Feel's `chamber_door_looks.gd`).
var looks: DoorLooksScript = null

## By sign (`_key`): where it is drawn (its board's middle), where its doorway's middle is, and how far
## up its board stands (0 to 1). Kept over frames for the easing.
var _at: Dictionary[int, Vector2] = {}
var _doorway: Dictionary[int, Vector2] = {}
var _up: Dictionary[int, float] = {}
## The signs that stand aside (ASIDE_FROM): the way out of its doorway each was last sent.
var _aside: Dictionary[int, Vector2] = {}
## The signs of this frame and of the last, the first `_count` and `_last_count` of each (the rest is room
## kept, so no frame allocates); a view's that went come last.
var _shown: PackedInt32Array = PackedInt32Array()
var _count: int = 0
var _last: PackedInt32Array = PackedInt32Array()
var _last_count: int = 0
## What this view's next sign keeps clear of: the first `_taken_count` (the rest have no area).
var _taken: Array[Rect2] = []
var _taken_count: int = 0
var _kept: int = 0
## The frames stepped (SEARCH_EVERY).
var _frame: int = 0
## How many of this frame's signs stand (`_shown`'s first; the rest fold down behind them).
var _standing: int = 0
## Scratch: a tip's corners.
var _tip: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _board: PackedColorArray = Palette.shades_of(&"stone")
var _canvas: Node2D = Node2D.new()


func _init() -> void:
	layer = LAYER
	_canvas.name = "Signs"
	_canvas.draw.connect(_draw_signs)
	add_child(_canvas)


func _ready() -> void:
	PictureGrid.keep_fitted(self)


## A drawn frame, `delta` real seconds on: every lit door's sign put on each of `views` (layout
## pixels), clear of `panels` (the HUD's, in the picture's; null: none).
## `darkness`: how dark each seat's view is (a move's fade).
func step(delta: float, views: ScreenViewsScript, panels: SeatPanels, darkness: PackedFloat32Array) -> void:
	var kept: PackedInt32Array = _last
	_last = _shown
	_last_count = _count
	_shown = kept
	_count = 0
	_frame += 1
	if looks != null and looks.doors() > 0:
		for view in views.count:
			_place_view(view, delta, views, panels, _light_of(views.seats[view], views.count == 1, darkness))
	_standing = _count
	for n in _last_count:
		if not _is_shown(_last[n]):
			_leave(_last[n], delta, views)
	if _last_count > 0 or _count > 0:
		_canvas.queue_redraw()


## How many signs are drawn, whether view `view_id` draws door `door`'s, and where that one stands and
## its box (layout pixels; for tests).
func signs() -> int:
	return _count


func has_sign(door: int, view_id: int = 0) -> bool:
	return _is_shown(_key(door, view_id))


func place_of(door: int, view_id: int = 0) -> Vector2:
	return _at.get(_key(door, view_id), Vector2.INF)


func up_of(door: int, view_id: int = 0) -> float:
	return _up.get(_key(door, view_id), 0.0)


static func _key(door: int, view_id: int) -> int:
	return (door << 4) | (view_id & 15)


func _is_shown(key: int) -> bool:
	var n: int = _shown.find(key)
	return n >= 0 and n < _count


func _show(key: int) -> void:
	if _count < _shown.size():
		_shown[_count] = key
	else:
		_shown.append(key)
	_count += 1


func _take(box: Rect2) -> void:
	if _taken_count < _taken.size():
		_taken[_taken_count] = box
	else:
		_taken.append(box)
	_taken_count += 1


## Sign `key`, drawn last frame and not placed this one: folded down where it stands when only its view
## went (the screen merged or split anew), else gone with its door.
func _leave(key: int, delta: float, views: ScreenViewsScript) -> void:
	var door: DoorLooksScript.Door = looks.find_door(key >> 4) if looks != null else null
	var up: float = _up[key] - delta / FOLD_SECONDS
	if door == null or door.light <= 0.0 or up <= 0.0 or looks.is_unseen(door) or views.view_of_id(key & 15) >= 0:
		_at.erase(key)
		_doorway.erase(key)
		_up.erase(key)
		_aside.erase(key)
		return
	_up[key] = up
	_show(key)


## The way out of its doorway at which a sign of `door` new to its view starts: the shortest of those the
## last frame drew, or `wanted` with none.
func _start_of(door: int, wanted: Vector2) -> Vector2:
	var out: Vector2 = wanted
	var least: float = INF
	for n in _last_count:
		var key: int = _last[n]
		if key >> 4 != door:
			continue
		var way: Vector2 = _at[key] - _doorway[key]
		if way.length() < least:
			least = way.length()
			out = way
	return out


## How light the view holding `seats` is (the one picture: as its darkest).
func _light_of(seats: int, single: bool, darkness: PackedFloat32Array) -> float:
	var dark: float = 0.0
	for seat in darkness.size():
		if single or seats & (1 << seat) != 0:
			dark = maxf(dark, darkness[seat])
	return clampf(1.0 - dark, 0.0, 1.0)


func _place_view(view: int, delta: float, views: ScreenViewsScript, panels: SeatPanels, light: float) -> void:
	_taken.fill(Rect2())
	_taken_count = 0
	if panels != null:
		for box: Rect2 in panels.boxes:
			if box.has_area():
				_take(transform.affine_inverse() * box)
	for seat in SeatPanels.SEATS:
		var wizard: Vector2 = looks.wizard_of(seat)
		if wizard.is_finite():
			_take(views.to_screen[view] * Rect2(wizard + WIZARD.position, WIZARD.size))
	for door: DoorLooksScript.Door in looks.all():
		if door.light <= 0.0 or looks.is_unseen(door):
			continue
		var key: int = _key(door.number, views.ids[view])
		var doorway: Vector2 = views.to_screen[view] * FrameScript.doorway_of(door.area, door.way)
		var place: Vector2 = _place_of(views, view, doorway, key)
		var half: Vector2 = _half_of(place.distance_to(doorway))
		_take(Rect2(place + Vector2(0.0, UNDER) - half, half * 2.0))
		# The way out of the doorway eases, not the place: the sign follows the picture at once.
		var out: Vector2 = place - doorway
		var known: bool = _at.has(key)
		var was: Vector2 = _at[key] - _doorway[key] if known else _start_of(door.number, out)
		out = was + ((out - was) * minf(1.0, delta * EASE)).limit_length(SPEED * delta)
		_at[key] = doorway + out
		_doorway[key] = doorway
		# One that was folding down as its view went stands up again from there.
		_up[key] = minf(minf(door.light, light), _up[key] + delta / FOLD_SECONDS if known else 1.0)
		_show(key)


## Where sign `key` belongs: in its doorway, or aside, clear of the lit doors' voting floors as well. One
## standing aside keeps its place while that is clear and no other is much nearer (STAY), so it never swaps
## sides back and forth; it looks for another only every SEARCH_EVERY frames, the signs in turn.
func _place_of(views: ScreenViewsScript, view: int, doorway: Vector2, key: int) -> Vector2:
	var had: Vector2 = doorway + _aside.get(key, Vector2.ZERO)
	var stays: bool = false
	if _aside.has(key):
		_take_floors(views, view)
		var half: Vector2 = _half_of(_aside[key].length())
		stays = _inside(views, view, had, half).distance_to(had) < 0.5 and _is_clear(had, half, _taken)
		_drop_floors()
		if stays and (_frame + _count) % SEARCH_EVERY != 0:
			return had
	var place: Vector2 = clear_place(views, view, doorway, _taken)
	if place.distance_to(doorway) <= (ASIDE_UNTIL if _aside.has(key) else ASIDE_FROM):
		_aside.erase(key)
		return place
	_take_floors(views, view)
	place = clear_place(views, view, doorway, _taken)
	_drop_floors()
	if stays and _aside[key].length() < place.distance_to(doorway) + STAY:
		return had
	_aside[key] = place - doorway
	return place


## The lit doors' voting floors in what the next sign keeps clear of, and out of it again.
func _take_floors(views: ScreenViewsScript, view: int) -> void:
	_kept = _taken_count
	for door: DoorLooksScript.Door in looks.all():
		if door.light > 0.0:
			_take(views.to_screen[view] * door.area)


func _drop_floors() -> void:
	while _taken_count > _kept:
		_taken_count -= 1
		_taken[_taken_count] = Rect2()


## How grown the tip is of a sign `far` from its doorway (0 to 1).
static func tip_of(far: float) -> float:
	return clampf((far - TIP_FROM) / TIP_OVER, 0.0, 1.0)


## The room a sign `far` from its doorway needs round its middle: its own, and its tip's.
static func _half_of(far: float) -> Vector2:
	return HALF + Vector2.ONE * TIP * tip_of(far)


## The place nearest `wanted` where a whole sign, and the tip it has there, lies in view `view`'s cell and
## clear of `taken`.
static func clear_place(views: ScreenViewsScript, view: int, wanted: Vector2, taken: Array[Rect2]) -> Vector2:
	var bare: Vector2 = _clear(views, view, wanted, taken, HALF)
	if bare.distance_to(wanted) <= TIP_FROM:
		return bare
	# The whole tip's room: how far out it ends is only known once it is placed.
	return _clear(views, view, wanted, taken, HALF + Vector2.ONE * TIP)


## The place nearest `wanted` where a sign that needs `half` round it lies in the cell and clear.
static func _clear(views: ScreenViewsScript, view: int, wanted: Vector2, taken: Array[Rect2], half: Vector2) -> Vector2:
	var at: Vector2 = _inside(views, view, wanted, half)
	for _pass in taken.size():
		var moved: bool = false
		for box: Rect2 in taken:
			if not box.has_area():
				continue
			var out: Vector2 = _out_of(views, view, at, box, half, taken)
			moved = moved or out != at
			at = out
		if not moved:
			break
	return at


## `at` moved in until its sign lies within view `view`'s cell (a cell too small: as near as it gets).
static func _inside(views: ScreenViewsScript, view: int, at: Vector2, half: Vector2) -> Vector2:
	var corners: int = views.corners(view)
	for _pass in 4:
		var moved: bool = false
		for n in corners:
			var from: Vector2 = views.corner(view, n)
			var edge: Vector2 = views.corner(view, (n + 1) % corners) - from
			if edge.length_squared() <= 0.0:
				continue
			# The cells run clockwise on screen, so inside is to the edge's right.
			var inward: Vector2 = Vector2(-edge.y, edge.x).normalized()
			var short: float = half.dot(inward.abs()) - (at + Vector2(0.0, UNDER) - from).dot(inward)
			if short > 0.01:
				at += inward * short
				moved = true
		if not moved:
			break
	return at


## `at` moved the shortest way that clears its sign of `box` and stays in the view's cell, one that clears
## the rest of `taken` too before one that does not (`at` when no way stays in).
static func _out_of(views: ScreenViewsScript, view: int, at: Vector2, box: Rect2, half: Vector2, taken: Array[Rect2]) -> Vector2:
	var middle: Vector2 = at + Vector2(0.0, UNDER)
	var wide: Rect2 = box.grow_individual(half.x, half.y, half.x, half.y)
	if middle.x <= wide.position.x or middle.x >= wide.end.x or middle.y <= wide.position.y or middle.y >= wide.end.y:
		return at
	var best: Vector2 = at
	var least: float = INF
	for way in 4:
		var by: Vector2 = Vector2.ZERO
		match way:
			0: by.x = wide.position.x - middle.x
			1: by.x = wide.end.x - middle.x
			2: by.y = wide.position.y - middle.y
			_: by.y = wide.end.y - middle.y
		if _inside(views, view, at + by, half).distance_to(at + by) >= 0.5:
			continue
		var cost: float = by.length() if _is_clear(at + by, half, taken) else by.length() + BLOCKED
		if cost < least:
			least = cost
			best = at + by
	return best


static func _is_clear(at: Vector2, half: Vector2, taken: Array[Rect2]) -> bool:
	var sign_box := Rect2(at + Vector2(0.0, UNDER) - half, half * 2.0).grow(-0.1)
	for box: Rect2 in taken:
		if box.has_area() and sign_box.intersects(box):
			return false
	return true


func _draw_signs() -> void:
	# A view's sign that went folds down behind those that stand.
	_draw_from(_standing, _count)
	_draw_from(0, _standing)


## The signs from `from` to `to` of `_shown`, the last first: every board, then every icon, so the icons are
## one draw call; but each sign whole while two lie over each other (one sliding to its place past another).
func _draw_from(from: int, to: int) -> void:
	var over: bool = _any_over(from, to)
	for pass_ in 1 if over else 2:
		for n in range(to - 1, from - 1, -1):
			var key: int = _shown[n]
			var door: DoorLooksScript.Door = looks.find_door(key >> 4)
			if door == null or _up[key] <= 0.0:
				continue
			var at: Vector2 = _at[key].round()
			if pass_ == 0:
				_draw_board(door, at, _doorway[key], _up[key])
			if over or pass_ == 1:
				_draw_icon(door, at, tall_of(_up[key]))


## Whether any two of the signs from `from` to `to` stand nearer than places clear of each other are (HALF each).
func _any_over(from: int, to: int) -> bool:
	for n in range(from, to):
		for other in range(from, n):
			var apart: Vector2 = (_at[_shown[n]] - _at[_shown[other]]).abs()
			if apart.x < HALF.x * 2.0 - 1.0 and apart.y < HALF.y * 2.0 - 1.0:
				return true
	return false


## How tall a board `up` (0 to 1) stands, in whole pixels.
static func tall_of(up: float) -> float:
	return roundf(BOARD * smoothstep(0.0, 1.0, up))


## How much of a picture `side` tall that ends `under` over the board's foot a board `tall` high shows.
static func shown_of(tall: float, side: float, under: float) -> float:
	return clampf(tall - under - MARK_IN, 0.0, side)


func _draw_board(door: DoorLooksScript.Door, at: Vector2, doorway: Vector2, up: float) -> void:
	var half: float = BOARD * 0.5
	var foot: float = at.y + half
	var tall: float = tall_of(up)
	if tall <= 0.0:
		return
	var board := Rect2(at.x - half, foot - tall, BOARD, tall)
	var rim: float = RIM + LEAD * door.lead
	_draw_tip(board.grow(rim), doorway - at, door.shades[1].lerp(door.shades[2], door.lead))
	_canvas.draw_rect(board.grow(rim + 1.0 + door.lead), Palette.OUTLINE)
	_canvas.draw_rect(board.grow(rim + door.lead), door.shades[2])
	_canvas.draw_rect(board.grow(rim), door.shades[0])
	_draw_count(board, rim, door)
	_canvas.draw_rect(board, Palette.OUTLINE)
	if tall > 2.0:
		_canvas.draw_rect(board.grow(-1.0), _board[0])
	for seat in door.lamps.size():
		var side: float = LAMP * door.lamps[seat] * up
		if side <= 0.0:
			continue
		var lamp := Rect2(Vector2(at.x + (float(seat) - 1.5) * LAMP_STEP, foot + LAMP_DROP) - Vector2.ONE * side * 0.5, Vector2.ONE * side)
		_canvas.draw_rect(lamp.grow(1.0), Palette.OUTLINE)
		_canvas.draw_rect(lamp, looks.hat_of(seat)[1])
		_canvas.draw_rect(Rect2(lamp.position, Vector2(side, side * 0.4)), looks.hat_of(seat)[2])


## The icon on a board `tall` high, rising out of its foot with it, and the fight mark over its corner.
func _draw_icon(door: DoorLooksScript.Door, at: Vector2, tall: float) -> void:
	var corner: Vector2 = at + Vector2(-BOARD, BOARD) * 0.5
	var light: Color = Color.WHITE.lerp(DIMMED, door.dim)
	KindIconScript.draw(_canvas, door.icon, corner + Vector2(PAD, -PAD - KindIconScript.SIDE), KindIconScript.SIDE, light, shown_of(tall, KindIconScript.SIDE, PAD))
	if door.fight_first:
		var under: float = BOARD - MARK_IN - KindIconScript.MARK
		var mark: float = shown_of(tall, KindIconScript.MARK, under)
		KindIconScript.draw_mark(_canvas, corner + Vector2(MARK_IN, -under - mark), mark, light)


## The count's share of the rim filled, clockwise from the middle of its top, in dashes while held.
func _draw_count(board: Rect2, rim: float, door: DoorLooksScript.Door) -> void:
	if door.fill <= 0.0:
		return
	var hold: float = looks.hold()
	var colour: Color = door.shades[2].lerp(looks.held_shade(), hold)
	var ring: Rect2 = board.grow(rim * 0.5)
	var length: float = 2.0 * (ring.size.x + ring.size.y)
	var end: float = length * door.fill
	var gap: float = DASH_GAP * hold
	var from: float = 0.0
	while from < end:
		_draw_run(ring, from, minf(from + DASH - gap, end), rim, colour)
		from += DASH


## The rim's stretch from `from` to `to` along `ring`, round its corners.
func _draw_run(ring: Rect2, from: float, to: float, wide: float, colour: Color) -> void:
	var start: float = -ring.size.x * 0.5
	var corner: Vector2 = ring.position
	# Its top twice: the right half first, the left half last.
	for side in 5:
		var way: Vector2 = WAYS[side % 4]
		var long: float = absf(ring.size.dot(way))
		var a: float = maxf(from, start)
		var b: float = minf(to, start + long)
		if b > a and b > 0.0:
			# Half a rim past each end, so a corner is whole.
			var p: Vector2 = corner + way * (maxf(a, 0.0) - start) - way * (wide * 0.5 if a == start else 0.0)
			var q: Vector2 = corner + way * (b - start) + way * (wide * 0.5 if b == start + long else 0.0)
			var across: Vector2 = Vector2(absf(way.y), absf(way.x)) * wide * 0.5
			_canvas.draw_rect(Rect2(p.min(q) - across, (q - p).abs() + across * 2.0), colour)
		start += long
		corner += way * long


## The tip at the edge of `rim` toward the doorway `to` away from the sign's middle, longer the further
## that is.
func _draw_tip(rim: Rect2, to: Vector2, colour: Color) -> void:
	var grown: float = tip_of(to.length())
	if grown * TIP < 1.0:
		return
	var way: Vector2 = to.normalized()
	var half: Vector2 = rim.size * 0.5
	var reach: float = minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
	var root: Vector2 = rim.get_center() + way * (reach - 1.0)
	var side: Vector2 = way.orthogonal() * TIP_HALF * grown
	var tip: Vector2 = root + way * (TIP * grown + 1.0)
	var edge: Vector2 = way.orthogonal() * 1.5
	_draw_corners(root + side + edge, tip + way * 1.5, root - side - edge, Palette.OUTLINE)
	_draw_corners(root + side, tip, root - side, colour)


func _draw_corners(a: Vector2, b: Vector2, c: Vector2, colour: Color) -> void:
	_tip[0] = a
	_tip[1] = b
	_tip[2] = c
	_canvas.draw_colored_polygon(_tip, colour)
