class_name PuzzleDice
extends RefCounted
## One puzzle's rolls (open-world OW6): the run's chance under PURPOSE, keyed by its room, each roll
## counted on from 0, so a puzzle's rolls never shift another's or any other roll (core/sim/README.md,
## "Chance"). Rolled as its biome begins, from the same seed always the same. With no game, every roll is
## its lowest (tests of the rules alone).

## The rolls' purpose.
const PURPOSE: StringName = &"puzzle"

var game: Sim = null
var key: int = 0
## The rolls made so far (the next one's counter).
var count: int = 0


static func of(of_game: Sim, of_key: int) -> PuzzleDice:
	var dice := PuzzleDice.new()
	dice.game = of_game
	dice.key = of_key
	return dice


## A whole number from 0 to `limit` - 1 (0 for `limit` under 2).
func below(limit: int) -> int:
	count += 1
	if game == null or limit < 2:
		return 0
	return game.chance_int(PURPOSE, key, count - 1, limit)


## True by `share` (0 to 1).
func by(share: float) -> bool:
	count += 1
	if game == null:
		return false
	return game.chance(PURPOSE, key, count - 1) < share


## `items` shuffled in place (a roll a swap, from the back).
func shuffle(items: PackedInt32Array) -> void:
	for at in range(items.size() - 1, 0, -1):
		var other: int = below(at + 1)
		var kept: int = items[at]
		items[at] = items[other]
		items[other] = kept
