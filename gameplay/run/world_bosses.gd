class_name WorldBosses
extends RefCounted
## The bosses of a run's world and the order they fall in (the wizard's castle CS8b): the one place that
## says which rooms are bosses', which boss waits for which, and when a place or the world is done. A
## place (a biome of the world) has one boss, or several on its written way (`MapRules.way_kinds`), in the
## order they stand; a mini boss is none of them, so it may be passed. Asked by the joins between places
## and the last gate (`WorldJoins`), the difficulty steps (`WorldScaling`), the bosses' gates
## (`GatherDoors.hold`), the keys' rooms, the save's unlock (Run) and the bots.
##
## Worked out from the map as its world begins and never changed: which of them are down is the rooms'
## own state (`RoomLife.CLEARED`), read as it is asked, so it is kept once.

const NONE: int = -1

## The boss rooms (world-wide numbers), place by place, each place's by how deep they stand, and the
## place each is of.
var rooms: PackedInt32Array = PackedInt32Array()
var places: PackedInt32Array = PackedInt32Array()
## The world's last place (`BiomeMap.last_place`; NONE: none).
var last: int = NONE


## The bosses of `map`, a boss's room by `is_boss` (a callable of a room number).
func begin(map: BiomeMap, is_boss: Callable) -> void:
	clear()
	if map == null:
		return
	last = map.last_place
	# A pocket world (its biome past the world's own) is no place: whatever stands there is passed by.
	for place in map.world_biomes():
		var of_place: Array[int] = []
		for room in range(map.first_room(place), map.first_room(place + 1)):
			if is_boss.call(room):
				of_place.append(room)
		of_place.sort_custom(func(a: int, b: int) -> bool: return map.depths[a] < map.depths[b] if map.depths[a] != map.depths[b] else a < b)
		for room: int in of_place:
			rooms.append(room)
			places.append(place)


## No world: no bosses.
func clear() -> void:
	rooms.resize(0)
	places.resize(0)
	last = NONE


## True when room `room` is a boss's.
func is_boss(room: int) -> bool:
	return rooms.has(room)


## True when every boss of place `place` is down (one with none: true).
func place_done(place: int, life: RoomLife) -> bool:
	for at in rooms.size():
		if places[at] == place and not life.has(rooms[at], RoomLife.CLEARED):
			return false
	return true


## How many places' bosses are all down: the steps a place entered now is harder by.
func places_done(life: RoomLife) -> int:
	var count: int = 0
	for at in rooms.size():
		# Counted at its place's last boss, so a place counts once.
		if (at + 1 == rooms.size() or places[at + 1] != places[at]) and place_done(places[at], life):
			count += 1
	return count


## True when every boss of the world is down.
func all_down(life: RoomLife) -> bool:
	return places_left(life) == 0


## The room of the only boss still standing (NONE: none stands, or more than one).
func only_one_left(life: RoomLife) -> int:
	var left: int = NONE
	for room: int in rooms:
		if not life.has(room, RoomLife.CLEARED):
			if left != NONE:
				return NONE
			left = room
	return left


## True when the last place's door opens (`WorldJoins`): every boss outside it is down.
func last_opens(life: RoomLife) -> bool:
	return places_left(life, last) == 0


## By boss outside the last place, in the places' order: 1 once it is down (empty: no last place).
func outside_down(life: RoomLife) -> PackedByteArray:
	var down := PackedByteArray()
	if last == NONE:
		return down
	for at in rooms.size():
		if places[at] != last:
			down.append(1 if life.has(rooms[at], RoomLife.CLEARED) else 0)
	return down


## How many places but `but` have a boss still standing.
func places_left(life: RoomLife, but: int = NONE) -> int:
	var count: int = 0
	for at in rooms.size():
		if (at == 0 or places[at - 1] != places[at]) and places[at] != but and not place_done(places[at], life):
			count += 1
	return count


## True while the boss of room `room` waits for one before it in its place's order, still standing.
func waits(room: int, life: RoomLife) -> bool:
	var at: int = rooms.find(room)
	for before in maxi(at, 0):
		if places[before] == places[at] and not life.has(rooms[before], RoomLife.CLEARED):
			return true
	return false
