class_name PolymorphKind
extends Resource
## What a body is turned into for a while (the Polymorph card's sheep; the owner, 2026-12-27), as data: how
## long, how it walks, and what is shown and heard. The body's part `Polymorph` runs it
## (gameplay/actor/polymorph.gd); a hit names it (`HitProfile.turns_into`), a card gives it to its hit
## (`CarrierCard.turns_into`).

## Seconds a body is it, and an elite.
@export var seconds: float = 5.0
@export var elite_seconds: float = 3.0
## Seconds after it in which nothing turns that body again.
@export var guard_seconds: float = 4.0
## The most it walks at (pixels a second), and the most it runs at, frightened (an AI's; at most RUN_MORE
## times the body's own speed).
@export var walk_speed: float = 36.0
@export var run_speed: float = 64.0
## The last seconds, in which it trembles: it is about to be itself again.
@export var warns: float = 0.8
## Shown and heard where it stands: as it turns, as it trembles, as it is itself again, and as a hit that
## cannot turn a body leaves only wool (a boss, one turned just now).
@export var turn_cue: StringName = &""
@export var warn_cue: StringName = &""
@export var back_cue: StringName = &""
@export var refused_cue: StringName = &""

const RUN_MORE: float = 1.3


## How fast a body whose own walk is `own` goes as it.
func pace_of(own: float, runs: bool) -> float:
	return minf(own * RUN_MORE, run_speed) if runs else minf(own, walk_speed)
