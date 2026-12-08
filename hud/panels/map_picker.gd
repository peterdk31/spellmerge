extends RefCounted
## The pick on the large map (the owner, 2026-11-19: "with the Y map open and not in a fight, the
## player can pick a cleared room on the map and teleport there alone"; 2026-12-08: a tap of Y opens a
## larger map where the pick moves, and each d-pad arm's next room is shown by an arrow). The HUD's,
## one a seat, polled by `panels.gd`:
##
## - **What may be picked:** the rooms Flow says the seat's wizard may teleport to now and their
##   middles (`teleport_rooms_shown`; none while it is in a fight, down or driving another body).
## - **Only on the large map** (`map_full.gd`; the held peek picks nothing): while it is open and there
##   is a room to go to, the pick is the room picked last if it still may be, else the first; a step
##   (a d-pad arm, `quick_*`, 1-4 on the keyboard; or a flick of the left stick, the arrows or WASD,
##   `map_full.gd`) moves it to the room that arm leads to (`ways_from`), and A (`take`; F or Enter)
##   sends `map_teleport_requested(seat, room)` once a press.
## - **Where each arm leads** (`ways_from`, the owner's ask of 2026-12-08: "no two directions should
##   lead to the same room when another room is free"): every other room lies in one arm's quarter,
##   the 90 degrees round that arm's way (a room exactly on a diagonal is the up or down arm's); an
##   arm leads to the nearest room in its quarter. An arm with an empty quarter leads to the nearest
##   room on its side (less than 90 degrees off its way) that no other arm leads to yet, the arms
##   asked in order (up, right, down, left); with none free it leads nowhere and draws no arrow.
## - **Told to the view** (`map_pick_changed`: the room and each arm's room, Feel draws the outline
##   and an arrow for each arm that leads somewhere) as either changes, -1 as the map shuts or
##   nothing may be picked.
##
## View only: the pick is this machine's, never the simulation's; the teleport is a command.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")

const SEATS: int = 4
const NONE: int = -1
## The arms, in `InputManager.QUICK_ACTIONS`' order.
const ARMS: int = 4

var events: EventsScript = null
## By seat: the rooms it may go to and their middles (world pixels), as told.
var _rooms: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var _at: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
## By seat: the room picked (NONE: none) and the room picked last (kept while the map is shut).
var _pick: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])
var _last: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])
## By seat: the room each arm leads to from its pick (ARMS a seat), as told last.
var _ways: Array[PackedInt32Array] = []


func _init() -> void:
	for seat in SEATS:
		var ways := PackedInt32Array()
		ways.resize(ARMS)
		ways.fill(NONE)
		_ways.append(ways)


func bind(bus: EventsScript) -> void:
	events = bus
	if events != null:
		ViewLater.hear(events.teleport_rooms_shown, _on_teleport_rooms_shown)


## The room seat `seat` has picked (NONE: none).
func pick_of(seat: int) -> int:
	return _pick[seat] if seat >= 0 and seat < SEATS else NONE


## The room each arm leads to from seat `seat`'s pick (NONE where it leads nowhere).
func ways_of(seat: int) -> PackedInt32Array:
	return _ways[seat] if seat >= 0 and seat < SEATS else PackedInt32Array()


## True while seat `seat` may pick a room now (its large map open with somewhere to go).
func picking(seat: int) -> bool:
	return pick_of(seat) != NONE


## True when Flow told seat `seat` a room it may go to now.
func has_rooms(seat: int) -> bool:
	return seat >= 0 and seat < SEATS and not _rooms[seat].is_empty()


## Seat `seat`'s poll: its large map open or not (`open`), the way of a step since the last poll
## (`way`, Vector2.ZERO: none; the nearest arm's) and whether A was pressed since then (`take_now`).
## True when A was the map's (a teleport asked).
func poll(seat: int, open: bool, way: Vector2, take_now: bool) -> bool:
	if seat < 0 or seat >= SEATS:
		return false
	if not open or _rooms[seat].is_empty():
		_set_pick(seat, NONE)
		return false
	if _pick[seat] == NONE or not _rooms[seat].has(_pick[seat]):
		_set_pick(seat, _last[seat] if _rooms[seat].has(_last[seat]) else _rooms[seat][0])
	if way != Vector2.ZERO:
		var arm: int = arm_of(way)
		if _ways[seat][arm] != NONE:
			_set_pick(seat, _ways[seat][arm])
	if take_now and events != null:
		events.map_teleport_requested.emit(seat, _pick[seat])
		return true
	return false


## The arm nearest way `way` (0 up, 1 right, 2 down, 3 left; a diagonal is up's or down's).
static func arm_of(way: Vector2) -> int:
	if absf(way.x) > absf(way.y):
		return 1 if way.x > 0.0 else 3
	return 2 if way.y > 0.0 else 0


## The room of `rooms` (middles `at`) each arm leads to from `from` (see the class doc), in
## `InputManager.QUICK_WAYS`' order; NONE where an arm leads nowhere.
static func ways_from(rooms: PackedInt32Array, at: PackedVector2Array, from: int) -> PackedInt32Array:
	var ways := PackedInt32Array([NONE, NONE, NONE, NONE])
	var here: int = rooms.find(from)
	if here < 0:
		return ways
	var best: PackedFloat32Array = PackedFloat32Array([INF, INF, INF, INF])
	for other in rooms.size():
		var offset: Vector2 = at[other] - at[here]
		if other == here or offset == Vector2.ZERO:
			continue
		var arm: int = arm_of(offset)
		var distance: float = offset.length()
		if distance < best[arm]:
			best[arm] = distance
			ways[arm] = rooms[other]
	for arm in ARMS:
		if ways[arm] != NONE:
			continue
		var way: Vector2 = InputManagerScript.QUICK_WAYS[arm]
		var nearest: float = INF
		for other in rooms.size():
			var offset: Vector2 = at[other] - at[here]
			if other == here or offset.dot(way) <= 0.0 or ways.has(rooms[other]):
				continue
			if offset.length() < nearest:
				nearest = offset.length()
				ways[arm] = rooms[other]
	return ways


## The room of `rooms` (middles `at`) the arm nearest `way` leads to from `from`, or `from` when it
## leads nowhere.
static func next_room(rooms: PackedInt32Array, at: PackedVector2Array, from: int, way: Vector2) -> int:
	var to: int = ways_from(rooms, at, from)[arm_of(way)]
	return from if to == NONE else to


func _set_pick(seat: int, room: int) -> void:
	if room == NONE and _pick[seat] == NONE:
		return
	var ways: PackedInt32Array = ways_from(_rooms[seat], _at[seat], room) if room != NONE else PackedInt32Array([NONE, NONE, NONE, NONE])
	if room == _pick[seat] and ways == _ways[seat]:
		return
	_pick[seat] = room
	_ways[seat] = ways
	if room != NONE:
		_last[seat] = room
	if events != null:
		events.map_pick_changed.emit(seat, room, ways)


func _on_teleport_rooms_shown(seat: int, rooms: PackedInt32Array, at: PackedVector2Array) -> void:
	if seat < 0 or seat >= SEATS:
		return
	_rooms[seat] = rooms
	_at[seat] = at
	if _pick[seat] != NONE:
		# The arms follow the rooms as they change under an open map (a room cleared meanwhile).
		_set_pick(seat, _pick[seat] if rooms.has(_pick[seat]) else NONE)
