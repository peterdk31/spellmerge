class_name NetWayBack
extends RefCounted
## A host's way back for friends whose machine was lost (docs/milestones/online-runs.md, step 5). While a friend's
## machine is in, or away and not gone by choice, a room is kept open that nobody sees, and its code is told to the
## friends' machines over their links; the next one is opened while the last still works for RENEW_LEFT_S, and the last is
## left open until the server closes it. So a machine lost at any moment has a code that works for minutes more. The room
## the players see (their "Online") serves as well while it is young: then none is opened beside it.
##
## Each machine has a number of its own (`new_key`), which it proves when it comes back (`NetReturn.proof`): what it had
## is remembered by it, for as long as a code it was told can work, and each seat until another machine's player has it.
## Whoever comes through a room of here must know such a number (`next_link`'s, `NetPlay`).
##
##     way_back.joined(guest.key)                  # a machine is in the run
##     way_back.lost(guest.key, guest.had_seats()) # gone, and not by choice (`left`: by choice)
##     way_back.step(shown_room)                   # each physics step; then tell the machines `code`
##     var link: NetLink = way_back.next_link()

## A room with less left than this is followed by the next, in seconds: a code told is good for 7 minutes at the least.
const RENEW_LEFT_S: int = 8 * 60
## Physics steps until another try after a room could not be opened.
const AGAIN_STEPS: int = 30 * 60

const TickScript := preload("res://core/sim/tick.gd")


class Room:
	extends RefCounted
	var handshake: NetHandshake = null
	var code: String = ""


class Machine:
	extends RefCounted
	var here: bool = true
	## By player of the machine, the seat it had last (-1: none).
	var had: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
	## Away: the code it was told last, and the steps it is still waited for.
	var told: String = ""
	var waits: int = 0


## The code the friends' machines are to know ("": none yet).
var code: String = ""
## Makes the handshake through a room.
var maker: Callable = Callable()
var _rooms: Array[Room] = []
var _machines: Dictionary[int, Machine] = {}
var _wait: int = 0
## The code of the room the last `next_link` came through.
var came_by: String = ""


func _init(room_maker: Callable) -> void:
	maker = room_maker


## A number for a machine: nobody else guesses it.
func new_key() -> int:
	var key: int = 0
	while key == 0 or _machines.has(key):
		key = Crypto.new().generate_random_bytes(8).decode_s64(0)
	return key


func knows(key: int) -> bool:
	return _machines.has(key)


## The number of the machine that says `proof` as it comes in by `room_code` (0: nobody known).
func key_of(proof: int, room_code: String) -> int:
	for key in _machines:
		if NetReturn.proof(key, room_code) == proof:
			return key
	return 0


func joined(key: int) -> void:
	var machine: Machine = _machines.get_or_add(key, Machine.new())
	machine.here = true


## Its link was lost; its players had the seats `had`, and `told` is the code it knows. It may come back.
func lost(key: int, had: PackedInt32Array, told: String) -> void:
	if _machines.has(key):
		had = had.duplicate()
		for seat in had:
			_taken(seat)
		var machine: Machine = _machines[key]
		machine.here = false
		machine.had = had
		machine.told = told
		machine.waits = TickScript.at_rate(NetReturn.GOOD_S * 60)


## Another machine's player had seat `seat` since: whoever is away longer has no claim to it any more.
func _taken(seat: int) -> void:
	for machine: Machine in _machines.values():
		var local: int = machine.had.find(seat) if not machine.here and seat >= 0 else -1
		if local >= 0:
			machine.had[local] = -1


## Whether a machine that is away knows no other code than `room_code`.
func needs(room_code: String) -> bool:
	return _machines.values().any(func(machine: Machine) -> bool: return not machine.here and machine.told == room_code)


## It left by choice: nothing is kept for it.
func left(key: int) -> void:
	_machines.erase(key)


## By player of machine `key`, the seat it had when it was lost.
func had_by(key: int) -> PackedInt32Array:
	return _machines[key].had if _machines.has(key) else PackedInt32Array([-1, -1, -1, -1])


func is_anybody_here() -> bool:
	return _machines.values().any(func(machine: Machine) -> bool: return machine.here)


func is_anybody_away() -> bool:
	return _machines.values().any(func(machine: Machine) -> bool: return not machine.here)


## Whether a machine that was lost can still come back through a room of here.
func waits_for_somebody() -> bool:
	return not _rooms.is_empty() and is_anybody_away()


## The room `handshake` with code `its_code`, closed for everybody else, goes on for a machine that is away.
func keep_room(handshake: NetHandshake, its_code: String) -> void:
	var room := Room.new()
	room.handshake = handshake
	room.code = its_code
	_rooms.append(room)


## A physics step. `shown`: the room the players see (null: none).
func step(shown: NetHandshake) -> void:
	_wait = maxi(0, _wait - 1)
	for key: int in _machines.keys():
		if not _machines[key].here:
			_machines[key].waits -= 1
			if _machines[key].waits <= 0:
				_machines.erase(key)
	var left_s: int = -1
	var making: bool = shown != null and shown.code() == ""
	var best: String = ""
	if shown != null and shown.code() != "":
		best = shown.code()
		left_s = shown.left_s()
	for room: Room in _rooms.duplicate():
		room.handshake.poll()
		if room.handshake.problem() != null:
			if room.code == "":
				_wait = AGAIN_STEPS
			_rooms.erase(room)
			continue
		if room.code == "":
			room.code = room.handshake.code()
			making = making or room.code == ""
		if room.code != "" and room.handshake.left_s() > left_s:
			best = room.code
			left_s = room.handshake.left_s()
	if best != "":
		code = best
	if not is_anybody_here():
		if not waits_for_somebody():
			_close_rooms()
	elif left_s < RENEW_LEFT_S and not making and _wait == 0:
		_open()


func _open() -> void:
	var room := Room.new()
	room.handshake = maker.call() as NetHandshake
	if room.handshake.offer() != null:
		_wait = AGAIN_STEPS
		return
	_rooms.append(room)


## The next machine that came through a room of here (null: none).
func next_link() -> NetLink:
	for room in _rooms:
		var link: NetLink = room.handshake.next_link()
		if link != null:
			came_by = room.code
			return link
	return null


func _close_rooms() -> void:
	for room in _rooms:
		room.handshake.close()
	_rooms.clear()
	code = ""


## The party is over, or the host is gone: nobody comes back.
func close() -> void:
	_close_rooms()
	_machines.clear()
	_wait = 0
