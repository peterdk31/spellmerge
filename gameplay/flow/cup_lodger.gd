class_name CupLodger
extends RefCounted
## Who lives in the castle's big teacup (docs/milestones/wizards-castle.md, "Who lives in the cup"; the owner,
## 2026-12-26: "A different one each time", "In a cup you fought around"): in a world with rooms that hold a home
## (a prop of the role `LodgerBase.HOME_ROLE`), one lodger (content/lodgers) lives in one of them.
##
## - **Which and where** are the run's chance, each under a purpose of its own (`WHO_PURPOSE`, `ROOM_PURPOSE`), so no
##   other roll of the run shifts. Never in a boss's room, nor in a room where somebody else talks or beside one (the
##   Magician's, a caged folk's): `rooms_for`. No room fits: nobody this run.
## - **It hides for as long as the fight goes on:** nothing is told of it until its room is won (`step`'s `won`).
## - **Its gift:** `COMES_OUT` seconds after that, each seat whose standing body comes near is given its own, once a
##   run. Nobody waits for anybody.
##
## **State** (Flow's, hashed and snapshotted); where it lives is read from the map (`lay`). It has no body, blocks
## nothing and is hit by nothing: what is seen of it is Feel's (`lodger_shown`).

const EventsScript := preload("res://core/events/events.gd")

## Not state: the bus; how a place is put on open ground; where it lives, as read from the map.
const DERIVED: Array[StringName] = [&"events", &"on_ground", &"_at"]

const WHO_PURPOSE: StringName = &"lodger_who"
const ROOM_PURPOSE: StringName = &"lodger_room"
const TALK_PURPOSE: StringName = &"lodger_talk"
const NONE: int = -1
const SEATS: int = 4
## How many different ways its talk may go (`talk`).
const TALKS: int = 1 << 20
## Seconds from the win until it is out and gives, and how near a body is by then (world pixels, from its home's feet;
## the view has it climb out at the same: whoever it talks to is given to).
const COMES_OUT: float = 4.0
const NEAR: float = 96.0
## Where gifts may lie, from its home's feet, the best first: in a row before it, else beside its mouth, else behind it;
## each seat has its own of those that are open ground for this radius (one home stands at its table's very edge).
const GIFT_GROUND: float = 14.0
const GIFTS: Array[Vector2] = [
	Vector2(-33.0, 40.0), Vector2(4.0, 36.0), Vector2(-70.0, 34.0), Vector2(41.0, 32.0),
	Vector2(-66.0, -10.0), Vector2(-100.0, -10.0), Vector2(-72.0, -44.0), Vector2(-106.0, -44.0),
	Vector2(-20.0, -76.0), Vector2(20.0, -76.0), Vector2(60.0, -60.0), Vector2(74.0, 4.0),
]

## A saved run keeps (`RunKeep`, by `KeptWorld`) all of it.
const SAVED: Array[StringName] = [&"room", &"id", &"talk", &"since", &"given"]

var events: EventsScript = null
## The nearest open ground to a place for a thing of a radius: `(at, radius) -> Vector2` (Flow's; none given: the place).
var on_ground: Callable = Callable()
## The room it lives in (NONE: nobody does), who it is, and which way its talk goes.
var room: int = NONE
var id: StringName = &""
var talk: int = 0
## The seconds since its room was won, up to COMES_OUT (below 0: not won yet).
var since: float = -1.0
## The seats it gave to, a bit each.
var given: int = 0

var _at: Vector2 = Vector2.ZERO


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return "" if room >= NONE and talk >= 0 and talk < TALKS and is_finite(since) else "a lodger that is nowhere"


## A new world: one of `ids` moves into one of `rooms` (`rooms_for`); nobody with either empty. `game`: the run's chance.
func begin(world: BiomeWorld, rooms: PackedInt32Array, ids: Array[StringName], game: Sim) -> void:
	forget()
	if rooms.is_empty() or ids.is_empty():
		return
	room = rooms[game.chance_int(ROOM_PURPOSE, 0, 0, rooms.size()) if game != null else 0]
	id = ids[game.chance_int(WHO_PURPOSE, 0, 0, ids.size()) if game != null else 0]
	talk = game.chance_int(TALK_PURPOSE, 0, 0, TALKS) if game != null else 0
	lay(world)


