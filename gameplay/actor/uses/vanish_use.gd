class_name VanishUse
extends UseEffect
## A use that fades its user out and lets it steer its glow to where it comes back (the owner,
## 2026-12-22, "Steer the glow"): a `FadeMove` whose glow is steered (`FadeMove`), run by
## the body's `FadeAway`. Refused to a body held still (dazed, frozen), one a card or a jump moves, and
## one that fades already.

@export var move: FadeMove = null


func refusal(body: Node2D) -> String:
	var actor := body as Actor
	if actor == null or actor.fade == null or actor.mover == null:
		return NO_BODY
	if actor.is_held() or not actor.fade.ready_for(move):
		return NOT_NOW
	return ""


func begin(body: Node2D) -> void:
	(body as Actor).fade.start(move)


func reach() -> float:
	return move.reach() if move != null else 0.0


func takes() -> float:
	return move.takes() if move != null else 0.0


func problems() -> PackedStringArray:
	if move == null:
		return PackedStringArray(["the vanish has no move: give it a FadeMove."])
	return move.problems()
