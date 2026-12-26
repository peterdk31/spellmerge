class_name TideShore
extends RefCounted
## Where a room's tide runs in the world (BJ1): its `RoomTide` laid with the room's piece, mirrored
## with it. Worked out from the layout (`of`), never state; the tide area binds it again whenever the
## piece is laid (gameplay/tide/README.md).
##
## A wave's place is told in the shore's own measure: `far`, pixels in from the sea's edge, and the
## lane, counted along the edge from `corner`.

const CELL: float = float(RoomTide.CELL)

var tide: RoomTide = null
## The end of the sea's edge the lanes are counted from, the way inland and the way along the edge
## (unit steps), in world pixels.
var corner: Vector2 = Vector2.ZERO
var inland: Vector2 = Vector2.RIGHT
var along: Vector2 = Vector2.DOWN
var lanes: int = 0
## The room it is in, and how that is mirrored.
var area: Rect2 = Rect2()
var mirror: int = 0
## The room's cover cells, for an AI's look (`CoverSight.open`).
var origin: Vector2 = Vector2.ZERO
var columns: int = 0
var rows: int = 0


## The shore of `room_tide` in the piece `layout_root`, where it stands and mirrored as it is.
static func of(room_tide: RoomTide, layout_root: Node) -> TideShore:
	var mirror: int = PieceShape.mirror_of(layout_root)
	var piece := layout_root as Node2D
	return at(room_tide, Rect2(piece.position if piece != null else Vector2.ZERO, PieceShape.extent_of(layout_root)), mirror)


## The shore of `room_tide` in a room over `area` (world pixels), mirrored by `mirror`
## (`PieceShape.MIRROR_X`, `MIRROR_Y`, both or 0).
static func at(room_tide: RoomTide, area: Rect2, mirror: int = 0) -> TideShore:
	var made := TideShore.new()
	made.area = area
	made.mirror = mirror
	made.tide = room_tide
	made.origin = area.position
	made.columns = ceili(area.size.x / CELL)
	made.rows = ceili(area.size.y / CELL)
	var side: RoomTide.Shore = room_tide.side
	var across: bool = side == RoomTide.Shore.LEFT or side == RoomTide.Shore.RIGHT
	var far_side: bool = side == RoomTide.Shore.RIGHT or side == RoomTide.Shore.BOTTOM
	if mirror & (PieceShape.MIRROR_X if across else PieceShape.MIRROR_Y) != 0:
		far_side = not far_side
	var way: float = -1.0 if far_side else 1.0
	if across:
		made.corner = Vector2(area.end.x if far_side else area.position.x, area.position.y)
		made.inland = Vector2(way, 0.0)
		made.along = Vector2.DOWN
		made.lanes = made.rows
	else:
		made.corner = Vector2(area.position.x, area.end.y if far_side else area.position.y)
		made.inland = Vector2(0.0, way)
		made.along = Vector2.RIGHT
		made.lanes = made.columns
	made.corner += made.inland * room_tide.edge
	return made


## The shore of `other` in the same room, laid as this one is.
func with(other: RoomTide) -> TideShore:
	return at(other, area, mirror)


## How much further in than the tide's `reach` lane `lane` runs, by its coast (`RoomTide.coast`), turned over with the room.
func coast_of(lane: int) -> float:
	var share: float = (float(lane) + 0.5) / float(maxi(lanes, 1))
	var turns: int = PieceShape.MIRROR_Y if absf(inland.x) > 0.5 else PieceShape.MIRROR_X
	return tide.coast_at(1.0 - share if mirror & turns != 0 else share)


## How far in from the sea's edge `point` is (below 0: in the sea).
func far_of(point: Vector2) -> float:
	return (point - corner).dot(inland)


## The lane `point` is in (outside 0 to `lanes` - 1: in none).
func lane_of(point: Vector2) -> int:
	return floori((point - corner).dot(along) / CELL)


## The middle of lane `lane`, `far` pixels in.
func point_at(lane: int, far: float) -> Vector2:
	return corner + along * ((float(lane) + 0.5) * CELL) + inland * far
