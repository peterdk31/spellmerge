class_name Tow
extends RefCounted
## How a body is drawn in over the floor by somebody else: the one rule a hooked body (`Hooks`) and a reeled
## one (`CombatReels`, the Reel card) share. It goes straight at who draws it, whatever stands between holds it
## up as it does anyone who walks (its own mover's walls), and it is let go before ground it would fall through.
## Nothing here keeps state.

## How far ahead of a towed body its ground is looked at (px).
const AHEAD: float = 10.0


## The velocity `body` is drawn at toward `to` this step, at `speed` (px/s); INF when it is let go: `lets_go` px
## off `to`, over a hole, or out of play.
static func velocity_of(body: Actor, to: Vector2, speed: float, lets_go: float, grid: RoomGrid) -> Vector2:
	if body.is_dying() or body.is_down() or body.is_out_of_reach():
		return Vector2.INF
	var way: Vector2 = to - body.place()
	var far: float = way.length()
	if far <= lets_go or falls_ahead(body, way, grid):
		return Vector2.INF
	return way / far * speed


## Whether `body` would come over a hole of `grid` (null: a world with none), going `way`.
static func falls_ahead(body: Actor, way: Vector2, grid: RoomGrid) -> bool:
	if grid == null or body.hovers():
		return false
	return grid.touches_hole(body.place() + way.limit_length(AHEAD), body.wall_radius())
