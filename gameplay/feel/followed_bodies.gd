extends RefCounted
## Which body each seat's picture follows, for this machine's cameras (`party_camera.gd`, the one picture,
## and `split_camera.gd`, a view a group; Feel hands both the same one). View only, on real time: nothing
## in the simulation reads it.
##
## - **The body the seat drives** (`ActorsView.shown_of_seat`): its wizard, or while it possesses another
##   body, that one. A possession has no leash, so the two can be farther apart than any picture shows: the
##   picture is then the driven body's, and the wizard left standing (`left_of`) is held in it only while
##   there is room (`PartyCamera.look`).
## - **A far change is made in the dark** (`step`): when a possession begins, ends or moves on and the next
##   body is not in the seat's own picture, the seat's place stays where it was while its view darkens
##   (`cut_seats`, to `ViewFades.asked`), changes once it is dark, and its camera jumps there unseen, as after
##   a far move of a wizard (Flow's `MoveFade`). A body in the picture is eased to. Players who share the one
##   picture go dark with it, all of them: it jumps, or splits into views that each lighten.

const ActorsScript := preload("res://core/actors/actors.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")

## The seats whose view is to be drawn dark this frame for a far change (a bit a seat; `step`): from the
## change until the frame it is made in, that one too. Read only.
var cut_seats: int = 0

## By seat: the body followed (Actors.NONE: none yet) and where it was last drawn.
var _followed: PackedInt32Array = PackedInt32Array()
var _last: PackedVector2Array = PackedVector2Array()
## The seats whose followed body is not their own (a bit a seat), and those waiting for the dark.
var _away: int = 0
var _waiting: int = 0


func _init() -> void:
	_followed.resize(ActorsScript.SEATS)
	_last.resize(ActorsScript.SEATS)
	reset()


## Nothing followed (a new room: its first picture is jumped to).
func reset() -> void:
	_followed.fill(ActorsScript.NONE)
	_away = 0
	_waiting = 0
	cut_seats = 0


## A drawn frame, before the cameras look: each seat's body found in `table`, with `dark` the seats whose
## view is fully dark and `here` the seats played on this machine (a bit a seat; `here` 0: every seat), and
## what was shown last: the split's `views`, or with none (null: no split) the one `picture` (world pixels; no area: none yet).
func step(table: ActorsScript, dark: int, here: int, views: ScreenViewsScript, picture: Rect2) -> void:
	cut_seats = _waiting
	if table == null:
		return
	for seat in ActorsScript.SEATS:
		var bit: int = 1 << seat
		var id: int = table.view.shown_of_seat(seat)
		var at: Vector2 = _drawn(table.view, id)
		if not at.is_finite():
			_followed[seat] = ActorsScript.NONE
			_waiting &= ~bit
			continue
		var away: bool = id != table.view.home_of_seat(seat)
		if _waiting & bit != 0:
			if dark & bit == 0:
				continue
			_waiting &= ~bit
		elif _followed[seat] != ActorsScript.NONE and _followed[seat] != id and (away or _away & bit != 0) and not _shows(views, picture, seat, at):
			_waiting |= bit
			cut_seats |= bit
			continue
		_followed[seat] = id
		_last[seat] = at
		_away = _away | bit if away else _away & ~bit
	var all: int = here if here != 0 else (1 << ActorsScript.SEATS) - 1
	cut_seats &= all
	if cut_seats != 0 and (views == null or views.count == 0):
		cut_seats = all


## Whether seat `seat`'s own picture shows `at` (true with no picture of it yet: nothing to cut from).
static func _shows(views: ScreenViewsScript, picture: Rect2, seat: int, at: Vector2) -> bool:
	if views == null or views.count == 0:
		return not picture.has_area() or picture.has_point(at)
	var found: bool = false
	for view in views.count:
		if views.seats[view] & (1 << seat) != 0:
			found = true
			if views.view_world_box(view).has_point(at):
				return true
	return not found


## Where seat `seat`'s picture looks (world pixels): the body it drives, as it is drawn, or where it looked
## last while a far change waits for the dark. INF: no body in the world.
func place_of(table: ActorsScript, seat: int) -> Vector2:
	if _waiting & (1 << seat) != 0:
		return _last[seat]
	return _drawn(table.view, table.view.shown_of_seat(seat))


## Where the wizard seat `seat` left standing is drawn (INF: it drives its own, or a far change waits).
func left_of(table: ActorsScript, seat: int) -> Vector2:
	var home: int = table.view.home_of_seat(seat)
	if _waiting & (1 << seat) != 0 or home == table.view.shown_of_seat(seat):
		return Vector2.INF
	return _drawn(table.view, home)


## Which of `seats` (a bit a seat; 0: every seat) have a body in the world.
func standing(table: ActorsScript, seats: int) -> int:
	var found: int = 0
	for seat in ActorsScript.SEATS:
		if (seats == 0 or seats & (1 << seat) != 0) and place_of(table, seat).is_finite():
			found |= 1 << seat
	return found


## The box round the bodies `seats` follow (a bit a seat; 0: every seat), and, `with_left`, the wizards they
## left standing. A negative size with none in the world.
func box(table: ActorsScript, seats: int, with_left: bool) -> Rect2:
	var low := Vector2.INF
	var high := -Vector2.INF
	for seat in ActorsScript.SEATS:
		if seats != 0 and seats & (1 << seat) == 0:
			continue
		for left in 2 if with_left else 1:
			var at: Vector2 = left_of(table, seat) if left == 1 else place_of(table, seat)
			if at.is_finite():
				low = low.min(at)
				high = high.max(at)
	if low.x > high.x:
		return Rect2(Vector2.ZERO, -Vector2.ONE)
	return Rect2(low, high - low)


## Where actor `id` is drawn: between its last two ticks (core/actors/drawn_places.gd), so a camera eases
## after a body that moves evenly; from the table's view, never the table (perf plan T4-10c). INF: not in the world.
static func _drawn(view: ActorsView, id: int) -> Vector2:
	var body := view.node_of(id) as Node2D
	return view.place_of(body) if body != null and body.is_inside_tree() else Vector2.INF
