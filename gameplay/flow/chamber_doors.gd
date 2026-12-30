class_name ChamberDoors
extends RefCounted
## A chamber run's doors, the walk-in vote at them and the move to the next room (step CH1d of
## docs/milestones/chamber-runs.md, "Doors" and "The vote"). Flow's state (it holds one, as it holds its
## `GatherDoors`); on a map that is no `ChamberMap` it holds nothing (`is_on` false) and Flow never steps
## it.
##
## - **The party is in one room** (`room`). Its doors (`ChamberMap.doors_from`) are shut until the room
##   is cleared (`RoomLife.CLEARED`: a room with no fight as it is entered), then lit, all at once. The
##   Magician's are lit while his trick waits too (`step`'s `passable`), and dark while it is played.
## - **At a door** is on its zone: the floor just inside the lip at the door's socket, the mouth wide and
##   ZONE_DEPTH deep. A wizard's own body counts, where it stands (a seat driving another body too), and
##   only while present (`Actor.is_present`). **Standing** is not downed: a wizard falling, materializing
##   or gone stands, at no door.
## - **The count** runs while at least half of the standing wizards, rounded up, are at lit doors: for
##   `vote_seconds` of the room's kind. Below that it stops, and starts again from the whole count.
##   Changing doors keeps it. Once every standing wizard has been at a door for SETTLE_SECONDS on end it
##   is over at once.
## - **A revive holds it:** neither time moves while a downed wizard's revive gets on
##   (`Downed.revive_progress` grew since the last tick: a teammate stands by it).
## - **The door chosen** is the one with the most wizards; a tie goes to the one stood at first (the
##   earliest tick one of its wizards stepped onto it and stayed), then to the lower door number. It stays
##   chosen while the views darken and the next room is laid (`MoveFade`, Flow's `_ready_to_move`).
## - **The move** (`go`) takes every wizard, standing or downed, wherever it is: each goes back to its
##   own body, what the party cast is ended quietly (`Spells.clear_air`: shots, totems, walls), and each
##   is put beside the next room's entrance, a standing one materializing there (`MapTeleport.arrive`).
##   A wizard's souls are put at its feet (`_bring_souls`); what lies on the floor stays behind, but a reward not yet
##   picked, which waits for its player (`chamber_left`, Rewards'). A foe possessed gets its own
##   controller back and rests in the room left.
## - **Only the party's room is laid**, and from the dark of a move the next (`held_pieces`): the room left
##   is freed as the party goes, whoever is still in it resting there (dormant pieces).
## - **The view** is told the party's doors as they change (`chamber_door_shown`) and the count
##   (`chamber_vote_shown`), and door NONE when they are forgotten (the next room, the run gone, a
##   restore). Never read back by the simulation.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const DownedScript := preload("res://gameplay/player/downed.gd")

const SEATS: int = ActorsScript.SEATS
## No room, no door; no count running (`left`).
const NONE: int = -1
const STOPPED: float = -1.0
## How long a count runs: in a room of a fight, a chest or nothing; in one whose special fills keep
## players busy (a shop, a Spellmerger, a rest room's fountain); and how long every standing wizard is
## at a door before it is over at once.
const VOTE_SECONDS: float = 8.0
const BREATHER_SECONDS: float = 20.0
const SETTLE_SECONDS: float = 1.0
## How deep a door's zone reaches into its room from the lip, in pixels.
const ZONE_DEPTH: float = 40.0
## Where the party arrives: this far inside the entrance's socket, each seat this far off the middle.
const ARRIVE_IN: float = 40.0
const ARRIVE_SPREAD: float = 12.0
## The clear ground an arriving wizard is put on, round its middle.
const ARRIVE_GROUND: float = 8.0
## The steps the count is told to the view in.
const COUNT_STEPS: int = 32

## Not state: the bus and the rooms' kinds (Flow's), the map (`BiomeWorld`'s), the party's room's doors and
## how long a count runs in it, read from them, and what the view was last told.
const DERIVED: Array[StringName] = [&"events", &"kind_of", &"_seconds", &"_map", &"_here", &"_zones", &"_ways", &"_shown", &"_count_told"]

