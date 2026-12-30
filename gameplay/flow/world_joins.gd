class_name WorldJoins
extends RefCounted
## The joins between a world's biomes (open-world OW11b, docs/milestones/open-world.md, "A biome is a
## room of the world" and "Many ways between two biomes"): Flow's state, as its doors are
## (`GatherDoors`, `LockDoors`); pure rules on it. Every join is an ordinary bridge of the world's map
## (`BiomeMap.bridge_joins`, made by `WorldMap.combined`).
##
## - **A main join** is seen from the start and **sealed** until it opens: both its mouths shut
##   (`RoomGrid.shut_mouth`, a wall to everything) while its near biome (the one nearer the start
##   biome, whose boss it leads on past) still has its boss alive. It opens as that boss falls (its
##   room cleared), or once its far biome is reached (a room of it entered: a Void Step wearer came
##   across the dark), so the way back is never shut. Once open it stays open.
## - **A hidden join** is hidden while either biome it joins still has its boss alive: its bridge is
##   never laid (`PieceLaying.hold`: its cells read as built walls, its rooms' sockets stay plain slab
##   lip, nothing walks onto it) and it is on no map. Once both bosses are down it opens and shows.
## - **The last place's door** (the wizard's castle CS8b; `BiomeMap.last_place`) is the main join into it:
##   sealed until every boss outside it is down, reached or not. Until then none of the place is laid
##   (`held_pieces`), so nobody comes in across the dark either; the
##   bridge to it neither (a bridge laid lays both its rooms), the hall's edge closed where it will leave, and the
##   views are told what it waits for (Flow's `Gates`, `GateRule.GATE_BOSSES`).
## - **Its doorstep** (CS8a): where the place's first room is one (`BiomeMap.room_behind` is a room past it), the
##   door is that room's way on instead: the join into the place opens as any main join, the doorstep is there to be
##   seen, and what is held until the bosses are down is everything past it, with the bridge that leads there.
## - **A biome's boss is down** when every boss of it is (`bosses`, `WorldBosses`: the one place that
##   knows them).
## - **The last gate** (OW12) opens where the last boss fell (the owner, 2026-12-25): in that boss's room,
##   whichever it is, as it is cleared (`last_boss_fell_in`, the one rule of it). It stands nowhere before.
## - **The view** is told which joins are sealed (with their mouths) and which are hidden as that
##   changes, and again after a restore (`world_joins_shown`); and which of the bosses the last place's
##   door waits for are down (`last_door_shown`, with a cue at the door as one falls: LIGHT_CUE, and
##   OPEN_CUE for the last). Never read back by the simulation.
##
## A world of one biome has no joins: nothing here changes a run of one biome.

const EventsScript := preload("res://core/events/events.gd")

const NONE: int = -1

## The cues at the last place's door as a boss it waits for falls, and as the last of them does and it opens.
const LIGHT_CUE: StringName = &"skull_lights"
const OPEN_CUE: StringName = &"skulls_blaze"

## Not state: the bus (set by Flow) and what the view was last told (only drawn).
const DERIVED: Array[StringName] = [&"events", &"_told_sealed", &"_told_hidden", &"_told_down"]

## A saved run keeps (`RunKeep`, by `KeptWorld`) which joins opened, and the last place's door; the joins are the map's.
const SAVED: Array[StringName] = [&"open", &"door_open"]
const ANEW: Array[StringName] = [&"bridges", &"hidden", &"biome_a", &"biome_b", &"bosses", &"first_rooms", &"rooms", &"door_room"]

var events: EventsScript = null
## Each join: its bridge in the world's map, hidden (1) or main (0), its two biomes (its near biome
## first for a main join), and 1 in `open` once it opened.
var bridges: PackedInt32Array = PackedInt32Array()
var hidden: PackedByteArray = PackedByteArray()
var biome_a: PackedInt32Array = PackedInt32Array()
var biome_b: PackedInt32Array = PackedInt32Array()
var open: PackedByteArray = PackedByteArray()
## The world's bosses, and the order they fall in.
var bosses: WorldBosses = WorldBosses.new()
## Each biome's rooms (`first_rooms[b]` up to `first_rooms[b + 1]`).
var first_rooms: PackedInt32Array = PackedInt32Array()
## How many rooms the world's map has: a join's piece is this plus its bridge.
var rooms: int = 0
## The room behind the last place's door (`BiomeMap.room_behind`; NONE: no last place), and 1 once the door opened.
var door_room: int = NONE
var door_open: int = 0
var _told_sealed: PackedInt32Array = PackedInt32Array()
var _told_hidden: PackedInt32Array = PackedInt32Array()
var _told_down: PackedByteArray = PackedByteArray()