## Read where it lives from the world laid again (after a restore), and tell the view.
func lay(world: BiomeWorld) -> void:
	_at = home_in(world.room_places(room)) if room != NONE and world != null and world.map != null else Vector2.INF
	tell()


## Nobody lives anywhere (a run's end, a new world).
func forget() -> void:
	var had: bool = room != NONE
	room = NONE
	id = &""
	talk = 0
	since = -1.0
	given = 0
	_at = Vector2.INF
	if had:
		tell()


## Where it lives (world pixels, its home's feet; INF: nowhere).
func home() -> Vector2:
	return _at


## Whether its room has been won.
func is_awake() -> bool:
	return since >= 0.0


## `delta` seconds on; `won`: whether its room is won now; `driven`: the seats' driven bodies, by seat.
func step(delta: float, won: bool, driven: Array[Node2D]) -> void:
	if room == NONE or not _at.is_finite():
		return
	if since < 0.0:
		if won:
			since = 0.0
			tell()
		return
	since = minf(since + delta, COMES_OUT)
	if since < COMES_OUT:
		return
	for seat in mini(SEATS, driven.size()):
		if given & (1 << seat) != 0 or not is_instance_valid(driven[seat]):
			continue
		var body := driven[seat] as Actor
		if body == null or not body.is_present() or body.room != room or body.local_place().distance_to(_at) > NEAR:
			continue
		given |= 1 << seat
		if events != null:
			events.lodger_gift_due.emit(room, id, seat, gift_spot(seat))


## Where seat `seat`'s gift lies: the seat's own of the spots that are open ground (GIFTS); with too few of them, the
## nearest open ground to one.
func gift_spot(seat: int) -> Vector2:
	var before: int = 0
	for spot: Vector2 in GIFTS:
		if not on_ground.is_valid() or (on_ground.call(_at + spot, GIFT_GROUND) as Vector2).distance_to(_at + spot) < 1.0:
			if before == seat:
				return _at + spot
			before += 1
	return on_ground.call(_at + GIFTS[seat], GIFT_GROUND)


## Tell the view who lives where: only once its room is won (nobody, before that).
func tell() -> void:
	if events == null:
		return
	if room == NONE or not is_awake() or not _at.is_finite():
		events.lodger_shown.emit(NONE, &"", Vector2.ZERO, 0.0, 0)
	else:
		events.lodger_shown.emit(room, id, _at, since, talk)


## Where the first home of `places` stands (its feet; INF: there is none).
static func home_in(places: RoomPlaces) -> Vector2:
	if places != null:
		for at in places.placed.size():
			var prop := places.placed[at] as PropBase
			if prop != null and prop.role == LodgerBase.HOME_ROLE:
				return places.placed_at[at]
	return Vector2.INF


## The rooms of `world` a lodger may live in, in order: those with a home, but a boss's; never one of `talkers`
## (the rooms somebody else talks in) nor one beside it. `kind_of(room)`: its `RoomKind`.
static func rooms_for(world: BiomeWorld, kind_of: Callable, talkers: PackedInt32Array) -> PackedInt32Array:
	var found := PackedInt32Array()
	if world == null or world.map == null:
		return found
	for at in world.map.rooms():
		var kind := kind_of.call(at) as RoomKind
		if (kind == null or kind.fill != RoomKind.FILL_BOSS) and not by_a_talker(world.map, at, talkers) and home_in(world.room_places(at)).is_finite():
			found.append(at)
	return found


## Whether room `room` of `map` is one of `talkers` or beside one.
static func by_a_talker(map: BiomeMap, room: int, talkers: PackedInt32Array) -> bool:
	if talkers.has(room):
		return true
	for next: int in map.neighbours(room):
		if talkers.has(next):
			return true
	return false