var events: EventsScript = null
## The kind of a room (a room to its RoomKind, null for none): Flow's.
var kind_of: Callable = Callable()
## The room the party is in (NONE: no chamber map).
var room: int = NONE
## By seat: the lit door its wizard is at (NONE: none), and the tick (`clock`) it stepped onto it.
var at_door: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])
var since: PackedInt64Array = PackedInt64Array([0, 0, 0, 0])
## Ticks stepped in this run.
var clock: int = 0
## Seconds left of the count (STOPPED: none running), and how long every standing wizard has been at a door.
var left: float = STOPPED
var settled: float = 0.0
## The door the vote chose, until the party went through it (NONE: none yet).
var chosen: int = NONE
## The room the party is about to be moved to, laid from when its views are dark (NONE: none yet).
var ahead: int = NONE
## By seat: how far its wizard's revive had got at the last tick.
var revive_seen: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _map: ChamberMap = null
## How long a count runs in the party's room (`vote_seconds`).
var _seconds: float = VOTE_SECONDS
## The party's room's doors, each one's zone in the world and the way out through it.
var _here: PackedInt32Array = PackedInt32Array()
var _zones: Array[Rect2] = []
var _ways: PackedVector2Array = PackedVector2Array()
## What the view was told of each of `_here` (NONE: nothing yet), and of the count.
var _shown: PackedInt32Array = PackedInt32Array()
var _count_told: Vector3i = Vector3i(NONE, 0, 0)


## How long a count runs in a room of `kind` (null: as a fight's).
static func vote_seconds(kind: RoomKind) -> float:
	return BREATHER_SECONDS if kind != null and not kind.special_fills().is_empty() else VOTE_SECONDS


## A world is laid (`world`): the party stands in its first room. Nothing on a map that is no ChamberMap.
func begin(world: BiomeWorld) -> void:
	clear()
	if world.map is ChamberMap:
		_arrive_in(EventsScript.FIRST_ROOM, world)


## No chamber run: nothing is held, the view told its doors are gone.
func clear() -> void:
	clock = 0
	at_door.fill(NONE)
	since.fill(0)
	revive_seen.fill(0.0)
	room = NONE
	_stop()
	_know(null)
	_forget(false)


## True in a chamber run.
func is_on() -> bool:
	return room != NONE


## True when room `room_cleared`, cleared, may open the portal home: on a chamber map only one with no
## door onward.
func may_end_in(room_cleared: int) -> bool:
	return _map == null or _map.is_end(room_cleared)


## One tick in the party's room: the wizards at its doors read, the count moved on by `delta`, the view
## told. The door the party is to go through now, or NONE. `passable`: the party may go on though the room
## is not cleared.
func step(delta: float, party: Array[Node2D], life: RoomLife, passable: bool = false) -> int:
	clock += 1
	var lit: bool = passable or life.has(room, RoomLife.CLEARED)
	var standing: int = 0
	var gathered: int = 0
	var held: bool = false
	var voters: int = 0
	for wizard: Node2D in party:
		var actor: Actor = _wizard(wizard)
		var seat: int = _seat_of(actor)
		if seat == NONE:
			continue
		held = _revive_gets_on(actor, seat) or held
		if actor.is_downed():
			continue
		standing += 1
		voters |= 1 << seat
		var door: int = _door_under(actor) if lit else NONE
		if door != NONE:
			gathered += 1
		if door != at_door[seat]:
			at_door[seat] = door
			since[seat] = clock
	# A seat with no wizard standing is at no door.
	for seat in SEATS:
		if voters & (1 << seat) == 0:
			at_door[seat] = NONE
	if standing == 0 or not lit:
		_stop()
	elif chosen == NONE:
		_count(delta, standing, gathered, held)
	_tell(lit, held)
	return chosen


## The views are dark for door `door`: the room it leads to may be laid now. True when it was not yet.
func look_ahead(door: int) -> bool:
	var to: int = _map.door_to(door)
	if ahead == to:
		return false
	ahead = to
	return true


## By piece of `map` (`pieces` of them), 1 for each kept unlaid (`PieceLaying.hold`): on a chamber map
## every room but the party's and the one it is about to be moved to, however near they stand and
## whoever was left in them.
func held_pieces(map: BiomeMap, pieces: int) -> PackedByteArray:
	var held := PackedByteArray()
	held.resize(pieces)
	if not is_on() or not map is ChamberMap:
		return held
	held.fill(1)
	for kept: int in [room, ahead]:
		if kept >= 0 and kept < pieces:
			held[kept] = 0
	return held


## The move to the door chosen gave up (its next room never laid): the vote starts over.
func vote_again() -> void:
	_stop()


## The seats a move takes (every wizard of `party`), a bit a seat: whose views darken first.
func seats_of(party: Array[Node2D]) -> int:
	var seats: int = 0
	for wizard: Node2D in party:
		var seat: int = _seat_of(_wizard(wizard))
		if seat != NONE:
			seats |= 1 << seat
	return seats


## True once the party left the run's first room.
func moved_on() -> bool:
	return is_on() and room != EventsScript.FIRST_ROOM


