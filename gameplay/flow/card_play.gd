class_name CardPlay
extends TrickPlay
## A card in the hat as it is played (docs/milestones/magician.md, "A card in the hat"; `CardTrickBase`):
## each player may give one card a visit, in any order. Who has had a turn and when it is over is here; the
## hat itself, what may be given and what comes out are the Rewards area's (`CardHat`), told who may still
## give (`card_hat_told`) and answering each card given (`card_given`, `gave`).
##
## It is over once every player standing in the room has had a turn, or `wait_seconds` after the last card; who
## stands at the hat without having had theirs holds that for `choosing_seconds` at most. It never ends
## before he has shown what came out.
##
## **State** (Flow's), by trick: how many cards were given, the phase's second of the last, the one until
## which he is busy showing, and the seats the hat is open to (a bit each).

var given: PackedInt32Array = PackedInt32Array()
var given_at: PackedFloat32Array = PackedFloat32Array()
var busy_until: PackedFloat32Array = PackedFloat32Array()
var open_to: PackedInt32Array = PackedInt32Array()


func fresh(count: int) -> void:
	given.resize(count)
	given.fill(0)
	given_at.resize(count)
	given_at.fill(0.0)
	busy_until.resize(count)
	busy_until.fill(0.0)
	open_to.resize(count)
	open_to.fill(0)


func begin(tricks: TrickRooms, trick: int, _driven: Array[Node2D], _game: Sim) -> void:
	tricks.clear_places(trick)
	tricks.go_to(trick, TrickLook.Phase.CARD)
	_open_hat(tricks, trick)


func step(tricks: TrickRooms, trick: int, _delta: float, driven: Array[Node2D], _game: Sim) -> bool:
	var rules := tricks.rules_of(trick) as CardTrickBase
	var now: float = tricks.seconds[trick]
	_open_hat(tricks, trick)
	if now < busy_until[trick]:
		return false
	var waiting: bool = false
	var choosing: bool = false
	for seat in TrickRooms.SEATS:
		var body: Actor = tricks.body_of(trick, driven, seat)
		if body != null and tricks.played[trick * TrickRooms.SEATS + seat] == 0:
			waiting = true
			choosing = choosing or TrickLook.at_hat(body.local_place(), tricks.middle_of(trick))
	var until: float = given_at[trick] + rules.wait_seconds + (rules.choosing_seconds if choosing else 0.0)
	if now < until and (waiting or given[trick] == 0):
		return false
	# Shut before the end, so no card is given into it.
	open_to[trick] = 0
	_tell_hat(tricks, trick, 0)
	return true


## Seat `seat` gave a card in room `room` and `way` (`TrickLook.Way`) came of it (`card_given`).
func gave(tricks: TrickRooms, room: int, seat: int, way: int) -> void:
	var trick: int = tricks.trick_of(room)
	if trick < 0 or seat < 0 or seat >= TrickRooms.SEATS or tricks.phases[trick] != TrickLook.Phase.CARD:
		return
	var now: float = tricks.seconds[trick]
	given[trick] += 1
	given_at[trick] = now
	# One after the other, however many give at once.
	busy_until[trick] = maxf(busy_until[trick], now) + (tricks.rules_of(trick) as CardTrickBase).show_seconds
	tricks.played[trick * TrickRooms.SEATS + seat] = 1
	tricks.right[trick * TrickRooms.SEATS + seat] = 0 if way == TrickLook.Way.RABBIT else 1
	tricks.tell(trick)
	_open_hat(tricks, trick)


## Nothing at the end: what came out of the hat is all it gives.
func gives(_tricks: TrickRooms, _trick: int, _seat: int) -> int:
	return 0


func round_of(trick: int) -> int:
	return given[trick]


## The hat as it was last said, while he plays: before and after that he has none.
func tell(tricks: TrickRooms, trick: int) -> void:
	if tricks.phases[trick] == TrickLook.Phase.CARD:
		_tell_hat(tricks, trick, open_to[trick])


## The hat is open to every seat that has not had its turn (one somebody left and another took has it anew):
## told as that changes.
func _open_hat(tricks: TrickRooms, trick: int) -> void:
	var seats: int = 0
	for seat in TrickRooms.SEATS:
		if tricks.played[trick * TrickRooms.SEATS + seat] == 0:
			seats |= 1 << seat
	if seats != open_to[trick]:
		open_to[trick] = seats
		_tell_hat(tricks, trick, seats)


func _tell_hat(tricks: TrickRooms, trick: int, seats: int) -> void:
	if tricks.events != null:
		tricks.events.card_hat_told.emit(tricks.room_of(trick), tricks.middle_of(trick), seats)
