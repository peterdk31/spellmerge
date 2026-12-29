class_name MapTeleport
extends RefCounted
## A teleport from the held Y map (the owner, 2026-11-19: "with the Y map open and not in a fight,
## the player can pick a cleared room on the map and teleport there alone"): Flow's, as its doors are
## (`LockDoors`). Which rooms a seat's wizard may go to now, the hint each seat is told of them, and
## the teleport itself.
##
## - **Who may** (`may_go`): the seat's own wizard (not a foe it possesses: "only that player"),
##   standing (not down, falling or spawning in), in a biome, where no fight is under way round it:
##   the place it stands on is not a room whose fight is started and not cleared, nor sealed, and on
##   a bridge neither end's room is in a fight. A wearer of Void Step standing on the void between the
##   pieces (in no place) is in no fight and may go too.
## - **Where to** (`rooms_for`): every cleared room of the biome (`RoomLife.CLEARED`: a fight won, or
##   a room with none, the start room among them) but the one it stands in.
## - **The hint** (`tell`): each seat is told its rooms and their middles as they change
##   (`teleport_rooms_shown`, view only: the HUD's map picker), and why it may not go (`why_not`,
##   `teleport_reason_shown`: in a fight, down, driving another body; none otherwise, so the HUD's
##   large map can say it), and told none as the biome goes and after a restore (`forget`).
## - **The teleport** (`go`, the command `map_teleport_requested`'s, at the tick's start): checked
##   again (a pick from a stale hint does nothing), the wizard is put at the room's spawn nearest its
##   middle (`spot_in`), on clear ground, and materializes there (`Actor.spawn` for ARRIVE_SECONDS in
##   ARRIVE_STYLE: it cannot be hurt or act meanwhile, and Feel draws it built out of light by whole
##   pixels), and
##   `wizard_teleported` tells Feel where it left (its stepped vanish). Nobody else moves; nothing
##   waits (a free split).
##
## **A far room laid first** (open-world OW10a, "Laid around the players"): a pick whose room is not
## laid round its spot waits (`waiting`, by seat), its room laid at the tick's boundary, and Flow
## makes the teleport on a later tick once it is (`go` checks again then), the same on every machine.
##
## **State:** the picks waiting for their room to be laid (`waiting`); who may go is read from the
## room life and the bodies, and the teleport is the body's position and its spawn (state). The hints
## are this machine's (DERIVED).

const NONE: int = -1
const SEATS: int = 4
## How long a teleported wizard materializes, in seconds, and in which spawn style (content/spawn_styles).
const ARRIVE_SECONDS: float = 0.6
const ARRIVE_STYLE: StringName = &"materialize"

const DERIVED: Array[StringName] = [&"events", &"_told", &"_told_why", &"_none_told"]
## Why a seat may not go (`why_not`, `teleport_reason_shown`): nothing stops it (or no room is cleared
## to go to), in a fight or sealed in, down or leaving, driving another body.
const WHY_NONE: StringName = &""
const WHY_FIGHT: StringName = &"fight"
const WHY_DOWN: StringName = &"down"
const WHY_DRIVING: StringName = &"driving"
## In a chamber run the party moves on by its doors and nobody teleports (`tell_none`).
const WHY_DOORS: StringName = &"doors"

var events: EventBus = null
## By seat: the room a pick waits to teleport to until it is laid (NONE: none).
var waiting: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])
## By seat: the rooms it was last told it may go to, in room order (a world's every room, open-world
## OW11b), and whether nothing was told yet (`_none_told`).
var _told: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var _none_told: PackedByteArray = PackedByteArray([1, 1, 1, 1])
## By seat: why it may not go, as last told (`teleport_reason_shown`).
var _told_why: Array[StringName] = [WHY_NONE, WHY_NONE, WHY_NONE, WHY_NONE]


## Every hint forgotten and told empty (the biome left, a snapshot restored): the next `tell` says
## each seat's again.
func forget() -> void:
	for seat in SEATS:
		_told[seat] = PackedInt32Array()
	_none_told.fill(1)
	_told_why.fill(WHY_NONE)
	if events != null:
		for seat in SEATS:
			events.teleport_rooms_shown.emit(seat, PackedInt32Array(), PackedVector2Array())
			events.teleport_reason_shown.emit(seat, WHY_NONE)


