class_name HoverUse
extends UseEffect
## A use that floats its user for `seconds` over props and pits, never over a wall or the void (the
## owner, 2026-12-22): the body's `Mover.hover_for`. At its end nothing helps it: over a pit it falls.
## Refused to a body held still (dazed, frozen), in the air, or fading.

## The shortest a hover may be: long enough to rise and to show that it ends (`HoverEndLook`).
const LEAST_SECONDS: float = 1.0

@export var seconds: float = 4.0


func refusal(body: Node2D) -> String:
	var actor := body as Actor
	if actor == null or actor.mover == null:
		return NO_BODY
	if actor.is_held() or actor.is_out_of_reach() or (actor.fade != null and actor.fade.is_fading()):
		return NOT_NOW
	return ""


func begin(body: Node2D) -> void:
	(body as Actor).mover.hover_for(seconds)


func problems() -> PackedStringArray:
	if not is_finite(seconds) or seconds < LEAST_SECONDS:
		return PackedStringArray(["the hover lasts %s seconds; at least %s." % [seconds, LEAST_SECONDS]])
	return PackedStringArray()
