class_name Gusts
extends RefCounted
## A gust that a body's look sends through its room (a great spring whipping open): light things feel it as it passes
## them, each when its front gets there. A look `blow`s one; a look that may feel it holds a `Felt` and asks it as it
## is drawn (a prop's layer that is `blown`, a player's staff). Only the last one blows.
##
## Drawn only: nothing in the game reads it.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true
## How fast its front goes (px a second).
const FRONT: float = 620.0

static var _count: int = 0
static var _at: Vector2 = Vector2.ZERO
static var _reach: float = 0.0


## A gust from `at` that dies out `reach` px away.
static func blow(at: Vector2, reach: float) -> void:
	_count += 1
	_at = at
	_reach = maxf(reach, 1.0)


## What one thing feels of them.
class Felt extends RefCounted:
	const VIEW_ONLY: bool = true
	var _heard: int = Gusts._count
	var _left: float = -1.0
	var _push: Vector2 = Vector2.ZERO

	## `delta` on, standing at `place`: the way it is pushed, up to 1 long, in the step the front reaches it (else
	## zero).
	func step(delta: float, place: Vector2) -> Vector2:
		if _heard != Gusts._count:
			_heard = Gusts._count
			var way: Vector2 = place - Gusts._at
			var far: float = way.length()
			_push = way / maxf(far, 1.0) * maxf(1.0 - far / Gusts._reach, 0.0)
			_left = far / FRONT if _push != Vector2.ZERO else -1.0
		if _left < 0.0:
			return Vector2.ZERO
		_left -= delta
		return _push if _left < 0.0 else Vector2.ZERO
