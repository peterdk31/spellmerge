class_name ChamberMap
extends BiomeMap
## A chamber run's map (docs/milestones/chamber-runs.md, "The map"): rooms in rows, joined by **doors**
## alone, no bridge and no rune. A party stands in one room, picks one of its doors and arrives in the
## room that door leads to; there is no way back. Everything that reads a room of a run's map reads this
## one as it reads a biome's (`BiomeMap`: templates, places, kinds, fills, depths); what it adds is its
## doors and each room's entrance.
##
## **A door** is a socket of a room and the room it leads to (`door_ends`), numbered from 0 across the
## map. A room's doors: `doors_from(room)`, in the order they stand from the top of the room; the one
## at a socket: `door_at`. **An entrance** is the socket a party arrives at, the same whichever door it
## came by (`room_entrances`); it is never one of the room's doors. A free socket stays a lip.
##
## **Doors are joins** wherever who joins whom is read (`neighbours`, `joins_of`), both ways, so a room's
## depth is its row counted from the run's start. Only `leads_to` and `doors_from` say the way a door goes.
##
## **Levels are biomes** (`room_biomes`, `biome_ids`, as a world's combined map has them): level `l`'s
## rooms are `biome_of(room) == l`, numbered row by row from `first_room(l)`, its boss's last. A level's
## boss leads on to the next level's first room; the last level's boss has no door (`is_end`).
##
## Made by `ChamberGenerator`, by hand in the tests; kept as the run's map is, plain rows of state.

## How many numbers a door's `door_ends` row holds: the room it stands in, that room's socket, the room
## it leads to.
const DOOR_FIELDS: int = 3
## No door, room or socket.
const NONE: int = -1

## A saved run keeps (`RunKeep`) these with a biome map's own.
const SAVED_CHAMBER: Array[StringName] = [&"door_ends", &"room_entrances"]

## Its doors, DOOR_FIELDS numbers a door.
var door_ends: PackedInt32Array = PackedInt32Array()
## Each room's entrance: the socket a party arrives at (NONE: the run's first room, which no door leads to).
var room_entrances: PackedInt32Array = PackedInt32Array()


## A room as `BiomeMap.add_room` adds it, its party arriving at socket `entrance`, of level `level`: its number.
func add_chamber(template: StringName, place: Vector2, mirror: int, kind: StringName, entrance: int, level: int = 0) -> int:
	var room: int = add_room(template, place, mirror, kind)
	room_entrances.append(entrance)
	room_biomes.append(level)
	return room


## A door at room `from`'s socket `socket` leading to room `to`: its number.
func add_door(from: int, socket: int, to: int) -> int:
	door_ends.append_array(PackedInt32Array([from, socket, to]))
	return doors() - 1


## How many doors it has.
func doors() -> int:
	return door_ends.size() / DOOR_FIELDS


## The room door `door` stands in.
func door_room(door: int) -> int:
	return door_ends[door * DOOR_FIELDS]


## The socket of its room door `door` stands at.
func door_socket(door: int) -> int:
	return door_ends[door * DOOR_FIELDS + 1]


## The room door `door` leads to.
func door_to(door: int) -> int:
	return door_ends[door * DOOR_FIELDS + 2]


## The doors standing in room `room` (their numbers), in order.
func doors_from(room: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for door in doors():
		if door_room(door) == room:
			out.append(door)
	return out


## The door at room `room`'s socket `socket` (NONE: a free socket, or the entrance).
func door_at(room: int, socket: int) -> int:
	for door in doors():
		if door_room(door) == room and door_socket(door) == socket:
			return door
	return NONE


## The rooms room `room`'s doors lead to, a room a door, in `doors_from`'s order.
func leads_to(room: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for door: int in doors_from(room):
		out.append(door_to(door))
	return out


## The socket a party arrives at in room `room` (NONE: the run's first room).
func entrance_of(room: int) -> int:
	return room_entrances[room] if room >= 0 and room < room_entrances.size() else NONE


## True when no door leads on from room `room`: the last level's boss's, where the run ends.
func is_end(room: int) -> bool:
	return doors_from(room).is_empty()


## Room `room`'s row in its level (0: the level's first room).
func row_of(room: int) -> int:
	return depths[room] - depths[first_room(biome_of(room))]


## The rooms joined to room `room`: by its bridges and runes, then its doors, those out and those in.
func neighbours(room: int) -> PackedInt32Array:
	var out: PackedInt32Array = super(room)
	for door in doors():
		if door_room(door) == room:
			out.append(door_to(door))
		elif door_to(door) == room:
			out.append(door_room(door))
	return out


## True when `other` is the same chamber map, row for row.
func same_as(other: BiomeMap) -> bool:
	var chambers := other as ChamberMap
	return chambers != null and super(other) and door_ends == chambers.door_ends and room_entrances == chambers.room_entrances


## A copy, row for row: a `ChamberMap`.
func copy() -> BiomeMap:
	var out := ChamberMap.new()
	copied_into(out)
	out.door_ends = door_ends.duplicate()
	out.room_entrances = room_entrances.duplicate()
	return out


## What breaks the rules, one line each: a biome map's own (`BiomeMap.problems`: places, templates,
## overlaps, every room reached, its depths), and its doors': rows of one length, no bridge or rune, a
## door's room, socket and far room there, no socket two doors' or a door's and the entrance's, a door
## leading one row on, an entrance in every room but the first, and one level's rooms after another's.
func problems(shapes: Dictionary, templates: bool = true) -> PackedStringArray:
	if door_ends.size() != doors() * DOOR_FIELDS or room_entrances.size() != rooms() or room_biomes.size() != rooms():
		return PackedStringArray(["the map's chamber rows (door_ends, room_entrances, room_biomes) are not whole: make it with add_chamber and add_door."])
	for door in doors():
		if door_room(door) < 0 or door_room(door) >= rooms() or door_to(door) < 0 or door_to(door) >= rooms():
			return PackedStringArray(["door %d leads from room %d to room %d, which are not both there." % [door, door_room(door), door_to(door)]])
	var found: PackedStringArray = super(shapes, templates)
	if not found.is_empty():
		return found
	if bridges() > 0 or runes() > 0:
		found.append("a chamber map has %d bridges and %d runes: its rooms are joined by doors alone." % [bridges(), runes()])
	var used: Dictionary = {}
	for room in rooms():
		var entrance: int = entrance_of(room)
		if (entrance == NONE) != (room == 0):
			found.append("room %d's entrance is %d: every room but the first has one." % [room, entrance])
		if entrance != NONE:
			used[Vector2i(room, entrance)] = "the entrance"
			if entrance < 0 or entrance >= room_shape(room, shapes).sockets():
				found.append("room %d's entrance is its socket %d, which is not there." % [room, entrance])
		if room > 0 and room_biomes[room] < room_biomes[room - 1]:
			found.append("room %d is of level %d, after a room of level %d: a level's rooms follow the one before's." % [room, room_biomes[room], room_biomes[room - 1]])
	for door in doors():
		var at := Vector2i(door_room(door), door_socket(door))
		if at.y < 0 or at.y >= room_shape(at.x, shapes).sockets():
			found.append("door %d stands at room %d's socket %d, which is not there." % [door, at.x, at.y])
		if used.has(at):
			found.append("door %d stands at room %d's socket %d, taken by %s." % [door, at.x, at.y, used[at]])
		used[at] = "door %d" % door
		if depths[door_to(door)] != depths[at.x] + 1:
			found.append("door %d leads from row %d to row %d: a door leads one row on." % [door, depths[at.x], depths[door_to(door)]])
	return found
