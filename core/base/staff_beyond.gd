class_name StaffBeyond
extends Resource
## How a planted staff casts from behind whom its body aims at (`StaffPlant.beyond`): it stands at the far edge of the
## room, on the line from the body past its target, and its line runs back to the body. It is set anew before each cast,
## so it turns as either moves, and goes from one player to the next. What it throws is drawn in to the body: a rake's
## leaves (the Rake).

const STEP: float = 0.382

## How far in from the room's edge it stands, and how far to either side of it the room must reach still, so that a row
## of shots has its ways in a corner too (px).
@export_range(0.0, 200.0) var inset: float = 30.0
@export_range(0.0, 400.0) var half_width: float = 100.0
## How far its line wanders to the side from cast to cast (px): the gap of its row, so what was free in one is not in
## the next. By golden steps (`STEP`): it comes back to no place soon.
@export_range(0.0, 200.0) var weaves: float = 0.0
## A wall behind the target has it stand on this side of it, but one nearer to them than this is their cover (px).
@export_range(0.0, 400.0) var cover_within: float = 90.0
## The staffs, by their place in the attack, that cast from the body itself instead, at that player: what it drew in goes
## out again.
@export var from_body: PackedInt32Array = PackedInt32Array()


## Where it stands in `room` for a body at `feet` with its target at `at`, for its cast number `cast` (x, y), and the
## angle of its line (z).
func place(feet: Vector2, at: Vector2, room: Rect2, cast: int) -> Vector3:
	var way: Vector2 = (at - feet).normalized() if at.distance_squared_to(feet) > 1.0 else Vector2.DOWN
	var side: Vector2 = way.orthogonal()
	var inner: Rect2 = room.grow(-inset)
	var far: float = minf(_as_far(feet + side * half_width, way, inner), _as_far(feet - side * half_width, way, inner))
	if far <= at.distance_to(feet):
		# (They stand in a corner: right at its edge behind them, with as much of the row as has room.)
		far = maxf(far, _as_far(feet, way, inner))
	var from: Vector2 = feet + way * far + side * (weaves * (fposmod(cast * STEP, 1.0) - 0.5))
	return Vector3(from.x, from.y, DMath.angle(-way))


## How far from `from` along `way` the edge of `box` is (0 for a point past it already).
static func _as_far(from: Vector2, way: Vector2, box: Rect2) -> float:
	var far: float = INF
	if absf(way.x) > 0.0001:
		far = ((box.end.x if way.x > 0.0 else box.position.x) - from.x) / way.x
	if absf(way.y) > 0.0001:
		far = minf(far, ((box.end.y if way.y > 0.0 else box.position.y) - from.y) / way.y)
	return maxf(far, 0.0)


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if not is_finite(inset) or not is_finite(half_width) or not is_finite(weaves):
		found.append("inset %s, half_width %s, weaves %s; all need numbers." % [inset, half_width, weaves])
	return found
