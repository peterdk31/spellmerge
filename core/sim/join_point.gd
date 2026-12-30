class_name JoinPoint
extends RefCounted
## Where a recording stands between two ticks, but for the state itself (`Snapshot`): what a machine that comes into it
## there needs of the frames service to go on as the one that records does (`Frames.join_point`, `Frames.play_from`).
## As bytes it is read strictly (`decode`): it comes from another machine.

## `tick` (32 bits), `runs` (16), `seats` (8), then each seat's `carried` (16).
const BYTES: int = 4 + 2 + 1 + 2 * Replay.SEATS
## The most runs a recording starts: a few in play, each a step of a dealer.
const MOST_RUNS: int = 1000

## The next tick.
var tick: int = 0
## How many runs the recording has started (`ReplayTape.runs`): the next one's seed is the dealer's next.
var runs: int = 0
## Who is seated (a bit each).
var seats: int = 0
## By seat, the presses of ticks that stood still, waiting for one that steps.
var carried: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])


func encode() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BYTES)
	out.encode_u32(0, tick)
	out.encode_u16(4, runs)
	out[6] = seats
	for seat in Replay.SEATS:
		out.encode_u16(7 + seat * 2, carried[seat])
	return out


## Reads `bytes`: "" when they are a join point, else why not.
func decode(bytes: PackedByteArray) -> String:
	if bytes.size() != BYTES:
		return "a join point of %d bytes" % bytes.size()
	tick = bytes.decode_u32(0)
	runs = bytes.decode_u16(4)
	seats = bytes[6]
	if tick >= Replay.MAX_TICKS:
		return "a run joined at tick %d" % tick
	if runs > MOST_RUNS:
		return "%d runs started" % runs
	if seats >= 1 << Replay.SEATS:
		return "seats %d" % seats
	for seat in Replay.SEATS:
		carried[seat] = bytes.decode_u16(7 + seat * 2)
		if carried[seat] > 0x0f:
			return "presses %d" % carried[seat]
	return ""
