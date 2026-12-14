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
const DERIVED: Array[StringName] = [&"_ids", &"_shot_places", &"_places", &"_woken", &"_woke", &"_shot_list", &"_told", &"_fighting", &"_flags_hash"]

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
## Scratch: the places `wake` woke this tick, in the order it woke them (`_woke` of them), the places
## a shot is in (`ProjectileManager.shot_places`' list) and the grid's awake places as `wake` found
## them: what is told the grid is only what changed (`_tell_changes`), never every place.
var _woken: PackedInt32Array = PackedInt32Array()
var _woke: int = 0
var _shot_list: PackedInt32Array = PackedInt32Array()
var _told: PackedInt32Array = PackedInt32Array()
## The rooms whose fight is under way (STARTED, not CLEARED), lowest first (`fights_under_way`), worked
## out again from `flags` when they changed since (their hash, `_flags_hash`: a fight begun or cleared,
## a restore).
var _fighting: PackedInt32Array = PackedInt32Array()
var _flags_hash: int = -1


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


## The rooms whose fight is under way (STARTED and not CLEARED), lowest first: what a tick walks for
## the fights' spawning and clearing, never every room of the world (dormant pieces, the owner,
## 2026-12-13). Read only, and only until the next call: a flag set meanwhile is in the next one.
func fights_under_way() -> PackedInt32Array:
	var now: int = hash(flags)
	if now != _flags_hash:
		_flags_hash = now
		_fighting = PackedInt32Array()
		for room in flags.size():
			if (flags[room] & STARTED) != 0 and (flags[room] & CLEARED) == 0:
				_fighting.append(room)
	return _fighting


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
	if _woken.size() < awake.size():
		_woken.resize(awake.size())
	_woke = 0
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
	# place is found, as before between them: what it reads is the body's own, never a place. In
	# native calls when the module is loaded and no node came or went in the steps (`TreeLater.settled`:
	# `in_play` is then `is_inside_tree()`), `BodyKernel.wake_bodies`, which hands back each body whose
	# place GDScript finds (`ASK_GDSCRIPT`) for `_wake_one`, else `_wake_one` for each.
	var kernel: Object = WallSlide.kernel() if TreeLater.settled() else null
	if kernel != null and not kernel.has_method(&"wake_bodies"):
		kernel = null
	var next: int = 0
	while next < count:
		if kernel != null:
			var done: Vector3i = kernel.call(&"wake_bodies", table, _ids, next, count, _places, counts, PieceLaying.UNLAY_TICKS, strays, awake, _woken, _woke, ActorsScript.TEAM_WORLD, ActorsScript.NONE)
			if done.x < 0:
				# Refused (logged): GDScript takes the rest.
				kernel = null
				continue
			_woke = done.y
			strays = done.z != 0
			next = done.x
			if next >= count:
				break
		strays = _wake_one(next, table, counts, strays)
		next += 1
	if projectiles != null:
		var shots: int = projectiles.shot_places(projectiles.grid(), _shot_places, _shot_list)
		for n in shots:
			var place: int = _shot_list[n]
			if place < awake.size() and awake[place] == 0:
				_wake_place(place)
	table.sleep_with_places(_ids, count, _places, awake)
	if projectiles != null:
		_tell_changes(projectiles.grid())
	return strays


## `wake`'s second pass for its `n`th open body (`_places[n]` its place from the first): a body in a
## piece whose count is up may rest (`strays`, asked until one may: returned), and a place still asleep
## is woken by a body in it that acts. The reference `BodyKernel.wake_bodies` mirrors, and the fallback.
func _wake_one(n: int, table: ActorsScript, counts: PackedInt32Array, strays: bool) -> bool:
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
			_wake_place(place)
	return strays


## Place `place` awake this tick (`wake`), and listed as woken.
func _wake_place(place: int) -> void:
	awake[place] = 1
	_woken[_woke] = place
	_woke += 1


## `wake`'s sleep told to the grid as `tell_awake` tells it, by the changes alone: each place the grid
## holds awake that sleeps now put to sleep, each woken this tick woken (a few places, never every one
## of the world: dormant pieces, gameplay/flow/README.md).
func _tell_changes(grid: RoomGrid) -> void:
	var held: PackedInt32Array = grid.awake_places()
	var count: int = held.size()
	if _told.size() < count:
		_told.resize(maxi(count, awake.size()))
	# Copied first: putting a place to sleep changes the grid's list.
	for n in count:
		_told[n] = held[n]
	for n in count:
		var place: int = _told[n]
		if place < awake.size() and awake[place] == 0:
			grid.set_awake(place, false)
	for n in _woke:
		grid.set_awake(_woken[n], true)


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
