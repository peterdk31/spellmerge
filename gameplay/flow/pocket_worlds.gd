class_name PocketWorlds
extends RefCounted
## A world's pocket worlds as play goes (open-world OW13, docs/milestones/open-world.md, "D. Pocket
## worlds"): Flow's state, as its joins are (`WorldJoins`); pure rules on it. Flow moves the bodies.
## The pockets themselves are the world map's (`BiomeMap.pocket_first`, made with the world by
## `PocketMaker`): biomes past the world's, held unlaid (`held_pieces`) until their portal opens.
##
## - **A pocket opens** (`open`) once: a secret room's portal as its room is first entered (its rock
##   broken: a secret room keeps its secret), or a rift shard's where it was used (the next shard
##   pocket not opened, `free_shard_pocket`; Flow's `pocket_open_requested`, asked mid-tick and
##   answered at Flow's step, `ask`). Its pieces are no longer held, its entrance stands where it
##   opened and **a way out** stands in every one of its rooms (`exits`), each a portal back to the
##   entrance.
## - **Walking in** (`portal_at`): a wizard Flow lets move (`MapTeleport.may_go`: its own body driven,
##   standing, in no fight) whose place is within PORTAL_REACH of an open portal's middle goes through
##   it: the entrance to the pocket's first room, a way out to just beside the entrance. A portal in a
##   sealed room waits for its fight (`ready`). The far end is laid first (OW10a's two steps: `wanted`
##   keeps the wish while it is laid). A wizard set down in a portal must step out of it before it
##   takes one again (`standing_in`), so nobody bounces. Nobody waits for anyone: each goes alone.
## - **It closes** (`may_close`, `close`) for good once its last room (its deepest from its first: the
##   chest room) is cleared and no wizard's body, standing or down, is in it: a downed wizard is never
##   left behind. Its portals go, its pieces are held unlaid again, and what is left in it is dropped
##   (Flow crumbles its foes; the Items area drops its ground, `pocket_closed`). Nothing to come back
##   to (unlike a biome).
##
## The view is told the open portals as they change and again after a restore (`tell`:
## `pocket_portals_shown`). Never read back by the simulation.

const NONE: int = -1
const SEATS: int = 4
## A pocket's state: not opened yet, open, closed for good.
const SHUT: int = 0
const OPEN: int = 1
const GONE: int = 2
## How near a portal's middle a wizard's place must be to go through it, in world pixels (its floor:
## the look's ring, `gameplay/feel/pocket_portal_looks.gd`).
const PORTAL_REACH: float = 12.0
## How far a portal stands from its room's spot, in pixels (`portal_spot`).
const PORTAL_RISE: float = 56.0
## Where a way out sets a wizard down: this far below the entrance's middle (out of its reach).
const STEP_OUT: Vector2 = Vector2(0.0, 30.0)

## Not state: the bus (set by Flow) and what the view was last told (only drawn).
## Scratch for `tell` (kept, so a tick makes no new array).
const DERIVED: Array[StringName] = [&"events", &"_told", &"_told_ready", &"_sources", &"_places", &"_ends", &"_readies"]

## A saved run keeps (`RunKeep`, by `KeptWorld`) each pocket and its portals, not who stands in one.
const SAVED: Array[StringName] = [&"states", &"entries", &"host_rooms", &"exits", &"last_rooms"]
const ANEW: Array[StringName] = [&"first_room", &"standing_in", &"wanted", &"ask_actors", &"ask_places", &"ask_kinds", &"ask_ids"]

var events: EventBus = null
## By pocket: SHUT, OPEN or GONE; its entrance's middle (world-local; zero while shut); the room its
## entrance stands in (NONE: on no room).
var states: PackedByteArray = PackedByteArray()
var entries: PackedVector2Array = PackedVector2Array()
var host_rooms: PackedInt32Array = PackedInt32Array()
## The map's number of the first pocket's first room (every pocket room from it on); by pocket room
## from it, its way out's middle (set as its pocket opens).
var first_room: int = 0
var exits: PackedVector2Array = PackedVector2Array()
## By seat: the portal its wizard was set down in and has not stepped out of yet, and the portal it
## wants to go through while its far end is laid (NONE: none). A portal's number: a pocket's entrance
## is its pocket's number, a way out the pocket count plus its room's place in `exits`.
var standing_in: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])
var wanted: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])
## The rift shards used and not answered yet (heard mid-tick, answered at Flow's step): by ask, its
## actor, its place (world), and the item's kind and id.
var ask_actors: PackedInt32Array = PackedInt32Array()
var ask_places: PackedVector2Array = PackedVector2Array()
var ask_kinds: Array[StringName] = []
var ask_ids: Array[StringName] = []
## By pocket: its last room (`last_room`, set as it opens; NONE while shut).
var last_rooms: PackedInt32Array = PackedInt32Array()
var _told: PackedVector2Array = PackedVector2Array()
var _told_ready: PackedByteArray = PackedByteArray()
var _sources: PackedInt32Array = PackedInt32Array()
var _places: PackedVector2Array = PackedVector2Array()
var _ends: PackedInt32Array = PackedInt32Array()
var _readies: PackedByteArray = PackedByteArray()


