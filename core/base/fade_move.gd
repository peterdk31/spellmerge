class_name FadeMove
extends Resource
## A move of a body's own (graveyard GY13): it fades out where it stands, a glow shows where it will
## be, and it fades in there, with nobody and nothing touching it in between. Numbers only: an
## `AIProfile` names one (`AIProfile.fade`), so an enemy has it, or a boss from one of its phases on,
## by its data. The body's `FadeAway` (gameplay/actor/fade_away.gd) runs it.

## Seconds it takes to fade out. It stands, casts nothing and can still be hit.
@export var out_seconds: float = 0.6
## Seconds it is gone, the glow standing where it will appear.
@export var glow_seconds: float = 0.8
## Seconds it takes to fade back in. It is there from the first of them: it can be hit and touched.
@export var in_seconds: float = 0.4
## The least seconds from the end of one to the start of the next, and from its first step in play to
## its first.
@export var every: float = 8.0
## The least pixels from where it appears to every wizard, as the place is picked (when the glow
## starts to show).
@export var clearance: float = 96.0
## Seconds from when it is back whole in which it still casts nothing (it walks).
@export var quiet_seconds: float = 0.8

## The shortest a stage may be: long enough that no look of it is ever one jump.
const LEAST_SECONDS: float = 0.1


## What is wrong with it, one line each (empty when it is fine).
func problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for part: Array in [["out_seconds", out_seconds], ["glow_seconds", glow_seconds], ["in_seconds", in_seconds]]:
		if not is_finite(part[1]) or part[1] < LEAST_SECONDS:
			found.append("%s is %s; at least %s." % [part[0], part[1], LEAST_SECONDS])
	for part: Array in [["every", every], ["clearance", clearance], ["quiet_seconds", quiet_seconds]]:
		if not is_finite(part[1]) or part[1] < 0.0:
			found.append("%s is %s; 0 or more." % [part[0], part[1]])
	return found
