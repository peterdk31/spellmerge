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
## (`wake`): a body no world prop is (a wizard, standing or downed, an enemy, a totem, a soul) that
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
const NOT_FOUND: int = -1

## Not state: scratch reused each tick (the open ids, the places shots are in), and where the bodies at
## rest were found (`_found`, by id: found again after `_found_for` changes).
const DERIVED: Array[StringName] = [&"_ids", &"_shot_places", &"_places", &"_woken", &"_woke", &"_shot_list", &"_told", &"_fighting", &"_flags_hash", &"_asked", &"_asked_places", &"_asked_at", &"_found", &"_found_at", &"_found_node", &"_found_grid", &"_found_for"]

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
## Scratch: the bodies `wake` asks this tick, the open ones but those at rest where they were found
## (`_ask_moved`): their ids, lowest first, their places, and where each stands in `_ids`.
var _asked: PackedInt32Array = PackedInt32Array()
var _asked_places: PackedInt32Array = PackedInt32Array()
var _asked_at: PackedInt32Array = PackedInt32Array()
## By actor id: the place its body was last found in, where it stood then and its node (NOT_FOUND: none
## kept). A still body (`Actors.still`: nothing drives or steps it) that has not moved since stands in
## the same place and wakes none, so nothing is asked of it.
var _found: PackedInt32Array = PackedInt32Array()
var _found_at: PackedVector2Array = PackedVector2Array()
var _found_node: PackedInt64Array = PackedInt64Array()
## What `_found` was found by: the grid, its count of places laid and the table's dormancy count (a
## laying, a restore); any other, and every body is asked again.
var _found_grid: RoomGrid = null
var _found_for: PackedInt64Array = PackedInt64Array([NOT_FOUND, NOT_FOUND])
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
	forget_found()


## Room `room`, not entered yet, has the fight `fight` in place of its own.
func refill(room: int, fight: RoomFight) -> void:
	if room >= 0 and room < fights.size() and not has(room, ENTERED):
		fight.level = fights[room].level
		fights[room] = fight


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
	var asked: int = _ask_moved(table, projectiles.grid() if projectiles != null else null, count, counts)
	# Every body's place made current and kept for the second pass, in one native call when the
	# module is loaded (sim-native SN2, `RoomGrid.find_places`), else `gd_find_places`.
	if projectiles == null or not projectiles.grid().find_places(table.nodes(), _asked, asked, table.places, projectiles, _asked_places):
		gd_find_places(table, _asked, asked, _asked_places)
	if TreeLater.entering() > 0:
		# A body that entered play in these steps, its node not yet in the tree (`Actor.enter_play`),
		# finds its place as one in the tree does: both passes above ask the tree, alike to the bit.
		for n in asked:
			var body := table.node_of(_asked[n]) as Actor
			if body != null and not body.is_inside_tree() and TreeLater.in_play(body):
				body.find_room()
				_asked_places[n] = body.room
	_keep_found(table, asked)
	# Each place awake while a body that acts is in it, asked of the bodies in id order; a place
	# already awake is not asked again (`keeps_awake` changes nothing). Asked after every body's
	# place is found, as before between them: what it reads is the body's own, never a place. In
	# native calls when the module is loaded and no node came or went in the steps (`TreeLater.settled`:
	# `in_play` is then `is_inside_tree()`), `BodyKernel.wake_bodies`, which hands back each body whose
	# place GDScript finds (`ASK_GDSCRIPT`) for `_wake_one`, else `_wake_one` for each.
	var kernel: Object = WallSlide.kernel() if TreeLater.settled() else null
	var next: int = 0
	while next < asked:
		if kernel != null:
			var done: Vector3i = kernel.call(&"wake_bodies", table, _asked, next, asked, _asked_places, counts, PieceLaying.unlay_ticks(), strays, awake, _woken, _woke, ActorsScript.TEAM_WORLD, ActorsScript.NONE)
			if done.x < 0:
				# Refused (logged): GDScript takes the rest.
				kernel = null
				continue
			_woke = done.y
			strays = done.z != 0
			next = done.x
			if next >= asked:
				break
		strays = _wake_one(next, table, counts, strays)
		next += 1
	for n in asked:
		_places[_asked_at[n]] = _asked_places[n]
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


