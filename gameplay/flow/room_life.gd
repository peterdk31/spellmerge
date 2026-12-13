class_name RoomLife
extends RefCounted
## A biome's room life (connected biomes CB3, docs/milestones/connected-biomes.md, "Room state" and
## "A room is awake"): Flow's state of each room of the biome laid (`BiomeWorld`), and the rules that
## read it. Pure rules on state; Flow stands the bodies and sends the events.
##
## **Each room** (by its number in the map) is, as play goes: ENTERED (a wizard's own body stepped
## onto it: `room_entered`), STARTED (its fight began as it was entered), SEALED (while its fight is
## under way: nothing inside leaves, a wizard outside still walks in; `RoomGrid.set_sealed`) and
## CLEARED (its fight is over, or it had none: `room_cleared`, once). Its fight (`RoomFight`: what
## stands in it, its pace, its scale and its queue) is the run's, given as the biome starts. What lies
## on its floor is the Items area's, which keeps it (a room never forgets); a shop's shelf, a
## fountain's pool and the party's map come with their kinds (CB9 to CB11).
##
## **Each place** (the rooms, then the bridges: the grid's places) is awake while anything acts in it
## (`wake`): a body no world prop is (a wizard, standing or downed, an enemy, a decoy, a soul) that
## is not still, or a shot flying there. It wakes as soon as one is there and sleeps the tick after
## the last went; only the state decides it, so every machine sleeps and wakes it alike. A sleeping
## place's bodies are skipped (`Actors.asleep`: the Tick steps none of them, Combat counts none of
## their statuses down), so what keeps time there (a prop's timer, a burn on a barrel) waits until it
## wakes, as if no time had passed for it (tests/gameplay/flow/test_room_life.gd).
##
## **Who is where** is each body's own state (`Actor.room`, kept as it moves), made current here for
## every open body each tick (`wake`), so a body stood, put somewhere or never moving is right too.

const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")

## A room's flags (`flags`).
const ENTERED: int = 1
const STARTED: int = 2
const SEALED: int = 4
const CLEARED: int = 8

## Not state: scratch reused each tick (the open ids, the places shots are in).
const DERIVED: Array[StringName] = [&"_ids", &"_shot_places", &"_places"]

## Each room's flags, by its number.
var flags: PackedByteArray = PackedByteArray()
## Each room's fight (one a room).
var fights: Array[RoomFight] = []
## Each place's wakefulness (1 awake), the rooms' then the bridges'.
var awake: PackedByteArray = PackedByteArray()
var _ids: PackedInt32Array = PackedInt32Array()
var _shot_places: PackedByteArray = PackedByteArray()
## Scratch: each open body's place this tick, in `_ids`' order (`wake`).
var _places: PackedInt32Array = PackedInt32Array()


## A biome's life begins: `rooms` rooms, each its fight of `room_fights` (a room past their end has
## none), and `places` places (rooms and bridges), all awake until the first `wake`.
func begin(rooms: int, places: int, room_fights: Array[RoomFight]) -> void:
	flags.resize(rooms)
	flags.fill(0)
	fights.clear()
	for room in rooms:
		fights.append(room_fights[room].fresh() if room < room_fights.size() and room_fights[room] != null else RoomFight.new())
	awake.resize(places)
	awake.fill(1)
	_ids.resize(ActorsScript.ACTORS)


## Nothing: no biome.
func clear() -> void:
	flags.resize(0)
	fights.clear()
	awake.resize(0)


## How many rooms there are (0: no biome).
func rooms() -> int:
	return flags.size()


## True when room `room` has `flag` (ENTERED, STARTED, SEALED, CLEARED).
func has(room: int, flag: int) -> bool:
	return room >= 0 and room < flags.size() and (flags[room] & flag) != 0


