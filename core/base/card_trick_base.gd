class_name CardTrickBase
extends TrickBase
## The card trick's numbers (docs/milestones/magician.md, "A card in the hat"): a player gives him one card
## of their bag and one of six things comes out of his hat (`TrickLook.Way`). Played by Flow's `CardPlay`;
## what comes out is the Rewards area's (`CardHat`).

## How long he waits for the next card, from the last given (or his beginning), and how much longer at most
## while somebody who has not had a turn stands at the hat.
@export var wait_seconds: float = 20.0
@export var choosing_seconds: float = 20.0
## How long he takes over one card, from its going in to what came out lying in its owner's bag to see.
@export var show_seconds: float = 2.8


func problems() -> PackedStringArray:
	var found: PackedStringArray = super()
	for seconds: float in [wait_seconds, choosing_seconds, show_seconds]:
		if seconds <= 0.0:
			found.append("%s: a time of 0 or less." % id)
	return found
