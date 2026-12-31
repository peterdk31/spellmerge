class_name JourneyHold
extends RefCounted
## The game stands while the party's way from one place of a chamber run to the next is seen
## (docs/milestones/journey-map.md). Flow's state, beside its `BossIntroHold`: only commands and the game's own
## count of ticks move it, so on every machine and in a replay it opens and closes on the same ticks.
##
## - **It opens** (`begin`) on the tick the party arrives in a later place than the one it left, the views still
##   dark, when the run waits for screens at all (`SessionRules.screen_waits`; off for automation): the game stops
##   (`Sim.stop(Sim.JOURNEY)`, whose picture runs on, so the new place's first looks are drawn behind it).
## - **It closes** when any seat with a wizard says it has seen it (`walked`, the command
##   `journey_walked_requested`), after MOST ticks with no word, when no wizard is left (`watch`), or with the run
##   (`clear`).
## - **A run's start, and a saved run gone on with,** open nothing: the world waits for its screens anyway
##   (`ScreenWait`). The view is only told where the party stands (`tell_start`).
## - **The view** is told `journey_opened` and `journey_closed`, and never read back. After a restore it is told
##   again, not fresh.

const EventsScript := preload("res://core/events/events.gd")
const TickScript := preload("res://core/sim/tick.gd")

const NONE: int = -1
## Ticks (at 60 a second; `Tick.at_rate`) it stands at most: twenty seconds, past any walk.
const MOST: int = 1200

## Not state: the bus and the question which staffs the party holds (set by Flow).
const DERIVED: Array[StringName] = [&"events", &"staffs_held"]

var events: EventsScript = null
## The staffs in the party's hands now, as `staffs_of` gives them: for the view alone.
var staffs_held: Callable = func() -> Array[StringName]: return []
## True while it is open (the game stands stopped for `Sim.JOURNEY`).
var opened: bool = false
## The run's places in their order, by biome id, and the places the party left and came to.
var places: Array[StringName] = []
var from: int = NONE
var to: int = NONE
## Ticks it has stood.
var stood: int = 0


## The run's places in the order they are walked.
static func places_of(map: BiomeMap) -> Array[StringName]:
	var out: Array[StringName] = []
	for place in map.biome_count():
		out.append(map.biome_id_of(map.first_room(place)))
	return out


## The party came from room `left` to room `room` of `map`, on `game` (the run's sim). True when it opened: only
## into a later place.
func begin(map: BiomeMap, left: int, room: int, game: Sim) -> bool:
	if opened or game == null or game.rules.screen_waits == 0 or map.biome_of(room) <= map.biome_of(left):
		return false
	places = places_of(map)
	from = map.biome_of(left)
	to = map.biome_of(room)
	stood = 0
	opened = true
	game.stop(Sim.JOURNEY)
	_tell(true)
	return true


## A chamber run of `map` begins in place `place` (`fresh`: a new run, its first steps; else a saved one goes on), each
## seat bringing the staff of `staffs` (`staffs_of`).
func tell_start(map: BiomeMap, place: int, fresh: bool, staffs: Array[StringName], game: Sim) -> void:
	if events != null and game != null and game.rules.screen_waits != 0 and map is ChamberMap:
		events.journey_opened.emit(places_of(map), NONE if fresh else place, place, true, staffs)


## By seat, the first staff in hand of its loadout in `party`, else `plain` (at a run's start, what a seat that brings
## nothing is given).
static func staffs_of(party: PartyLoadout, seats: int, plain: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for seat in seats:
		var brought: PlayerLoadout = party.of(seat) if party != null else null
		var staff: StringName = plain
		if brought != null:
			for number: int in brought.hands():
				if number != PlayerLoadout.NO_STAFF:
					staff = brought.staff_id(number)
					break
		out.append(staff)
	return out


## Seat `seat`'s machine has shown the way to place `place` (`wizards`: the seats with one, a bit each). True
## when it closed.
func walked(seat: int, place: int, wizards: int, game: Sim) -> bool:
	if not opened or place != to or seat < 0 or seat >= 31 or wizards & (1 << seat) == 0:
		return false
	return clear(game)


## A tick through its own stop: with no wizard left, or after MOST, it closes. True when it did.
func watch(wizards: int, game: Sim) -> bool:
	if not opened:
		return false
	stood += 1
	if wizards != 0 and stood < TickScript.at_rate(MOST):
		return false
	return clear(game)


## Closed (nothing when it is not open): the stop let go and the view told. True when it was open.
func clear(game: Sim) -> bool:
	if not opened:
		return false
	opened = false
	places.clear()
	from = NONE
	to = NONE
	stood = 0
	if game != null:
		game.go(Sim.JOURNEY)
	if events != null:
		events.journey_closed.emit()
	return true


## After a snapshot was restored: told as it stands.
func rebuild_derived() -> void:
	if opened:
		_tell(false)
	elif events != null:
		events.journey_closed.emit()


func _tell(fresh: bool) -> void:
	if events != null:
		events.journey_opened.emit(places.duplicate(), from, to, fresh, staffs_held.call())
