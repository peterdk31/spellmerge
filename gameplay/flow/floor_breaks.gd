class_name FloorBreaks
extends RefCounted
## The floors giving way (`FloorBreak`, `EnemyPhase.breaks`; docs/milestones/wizard-boss.md, "The fall"): a room each, how
## long its floor has been breaking, and which of its pieces are holes by now. A piece falls once its time is there: its
## holes go on the grid at the tick's close (`lay_fallen`), and again with the grid's other layers whenever that is laid
## anew (`relay`), so a snapshot in the middle of one goes on where it was. What fell stays a hole while the room stands.
##
## State (hashed and snapshotted with Flow's): the rooms, their breaks and clocks. The view is told of each as it begins
## as each piece cracks and falls, and after a restore
## (`floor_breaks_shown`); between those it runs on by itself.

const EventsScript := preload("res://core/events/events.gd")

## Not state: the bus; the pieces fallen since the last laying.
const DERIVED: Array[StringName] = [&"events", &"_due"]

var events: EventsScript = null
## A row a room: its number, its break, the seconds since it began.
var rooms: PackedInt32Array = PackedInt32Array()
var breaks: Array[FloorBreak] = []
var clocks: PackedFloat64Array = PackedFloat64Array()

## The pieces fallen and not on the grid yet: the row and the piece.
var _due: Array[Vector2i] = []


func clear() -> void:
	if not rooms.is_empty() and events != null:
		events.floor_breaks_shown.emit(-1, null, Vector2.ZERO, 0.0)
	rooms.clear()
	breaks.clear()
	clocks.clear()
	_due.clear()


## The floor of `room` begins to break as `how` says. A room breaks once: false for one that did, or with no such floor.
func begin(room: int, how: FloorBreak, world: BiomeWorld) -> bool:
	if room < 0 or how == null or rooms.has(room) or not _is_of(room, how, world):
		return false
	rooms.append(room)
	breaks.append(how)
	clocks.append(0.0)
	_tell(rooms.size() - 1, world)
	return true


## `delta` seconds on. True when a piece fell: whoever steps it lays it at the tick's close (`lay_fallen`).
func step(delta: float, world: BiomeWorld) -> bool:
	for row in rooms.size():
		var how: FloorBreak = breaks[row]
		var was: float = clocks[row]
		if was > how.ends_at():
			continue
		clocks[row] = was + delta
		if how.next_moment(was) <= clocks[row]:
			_tell(row, world)
		for piece in how.count():
			if how.falls_at[piece] > was and how.falls_at[piece] <= clocks[row]:
				_due.append(Vector2i(row, piece))
	return not _due.is_empty()


## The pieces that fell since the last laying, holes on `grid`.
func lay_fallen(grid: RoomGrid, world: BiomeWorld) -> void:
	for due: Vector2i in _due:
		_lay(due.x, due.y, grid, world)
	_due.clear()


## Every piece that has fallen by now, on a grid laid anew.
func relay(grid: RoomGrid, world: BiomeWorld) -> void:
	_due.clear()
	for row in rooms.size():
		for piece in breaks[row].count():
			if breaks[row].falls_at[piece] <= clocks[row]:
				_lay(row, piece, grid, world)


## The view told every break as it stands (after a restore).
func tell_all(world: BiomeWorld) -> void:
	if events != null:
		events.floor_breaks_shown.emit(-1, null, Vector2.ZERO, 0.0)
	for row in rooms.size():
		_tell(row, world)


func _lay(row: int, piece: int, grid: RoomGrid, world: BiomeWorld) -> void:
	if grid == null or world == null or world.map == null:
		return
	var how: FloorBreak = breaks[row]
	var corner: Vector2 = world.room_rect(rooms[row]).position
	for n in how.holes.size():
		if how.pieces[n] == piece:
			grid.add_hole(Rect2(how.holes[n].position + corner, how.holes[n].size))


## Whether `room` is the one `how` was drawn for: as big, and as its scene has it.
func _is_of(room: int, how: FloorBreak, world: BiomeWorld) -> bool:
	return world != null and world.map != null and room < world.map.rooms() and world.map.room_mirrors[room] == 0 and world.room_rect(room).size == how.size


func _tell(row: int, world: BiomeWorld) -> void:
	if events != null and world != null and world.map != null:
		events.floor_breaks_shown.emit(rooms[row], breaks[row], world.room_rect(rooms[row]).position, clocks[row])