## A world's pockets begin from `map`: every one shut, nothing asked.
func begin(map: BiomeMap) -> void:
	clear()
	if map == null or map.pockets() == 0:
		return
	states.resize(map.pockets())
	entries.resize(map.pockets())
	host_rooms.resize(map.pockets())
	host_rooms.fill(NONE)
	last_rooms.resize(map.pockets())
	last_rooms.fill(NONE)
	first_room = map.first_room(map.pocket_first)
	exits.resize(map.rooms() - first_room)


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	for pocket in states.size():
		if states[pocket] > GONE:
			return "a pocket in no state"
	return RunKeep.uneven(self, [[&"states", &"entries", &"host_rooms", &"last_rooms"]])


## No world: no pockets.
func clear() -> void:
	states.resize(0)
	entries.resize(0)
	host_rooms.resize(0)
	last_rooms.resize(0)
	first_room = 0
	exits.resize(0)
	standing_in.fill(NONE)
	wanted.fill(NONE)
	ask_actors.resize(0)
	ask_places.resize(0)
	ask_kinds.clear()
	ask_ids.clear()
	_told.resize(0)
	_told_ready.resize(0)


## How many pockets the world has.
func pockets() -> int:
	return states.size()


## True while pocket `pocket` is open.
func is_open(pocket: int) -> bool:
	return pocket >= 0 and pocket < states.size() and states[pocket] == OPEN


## Where a pocket's portal stands in a room of rectangle `rect` and places `places` with no portal zone:
## PORTAL_RISE from the spot nearest its middle (`MapTeleport.spot_in`), clear of a chest's rewards laid
## round the middle: up from a spot at or below the middle, down from one above it, so a room mirrored
## top to bottom has it mirrored too and never in its wall.
static func portal_spot(places: RoomPlaces, rect: Rect2) -> Vector2:
	var spot: Vector2 = MapTeleport.spot_in(places, rect)
	return spot + Vector2(0.0, PORTAL_RISE if spot.y < rect.get_center().y else -PORTAL_RISE)


## Pocket `pocket`'s rooms in `map`: [its first room, one past its last].
static func rooms_of(map: BiomeMap, pocket: int) -> Vector2i:
	var biome: int = map.pocket_biome(pocket)
	return Vector2i(map.first_room(biome), map.first_room(biome + 1))


## Pocket `pocket`'s last room in `map`: the one deepest from its first room over its own bridges
## (the chest room, which its rules stand deepest; the highest number of the deepest).
static func last_room(map: BiomeMap, pocket: int) -> int:
	var span: Vector2i = rooms_of(map, pocket)
	var depth := PackedInt32Array()
	depth.resize(span.y - span.x)
	depth.fill(-1)
	depth[0] = 0
	var queue := PackedInt32Array([span.x])
	var at: int = 0
	var deepest: int = span.x
	while at < queue.size():
		var room: int = queue[at]
		at += 1
		if depth[room - span.x] > depth[deepest - span.x] or (depth[room - span.x] == depth[deepest - span.x] and room > deepest):
			deepest = room
		for next: int in map.neighbours(room):
			if next >= span.x and next < span.y and depth[next - span.x] < 0:
				depth[next - span.x] = depth[room - span.x] + 1
				queue.append(next)
	return deepest


## The pocket whose portal stands in secret room `room` (its source), else NONE.
static func pocket_of_secret(map: BiomeMap, room: int) -> int:
	if map == null or room < 0:
		return NONE
	return map.pocket_sources.find(room)


## The next rift shard's pocket not opened yet (a shard's sources in turn), else NONE.
func free_shard_pocket(map: BiomeMap) -> int:
	for pocket in states.size():
		if states[pocket] == SHUT and PocketMaker.is_shard(map.pocket_sources[pocket]):
			return pocket
	return NONE


## By piece of `map` (`pieces` of them: rooms, then bridges), 1 where it is a pocket's not open
## (`PieceLaying.hold`): a shut or closed pocket is never laid.
func held_pieces(map: BiomeMap, pieces: int) -> PackedByteArray:
	var held := PackedByteArray()
	held.resize(pieces)
	if map == null or states.is_empty():
		return held
	for room in range(first_room, mini(map.rooms(), pieces)):
		if states[map.pocket_of(room)] != OPEN:
			held[room] = 1
	for bridge in map.bridges():
		var room: int = map.end_room(bridge, 0)
		var piece: int = map.rooms() + bridge
		if room >= first_room and piece < pieces and states[map.pocket_of(room)] != OPEN:
			held[piece] = 1
	return held


## A rift shard's use heard (`pocket_open_requested`): kept until Flow's step answers it.
func ask(actor: int, place: Vector2, kind: StringName, id: StringName) -> void:
	ask_actors.append(actor)
	ask_places.append(place)
	ask_kinds.append(kind)
	ask_ids.append(id)


