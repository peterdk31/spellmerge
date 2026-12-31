class_name NetMessage
extends RefCounted
## One message on the wire (netcode spike S2, docs/milestones/netcode-spike.md): everything two
## machines say to each other. A kind byte, the length of what follows (32 bits), then the kind's
## own bytes, and nothing after.
##
## | Kind | From | Holds |
## |---|---|---|
## | HEADER | host | how many ticks its recording has by now, and the run's header (`Replay.header_bytes`), once, first |
## | TICK | host | a tick's number and its bytes (`Replay.tick_bytes`), every tick, in order |
## | FRAME | client | the host's tick a frame is for, and the frame (`InputFrame` bytes) |
## | HASHES | client | a tick, and each area's hash by name (the check, `NetChecks`) |
## | PARTED | host | a tick whose check failed, a tick to come after which both write their state down, and the areas that differ (some of them) |
## | PING, PONG | client, host | a stamp, sent back as it came |
## | SEAT_ASK | client | one of its players wants a seat: which of its players (0 to 3), never a device |
## | RUN | client | it plays the host's next recording from here: which one (the headers it has taken, a byte: 0 to 255, then round again), so what it sent before is known to be of the one before |
## | JOIN | host | the run is under way: where its recording stood (`JoinPoint`) as its state was copied, and that state's length; first of all, and never where a run is joined from its start |
## | STATE | host | the next part of that state (`StateWriter`'s bytes), in order; the header follows the last |
## | PARTY | host | its start screen as it stands (`PartyTold`), to a machine that came before the run, as it changes |
## | PARTY_ACT | client | what one of its players does there: which of its players, what (`PartyTold.Act`), and with which wizard |
## | BACK | host | how a machine in the run comes back if its link is lost: its number, a room's code |
## | AGAIN | client | it was here before: the proof of its number (`NetReturn.proof`), first of all it says |
## | BYE | both | it leaves by choice: nobody waits for it |
## | LOBBY | host | how many asks it has answered, and for each of the four seats which of that client's players holds it (NOBODY: none of them) |
##
## The decoder is strict, as the frame's and the replay's are: every size is checked against the
## kind's limit before anything is read, a number is in range, a name is plain text, nothing is
## left over, and anything else rejects the whole message (`decode` says why). It checks the
## envelope; a header's, a tick's and a frame's own bytes are checked by `Replay` and `InputFrame`
## when the session hands them on. No `bytes_to_var`, no objects, no code, no path.
##
##     var bytes: PackedByteArray = NetMessage.of_tick(12, replay.tick_bytes(12))
##     var message := NetMessage.new()
##     if message.decode(bytes) == "" and message.kind == NetMessage.TICK:
##         replay.add_tick_bytes(message.body)

const HEADER: int = 1
const TICK: int = 2
const FRAME: int = 3
const HASHES: int = 4
const PARTED: int = 5
const PING: int = 6
const PONG: int = 7
const SEAT_ASK: int = 8
const LOBBY: int = 9
const RUN: int = 10
const JOIN: int = 11
const STATE: int = 12
const PARTY: int = 13
const PARTY_ACT: int = 14
const BACK: int = 15
const AGAIN: int = 16
const BYE: int = 17
## LOBBY: a seat that is none of this client's.
const NOBODY: int = 255
## A machine's players are 0 to this.
const MAX_LOCAL: int = 3

