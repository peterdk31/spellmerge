extends RefCounted
## How much of a dark hall's candles are lit (`RoomBase.dark_hall`; docs/milestones/wizards-castle.md, CS10), for the
## music that opens up with them (`MusicTrack.by_light`). A candle is a prop that a won room lights (`PropStates.on_cleared`),
## and it is lit in that state. A room that is no dark hall, or has no such prop, counts as all lit.
##
## Looked at every POLL seconds, for the room the music follows; the music itself eases to what it is told. View only.

const ActorsScript := preload("res://core/actors/actors.gd")

const VIEW_ONLY: bool = true

const POLL: float = 0.25

## The share lit when last looked at (0 to 1).
var share: float = 1.0

## The share told instead while sounds are tried (`sound_desk.gd`; below 0: none is).
var tried: float = -1.0

var _place: int = -1
var _wait: float = 0.0
var _ids: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_ids.resize(ActorsScript.ACTORS)


## `delta` seconds on in the room `place` of `grid`, `room` its template: the share of its candles lit.
func step(delta: float, room: RoomBase, place: int, grid: RoomGrid, table: ActorsView) -> float:
	_wait -= delta
	if _wait <= 0.0 or place != _place:
		_wait = POLL
		_place = place
		share = _lit_in(place, grid, table) if room != null and room.dark_hall and grid != null and table != null else 1.0
	return share if tried < 0.0 else tried


func _lit_in(place: int, grid: RoomGrid, table: ActorsView) -> float:
	var candles: int = 0
	var lit: int = 0
	for n in table.open_ids(_ids):
		var body := table.node_of(_ids[n]) as Actor
		if body == null or body.prop == null or body.prop.states == null or body.prop.states.on_cleared == &"":
			continue
		if grid.place_at(body.seen.place_seen()) != place:
			continue
		candles += 1
		if body.seen.state_id() == body.prop.states.on_cleared:
			lit += 1
	return float(lit) / candles if candles > 0 else 1.0
