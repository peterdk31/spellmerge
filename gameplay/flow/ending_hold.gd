class_name EndingHold
extends RefCounted
## The run's ending as the game's (the wizard's castle CS9, docs/milestones/wizards-castle.md, "The ending"): the
## Favourite fell, and the wizard picks one of the party up. Counted in ticks, so it runs the same on every machine
## and in a replay. Flow's state (it holds one, as its `BossIntroHold`); what is seen is Feel's
## (gameplay/feel/ending/), told by the events alone, and nothing in the game reads his hand.
##
## - **It opens** (`open_with`) as the last boss falls: from that tick the run is won, whoever is down.
## - **For the first beat the game goes on** (`EndingBeats.FALLS`); then it stands (`Sim.stop(STOP)`, the picture
##   going on) to the end. A pause stops this too: its step runs through its own stop alone.
## - **Whom he takes** (`seat`): the first of `best` (the seats, the one that dealt most first) with a wizard here. One
##   that leaves gives its place to the next, told again.
## - **It is over** when its beats are, or a seat skips it (`ending_skip_requested`): Flow sends the party home.
## - **The farewell** (`open_with`'s `last`; docs/milestones/wizard-boss.md): after the wizard's own fall the party goes
##   down the hole by itself. The same table from `EndingBeats.FAREWELL` on: the game stands at once, and nobody is taken.
## - **A snapshot** restores its members; `rebuild_derived` tells it as it stands.

const EventsScript := preload("res://core/events/events.gd")

## The reason it stops the game.
const STOP: StringName = Sim.ENDING
const SEATS: int = 4

## Not state: the bus (set by Flow).
const DERIVED: Array[StringName] = [&"events"]

var events: EventsScript = null

var opened: bool = false
## Ticks since it opened.
var ticks: int = 0
## Whom he takes (-1: nobody is left).
var seat: int = -1
## The farewell, after the wizard's own fall.
var farewell: bool = false
## The seats that took part, the one that dealt most first.
var best: PackedInt32Array = PackedInt32Array()
## Where the run's last boss fell (the world's pixels).
var fell_at: Vector2 = Vector2.ZERO


## The run's last boss fell: it opens, with the seats in `here` (a bit each); `last`: the farewell, at `rate` ticks a second.
func open_with(here: int, last: bool = false, rate: int = 60) -> void:
	if opened:
		return
	opened = true
	farewell = last
	ticks = ceili(EndingBeats.start_of(EndingBeats.FAREWELL) * float(rate)) + 1 if last else 0
	seat = _first_of(here)
	_tell(true)


## Heard from the Run area as Flow asks (`run_best_told`).
func rank(seats: PackedInt32Array) -> void:
	best = seats.duplicate()


## A tick of it, `rate` a second, with the seats in `here` (a bit each) still playing. True when it is over.
func step(game: Sim, rate: int, here: int) -> bool:
	if not opened:
		return false
	var was: int = EndingBeats.beat_at(seconds(rate))
	ticks += 1
	var now: int = EndingBeats.beat_at(seconds(rate))
	if now > EndingBeats.FALLS and not game.stopped_for(STOP):
		game.stop(STOP)
	var taken: int = _first_of(here)
	if taken != seat:
		seat = taken
		_tell(false)
	elif now != was and events != null:
		events.ending_beat_told.emit(now)
	return seat < 0 or seconds(rate) >= EndingBeats.whole()


## How far into it the game is (seconds), at `rate` ticks a second.
func seconds(rate: int) -> float:
	return float(ticks) / float(rate)


## Over, or the run gone: the game goes on. One that never opened forgets where a boss fell, so the next run starts afresh.
func close(game: Sim) -> void:
	var was: bool = opened
	opened = false
	farewell = false
	ticks = 0
	seat = -1
	best = PackedInt32Array()
	fell_at = Vector2.ZERO
	if not was:
		return
	if game != null:
		game.go(STOP)
	if events != null:
		events.ending_closed.emit()


## Told as the snapshot has it: open, or not.
func rebuild_derived() -> void:
	if opened:
		_tell(false)
	elif events != null:
		events.ending_closed.emit()


func _first_of(here: int) -> int:
	for at in best:
		if at >= 0 and here & (1 << at) != 0:
			return at
	for at in SEATS:
		if here & (1 << at) != 0:
			return at
	return -1


func _tell(fresh: bool) -> void:
	if events != null:
		events.ending_opened.emit(seat, fell_at, ticks, fresh, farewell)
