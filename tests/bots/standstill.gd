extends RefCounted
## Tells when no bot of a playtest got anywhere for a minute (tests/bots/playtest.gd): where each is and
## what it wants, in a fight or out of one, and again each minute it goes on. A run whose bots waited for
## each other for good logged nothing more and read as a frozen game (seed 14, 2026-12-24).
##
##     for line in standstill.lines(wizards, wants, ticks):
##         print(line)

## Ticks (60 a second) without a bot leaving its spot before it is told, and between tellings.
const AGAIN: int = 3600
## A bot this near (pixels) where it stood is at the same spot: one pacing to and fro gets nowhere too.
const SPOT: float = 96.0

var _spots: PackedVector2Array = PackedVector2Array()
var _since: int = 0


## The lines to log at tick `ticks` (none but once each AGAIN ticks of a standstill): `wizards` by seat
## (null: none), and `wants`, asked for a seat only when it is told, what that bot is after. A downed
## wizard gets nowhere, wherever it crawls; with every one down, or none, it is no standstill.
func lines(wizards: Array[Actor], wants: Callable, ticks: int) -> PackedStringArray:
	var out := PackedStringArray()
	var up: int = 0
	var moved: bool = _spots.size() != wizards.size()
	for seat in wizards.size():
		var wizard: Actor = wizards[seat]
		if wizard == null or wizard.is_down():
			continue
		up += 1
		if not moved and wizard.global_position.distance_to(_spots[seat]) > SPOT:
			moved = true
	if moved or up == 0:
		_spots.resize(wizards.size())
		for seat in wizards.size():
			_spots[seat] = wizards[seat].global_position if wizards[seat] != null else Vector2.ZERO
		_since = ticks
		return out
	var still: int = ticks - _since
	if still == 0 or still % AGAIN != 0:
		return out
	out.append("STANDSTILL: no bot got anywhere for %d s (the game runs on)" % (still / 60))
	for seat in wizards.size():
		if wizards[seat] != null:
			out.append("STANDSTILL P%d%s at %s: %s" % [seat + 1, " (down)" if wizards[seat].is_down() else "", wizards[seat].global_position.round(), wants.call(seat)])
	return out