## A world's joins begin from `map` (every join shut, every hidden one hidden), its rooms' bosses found
## by `is_boss` (a callable of a room number: true for a boss's room); `behind_door`: the room behind the last
## place's door (`BiomeMap.room_behind`; NONE: there is no last place).
func begin(map: BiomeMap, is_boss: Callable, behind_door: int = NONE) -> void:
	clear()
	if map == null:
		return
	rooms = map.rooms()
	var count: int = map.biome_count()
	for biome in count + 1:
		first_rooms.append(map.first_room(biome))
	bosses.begin(map, is_boss)
	door_room = behind_door if bosses.last != NONE else NONE
	var depths: PackedInt32Array = biome_depths(map, count)
	for bridge in map.bridges():
		var mark: int = map.join_of(bridge)
		if mark == BiomeMap.JOIN_NONE:
			continue
		var a: int = map.biome_of(map.end_room(bridge, 0))
		var b: int = map.biome_of(map.end_room(bridge, 1))
		if mark == BiomeMap.JOIN_MAIN and depths[b] < depths[a]:
			var swap: int = a
			a = b
			b = swap
		bridges.append(bridge)
		hidden.append(1 if mark == BiomeMap.JOIN_HIDDEN else 0)
		biome_a.append(a)
		biome_b.append(b)
		open.append(0)


## No world: no joins.
func clear() -> void:
	bridges.resize(0)
	hidden.resize(0)
	biome_a.resize(0)
	biome_b.resize(0)
	open.resize(0)
	bosses.clear()
	first_rooms.resize(0)
	rooms = 0
	door_room = NONE
	door_open = 0
	_told_sealed.resize(0)
	_told_hidden.resize(0)
	_told_down.resize(0)


## How many joins there are.
func joins() -> int:
	return bridges.size()


## True when join `join` is open.
func is_open(join: int) -> bool:
	return join >= 0 and join < open.size() and open[join] != 0


## True when bridge `bridge` of the world's map may be walked: a biome's own bridge, or a join that
## opened (a bot's route, bench/bots/bot.gd).
func passable(bridge: int) -> bool:
	var join: int = bridges.find(bridge)
	return join < 0 or open[join] != 0


## True when room `room`, just cleared, was the world's last boss's: the run ends there. Never in a run
## of one biome, whose boss's portal home ends it.
func last_boss_fell_in(room: int, life: RoomLife) -> bool:
	return joins() > 0 and bosses.is_boss(room) and bosses.all_down(life)


## True when join `join` is the last place's door (never of a place with a doorstep, whose door is past its join).
func is_last_door(join: int) -> bool:
	return bosses.last != NONE and not has_doorstep() and hidden[join] == 0 and biome_b[join] == bosses.last


## True when the last place's first room is its doorstep, before its door.
func has_doorstep() -> bool:
	return door_room != NONE and door_room != first_rooms[bosses.last]


## The room behind the last place's door while it is shut (NONE: no last place, or its door open).
func last_room_shut() -> int:
	return door_room if door_open == 0 else NONE


## True when room `room` of the world is behind the last place's door.
func _is_behind_door(room: int) -> bool:
	var first: int = first_rooms[bosses.last]
	return room >= first and room < first_rooms[bosses.last + 1] and not is_doorstep(room)


## True when room `room` is the last place's doorstep: its first room, before its door.
func is_doorstep(room: int) -> bool:
	return has_doorstep() and room == first_rooms[bosses.last]


## True when a room of biome `biome` was entered.
func reached(biome: int, life: RoomLife) -> bool:
	if biome < 0 or biome + 1 >= first_rooms.size():
		return false
	for room in range(first_rooms[biome], first_rooms[biome + 1]):
		if life.has(room, RoomLife.ENTERED):
			return true
	return false


## The joins opened as `life` now says (see the class doc), each opened mouth unshut in `grid` (null:
## none). True when any opened (the laying's held pieces and the view are told again by Flow).
func follow(life: RoomLife, world: BiomeWorld, grid: RoomGrid) -> bool:
	var changed: bool = false
	if last_room_shut() != NONE and bosses.last_opens(life):
		door_open = 1
		changed = true
	for join in joins():
		if open[join] != 0:
			continue
		var opens: bool
		if hidden[join] != 0:
			opens = bosses.place_done(biome_a[join], life) and bosses.place_done(biome_b[join], life)
		elif is_last_door(join):
			opens = door_open != 0
		else:
			opens = bosses.place_done(biome_a[join], life) or reached(biome_b[join], life)
		if opens:
			open[join] = 1
			changed = true
			if hidden[join] == 0 and grid != null and world != null:
				for end in 2:
					grid.shut_mouth(world.mouth_rect(bridges[join], end), false)
	return changed


