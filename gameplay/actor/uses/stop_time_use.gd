class_name StopTimeUse
extends UseEffect
## A use that stops time for everything not on its user's side for `seconds` (the Pocket Watch; the owner,
## 2026-12-26): `Actors.stopped` (core/actors/stopped_time.gd), which every area that steps asks. Refused
## while time stands still already. No enemy wears it (`foe_problem`): it would stop the players.

## What Feel shows of the moment it is used (content/cues).
const CUE: StringName = &"time_stop"
const STANDS_ALREADY: String = "Time already stands still."

@export var seconds: float = 2.0


func refusal(body: Node2D) -> String:
	var actor := body as Actor
	if actor == null or actor.actors == null:
		return NO_BODY
	return STANDS_ALREADY if actor.actors.stopped.is_on() else ""


func begin(body: Node2D) -> void:
	var actor := body as Actor
	actor.actors.stopped.stop_all_but(actor.team(), seconds, actor.place())
	if actor.events != null:
		actor.events.cue_shown.emit(actor.id, CUE, actor.place(), Vector2.ZERO, 0.0, Color.WHITE, 0)


func foe_problem() -> String:
	return "stops the players' time"


func problems() -> PackedStringArray:
	if not is_finite(seconds) or seconds <= 0.0:
		return PackedStringArray(["time stands still for %s seconds; more than 0." % seconds])
	return PackedStringArray()
