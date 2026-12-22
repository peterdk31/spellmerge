class_name FadeMove
extends Resource
## A vanish (graveyard GY13; the owner, 2026-12-22, "Steer the glow"): a body fades out where it stands, is
## gone, with nobody and nothing touching it, while whoever drives it steers its glow, and fades in where
## the glow is. Numbers only: a relic's use names one for its wearer (`VanishUse`), a wizard or an enemy.
## The body's `FadeAway` (gameplay/actor/fade_away.gd) runs it.

## Seconds it takes to fade out. It stands, casts nothing and can still be hit.
@export var out_seconds: float = 0.2
## Seconds it is gone, its glow steered.
@export var glow_seconds: float = 1.0
## Seconds it takes to fade back in. It is there from the first of them: it can be hit and touched.
@export var in_seconds: float = 0.25
## Pixels a second the glow goes, steered at full tilt.
@export var steer_speed: float = 220.0

## The shortest a stage may be: long enough that no look of it is ever one jump.
const LEAST_SECONDS: float = 0.1


## How far the glow can go, in pixels.
func reach() -> float:
	return glow_seconds * steer_speed


## The seconds it takes in all.
func takes() -> float:
	return out_seconds + glow_seconds + in_seconds


## What is wrong with it, one line each (empty when it is fine).
func problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for part: Array in [["out_seconds", out_seconds], ["glow_seconds", glow_seconds], ["in_seconds", in_seconds]]:
		if not is_finite(part[1]) or part[1] < LEAST_SECONDS:
			found.append("%s is %s; at least %s." % [part[0], part[1], LEAST_SECONDS])
	if not is_finite(steer_speed) or steer_speed <= 0.0:
		found.append("steer_speed is %s; above 0, or nobody could steer the glow." % steer_speed)
	return found