## True when a door leads on from the party's room: a move is still to come.
func leads_on() -> bool:
	return not _here.is_empty()


## Where each seat arrives through door `door`, by seat: beside the next room's entrance.
func arrivals(door: int, world: BiomeWorld) -> PackedVector2Array:
	return arrivals_in(_map.door_to(door), world)


## Where each seat arrives in room `to` (not the run's first, which has no entrance), by seat.
func arrivals_in(to: int, world: BiomeWorld) -> PackedVector2Array:
	var entrance: int = _map.entrance_of(to)
	var out: Vector2 = world.socket_way(to, entrance)
	var side := Vector2(-out.y, out.x) * ARRIVE_SPREAD
	var spots := PackedVector2Array()
	for seat in SEATS:
		var row: float = ARRIVE_IN + ARRIVE_SPREAD * 2.0 * float(seat / 2)
		spots.append(world.socket_point(to, entrance) - out * row + side * (1.0 if seat % 2 == 1 else -1.0))
	return spots


## The whole party goes through door `door` (the class doc, "The move"), its next room laid already: each
## wizard to its seat's place of `spots`, put on clear ground by `on_ground` (a spot and a radius to a
## spot: Flow's). The party's room is the next one from here on.
func go(door: int, party: Array[Node2D], spots: PackedVector2Array, world: BiomeWorld, spells: SpellsScript, table: ActorsScript, on_ground: Callable) -> void:
	if events != null:
		events.chamber_left.emit(room)
	for wizard: Node2D in party:
		_come_home(_wizard(wizard))
	_end_casts(spells, table)
	_put(party, spots, table, on_ground)
	_arrive_in(_map.door_to(door), world)


## A saved run goes on (run saves, `KeptRun`): the party, just made, arrives in room `to` as through one of
## the doors that lead there.
func go_on_in(to: int, party: Array[Node2D], world: BiomeWorld, table: ActorsScript, on_ground: Callable) -> void:
	_put(party, arrivals_in(to, world), table, on_ground)
	_arrive_in(to, world)


## Each wizard of `party` to its seat's place of `spots`, whatever stays with it too.
func _put(party: Array[Node2D], spots: PackedVector2Array, table: ActorsScript, on_ground: Callable) -> void:
	for wizard: Node2D in party:
		var actor: Actor = _wizard(wizard)
		var seat: int = _seat_of(actor)
		if seat == NONE:
			continue
		var at: Vector2 = on_ground.call(spots[seat], ARRIVE_GROUND)
		# A fall, a leap or a cast waiting ends in the room it leaves.
		actor.placed()
		if actor.is_downed():
			actor.set_local_place(at)
			actor.find_room()
		else:
			MapTeleport.arrive(seat, actor, at, events)
		_bring_souls(actor, table)


## Set again from the world laid (after a restore), the view told every door as it stands; `life` as
## `step`'s.
func rebuild(world: BiomeWorld, life: RoomLife) -> void:
	_know(world if is_on() else null)
	_forget(true)
	_tell(life.has(room, RoomLife.CLEARED), false)


## Door `door`'s zone in the world, while the party is in its room (empty: it is not).
func zone_of(door: int) -> Rect2:
	var at: int = _here.find(door)
	return _zones[at] if at >= 0 else Rect2()


## The doors of the party's room, in order.
func doors_here() -> PackedInt32Array:
	return _here


# --- The vote -------------------------------------------------------------------------------------

func _count(delta: float, standing: int, gathered: int, held: bool) -> void:
	if gathered * 2 < standing or gathered == 0:
		_stop()
		return
	if left == STOPPED:
		left = _seconds
	if held:
		return
	left = maxf(left - delta, 0.0)
	settled = settled + delta if gathered == standing else 0.0
	if left <= 0.0 or settled >= SETTLE_SECONDS:
		chosen = _leader()


func _stop() -> void:
	left = STOPPED
	settled = 0.0
	chosen = NONE
	ahead = NONE


## The door most wizards are at; among as many, the one stood at first, then the first by number (NONE:
## nobody is at a door).
func _leader() -> int:
	var best: int = NONE
	var most: int = 0
	var first: int = 0
	for door: int in _here:
		var wizards: int = 0
		var stood: int = clock
		for seat in SEATS:
			if at_door[seat] == door:
				wizards += 1
				stood = mini(stood, since[seat])
		if wizards > most or (wizards == most and wizards > 0 and stood < first):
			best = door
			most = wizards
			first = stood
	return best