## The envelope: the kind, then the length of the rest.
const HEAD_BYTES: int = 5
## The highest tick a message may name: a replay's limit, and a frame sent ahead of it.
const MAX_TICK: int = Replay.MAX_TICKS + 3600
## Limits, by what a message holds.
## A replay's header at its most (with every seat's staffs full, the ground and the unlocks at their
## most, about 85 kB; a few hundred bytes as played).
const MAX_HEADER: int = Replay.MAX_HEADER_BYTES
## The state of a run joined: its length, and a part's (one packet of a link's: `NetRtcLink.CHUNK`).
const MAX_STATE: int = StateForm.HEAD_BYTES + StateForm.MAX_PACKED_BYTES
const MAX_PART: int = 15000
const MAX_TICK_BYTES: int = 1 + Replay.SEATS * (2 + InputFrame.MAX_BYTES)
const MAX_NAME: int = 64
## A check's areas: every actor's body and its part of the one area kept by actor id (Spells'
## casters, props W3, `SimHash.ActorPart`), and the services. Another area that lists BY_ACTOR
## needs another ACTORS here (tests/net/test_net_message.gd counts them).
const MAX_AREAS: int = 2 * preload("res://core/actors/actors.gd").ACTORS + 256
const MAX_PARTED: int = 16
## The longest message there is (a check of MAX_AREAS areas).
const MAX_BYTES: int = HEAD_BYTES + 6 + MAX_AREAS * (1 + MAX_NAME + 8)

var kind: int = 0
## TICK: the tick's number. FRAME: the host's tick the frame is for. HASHES, PARTED: the tick checked.
var tick: int = 0
## PING, PONG: the stamp (32 bits).
var stamp: int = 0
## HEADER: the header's bytes. TICK: the tick's. FRAME: the frame's.
## JOIN: the join point's. STATE: the part's.
var body: PackedByteArray = PackedByteArray()
## JOIN: the state's length.
var size: int = 0
## HASHES: each area's hash, by name.
var hashes: Dictionary[String, int] = {}
## PARTED: the tick both write their state down after, and the areas that differ.
var written_after: int = 0
var names: PackedStringArray = PackedStringArray()
## PARTY: the start screen's.
## BACK: the machine's number, never 0, and a room's code. AGAIN: its proof.
var key: int = 0
var code: String = ""
## PARTY_ACT: what the player does (`PartyTold.Act`), and with which wizard (0 where it names none).
var act: int = 0
var wizard: int = 0
## SEAT_ASK, PARTY_ACT: which of the client's players asks (0 to MAX_LOCAL).
var local: int = 0
## RUN: which of the host's recordings the client plays from here (0 to 255, then round again).
var run: int = 0
## LOBBY: the asks answered so far (0 to 255, then round again), and for each seat which of the
## client's players holds it (0 to MAX_LOCAL, or NOBODY).
var answered: int = 0
var holders: PackedByteArray = PackedByteArray()


## `ticks`: how many the recording has as this is sent.
static func of_header(replay_header: PackedByteArray, ticks: int = 0) -> PackedByteArray:
	return _numbered(HEADER, ticks, replay_header)


static func of_tick(number: int, tick_bytes: PackedByteArray) -> PackedByteArray:
	return _numbered(TICK, number, tick_bytes)


## `frame` for the host's tick `for_tick`.
static func of_frame(for_tick: int, frame_bytes: PackedByteArray) -> PackedByteArray:
	return _numbered(FRAME, for_tick, frame_bytes)


## The check of tick `number`: `area_hashes` by name (`SimHash.areas`). A name that is not plain
## text of 1 to MAX_NAME bytes, and any area past MAX_AREAS, is left out (the other machine then
## sees it missing).
static func of_hashes(number: int, area_hashes: Dictionary[String, int]) -> PackedByteArray:
	var out: PackedByteArray = _start(HASHES, 0)
	out.resize(HEAD_BYTES + 6)
	out.encode_u32(HEAD_BYTES, number)
	var count: int = 0
	for name: String in area_hashes:
		if count >= MAX_AREAS or not _is_name(name.to_utf8_buffer()):
			# The other machine will see it missing, and say the games parted there.
			push_warning("NetMessage: the area %s does not fit a check (its name, or more than %d areas), so it is left out." % [name, MAX_AREAS])
			continue
		_add_name(out, name)
		var at: int = out.size()
		out.resize(at + 8)
		out.encode_s64(at, area_hashes[name])
		count += 1
	out.encode_u16(HEAD_BYTES + 4, count)
	out.encode_u32(1, out.size() - HEAD_BYTES)
	return out