## True when `wizard` (a seat's own, which it drives now: `driven`) may teleport from the map now
## (see the class doc).
static func may_go(wizard: Actor, driven: Node2D, life: RoomLife, map: BiomeMap) -> bool:
	if wizard == null or not is_instance_valid(wizard) or driven != wizard or map == null or life == null or life.rooms() <= 0:
		return false
	if wizard.is_down() or wizard.is_leaving() or wizard.is_dying():
		return false
	var place: int = wizard.room
	if place < 0:
		# Over the void between the pieces (Void Step: only its wearer stands there): in no room, so
		# in no fight; it may go.
		return wizard.mover != null and wizard.mover.on_void
	if place < life.rooms():
		return calm(place, life)
	var bridge: int = place - life.rooms()
	if bridge >= map.bridges():
		return false
	for end in 2:
		if _fighting(map.end_room(bridge, end), life):
			return false
	return true


## Why `wizard` (a seat's own, its body driven `driven`) may not teleport now (see WHY_*): WHY_NONE
## when `may_go` holds, or out of a biome.
static func why_not(wizard: Actor, driven: Node2D, life: RoomLife, map: BiomeMap) -> StringName:
	return _why(wizard, driven, life, map, may_go(wizard, driven, life, map))


## `why_not`, `goes` being what `may_go` said.
static func _why(wizard: Actor, driven: Node2D, life: RoomLife, map: BiomeMap, goes: bool) -> StringName:
	if wizard == null or not is_instance_valid(wizard) or map == null or life == null or life.rooms() <= 0:
		return WHY_NONE
	if wizard.is_down() or wizard.is_leaving() or wizard.is_dying():
		return WHY_DOWN
	if wizard.is_gone():
		return WHY_NONE
	if driven != wizard:
		return WHY_DRIVING
	if wizard.room >= 0 and not goes:
		return WHY_FIGHT
	return WHY_NONE


## The rooms `wizard` may teleport to now, in room order (none when it may not go at all): any
## cleared room of any biome of the world (open-world OW11b).
static func rooms_for(wizard: Actor, driven: Node2D, life: RoomLife, map: BiomeMap) -> PackedInt32Array:
	if not may_go(wizard, driven, life, map):
		return PackedInt32Array()
	var rooms: PackedInt32Array = life.rooms_with(RoomLife.CLEARED)
	var own: int = rooms.find(wizard.room) if wizard.room >= 0 else -1
	if own >= 0:
		rooms.remove_at(own)
	if map.pocket_first >= 0:
		for at in range(rooms.size() - 1, -1, -1):
			if _in_pocket(map, rooms[at]):
				rooms.remove_at(at)
	return rooms


## True when `wizard` may teleport to `room` now (`rooms_for` holds it), read in place (no list made).
static func may_go_to(wizard: Actor, driven: Node2D, life: RoomLife, map: BiomeMap, room: int) -> bool:
	if not may_go(wizard, driven, life, map) or room < 0 or room >= life.rooms() or room == wizard.room:
		return false
	if not life.has(room, RoomLife.CLEARED):
		return false
	return not _in_pocket(map, room)


## True for a room of a pocket world, which is reached by its portals alone (open-world OW13): never a target.
static func _in_pocket(map: BiomeMap, room: int) -> bool:
	return map.pocket_first >= 0 and map.pocket_of(room) >= 0


## True when `told` is what `rooms_for` says now, read in place (no list made); `goes` is what `may_go` said.
static func _same_rooms(told: PackedInt32Array, wizard: Actor, life: RoomLife, map: BiomeMap, goes: bool) -> bool:
	if not goes:
		return told.is_empty()
	var count: int = 0
	for room in life.rooms():
		if room == wizard.room or not life.has(room, RoomLife.CLEARED) or _in_pocket(map, room):
			continue
		if count >= told.size() or told[count] != room:
			return false
		count += 1
	return count == told.size()


