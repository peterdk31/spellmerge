class_name HatsTrick
extends RefCounted
## The three hats' rolls (the Magician, docs/milestones/magician.md, "Three hats"): pure rules, the
## run's chance under PURPOSE keyed by the trick's room, every roll of a round at a counter of its own,
## so nothing shifts another roll. The shuffle is honest: the star stays under its hat, and every move
## is one the players can follow (`TrickLook`'s moves).

const PURPOSE: StringName = &"trick"
## A round's counters: the star's hat, then two for each move.
const ROUND_STRIDE: int = 64


## The place the star goes under in round `of_round` (no game: the first, tests of the rules alone).
static func star(game: Sim, room: int, of_round: int) -> int:
	return game.chance_int(PURPOSE, room, of_round * ROUND_STRIDE, TrickLook.HATS) if game != null else 0


## Round `of_round`'s moves by `rules`: a swap never undoes the one before it.
static func moves(game: Sim, room: int, of_round: int, rules: HatsTrickBase) -> PackedByteArray:
	var out := PackedByteArray()
	var last: int = TrickLook.NONE
	for at in rules.swaps[of_round]:
		var counter: int = of_round * ROUND_STRIDE + 1 + at * 2
		var move: int = 0
		if of_round >= rules.rings_from and game != null and game.chance(PURPOSE, room, counter) < rules.ring_share:
			move = TrickLook.RING_ON if game.chance_int(PURPOSE, room, counter + 1, 2) == 0 else TrickLook.RING_BACK
			# Never the ring that takes back the last one.
			if last >= TrickLook.RING_ON and move != last:
				move = last
		else:
			var pairs: int = TrickLook.PAIRS.size()
			var fresh: bool = last < 0 or last >= pairs
			var pick: int = game.chance_int(PURPOSE, room, counter + 1, pairs if fresh else pairs - 1) if game != null else 0
			move = pick if fresh else (last + 1 + pick) % pairs
		out.append(move)
		last = move
	return out
