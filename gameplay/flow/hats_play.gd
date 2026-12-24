class_name HatsPlay
extends TrickPlay
## The three hats as they are played (docs/milestones/magician.md, "Three hats"; `HatsTrickBase`), the rolls
## `HatsTrick`'s. A round is HIDE (the star under a hat), SHUFFLE (the round's moves, one after another),
## PICK and REVEAL. A player picks by standing before a hat (`TrickLook.PICK_AREA`), and may change until
## the time is up; any number may share one. A pick is over at once when every standing player near has
## been before a hat for `settle_seconds` (`pick_least` into it at the earliest); a round nobody picks in
## ends the trick.

## By trick: its round, the place the star went under, and how many moves of the shuffle were told.
var rounds: PackedByteArray = PackedByteArray()
var stars: PackedByteArray = PackedByteArray()
var begun: PackedByteArray = PackedByteArray()
## By trick, MOST_SWAPS each: the round's moves (0 past them), and how many it has.
var moves: PackedByteArray = PackedByteArray()
var move_counts: PackedByteArray = PackedByteArray()


func fresh(count: int) -> void:
	rounds.resize(count)
	rounds.fill(0)
	stars.resize(count)
	stars.fill(TrickLook.MIDDLE)
	begun.resize(count)
	begun.fill(0)
	moves.resize(count * HatsTrickBase.MOST_SWAPS)
	moves.fill(0)
	move_counts.resize(count)
	move_counts.fill(0)


func begin(tricks: TrickRooms, trick: int, _driven: Array[Node2D], game: Sim) -> void:
	_begin_round(tricks, trick, 0, game)


func step(tricks: TrickRooms, trick: int, delta: float, driven: Array[Node2D], game: Sim) -> bool:
	var rules := tricks.rules_of(trick) as HatsTrickBase
	var now: float = tricks.seconds[trick]
	match tricks.phases[trick]:
		TrickLook.Phase.HIDE:
			if now >= rules.hide_seconds:
				begun[trick] = 0
				tricks.go_to(trick, TrickLook.Phase.SHUFFLE)
		TrickLook.Phase.SHUFFLE:
			var at: int = floori(now / rules.move_seconds(rounds[trick]))
			if at >= move_counts[trick]:
				tricks.go_to(trick, TrickLook.Phase.PICK)
			elif at != begun[trick]:
				begun[trick] = at
				tricks.tell(trick)
		TrickLook.Phase.PICK:
			var here: int = tricks.read_places(trick, driven, false)
			tricks.settled[trick] = tricks.settled[trick] + delta if here > 0 and here == tricks.standing(trick, driven) else 0.0
			if now >= rules.pick_seconds or (now >= rules.pick_least and tricks.settled[trick] >= rules.settle_seconds):
				_score(tricks, trick)
				tricks.go_to(trick, TrickLook.Phase.REVEAL)
		TrickLook.Phase.REVEAL:
			if now >= rules.reveal_seconds:
				if tricks.nobody_placed(trick) or rounds[trick] + 1 >= rules.rounds():
					return true
				_begin_round(tricks, trick, rounds[trick] + 1, game)
	return false


func gives(tricks: TrickRooms, trick: int, seat: int) -> int:
	var rules := tricks.rules_of(trick) as HatsTrickBase
	var right: int = tricks.rights_of(trick)[seat]
	if right >= rules.rounds():
		return A_PICK
	return rules.coins[right] if tricks.played_of(trick)[seat] != 0 else 0


func round_of(trick: int) -> int:
	return rounds[trick]


func star_of(trick: int) -> int:
	return stars[trick]


## Trick `trick`'s moves of this round.
func moves_of(trick: int) -> PackedByteArray:
	var first: int = trick * HatsTrickBase.MOST_SWAPS
	return moves.slice(first, first + move_counts[trick])


## The place whose hat holds the star, once the round's shuffle is over.
func star_place(trick: int) -> int:
	return TrickLook.place_after(stars[trick], moves_of(trick), move_counts[trick])


func _begin_round(tricks: TrickRooms, trick: int, number: int, game: Sim) -> void:
	var room: int = tricks.room_of(trick)
	rounds[trick] = number
	stars[trick] = HatsTrick.star(game, room, number)
	var row: PackedByteArray = HatsTrick.moves(game, room, number, tricks.rules_of(trick) as HatsTrickBase)
	move_counts[trick] = row.size()
	for at in row.size():
		moves[trick * HatsTrickBase.MOST_SWAPS + at] = row[at]
	tricks.clear_places(trick)
	tricks.go_to(trick, TrickLook.Phase.HIDE)


func _score(tricks: TrickRooms, trick: int) -> void:
	var star: int = star_place(trick)
	for seat in TrickRooms.SEATS:
		var place: int = tricks.picks[trick * TrickRooms.SEATS + seat]
		if place != TrickLook.NONE:
			tricks.played[trick * TrickRooms.SEATS + seat] = 1
		if place == star:
			tricks.right[trick * TrickRooms.SEATS + seat] += 1
