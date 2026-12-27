class_name EndingBeats
extends RefCounted
## The run's last pictures and how long each stands (the wizard's castle CS9, docs/milestones/wizards-castle.md,
## "The ending"): the one table Flow counts by (`EndingHold`, in ticks) and Feel draws by (gameplay/feel/ending/).

## In order. FALLS: the Favourite lies as it fell, and the game still goes. From SHADOW on the game stands: the
## hand's shadow comes; it FEELS over the carpet; PATS the Favourite; TAKES the one it came for; LIFTS them; his FACE;
## he DROPS the Favourite down the hole; the CREDITS as it falls; the BOTTOM it lies at.
enum { FALLS, SHADOW, FEELS, PATS, TAKES, LIFTS, FACE, DROPS, CREDITS, BOTTOM }
## Seconds each stands, by its number.
const SECONDS: Array[float] = [3.0, 3.0, 4.6, 4.2, 3.2, 4.0, 5.6, 4.6, 22.0, 5.4]
## The farewell (docs/milestones/wizard-boss.md: he is dead, and nobody picks anybody up) is the same table from here on:
## the party goes down the hole by itself, in the time DROPS has; the CREDITS as it falls; the BOTTOM it lands on.
const FAREWELL: int = DROPS
## Seconds into FACE he says "Huh. Still works.", and into BOTTOM his "Oops." comes down the hole.
const HE_SAYS: float = 3.0
const OOPS: float = 0.95


## The beat an ending starts at: the FAREWELL's, or the first.
static func first_of(farewell: bool) -> int:
	return FAREWELL if farewell else FALLS


## Seconds from the ending's first moment to `beat`'s (to its very end for a beat past the last).
static func start_of(beat: int) -> float:
	var sum: float = 0.0
	for at in mini(beat, SECONDS.size()):
		sum += SECONDS[at]
	return sum


## All of it (seconds).
static func whole() -> float:
	return start_of(SECONDS.size())


## The beat `seconds` in (the last from its start on).
static func beat_at(seconds: float) -> int:
	var left: float = seconds
	for at in SECONDS.size():
		left -= SECONDS[at]
		if left < 0.0:
			return at
	return SECONDS.size() - 1


## How far into its beat `beat` the ending is `seconds` in (0 to 1).
static func share_of(beat: int, seconds: float) -> float:
	return clampf((seconds - start_of(beat)) / SECONDS[beat], 0.0, 1.0)