## Every main join's mouths laid into `grid` from the world laid in `world`: shut while sealed (as the
## world begins, after a restore and after pieces were laid: the grid's layers are not state).
func lay(world: BiomeWorld, grid: RoomGrid) -> void:
	if grid == null or world == null:
		return
	for join in joins():
		if hidden[join] == 0 and open[join] == 0:
			for end in 2:
				var mouth: Rect2 = world.mouth_rect(bridges[join], end)
				# Within a laying's relay window only (open-world OW10c): a mouth out of it is kept.
				if grid.relay_touches(mouth):
					grid.shut_mouth(mouth, true)


## By piece (`pieces` of them), 1 for each hidden join not shown yet and, while its door is shut, for
## every room behind it in `map` and every bridge of theirs, its own with them: the pieces the laying never lays (`PieceLaying.hold`).
func held_pieces(map: BiomeMap, pieces: int) -> PackedByteArray:
	var held := PackedByteArray()
	held.resize(pieces)
	if map != null and pieces > 0 and last_room_shut() != NONE:
		for room in range(first_rooms[bosses.last], first_rooms[bosses.last + 1]):
			held[room] = 1 if _is_behind_door(room) else 0
		for bridge in map.bridges():
			# Its door's bridge too: a bridge laid lays both its rooms (`PieceLaying`).
			if _is_behind_door(map.end_room(bridge, 0)) or _is_behind_door(map.end_room(bridge, 1)):
				held[rooms + bridge] = 1
	for join in joins():
		var piece: int = rooms + bridges[join]
		if hidden[join] != 0 and open[join] == 0 and piece < pieces:
			held[piece] = 1
	return held


## The view told which joins are sealed and which hidden, where that changed, or `again` (after a
## restore, a world begun): `world_joins_shown`.
func tell(world: BiomeWorld, again: bool = false) -> void:
	var sealed := PackedInt32Array()
	var still_hidden := PackedInt32Array()
	for join in joins():
		if open[join] != 0:
			continue
		if hidden[join] != 0:
			still_hidden.append(rooms + bridges[join])
		else:
			sealed.append(rooms + bridges[join])
	if not again and sealed == _told_sealed and still_hidden == _told_hidden:
		return
	_told_sealed = sealed
	_told_hidden = still_hidden
	if events == null:
		return
	var mouths: Array[Rect2] = []
	for piece: int in sealed:
		for end in 2:
			mouths.append(world.mouth_rect(piece - rooms, end) if world != null else Rect2())
	events.world_joins_shown.emit(sealed, mouths, still_hidden, again)


## The view told where the last place's door is and which of the bosses it waits for `life` says are down,
## where that changed, or `again` (after a restore, a world begun): `last_door_shown`, and as one falls its
## cue at the door.
func tell_door(world: BiomeWorld, life: RoomLife, again: bool = false) -> void:
	var down: PackedByteArray = bosses.outside_down(life)
	if events == null or (not again and down == _told_down):
		return
	_told_down = down
	var door: Vector2i = _door_before(world.map) if world != null else Vector2i(NONE, 0)
	if door.x != NONE:
		var room: int = world.map.end_room(door.x, door.y)
		var mouth: Rect2 = world.mouth_rect(door.x, door.y)
		events.last_door_shown.emit(room, mouth, world.socket_way(room, world.map.end_socket(door.x, door.y)), down, again)
		if not again:
			events.cue_shown.emit(EventsScript.NO_PLAYER, OPEN_CUE if not down.has(0) else LIGHT_CUE, mouth.get_center(), Vector2.ZERO, 0.0, Color.WHITE, 0)
	elif again:
		events.last_door_shown.emit(NONE, Rect2(), Vector2.ZERO, PackedByteArray(), true)


## The last place's door in `map` as who comes to it meets it: the bridge behind it, and which end of that stands
## before the door (the doorstep's, or the join's outside the place). (NONE, 0) with no last place.
func _door_before(map: BiomeMap) -> Vector2i:
	if has_doorstep():
		for bridge in map.bridges():
			for end in 2:
				if map.end_room(bridge, 1 - end) == door_room and is_doorstep(map.end_room(bridge, end)):
					return Vector2i(bridge, end)
	for join in joins():
		if is_last_door(join):
			return Vector2i(bridges[join], 0 if map.biome_of(map.end_room(bridges[join], 0)) != bosses.last else 1)
	return Vector2i(NONE, 0)


## Each biome's depth in the world by its main joins (the start biome 0; also a biome's scaling,
## `WorldScaling`).
static func biome_depths(map: BiomeMap, count: int) -> PackedInt32Array:
	var joined: Array[PackedInt32Array] = []
	for biome in count:
		joined.append(PackedInt32Array())
	for bridge in map.bridges():
		if map.join_of(bridge) != BiomeMap.JOIN_MAIN:
			continue
		var a: int = map.biome_of(map.end_room(bridge, 0))
		var b: int = map.biome_of(map.end_room(bridge, 1))
		joined[a].append(b)
		joined[b].append(a)
	return GraphBuilder.depths(joined, 0)
