class_name ShotShatter
extends Resource
## How shots break: a boss's as a phase clears the air (`PhaseLook.shatter`, with `EnemyPhase.clears_air`) or as it falls
## (`EnemyBase.shatter`), what the fallen left as a room is won (gameplay/flow, `ClearedAir`), and what a use breaks (`BreakShotsUse`). They have
## left the game at once and hurt nobody; what is seen of them stops where it is, pales and cracks, and bursts into
## shards of its own colour, the ones nearest the body first (`ShotBreaks`; Feel's `shatter_looks.gd` draws it).

## Seconds from the clearing until the first ones burst: they stop, pale and crack meanwhile.
@export_range(0.1, 2.0, 0.01) var hold: float = 0.3
## Seconds from the first burst until the farthest one's.
@export_range(0.0, 3.0, 0.01) var spread: float = 0.5
## One sound for all of them, from the body, as the clearing starts; none is heard where no shot broke (empty: none).
@export var sound: StringName = &""


## What is wrong with it, in words (empty: nothing).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if not is_finite(hold) or hold <= 0.0 or not is_finite(spread) or spread < 0.0:
		found.append("hold %s (above 0), spread %s (0 or more)." % [hold, spread])
	return found