## Every body asked again at the next `wake`, at rest or not.
func forget_found() -> void:
	_found_node.resize(ActorsScript.ACTORS)
	_found_node.fill(NOT_FOUND)
	_found.resize(ActorsScript.ACTORS)
	_found_at.resize(ActorsScript.ACTORS)
	_found_grid = null
	_found_for.fill(NOT_FOUND)


## The first `count` of `_ids` told apart: a body at rest where it was found (still, its node and its
## place in the table as then) has its place in `_places` at once; the others are listed to be asked
## (`_asked`). One in a piece whose count is up is asked too: it may rest (`may_rest`). How many are asked.
func _ask_moved(table: ActorsScript, grid: RoomGrid, count: int, counts: PackedInt32Array) -> int:
	var laid: int = grid.places_laid if grid != null else 0
	if _found_grid != grid or _found_for[0] != laid or _found_for[1] != table.dormancy_changes:
		forget_found()
		_found_grid = grid
		_found_for[0] = laid
		_found_for[1] = table.dormancy_changes
	if _asked.size() < count:
		_asked.resize(count)
		_asked_places.resize(count)
		_asked_at.resize(count)
	var still: PackedByteArray = table.still
	var nodes: PackedInt64Array = table.nodes()
	var stands: PackedVector2Array = table.places
	var unlaid: int = PieceLaying.unlay_ticks()
	var asked: int = 0
	for n in count:
		var id: int = _ids[n]
		if still[id] != 0 and _found_node[id] == nodes[id] and _found_at[id] == stands[id]:
			var place: int = _found[id]
			if place < 0 or place >= counts.size() or counts[place] < unlaid:
				_places[n] = place
				continue
		_asked[asked] = id
		_asked_at[asked] = n
		asked += 1
	return asked


## Where the first `asked` of `_asked` were found is kept for the ticks they rest there: the still ones,
## and none while a node came or went in the steps (its place is not found by the tree yet) or where
## the place is GDScript's to find. What was kept of any other asked is dropped: it was found elsewhere
## since, so standing where it once stood says nothing of its `room` now.
func _keep_found(table: ActorsScript, asked: int) -> void:
	var settled: bool = TreeLater.settled()
	for n in asked:
		var id: int = _asked[n]
		if settled and table.still[id] != 0 and _asked_places[n] != RoomGrid.ASK_GDSCRIPT:
			_found[id] = _asked_places[n]
			_found_at[id] = table.places[id]
			_found_node[id] = table.nodes()[id]
		else:
			_found_node[id] = NOT_FOUND


## `wake`'s second pass for its `n`th body asked (`_asked_places[n]` its place from the first): a body in a
## piece whose count is up may rest (`strays`, asked until one may: returned), and a place still asleep
## is woken by a body in it that acts. The reference `BodyKernel.wake_bodies` mirrors, and the fallback.
func _wake_one(n: int, table: ActorsScript, counts: PackedInt32Array, strays: bool) -> bool:
	var place: int = _asked_places[n]
	if place == RoomGrid.ASK_GDSCRIPT:
		var asked := table.node_of(_asked[n]) as Actor
		if asked != null:
			asked.find_room()
		place = asked.room if asked != null else RoomGrid.NO_PLACE
		_asked_places[n] = place
	if place >= 0 and place < counts.size() and counts[place] >= PieceLaying.unlay_ticks() and not strays:
		strays = may_rest(table.node_of(_asked[n]) as Actor, table)
	if place >= 0 and place < awake.size() and awake[place] == 0:
		var body := table.node_of(_asked[n]) as Actor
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
func gd_find_places(table: ActorsScript, ids: PackedInt32Array, count: int, places: PackedInt32Array) -> void:
	for n in count:
		var body := table.node_of(ids[n]) as Actor
		if body == null:
			places[n] = RoomGrid.NO_PLACE
			continue
		# In the tree, as the native kernel asks (`BodyKernel.places`, which mirrors this to the bit): a
		# body entering play in the steps finds its room after both (`wake`).
		if body.is_inside_tree():
			body.find_room()
		places[n] = body.room


## True when `body` keeps the place it is in awake: it acts (a seat drives it, or it is no world prop
## and not still), and it is not dying.
static func keeps_awake(body: Actor, table: ActorsScript) -> bool:
	if body.is_dying():
		return false
	# A body a seat drives acts, a prop a wizard possesses too.
	if body.controller != null and body.controller.seat >= 0:
		return true
	return not table.is_still(body.id) and body.own_team() != ActorsScript.TEAM_WORLD
