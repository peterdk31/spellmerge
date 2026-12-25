class_name BossJoins
extends RefCounted
## A biome's boss gate's invitation (open-world OW12, docs/milestones/open-world.md, decision 17: "a
## biome's boss gate pulls nobody by force"): Flow's state, as its doors are (`GatherDoors`); pure
## rules on it. Flow moves the bodies.
##
## - **The invitation** opens as a biome's boss gate opens (`open`): the gate brought in the wizards
##   at it (the standing wizards of its biome) and nobody else. Every other standing wizard is offered
##   to come (`offered`, the HUD's prompt, `boss_join_offered`) while the invitation stands, until
##   **the seal**: SEAL_SECONDS of the game stepping after the gate opened (the boss's intro, which
##   stops the game, is not counted: any player's A still moves it on).
## - **Taking it** (`take`, the command `boss_join_requested`, applied at the next tick's start): a
##   seat offered now wants to come (`wanted`), and Flow moves its wizard into the boss's room once
##   every piece round its spot is laid (OW10a's two steps: the target laid at a tick's boundary, the
##   move on a later tick, the same on every machine). A wish taken before the seal is kept past it
##   until its move is made; a seat whose wizard may no longer go (down, driving another body, in a
##   fight) is let go (`drop`). After the seal a take is refused.
## - **Who is offered** is Flow's (`may_join`, a callable of a seat): its own wizard standing and
##   driven, in no fight (`MapTeleport.may_go`), and not in the boss's room already.
## - **Nobody waits:** the invitation never holds the gate, the fight or any other wizard.
##
## The view is told each seat's offer as it changes (`boss_join_offered`), and every seat none as the
## biome goes and after a restore (`forget`). Never read back by the simulation.

const NONE: int = -1
const SEATS: int = 4
## How long the invitation stands after the gate opens, in seconds of the game stepping: the seal.
const SEAL_SECONDS: float = 10.0

## Not state: the bus (set by Flow) and what each seat was last told (only drawn).
const DERIVED: Array[StringName] = [&"events", &"_told"]

var events: EventBus = null
## The boss's room the invitation is for (NONE: none), and the seconds left before the seal (0 or
## less: sealed).
var room: int = NONE
var left: float = 0.0
## By seat: 1 while a taken invitation waits for its move.
var wanted: PackedByteArray = PackedByteArray([0, 0, 0, 0])
## By seat: whether it was last told it is offered (-1: nothing told yet).
var _told: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])


## The boss gate of room `boss_room` opened: the invitation stands for SEAL_SECONDS.
func open(boss_room: int) -> void:
	room = boss_room
	left = SEAL_SECONDS
	wanted.fill(0)


## No invitation (the biome left, a new one): nothing offered, nothing wanted.
func clear() -> void:
	room = NONE
	left = 0.0
	wanted.fill(0)


## True while the invitation stands (its seal not closed).
func is_open() -> bool:
	return room != NONE and left > 0.0


## True while seat `seat` is offered to come: the invitation stands, the seat may (`may_join`) and it
## has not taken it yet.
func offered(seat: int, may_join: Callable) -> bool:
	return is_open() and seat >= 0 and seat < SEATS and wanted[seat] == 0 and bool(may_join.call(seat))


## Seat `seat` takes the invitation (the command's): true when it was offered, its wish kept until
## its move is made. Refused (false) after the seal, or when the seat is not offered.
func take(seat: int, may_join: Callable) -> bool:
	if not offered(seat, may_join):
		return false
	wanted[seat] = 1
	return true


## Seat `seat`'s wish is done (its wizard moved in) or let go (it may no longer go).
func drop(seat: int) -> void:
	if seat >= 0 and seat < SEATS:
		wanted[seat] = 0


## True while any seat's wish waits for its move.
func any_wanted() -> bool:
	for seat in SEATS:
		if wanted[seat] != 0:
			return true
	return false


## One tick of `delta` seconds: the seal comes nearer; once it closed and no wish waits, the
## invitation is over.
func step(delta: float) -> void:
	if room == NONE:
		return
	left -= delta
	if left <= 0.0 and not any_wanted():
		room = NONE
		left = 0.0


## Each seat told whether it is offered now (`boss_join_offered`), where that changed: the boss's
## room and the seconds left before the seal (for the prompt's draining), or NONE when not.
func tell(may_join: Callable) -> void:
	for seat in SEATS:
		var now: int = 1 if offered(seat, may_join) else 0
		if now == _told[seat]:
			continue
		_told[seat] = now
		if events != null:
			events.boss_join_offered.emit(seat, room if now != 0 else NONE, maxf(left, 0.0) if now != 0 else 0.0)


## Every seat told it is offered nothing (the biome left, a snapshot restored): the next `tell` says
## each seat's again.
func forget() -> void:
	_told.fill(-1)
	if events != null:
		for seat in SEATS:
			events.boss_join_offered.emit(seat, NONE, 0.0)


## After a snapshot was restored: every seat told again at the next `tell`.
func rebuild_derived() -> void:
	forget()