## The rooms that have `flag`, in room order (a world's every room, open-world OW11b: no cap).
func rooms_with(flag: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for room in flags.size():
		if (flags[room] & flag) != 0:
			out.append(room)
	return out


func set_flag(room: int, flag: int, on: bool) -> void:
	if room < 0 or room >= flags.size():
		return
	flags[room] = (flags[room] | flag) if on else (flags[room] & ~flag)


## Each room's CLEARED flag as bytes (1 cleared), by room number: what the view is told
## (`rooms_cleared`), read from the flags and kept nowhere.
func cleared_rooms() -> PackedByteArray:
	var cleared := PackedByteArray()
	cleared.resize(flags.size())
	for room in flags.size():
		cleared[room] = 1 if (flags[room] & CLEARED) != 0 else 0
	return cleared


## True while place `place` is awake (a place out of the biome: always).
func is_awake(place: int) -> bool:
	return place < 0 or place >= awake.size() or awake[place] != 0


## The places told to the grid as awake or asleep (each tick's `wake`, and after a restore: the grid's
## sleep is not state), for the areas that step only an awake place's things (the cover, CB3b).
func tell_awake(grid: RoomGrid) -> void:
	for place in awake.size():
		grid.set_awake(place, awake[place] != 0)


## The places told to the grid as sealed or not, as the rooms' flags say (as a fight starts and is
## cleared, and after a restore: the grid's seals are not state).
func tell_seals(grid: RoomGrid) -> void:
	for room in flags.size():
		grid.set_sealed(room, has(room, SEALED))


## One tick's waking (see the class doc): every open body's place made current (`Actor.find_room`),
## each place awake while a body that acts or a shot is in it, and every body of a sleeping place
## asleep in the actor table (`Actors.sleep_with_places`), the rest awake; the places' sleep told to the
## projectile manager's grid (`tell_awake`). Walks the bodies in play alone (`Actors.open_ids`): a
## dormant body's place is unlaid and sleeps (gameplay/flow/README.md, "Dormant pieces").
## `counts`, the laying's (`PieceLaying.out_ticks`), finds a body in play standing in a piece not laid
## that may rest (`may_rest`: made in or put there since the last laying): true then, and Flow's laying
## makes it dormant at the tick's boundary.
func wake(table: ActorsScript, projectiles: ProjectileManagerScript, counts: PackedInt32Array = PackedInt32Array()) -> bool:
	if table == null or awake.is_empty():
		return false
	var strays: bool = false
	awake.fill(0)
	var count: int = table.open_ids(_ids)
	if _places.size() < count:
		_places.resize(count)
	# Every body's place made current and kept for the second pass, in one native call when the
	# module is loaded (sim-native SN2, `RoomGrid.find_places`), else `gd_find_places`.
	if projectiles == null or not projectiles.grid().find_places(table.nodes(), _ids, count, table.places, projectiles, _places):
		gd_find_places(table, count)
	if TreeLater.entering() > 0:
		# A body that entered play in these steps, its node not yet in the tree (`Actor.enter_play`),
		# finds its place as one in the tree does: both passes above ask the tree, alike to the bit.
		for n in count:
			var body := table.node_of(_ids[n]) as Actor
			if body != null and not body.is_inside_tree() and TreeLater.in_play(body):
				body.find_room()
				_places[n] = body.room
	# Each place awake while a body that acts is in it, asked of the bodies in id order; a place
	# already awake is not asked again (`keeps_awake` changes nothing). Asked after every body's
	# place is found, as before between them: what it reads is the body's own, never a place.
	for n in count:
		var place: int = _places[n]
		if place == RoomGrid.ASK_GDSCRIPT:
			var asked := table.node_of(_ids[n]) as Actor
			if asked != null:
				asked.find_room()
			place = asked.room if asked != null else RoomGrid.NO_PLACE
			_places[n] = place
		if place >= 0 and place < counts.size() and counts[place] >= PieceLaying.UNLAY_TICKS and not strays:
			strays = may_rest(table.node_of(_ids[n]) as Actor, table)
		if place >= 0 and place < awake.size() and awake[place] == 0:
			var body := table.node_of(_ids[n]) as Actor
			if body != null and TreeLater.in_play(body) and keeps_awake(body, table):
				awake[place] = 1
	if projectiles != null:
		projectiles.shot_places(projectiles.grid(), _shot_places)
		for place in mini(awake.size(), _shot_places.size()):
			if _shot_places[place] != 0:
				awake[place] = 1
	table.sleep_with_places(_ids, count, _places, awake)
	if projectiles != null:
		tell_awake(projectiles.grid())
	return strays


## True when `body` may rest while its piece is not laid (dormant pieces): a body in the tree that no
## seat drives or owns and that is not dying (its death plays out where it is). Its place is its
## state (`Actor.room`), so the same on every machine.
static func may_rest(body: Actor, table: ActorsScript) -> bool:
	if body == null or not body.is_inside_tree() or body.is_dying() or body.is_leaving():
		return false
	return table.seat_of(body.id) == ActorsScript.NONE and table.home_seat_of(body.id) == ActorsScript.NONE


## `wake`'s first pass in GDScript: the reference `BodyKernel.places` mirrors, and the fallback.
## Each open body in the tree has its place made current (`Actor.find_room`); `_places[n]` is the
## `room` of the `n`th open body after (NO_PLACE for a missing one), each body looked up once (the
## performance pass, 2026-11-21; the shots' places between move no body).
func gd_find_places(table: ActorsScript, count: int) -> void:
	for n in count:
		var body := table.node_of(_ids[n]) as Actor
		if body == null:
			_places[n] = RoomGrid.NO_PLACE
			continue
		# In the tree, as the native kernel asks (`BodyKernel.places`, which mirrors this to the bit): a
		# body entering play in the steps finds its room after both (`wake`).
		if body.is_inside_tree():
			body.find_room()
		_places[n] = body.room


## True when `body` keeps the place it is in awake: it acts (a seat drives it, or it is no world prop
## and not still), and it is not dying.
static func keeps_awake(body: Actor, table: ActorsScript) -> bool:
	if body.is_dying():
		return false
	# A body a seat drives acts, a prop a wizard possesses too.
	if body.controller != null and body.controller.seat >= 0:
		return true
	return not table.is_still(body.id) and body.own_team() != ActorsScript.TEAM_WORLD
