class_name Gusts
extends RefCounted
## A gust that a body's look sends through its room (a great spring whipping open): light things feel it as it passes
## them, each when its front gets there. A look `blow`s one; a look that may feel it holds a `Felt` and asks it as it
## is drawn (a prop's layer that is `blown`, a player's staff). Only the last one blows.
##
## A long breath drawn (`draw_in`) is the other way: all through it light things lean toward who draws it (a prop's
## layer that is `indrawn`: a flame), all at once.
##
## Drawn only: nothing in the game reads it.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true
## How fast its front goes (px a second).
const FRONT: float = 620.0
## A breath drawn: the share of it by which a thing leans all it does, how long it takes to come up again (s), how far to
## the side of it that is all it leans (px), and how it trembles meanwhile (a share, radians a second).
const DRAWN_BY: float = 0.7
const LETS_GO: float = 0.2
const LEANS_FROM: float = 70.0
const TREMBLES: float = 0.22
const TREMBLE_RATE: float = 31.0

static var _count: int = 0
static var _at: Vector2 = Vector2.ZERO
static var _reach: float = 0.0
static var _breaths: int = 0
static var _drawn_to: Vector2 = Vector2.ZERO
static var _drawn_from: float = 1.0
static var _drawn_for: float = 0.0


## A gust from `at` that dies out `reach` px away.
static func blow(at: Vector2, reach: float) -> void:
	_count += 1
	_at = at
	_reach = maxf(reach, 1.0)


## A breath drawn to `at` for `seconds`, felt `reach` px round it.
static func draw_in(at: Vector2, reach: float, seconds: float) -> void:
	_breaths += 1
	_drawn_to = at
	_drawn_from = maxf(reach, 1.0)
	_drawn_for = seconds


## What one thing feels of them.
class Felt extends RefCounted:
	const VIEW_ONLY: bool = true
	var _heard: int = Gusts._count
	var _left: float = -1.0
	var _push: Vector2 = Vector2.ZERO
	var _breathed: int = Gusts._breaths
	var _since: float = INF

	## What blew or was drawn while it did not listen (a look that stood still) is over for it.
	func miss() -> void:
		_heard = Gusts._count
		_left = -1.0
		_breathed = Gusts._breaths
		_since = INF

	## Whether anything blew or was drawn that it has not felt to its end.
	func is_due() -> bool:
		return _heard != Gusts._count or _breathed != Gusts._breaths or _left >= 0.0 or _since < Gusts._drawn_for + LETS_GO

	## `delta` on, standing at `place`: how far a breath drawn leans it, -1 (all to the left) to 1, eased in and out.
	func drawn(delta: float, place: Vector2) -> float:
		if _breathed != Gusts._breaths:
			_breathed = Gusts._breaths
			_since = 0.0
		if _since >= Gusts._drawn_for + LETS_GO:
			return 0.0
		_since += delta
		var way: Vector2 = Gusts._drawn_to - place
		var near: float = maxf(1.0 - way.length() / Gusts._drawn_from, 0.0)
		var held: float = smoothstep(0.0, Gusts._drawn_for * DRAWN_BY, _since) * (1.0 - smoothstep(Gusts._drawn_for, Gusts._drawn_for + LETS_GO, _since))
		return clampf(way.x / LEANS_FROM, -1.0, 1.0) * sqrt(near) * held * (1.0 - TREMBLES * (0.5 + 0.5 * sin(_since * TREMBLE_RATE)))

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
