extends "res://gameplay/feel/air_motes.gd"
## One air of a world whose rooms name different ones (`RoomBase.air`; gameplay/feel/room_lights.gd):
## given off as `AirMotes` is, but only where it is the nearest room's (`NearestRooms`), as thick there as
## it would be over a whole world of it. Where two airs meet, each point is asked for up to MIX px aside,
## so the one thins out as the other comes in, never a line.

const NearestRoomsScript := preload("res://gameplay/feel/nearest_rooms.gd")

const MIX: float = 96.0

var _nearest: NearestRoomsScript = null
## By number of `_nearest`: whether that look's air is this one (1).
var _is_mine: PackedByteArray = PackedByteArray()


func _init(table: RampTableScript, nearest: NearestRoomsScript, is_mine: PackedByteArray) -> void:
	super(table)
	_nearest = nearest
	_is_mine = is_mine


## As the air's own, INF (given off nowhere) for a point where another air drifts.
func _point(seen: ViewBoxesScript, bounds: Rect2) -> Vector2:
	var at: Vector2 = super(seen, bounds)
	if not at.is_finite():
		return at
	var asked: Vector2 = at + Vector2(_rng.randf_range(-MIX, MIX), _rng.randf_range(-MIX, MIX))
	return at if _is_mine[_nearest.at(asked)] != 0 else Vector2.INF
