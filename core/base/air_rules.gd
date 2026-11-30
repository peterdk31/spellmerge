class_name AirRules
extends RefCounted
## The numbers of a body in the air (a Leap's jump, content/spells/carriers/leap/; the owner,
## 2026-11-30): read by Feel (how high it is drawn, how small its shadow). Constants only; nothing
## here is state, and nothing in the simulation reads a height: a body in the air is out of reach
## for as long as its move lasts (`Actor.is_airborne`), whatever its arc.
##
## One gravity for every jump (the owner: "slower leaps, simply jump higher, they dont move slower"):
## a jump that takes longer rises higher, as a thrown thing does, and never floats along a low arc.

## How fast a body in the air falls, pixels a second a second: a jump of 0.48 s peaks 32 px up.
const GRAVITY: float = 1100.0
## A body this high or higher has its smallest shadow, this share of its own.
const SHADOW_FAR: float = 64.0
const SHADOW_LEAST: float = 0.5


## How high a jump of `seconds` is at its top (pixels): what one gravity gives it.
static func peak(seconds: float) -> float:
	return GRAVITY * seconds * seconds / 8.0


## How high a jump of `seconds` is `share` of the way through (0 as it leaves the floor, 1 as it
## lands), in pixels: the arc of a thrown thing.
static func height_at(seconds: float, share: float) -> float:
	var t: float = clampf(share, 0.0, 1.0)
	return 4.0 * peak(seconds) * t * (1.0 - t)


## The share of its own size a body's shadow has while the body is `height` pixels up.
static func shadow_share(height: float) -> float:
	return lerpf(1.0, SHADOW_LEAST, clampf(height / SHADOW_FAR, 0.0, 1.0))