## Every ask answered: forgotten.
func asked() -> void:
	ask_actors.resize(0)
	ask_places.resize(0)
	ask_kinds.clear()
	ask_ids.clear()


## Pocket `pocket` opens: its entrance at `entry` in room `host` (NONE: none), its ways out at
## `ways_out` (one a room of it, in order). False when it is not shut.
func open(map: BiomeMap, pocket: int, entry: Vector2, host: int, ways_out: PackedVector2Array) -> bool:
	if pocket < 0 or pocket >= states.size() or states[pocket] != SHUT:
		return false
	states[pocket] = OPEN
	entries[pocket] = entry
	host_rooms[pocket] = host
	last_rooms[pocket] = last_room(map, pocket)
	var span: Vector2i = rooms_of(map, pocket)
	for room in range(span.x, span.y):
		exits[room - first_room] = ways_out[room - span.x] if room - span.x < ways_out.size() else Vector2.ZERO
	return true


## Pocket `pocket` closed for good: its portals gone, no seat standing in or wanting them.
func close(map: BiomeMap, pocket: int) -> void:
	if pocket < 0 or pocket >= states.size():
		return
	states[pocket] = GONE
	for seat in SEATS:
		if _portal_pocket(map, standing_in[seat]) == pocket:
			standing_in[seat] = NONE
		if _portal_pocket(map, wanted[seat]) == pocket:
			wanted[seat] = NONE


## True when open pocket `pocket` may close: its last room cleared (in `life`) and none of `rooms`
## (every wizard's body's room, standing or down) in it.
func may_close(map: BiomeMap, pocket: int, life: RoomLife, rooms: PackedInt32Array) -> bool:
	if not is_open(pocket) or not life.has(last_rooms[pocket], RoomLife.CLEARED):
		return false
	for room: int in rooms:
		if map.pocket_of(room) == pocket:
			return false
	return true


## The open portal whose middle `place` is within PORTAL_REACH of (NONE: none).
func portal_at(map: BiomeMap, place: Vector2) -> int:
	var reach: float = PORTAL_REACH * PORTAL_REACH
	for pocket in states.size():
		if states[pocket] != OPEN:
			continue
		if place.distance_squared_to(entries[pocket]) <= reach:
			return pocket
		var span: Vector2i = rooms_of(map, pocket)
		for room in range(span.x, span.y):
			if place.distance_squared_to(exits[room - first_room]) <= reach:
				return states.size() + room - first_room
	return NONE


## The pocket portal `portal` belongs to (NONE: none).
func _portal_pocket(map: BiomeMap, portal: int) -> int:
	if portal < 0:
		return NONE
	if portal < states.size():
		return portal
	return map.pocket_of(first_room + portal - states.size())


## The pocket portal `portal` belongs to (NONE: none).
func pocket_of_portal(map: BiomeMap, portal: int) -> int:
	return _portal_pocket(map, portal)


## True when portal `portal` is an entrance (else a way out).
func is_entrance(portal: int) -> bool:
	return portal >= 0 and portal < states.size()


## The middle of portal `portal`.
func portal_place(portal: int) -> Vector2:
	if is_entrance(portal):
		return entries[portal]
	return exits[portal - states.size()]


## The room portal `portal` stands in (NONE: an entrance on no room).
func portal_room(portal: int) -> int:
	if is_entrance(portal):
		return host_rooms[portal]
	return first_room + portal - states.size()


## True when portal `portal` may be walked into now: its room is not sealed (a way out of a fight
## waits for it, as does an entrance a shard opened in one).
func is_ready(portal: int, life: RoomLife) -> bool:
	var room: int = portal_room(portal)
	return room == NONE or not life.has(room, RoomLife.SEALED)


## The view told the open portals and whether each may be walked into, where that changed, or `again`
## (after a restore, a world begun): `pocket_portals_shown`.
func tell(map: BiomeMap, life: RoomLife, again: bool = false) -> void:
	if events == null:
		return
	_sources.resize(0)
	_places.resize(0)
	_ends.resize(0)
	_readies.resize(0)
	for pocket in states.size():
		if states[pocket] != OPEN:
			continue
		_sources.append(map.pocket_sources[pocket])
		_places.append(entries[pocket])
		_readies.append(1 if is_ready(pocket, life) else 0)
		var span: Vector2i = rooms_of(map, pocket)
		for room in range(span.x, span.y):
			_places.append(exits[room - first_room])
			_readies.append(1 if is_ready(states.size() + room - first_room, life) else 0)
		_ends.append(_places.size())
	if not again and _places == _told and _readies == _told_ready:
		return
	# Told as copies: what hears it never holds the scratch.
	_told = _places.duplicate()
	_told_ready = _readies.duplicate()
	events.pocket_portals_shown.emit(_sources.duplicate(), _places.duplicate(), _ends.duplicate(), _readies.duplicate(), again)


## The view told again from nothing (after a restore).
func forget() -> void:
	_told.resize(0)
	_told_ready.resize(0)