## The check of tick `number` failed for `areas` (the first MAX_PARTED of them are named); both write their state down
## after tick `after`.
static func of_parted(number: int, areas: PackedStringArray, after: int = 0) -> PackedByteArray:
	var out: PackedByteArray = _start(PARTED, 0)
	out.resize(HEAD_BYTES + 9)
	out.encode_u32(HEAD_BYTES, number)
	out.encode_u32(HEAD_BYTES + 5, after)
	var count: int = 0
	for name in areas:
		if count >= MAX_PARTED:
			break
		if _is_name(name.to_utf8_buffer()):
			_add_name(out, name)
			count += 1
	out[HEAD_BYTES + 4] = count
	out.encode_u32(1, out.size() - HEAD_BYTES)
	return out


static func of_ping(with_stamp: int) -> PackedByteArray:
	return _stamped(PING, with_stamp)


static func of_pong(with_stamp: int) -> PackedByteArray:
	return _stamped(PONG, with_stamp)


## The client's player `player` (0 to MAX_LOCAL) wants a seat.
static func of_seat_ask(player: int) -> PackedByteArray:
	var out: PackedByteArray = _start(SEAT_ASK, 1)
	out.append(clampi(player, 0, MAX_LOCAL))
	return out


## The host's start screen, as bytes (`PartyTold.encode`).
static func of_party(told: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = _start(PARTY, told.size())
	out.append_array(told)
	return out


## The client's player `player` does `what` (`PartyTold.Act`) on the host's start screen, with wizard `with`.
static func of_party_act(player: int, what: int, with: int = 0) -> PackedByteArray:
	var out: PackedByteArray = _start(PARTY_ACT, 3)
	out.append(clampi(player, 0, MAX_LOCAL))
	out.append(what & 0xff)
	out.append(clampi(with, 0, PartyTold.SPOTS - 1))
	return out


## A machine in the run, whose number is `its_key`, comes back through the room `room_code`.
static func of_back(its_key: int, room_code: String) -> PackedByteArray:
	var out: PackedByteArray = of_again(its_key)
	out[0] = BACK
	out.append_array(room_code.to_ascii_buffer())
	out.encode_u32(1, out.size() - HEAD_BYTES)
	return out


## The client was here before: `proof` of its number.
static func of_again(proof: int) -> PackedByteArray:
	var out: PackedByteArray = _start(AGAIN, 8)
	var at: int = out.size()
	out.resize(at + 8)
	out.encode_s64(at, proof)
	return out


static func of_bye() -> PackedByteArray:
	return _start(BYE, 0)


## `asks` asks answered so far, and each of the four seats' holder among the client's players
## (`seat_holders`: four of 0 to MAX_LOCAL or NOBODY; anything else is written as NOBODY).
static func of_lobby(asks: int, seat_holders: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = _start(LOBBY, 1 + Replay.SEATS)
	out.append(asks & 0xff)
	for seat in Replay.SEATS:
		var holder: int = seat_holders[seat] if seat < seat_holders.size() else NOBODY
		out.append(holder if holder <= MAX_LOCAL else NOBODY)
	return out


## The client plays the host's recording number `number` (the headers it has taken) from here.
static func of_run(number: int) -> PackedByteArray:
	var out: PackedByteArray = _start(RUN, 1)
	out.append(number & 0xff)
	return out


## The run is under way: `point` is where its recording stood as its state, `size` bytes, was copied.
static func of_join(point: JoinPoint, size: int) -> PackedByteArray:
	return _numbered(JOIN, size, point.encode())


## A part of the state: at most MAX_PART bytes.
static func of_state(part: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = _start(STATE, part.size())
	out.append_array(part)
	return out


static func _start(of_kind: int, length: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(HEAD_BYTES)
	out[0] = of_kind
	out.encode_u32(1, length)
	return out


static func _numbered(of_kind: int, number: int, bytes: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = _start(of_kind, 4 + bytes.size())
	out.resize(HEAD_BYTES + 4)
	out.encode_u32(HEAD_BYTES, number)
	out.append_array(bytes)
	return out


static func _stamped(of_kind: int, with_stamp: int) -> PackedByteArray:
	var out: PackedByteArray = _start(of_kind, 4)
	out.resize(HEAD_BYTES + 4)
	out.encode_u32(HEAD_BYTES, with_stamp & 0xffffffff)
	return out


static func _add_name(out: PackedByteArray, name: String) -> void:
	var text: PackedByteArray = name.to_utf8_buffer()
	out.append(text.size())
	out.append_array(text)


## A name on the wire: 1 to MAX_NAME bytes of printable ASCII (an area's: "Combat", "actor 7").
static func _is_name(text: PackedByteArray) -> bool:
	if text.is_empty() or text.size() > MAX_NAME:
		return false
	for byte in text:
		if byte < 32 or byte > 126:
			return false
	return true


## Read `bytes` into this message: "" when they are one whole valid message, else why not (and the
## message is left empty, of kind 0).
func decode(bytes: PackedByteArray) -> String:
	_clear()
	var problem: String = _decode(bytes)
	if problem != "":
		_clear()
	return problem


func _clear() -> void:
	kind = 0
	tick = 0
	size = 0
	stamp = 0
	body = PackedByteArray()
	hashes = {}
	names = PackedStringArray()
	local = 0
	act = 0
	wizard = 0
	key = 0
	code = ""
	run = 0
	answered = 0
	holders = PackedByteArray()


func _decode(bytes: PackedByteArray) -> String:
	if bytes.size() < HEAD_BYTES:
		return "too short (%d bytes)" % bytes.size()
	if bytes.size() > MAX_BYTES:
		return "too long (%d bytes)" % bytes.size()
	var length: int = bytes.decode_u32(1)
	if length != bytes.size() - HEAD_BYTES:
		return "it says %d bytes and holds %d" % [length, bytes.size() - HEAD_BYTES]
	var of_kind: int = bytes[0]
	match of_kind:
		HEADER:
			if length < 5 or length > 4 + MAX_HEADER:
				return "a header of %d bytes" % length
			var no_count: String = _read_tick(bytes)
			if no_count != "":
				return no_count
			body = bytes.slice(HEAD_BYTES + 4)
		TICK:
			if length < 5 or length > 4 + MAX_TICK_BYTES:
				return "a tick of %d bytes" % length
			var problem: String = _read_tick(bytes)
			if problem != "":
				return problem
			body = bytes.slice(HEAD_BYTES + 4)
		FRAME:
			if length < 4 + InputFrame.HEAD_BYTES or length > 4 + InputFrame.MAX_BYTES:
				return "a frame of %d bytes" % length
			var problem: String = _read_tick(bytes)
			if problem != "":
				return problem
			body = bytes.slice(HEAD_BYTES + 4)
		HASHES:
			var problem: String = _read_hashes(bytes, length)
			if problem != "":
				return problem
		PARTED:
			var problem: String = _read_parted(bytes, length)
			if problem != "":
				return problem
		PING, PONG:
			if length != 4:
				return "a stamp of %d bytes" % length
			stamp = bytes.decode_u32(HEAD_BYTES)
		SEAT_ASK:
			if length != 1 or bytes[HEAD_BYTES] > MAX_LOCAL:
				return "a seat asked for by no player"
			local = bytes[HEAD_BYTES]
		BACK:
			if length != 8 + NetSignal.CODE_LENGTH:
				return "a way back of %d bytes" % length
			key = bytes.decode_s64(HEAD_BYTES)
			code = bytes.slice(HEAD_BYTES + 8).get_string_from_ascii()
			if key == 0 or not NetSignal.is_room_code(code):
				return "no way back"
		AGAIN:
			if length != 8 or bytes.decode_s64(HEAD_BYTES) == 0:
				return "a machine of no number"
			key = bytes.decode_s64(HEAD_BYTES)
		BYE:
			if length != 0:
				return "a leave of %d bytes" % length
		PARTY:
			if length < 1 or length > PartyTold.MAX_BYTES:
				return "a start screen of %d bytes" % length
			body = bytes.slice(HEAD_BYTES)
		PARTY_ACT:
			if length != 3 or bytes[HEAD_BYTES] > MAX_LOCAL or bytes[HEAD_BYTES + 1] >= PartyTold.Act.GONE or bytes[HEAD_BYTES + 2] >= PartyTold.SPOTS:
				return "nothing a player does on a start screen"
			local = bytes[HEAD_BYTES]
			act = bytes[HEAD_BYTES + 1]
			wizard = bytes[HEAD_BYTES + 2]
		RUN:
			if length != 1:
				return "a recording named in %d bytes" % length
			run = bytes[HEAD_BYTES]
		JOIN:
			if length != 4 + JoinPoint.BYTES:
				return "a join of %d bytes" % length
			size = bytes.decode_u32(HEAD_BYTES)
			if size < 1 or size > MAX_STATE:
				return "a state of %d bytes" % size
			body = bytes.slice(HEAD_BYTES + 4)
		STATE:
			if length < 1 or length > MAX_PART:
				return "a part of %d bytes" % length
			body = bytes.slice(HEAD_BYTES)
		LOBBY:
			if length != 1 + Replay.SEATS:
				return "a lobby of %d bytes" % length
			answered = bytes[HEAD_BYTES]
			holders = bytes.slice(HEAD_BYTES + 1)
			for seat in Replay.SEATS:
				if holders[seat] > MAX_LOCAL and holders[seat] != NOBODY:
					return "seat %d held by player %d" % [seat, holders[seat]]
				# A player holds one seat.
				if holders[seat] != NOBODY and holders.find(holders[seat]) != seat:
					return "player %d on two seats" % holders[seat]
		_:
			return "unknown kind %d" % of_kind
	kind = of_kind
	return ""


func _read_tick(bytes: PackedByteArray) -> String:
	var number: int = bytes.decode_u32(HEAD_BYTES)
	if number > MAX_TICK:
		return "tick %d" % number
	tick = number
	return ""


func _read_hashes(bytes: PackedByteArray, length: int) -> String:
	if length < 6:
		return "a check of %d bytes" % length
	var problem: String = _read_tick(bytes)
	if problem != "":
		return problem
	var count: int = bytes.decode_u16(HEAD_BYTES + 4)
	if count > MAX_AREAS:
		return "%d areas" % count
	var at: int = HEAD_BYTES + 6
	for i in count:
		var end: int = _name_end(bytes, at)
		if end < 0 or end + 8 > bytes.size():
			return "area %d is cut short or no name" % i
		var name: String = bytes.slice(at + 1, end).get_string_from_ascii()
		if hashes.has(name):
			return "area %s twice" % name
		hashes[name] = bytes.decode_s64(end)
		at = end + 8
	if at != bytes.size():
		return "%d bytes left over" % (bytes.size() - at)
	return ""


func _read_parted(bytes: PackedByteArray, length: int) -> String:
	if length < 9:
		return "a parting of %d bytes" % length
	var problem: String = _read_tick(bytes)
	if problem != "":
		return problem
	var count: int = bytes[HEAD_BYTES + 4]
	if count > MAX_PARTED:
		return "%d areas parted" % count
	written_after = bytes.decode_u32(HEAD_BYTES + 5)
	if written_after > MAX_TICK:
		return "a state after tick %d" % written_after
	var at: int = HEAD_BYTES + 9
	for i in count:
		var end: int = _name_end(bytes, at)
		if end < 0:
			return "area %d is cut short or no name" % i
		names.append(bytes.slice(at + 1, end).get_string_from_ascii())
		at = end
	if at != bytes.size():
		return "%d bytes left over" % (bytes.size() - at)
	return ""


## Where the name at `at` (its length, then its text) ends, or -1 when there is no valid name.
static func _name_end(bytes: PackedByteArray, at: int) -> int:
	if at >= bytes.size():
		return -1
	var end: int = at + 1 + bytes[at]
	if end > bytes.size() or not _is_name(bytes.slice(at + 1, end)):
		return -1
	return end