## Tell each seat (its own wizard `wizard_of.call(seat)`, the body it drives `driven[seat]`) the
## rooms it may teleport to, where they changed.
func tell(wizard_of: Callable, driven: Array[Node2D], biome: BiomeWorld, life: RoomLife) -> void:
	for seat in SEATS:
		var wizard := wizard_of.call(seat) as Actor
		var body: Node2D = driven[seat] if seat < driven.size() else null
		var goes: bool = may_go(wizard, body, life, biome.map)
		var why: StringName = _why(wizard, body, life, biome.map, goes)
		if why != _told_why[seat]:
			_told_why[seat] = why
			if events != null:
				events.teleport_reason_shown.emit(seat, why)
		# Compared where it stands, so a tick with nothing new makes no list (a world's every room).
		if _none_told[seat] == 0 and _same_rooms(_told[seat], wizard, life, biome.map, goes):
			continue
		var rooms: PackedInt32Array = rooms_for(wizard, body, life, biome.map)
		_told[seat] = rooms
		_none_told[seat] = 0
		if events == null:
			continue
		var middles := PackedVector2Array()
		for room: int in rooms:
			middles.append(biome.room_rect(room).get_center())
		events.teleport_rooms_shown.emit(seat, rooms, middles)


## Tell each seat that it may teleport nowhere, and `why`, where it was not told so yet.
func tell_none(why: StringName) -> void:
	for seat in SEATS:
		if _told_why[seat] == why:
			continue
		_told_why[seat] = why
		if events != null:
			events.teleport_reason_shown.emit(seat, why)


## Teleport seat `seat`'s `wizard` to `room` if it may (see the class doc): put at `at` (clear
## ground in the room, found by the caller) and materializing there. True when it went.
func go(seat: int, wizard: Actor, driven: Node2D, life: RoomLife, map: BiomeMap, room: int, at: Vector2) -> bool:
	if not may_go_to(wizard, driven, life, map, room):
		return false
	arrive(seat, wizard, at, events)
	return true


## Seat `seat`'s `wizard` put at `at` and materializing there (`Actor.spawn` for ARRIVE_SECONDS in
## ARRIVE_STYLE), `bus` (the events, or null) told where it left (`wizard_teleported`): a teleport's
## arrival, from the map or a secret rune (`SecretRunes`).
static func arrive(seat: int, wizard: Actor, at: Vector2, bus: EventBus) -> void:
	var from: Vector2 = wizard.local_place()
	if wizard.fade != null:
		# It stands whole where it arrives, and vanishes no more.
		wizard.fade.drop()
	wizard.set_local_place(at)
	wizard.velocity = Vector2.ZERO
	wizard.find_room()
	wizard.spawn(ARRIVE_SECONDS, ARRIVE_STYLE)
	if bus != null:
		bus.wizard_teleported.emit(seat, from, at)


## True when room `room` has no fight under way and is not sealed (a teleport may leave it).
static func calm(room: int, life: RoomLife) -> bool:
	return not _fighting(room, life) and not life.has(room, RoomLife.SEALED)


## Where a wizard teleported into a room of rectangle `rect` and places `places` stands: the room's
## spawn nearest its middle (a player's first, else an enemy's: open floor, clear of its props), else
## its middle. The caller puts it on clear ground.
static func spot_in(places: RoomPlaces, rect: Rect2) -> Vector2:
	var middle: Vector2 = rect.get_center()
	if places == null:
		return middle
	var spawns: PackedVector2Array = places.player_spawns if not places.player_spawns.is_empty() else places.enemy_spawns
	var best: Vector2 = middle
	var best_distance: float = INF
	for spawn in spawns:
		var distance: float = spawn.distance_squared_to(middle)
		if distance < best_distance:
			best_distance = distance
			best = spawn
	return best


static func _fighting(room: int, life: RoomLife) -> bool:
	return room >= 0 and room < life.rooms() and life.has(room, RoomLife.STARTED) and not life.has(room, RoomLife.CLEARED)
