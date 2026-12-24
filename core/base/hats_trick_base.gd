class_name HatsTrickBase
extends TrickBase
## The three hats' numbers (docs/milestones/magician.md, "Three hats"): a round a row of `swaps`, each
## faster. Played by Flow's `HatsTrick` and `TrickRooms`; the view reads `swap_seconds` and
## `swap_pauses` to move the hats.

## The most moves a round may have (the state's row a round).
const MOST_SWAPS: int = 16

## By round: how many moves, the seconds each takes and the rest after each.
@export var swaps: PackedInt32Array = PackedInt32Array([5, 7, 9])
@export var swap_seconds: PackedFloat32Array = PackedFloat32Array([0.55, 0.42, 0.32])
@export var swap_pauses: PackedFloat32Array = PackedFloat32Array([0.14, 0.0, 0.0])
## The first round whose moves may be a ring of all three hats, and how often one is.
@export var rings_from: int = 2
@export_range(0.0, 1.0, 0.01) var ring_share: float = 0.3
@export_group("Its times (seconds)")
## The drum roll with every standing player in the room, and the most of it while somebody is away.
@export var roll_seconds: float = 3.0
@export var roll_most: float = 10.0
## The star shown and put under its hat; the most a pick takes; how long everybody stands at a hat for
## it to be over at once; the hats lifted.
@export var hide_seconds: float = 2.4
@export var pick_seconds: float = 6.0
@export var settle_seconds: float = 1.0
## The least a pick takes, so nobody still at the last round's hat has chosen before they looked.
@export var pick_least: float = 2.5
@export var reveal_seconds: float = 2.4
## From the last hats lifted to what the trick gives: the hats fly home, then the cannons.
@export var finale_seconds: float = 1.7


func rounds() -> int:
	return swaps.size()


## One move of round `of_round` and the rest after it, in seconds.
func move_seconds(of_round: int) -> float:
	return swap_seconds[of_round] + swap_pauses[of_round]


func problems() -> PackedStringArray:
	var found: PackedStringArray = super()
	if swaps.is_empty() or swap_seconds.size() != swaps.size() or swap_pauses.size() != swaps.size():
		found.append("%s: swaps, swap_seconds and swap_pauses are a row a round, one at least." % id)
	for at in swaps.size():
		if swaps[at] < 1 or swaps[at] > MOST_SWAPS:
			found.append("%s: round %d has %d moves; 1 to %d." % [id, at + 1, swaps[at], MOST_SWAPS])
	for seconds: float in swap_seconds:
		if seconds <= 0.0:
			found.append("%s: a move takes no time." % id)
	if coins.size() != rounds():
		found.append("%s: coins is a row for 0 to %d right." % [id, rounds() - 1])
	for seconds: float in [roll_seconds, hide_seconds, pick_seconds, settle_seconds, reveal_seconds, finale_seconds]:
		if seconds <= 0.0:
			found.append("%s: a phase takes no time." % id)
	if pick_least > pick_seconds:
		found.append("%s: pick_least is over pick_seconds." % id)
	if roll_most < roll_seconds:
		found.append("%s: roll_most is under roll_seconds." % id)
	return found
