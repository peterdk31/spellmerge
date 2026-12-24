extends RefCounted
## Where each seat's note by its wizard stands ("Open reward", `boss_join_prompts.gd`) so that it hides
## no player's face (2026-12-24: four wizards together after a chamber, each note over the eyes of who
## stood behind). A note takes the first of these places that covers no drawn wizard's face
## (`SeatSpots.face_under`), its own among them, and no lower seat's note: over its wizard, under it,
## to its right, to its left, under its corner panel. With none free it is not seen (the panel's
## "1 to pick" still says it, and A opens it all the same).
##
## Each place is kept EDGE inside the seat's view: the screen, or its cell while the screen is split.
## Smooth (docs/STYLE.md): a note changes place by fading out where it was and in where it goes, never
## across a face; it leaves a place that hides one at once, and goes back to a better one only once that has
## been free for BACK_SECONDS, so two wizards walking together never make it flicker.
## Screen pixels throughout. Nothing is allocated after it is made.
##
##     places.begin(spots, screen)                    # every frame, before the notes
##     places.foot_of(delta, seat, size, ...)         # then each shown note, lower seats first
##     places.seen(seat)                              # how far it is faded in there
##     places.forget(seat)                            # its note is gone: the next one chooses anew

const SEATS: int = 4
enum Side { OVER, UNDER, RIGHT, LEFT, PANEL, NONE }
## How far a note stands from its wizard, and how far inside its view's edge it is kept.
const GAP: float = 2.0
const EDGE: float = 4.0
## How far under the feet a note under a wizard stands: clear of the staff's head, which hangs there.
const UNDER_GAP: float = 8.0
## How long a note takes to fade fully out or in as it changes place, and how long a better place must
## have been free before it goes back there, in seconds.
const FADE_SECONDS: float = 0.12
const BACK_SECONDS: float = 0.6
## No place chosen yet.
const UNSET: int = -1

## This frame's faces by seat, and the notes placed so far this frame (no area: none).
var _faces: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
var _notes: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
var _screen: Vector2 = Vector2.ZERO
## By seat: the side its note stands on, how far it is faded in there, how long a better one was
## free, and where its lower middle was last put.
var _side: PackedInt32Array = PackedInt32Array([UNSET, UNSET, UNSET, UNSET])
var _seen: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _better: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _foot: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


## A new frame: the wizards drawn now (null: none known) on a screen of `screen`.
func begin(spots: SeatSpots, screen: Vector2) -> void:
	_screen = screen
	for seat in SEATS:
		_faces[seat] = SeatSpots.face_under(spots.at[seat], spots.zoom[seat]) if spots != null and spots.has(seat) else Rect2()
		_notes[seat] = Rect2()


## Where the lower middle of seat `seat`'s note of `size` goes this frame: its wizard's spot is `spot`, a world
## pixel `zoom` of the screen's; `views` the split screen's (null: one picture); `panel` the lower middle of
## a note under its corner panel (Vector2.INF: it has none).
func foot_of(delta: float, seat: int, size: Vector2, spot: Vector2, zoom: float, views: ScreenViews, panel: Vector2) -> Vector2:
	var view: int = views.view_of_seat(seat) if views != null else -1
	var best: int = Side.OVER
	while best < Side.NONE and not _is_free(seat, _box(best, size, spot, zoom, views, view, panel)):
		best += 1
	if _side[seat] == UNSET:
		# It first shows: already where it stands (the note itself fades in).
		_side[seat] = best
		_seen[seat] = 1.0 if best != Side.NONE else 0.0
	var to: int = best
	if best != _side[seat] and _side[seat] != Side.NONE and _is_free(seat, _box(_side[seat], size, spot, zoom, views, view, panel)):
		_better[seat] += delta
		if _better[seat] < BACK_SECONDS:
			to = _side[seat]
	else:
		_better[seat] = 0.0
	if to != _side[seat] and _seen[seat] <= 0.0:
		_side[seat] = to
		_better[seat] = 0.0
	var stays: bool = to == _side[seat] and to != Side.NONE
	_seen[seat] = move_toward(_seen[seat], 1.0 if stays else 0.0, delta / FADE_SECONDS)
	var box: Rect2 = _box(_side[seat], size, spot, zoom, views, view, panel)
	if box.has_area():
		_notes[seat] = box
		_foot[seat] = Vector2(box.get_center().x, box.end.y)
	return _foot[seat]


## How far seat `seat`'s note is faded in where it stands, 0 to 1.
func seen(seat: int) -> float:
	return _seen[seat]


## The side seat `seat`'s note stands on (`Side`; UNSET: none shown; for tests).
func side_of(seat: int) -> int:
	return _side[seat]


## Seat `seat`'s note is gone.
func forget(seat: int) -> void:
	_side[seat] = UNSET
	_seen[seat] = 0.0
	_better[seat] = 0.0


## The box of a note of `size` on `side` of its wizard, kept inside its view (no area: no such place).
func _box(side: int, size: Vector2, spot: Vector2, zoom: float, views: ScreenViews, view: int, panel: Vector2) -> Rect2:
	var half: Vector2 = size * 0.5
	var face: Rect2 = SeatSpots.face_under(spot, zoom)
	var middle: Vector2 = face.get_center()
	match side:
		Side.OVER:
			middle = spot - Vector2(0.0, half.y + GAP)
		Side.UNDER:
			middle = SeatSpots.feet_under(spot, zoom) + Vector2(0.0, half.y + UNDER_GAP)
		Side.RIGHT:
			middle.x = face.end.x + GAP + half.x
		Side.LEFT:
			middle.x = face.position.x - GAP - half.x
		Side.PANEL:
			middle = panel - Vector2(0.0, half.y)
			# Its panel in another's view: no place of its own.
			if not panel.is_finite() or (view >= 0 and not views.cell_holds(view, middle, half.length())):
				return Rect2()
		_:
			return Rect2()
	var low: Vector2 = half + Vector2(EDGE, EDGE)
	var high: Vector2 = _screen - low
	middle = Vector2(clampf(middle.x, low.x, maxf(low.x, high.x)), clampf(middle.y, low.y, maxf(low.y, high.y)))
	if view >= 0:
		# Drawn back toward the view's anchor, as Feel's markers are.
		var from: Vector2 = views.anchor[view]
		middle = from + (middle - from) * views.reach_inside(view, from, middle - from, half.length() + EDGE)
	return Rect2(middle - half, size)


## Whether seat `seat`'s note in `box` hides no face and no lower seat's note.
func _is_free(seat: int, box: Rect2) -> bool:
	if not box.has_area():
		return false
	for other in SEATS:
		if _faces[other].has_area() and box.intersects(_faces[other]):
			return false
		if other < seat and _notes[other].has_area() and box.intersects(_notes[other]):
			return false
	return true
