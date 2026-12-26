class_name UseEffect
extends Resource
## What using an item does to its user's body (`ItemUse.effect`; the owner's first two active relics,
## 2026-12-22): the base of every effect. **A new effect is a new script** in `gameplay/actor/uses/`
## that extends this, its numbers `@export`ed, and an item's use names one with its numbers: neither
## `ItemUse` nor the player controller learns of it.
##
##     class_name MendUse
##     extends UseEffect
##     func begin(body: Node2D) -> void:
##         (body as Actor).health.protect(seconds)
##
## The controller asks `refusal` first: with a reason, the use is refused with those words and nothing
## is spent. Else the item recharges (or is consumed) and `begin` starts the effect on the body, which
## runs it to its end by itself (its components' state): the effect goes on when the item is dropped,
## taken off or handed on meanwhile. The effect itself is read-only data and keeps nothing.

## Why a use is refused: this kind of body has no part that could do it, or it cannot now.
const NO_BODY: String = "This body cannot do that."
const NOT_NOW: String = "You can't do that right now."


## Why `body` (an `Actor`) cannot use it now, in words for its player; empty when it can.
func refusal(_body: Node2D) -> String:
	return ""


## Start it on `body`, which `refusal` had nothing against.
func begin(_body: Node2D) -> void:
	pass


## How far (pixels) whoever drives its user can take it while it is nowhere to be reached, 0 for an effect
## that takes it nowhere, and how many seconds that takes: an AI uses one only with a place to come back.
func reach() -> float:
	return 0.0


func takes() -> float:
	return 0.0


## What it does that no enemy may do (`RelicBase.foe_problems`), as "it ...", empty when any may use it.
func foe_problem() -> String:
	return ""


## What is wrong with its numbers, one line each (empty when it is fine).
func problems() -> PackedStringArray:
	return PackedStringArray()
