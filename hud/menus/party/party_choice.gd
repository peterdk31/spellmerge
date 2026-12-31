extends RefCounted
## Who plays which wizard as a saved run goes on (run saves RS6; the owner, 2026-12-30: "When a player joins he can
## scroll through the available wizards and select one to play. If none are available, a new one is created"). The
## rules of the party screen (`party_screen.gd`), with nothing drawn and no input read.
##
## Each seat is away, choosing, or has picked: a saved wizard (then no other seat's to pick) or, only while none is
## to be had, a new one. The run can start once somebody has joined and nobody still chooses.

const SEATS: int = 4
## What a seat has picked, when no saved wizard (0 to 3).
const AWAY: int = PartyTold.AWAY
const CHOOSING: int = PartyTold.CHOOSING
const NEW: int = PartyTold.NEW

## The saved wizards, by their seat (null: none).
var wizards: Array[KeptWizard] = []
## By seat, the wizard picked, or AWAY, CHOOSING, NEW.
var picked: PackedInt32Array = PackedInt32Array([AWAY, AWAY, AWAY, AWAY])


func _init(saved: Array[KeptWizard]) -> void:
	wizards = saved
	while wizards.size() < SEATS:
		wizards.append(null)


func join(seat: int) -> void:
	if picked[seat] == AWAY:
		picked[seat] = CHOOSING
		_settle()


func leave(seat: int) -> void:
	picked[seat] = AWAY


## Seat `seat` picks saved wizard `wizard`: false when it does not choose, or another had it first.
func pick(seat: int, wizard: int) -> bool:
	if picked[seat] != CHOOSING or not _is_free(wizard):
		return false
	picked[seat] = wizard
	_settle()
	return true


## Seat `seat` goes back a step: from its pick to choosing, from choosing (or a new wizard with none to be had) away.
func back(seat: int) -> void:
	if picked[seat] == AWAY:
		return
	picked[seat] = AWAY if leaves_by_back(seat) else CHOOSING


## Whether going back a step takes seat `seat` off its spot.
func leaves_by_back(seat: int) -> bool:
	return picked[seat] == CHOOSING or (picked[seat] == NEW and not _any_free())


## The wizards nobody has picked, by seat (null: not to be had).
func to_be_had() -> Array[KeptWizard]:
	var out: Array[KeptWizard] = []
	for wizard in SEATS:
		out.append(wizards[wizard] if _is_free(wizard) else null)
	return out


func is_in(seat: int) -> bool:
	return picked[seat] != AWAY


func has_picked(seat: int) -> bool:
	return is_in(seat) and picked[seat] != CHOOSING


func is_anybody_in() -> bool:
	return picked.count(AWAY) < SEATS


## `without`: the seats (a bit each) that may be left behind when they still choose.
func can_start(without: int = 0) -> bool:
	var ready: bool = false
	for seat in SEATS:
		if picked[seat] == CHOOSING and without & (1 << seat) == 0:
			return false
		ready = ready or has_picked(seat)
	return ready


## By seat, the seat its player plays from: its wizard's; a new wizard's is one no saved wizard has, its own where it
## can be (AWAY: nobody there).
func seats() -> PackedInt32Array:
	var to := PackedInt32Array([AWAY, AWAY, AWAY, AWAY])
	for seat in SEATS:
		if picked[seat] >= 0:
			to[seat] = picked[seat]
		elif picked[seat] == NEW and wizards[seat] == null:
			to[seat] = seat
	for seat in SEATS:
		if picked[seat] == NEW and to[seat] == AWAY:
			for other in SEATS:
				if wizards[other] == null and not to.has(other):
					to[seat] = other
					break
	return to


## With no wizard left, who still chooses gets a new one.
func _settle() -> void:
	if _any_free():
		return
	for seat in SEATS:
		if picked[seat] == CHOOSING:
			picked[seat] = NEW


func _any_free() -> bool:
	return range(SEATS).any(_is_free)


func _is_free(wizard: int) -> bool:
	return wizard >= 0 and wizard < SEATS and wizards[wizard] != null and not picked.has(wizard)
