class_name TideLook
extends RefCounted
## What a body finds when it looks out for the next wave (`Events.tide_looked`; docs/milestones/third-place.md,
## BJ7): when a wave comes over where it stands, and which way that wave runs. The tide area fills it at once.

## Seconds until the front of the next wave is there (INF: none comes so far, or it has passed).
var until: float = INF
## The way it runs, a unit step (ZERO: none).
var way: Vector2 = Vector2.ZERO
## Whether the room's waves run in as far as this at all, now or later.
var washed: bool = false


func clear() -> void:
	until = INF
	way = Vector2.ZERO
	washed = false


## A wave comes there in `seconds`, along `along`: kept if it is the first.
func note(seconds: float, along: Vector2) -> void:
	if seconds >= 0.0 and seconds < until:
		until = seconds
		way = along