## The door of the party's room whose zone `actor` is on (NONE: none).
func _door_under(actor: Actor) -> int:
	if not actor.is_present() or actor.room != room:
		return NONE
	var at: Vector2 = actor.local_place()
	for n in _here.size():
		if _zones[n].has_point(at):
			return _here[n]
	return NONE


## True when the revive of `actor`, the wizard of seat `seat`, got on since the last tick.
func _revive_gets_on(actor: Actor, seat: int) -> bool:
	var hero: DownedScript = DownedScript.of(actor)
	var progress: float = hero.revive_progress() if hero != null and actor.is_downed() else 0.0
	var gets_on: bool = progress > revive_seen[seat]
	revive_seen[seat] = progress
	return gets_on


# --- The move -------------------------------------------------------------------------------------

func _arrive_in(next: int, world: BiomeWorld) -> void:
	room = next
	at_door.fill(NONE)
	_stop()
	_know(world)
	_forget(false)


## `actor`'s seat back in it, and nobody else driving it.
static func _come_home(actor: Actor) -> void:
	if actor == null:
		return
	if actor.home_controller != null:
		actor.home_controller.end_possessions()
	if actor.possessed_by != null:
		actor.possessed_by.end()


## Every live spell of every body in play ends, quietly.
static func _end_casts(spells: SpellsScript, table: ActorsScript) -> void:
	if spells == null or table == null:
		return
	# A list of its own: a totem that ends closes its id.
	var ids := PackedInt32Array()
	ids.resize(ActorsScript.ACTORS)
	for n in table.open_ids(ids):
		spells.clear_air(ids[n])


## What still belongs to `wizard` once the casts are ended (its souls) put at its feet, in its new room:
## left for their leash, they would go to rest with the room left and never wake.
static func _bring_souls(wizard: Actor, table: ActorsScript) -> void:
	if table == null:
		return
	var ids := PackedInt32Array()
	ids.resize(ActorsScript.ACTORS)
	for n in table.open_ids(ids):
		var body := table.node_of(ids[n]) as Actor
		if body == null or body == wizard or body.belongs_to != wizard.id or body.is_dying():
			continue
		body.placed()
		body.velocity = Vector2.ZERO
		body.set_local_place(wizard.local_place())
		body.find_room()


static func _wizard(node: Node2D) -> Actor:
	return node as Actor if is_instance_valid(node) else null


static func _seat_of(actor: Actor) -> int:
	return actor.home_controller.seat if actor != null and actor.home_controller != null else NONE


# --- What is worked out from the map ----------------------------------------------------------------

## The party's room's doors read from `world`'s map (null: none).
func _know(world: BiomeWorld) -> void:
	_map = world.map as ChamberMap if world != null else null
	_here = _map.doors_from(room) if _map != null else PackedInt32Array()
	_seconds = vote_seconds(kind_of.call(room) as RoomKind if _map != null and kind_of.is_valid() else null)
	_zones.clear()
	_ways.clear()
	for door: int in _here:
		_zones.append(world.socket_strip(room, _map.door_socket(door), -ZONE_DEPTH, 0.0))
		_ways.append(world.socket_way(room, _map.door_socket(door)))


# --- The view ---------------------------------------------------------------------------------------

## The view told each door that changed, then the count.
func _tell(lit: bool, held: bool) -> void:
	if events == null:
		return
	for n in _here.size():
		var seats: int = 0
		for seat in SEATS:
			if at_door[seat] == _here[n]:
				seats |= 1 << seat
		var key: int = seats | (1 << SEATS if lit else 0)
		if _shown[n] != key:
			_shown[n] = key
			events.chamber_door_shown.emit(_here[n], _zones[n], _ways[n], _map.room_kinds[_map.door_to(_here[n])], lit, seats)
	var count := Vector3i(NONE, 0, 0)
	if chosen != NONE:
		count = Vector3i(chosen, COUNT_STEPS, 0)
	elif left != STOPPED:
		var share: float = maxf(1.0 - left / _seconds, settled / SETTLE_SECONDS)
		count = Vector3i(_leader(), clampi(floori(share * COUNT_STEPS), 0, COUNT_STEPS), 1 if held else 0)
	if count != _count_told:
		_count_told = count
		events.chamber_vote_shown.emit(count.x, float(count.y) / COUNT_STEPS, count.z != 0)


## The view's doors forgotten; `restored`: what it is told next is drawn as it stands.
func _forget(restored: bool) -> void:
	var had: bool = not _shown.is_empty() or restored
	_shown.resize(_here.size())
	_shown.fill(NONE)
	_count_told = Vector3i(NONE, 0, 0)
	if had and events != null:
		events.chamber_door_shown.emit(NONE, Rect2(), Vector2.ZERO, &"", restored, 0)
