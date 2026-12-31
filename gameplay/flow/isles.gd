class_name Isles
extends RefCounted
## A biome's islands across a gap (docs/milestones/across-the-void.md; the owner, 2026-12-23): each room
## whose template marks one (`IsleKind.ZONES`) has an island no walk reaches, always extra, with
## something worth it on it (`IsleKind`, content/isles, picked by weight from the run's chance, purpose
## KIND_PURPOSE keyed by the room). It is seen from the start and goes through three stages:
##
## - **WARDED**, until the room is cleared: its floor is stones on the grid (`RoomGrid`, as a solid
##   shot's), so nothing stands, lands or falls there, wizard, foe or item: nobody shoots from it at foes
##   that cannot answer, and no foe has a reason to go to the gap.
## - **OPEN**, once it is: whoever has a way across (content/rooms/README.md, "Ways across a gap") may
##   cross. A driven body standing on its plate (`PLATE_REACH`) raises the bridge.
## - **BRIDGED**, from then on: the bridge's rectangle is floor (`RoomGrid.cut`), for everyone and for
##   good. It is the way the others come over, and the way back of one whose hover ran out.
##
## State (hashed and snapshotted with Flow's): each island's kind and stage. Where they are is read
## from the map (`begin`, and `lay` after a restore); their stones and bridges go on the grid with its
## other layers whenever it is laid anew (`relay`). The view is told each (`isle_shown`) as it is laid
## and as its stage changes; -1 as they are all forgotten.

const EventsScript := preload("res://core/events/events.gd")

## Not state: the bus; each island as read from the map (its room, box, gifts' middle, plate and bridge,
## and the points of its floor's cells).
const DERIVED: Array[StringName] = [&"events", &"_rooms", &"_areas", &"_middles", &"_plates", &"_bridges", &"_floors", &"_risen"]

enum Stage { WARDED, OPEN, BRIDGED }

const KIND_PURPOSE: StringName = &"isle_kind"
## How near the plate's middle a body's feet come to press it, in pixels.
const PLATE_REACH: float = 12.0

## A saved run keeps (`RunKeep`, by `KeptWorld`) every island.
const SAVED: Array[StringName] = [&"kinds", &"stages"]

var events: EventsScript = null
## By island (the rooms' order): its kind's id (empty: nothing, no kind there is) and its stage.
var kinds: Array[StringName] = []
var stages: PackedByteArray = PackedByteArray()

var _rooms: PackedInt32Array = PackedInt32Array()
var _areas: Array[Rect2] = []
var _middles: PackedVector2Array = PackedVector2Array()
var _plates: PackedVector2Array = PackedVector2Array()
var _bridges: Array[Rect2] = []
var _floors: Array[PackedVector2Array] = []
## The islands whose bridge rose this tick, not on the grid yet (`lay_risen`, at the tick's close).
var _risen: PackedInt32Array = PackedInt32Array()


## A new biome's islands read from `world` and laid into `grid`, each warded, its kind picked among
## `among` with `game`.
func begin(world: BiomeWorld, grid: RoomGrid, game: Sim, among: Array[IsleKind]) -> void:
	_read(world)
	kinds.clear()
	stages.resize(_rooms.size())
	stages.fill(Stage.WARDED)
	for isle in _rooms.size():
		var room: int = _rooms[isle]
		kinds.append(pick(among, game.chance(KIND_PURPOSE, room, 0) if game != null else 0.0))
	relay(grid)
	tell_all()


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	for stage: int in stages:
		if stage > Stage.BRIDGED:
			return "an island in no state"
	return RunKeep.uneven(self, [[&"kinds", &"stages"]])


## The islands read again from `world` (after a restore), as the state says; their stones and bridges
## go on the grid with its other layers (`relay`). With no world, every island is forgotten.
func lay(world: BiomeWorld) -> void:
	_read(world)
	if stages.size() != _rooms.size() or kinds.size() != _rooms.size():
		stages.resize(_rooms.size())
		kinds.resize(_rooms.size())
	tell_all()


## Every island forgotten (a run's end, a new world).
func forget() -> void:
	lay(null)


## The kind `roll` (0 to 1) picks among `among` by weight; empty with none.
static func pick(among: Array[IsleKind], roll: float) -> StringName:
	var total: float = 0.0
	for kind: IsleKind in among:
		total += kind.weight
	var at: float = roll * total
	var last: StringName = &""
	for kind: IsleKind in among:
		last = kind.id
		at -= kind.weight
		if at < 0.0:
			break
	return last


func _read(world: BiomeWorld) -> void:
	if not _rooms.is_empty() and events != null:
		events.isle_shown.emit(-1, -1, &"", Stage.WARDED, Rect2(), Vector2.ZERO, Vector2.ZERO, Rect2())
	_rooms.resize(0)
	_areas.clear()
	_middles.resize(0)
	_plates.resize(0)
	_bridges.clear()
	_floors.clear()
	_risen.resize(0)
	if world == null or world.map == null:
		return
	for room in world.map.rooms():
		var places: RoomPlaces = world.room_places(room)
		if places == null or not places.zone(IsleKind.ZONE_ISLE).has_area():
			continue
		var area: Rect2 = places.zone(IsleKind.ZONE_ISLE)
		_rooms.append(room)
		_areas.append(area)
		_middles.append(places.zone(IsleKind.ZONE_GIFTS).get_center().floor())
		_plates.append(places.zone(IsleKind.ZONE_PLATE).get_center().floor())
		_bridges.append(places.zone(IsleKind.ZONE_BRIDGE))
		_floors.append(floor_of(places, area))


## The middles of the cells of `area` over none of `places`' holes: an island's floor (and what of the
## box is the room's wall, where a stone more changes nothing).
static func floor_of(places: RoomPlaces, area: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cell: float = RoomGrid.WALL_CELL
	var holes: Array[Rect2] = []
	for hole: Rect2 in places.holes:
		if hole.intersects(area):
			holes.append(hole)
	var y: float = area.position.y + cell * 0.5
	while y < area.end.y:
		var x: float = area.position.x + cell * 0.5
		while x < area.end.x:
			# A hole covers every cell any part of it does (`RoomGrid.add_hole`).
			var box := Rect2(Vector2(x, y) - Vector2(cell, cell) * 0.5, Vector2(cell, cell))
			if not holes.any(func(hole: Rect2) -> bool: return hole.intersects(box)):
				out.append(Vector2(x, y))
			x += cell
		y += cell
	return out


## Every island laid on `grid` as it stands, in the rooms `laid` says are laid (as `PuzzleRooms.relay`:
## the grid's layers are laid anew before this, so there is nothing to take back).
func relay(grid: RoomGrid, laid: PackedByteArray = PackedByteArray()) -> void:
	if grid == null:
		return
	for isle in _rooms.size():
		if not _is_laid(isle, laid):
			continue
		if stages[isle] == Stage.WARDED and grid.relay_touches(_areas[isle]):
			grid.relay_solid(_cells(isle, grid))
		elif stages[isle] == Stage.BRIDGED and grid.relay_touches(_bridges[isle]):
			grid.cut(_bridges[isle])


## The bridges risen since the last laying laid on `grid`, in the rooms laid (Flow's `_lay_pieces`); any
## other is on the grid with its other layers (`relay`).
func lay_risen(grid: RoomGrid, laid: PackedByteArray = PackedByteArray()) -> void:
	for isle: int in _risen:
		if grid != null and _is_laid(isle, laid):
			grid.cut(_bridges[isle])
	_risen.resize(0)


func _is_laid(isle: int, laid: PackedByteArray) -> bool:
	return laid.is_empty() or (_rooms[isle] < laid.size() and laid[_rooms[isle]] != 0)


func _cells(isle: int, grid: RoomGrid) -> PackedInt32Array:
	var cells := PackedInt32Array()
	for at: Vector2 in _floors[isle]:
		var cell: int = grid.cell_of(at)
		if cell >= 0:
			cells.append(cell)
	return cells


## Room `room` was cleared: its island's ward goes. False when it has none, or none warded.
func open(room: int, grid: RoomGrid, laid: PackedByteArray = PackedByteArray()) -> bool:
	var isle: int = _rooms.find(room)
	if isle < 0 or stages[isle] != Stage.WARDED:
		return false
	stages[isle] = Stage.OPEN
	if grid != null and _is_laid(isle, laid):
		grid.mark_cells(_cells(isle, grid), -1)
	_tell(isle)
	return true


## One step: the open islands whose plate a body of `bodies` (the driven ones) stands on are bridged.
## Returns their rooms (none, most steps); whoever steps it lays the bridges (`lay_risen`).
func step(bodies: Array[Node2D]) -> PackedInt32Array:
	var risen := PackedInt32Array()
	for isle in _rooms.size():
		if stages[isle] != Stage.OPEN:
			continue
		for node: Node2D in bodies:
			var body := node as Actor
			if body == null or not body.is_present() or body.is_airborne() or body.local_place().distance_to(_plates[isle]) > PLATE_REACH:
				continue
			stages[isle] = Stage.BRIDGED
			risen.append(_rooms[isle])
			_risen.append(isle)
			_tell(isle)
			break
	return risen


## How many islands there are; island `isle`'s room, and the island of room `room` (-1: none).
func isles() -> int:
	return _rooms.size()


func room_of(isle: int) -> int:
	return _rooms[isle]


func isle_of(room: int) -> int:
	return _rooms.find(room)


## Island `isle`'s box, the middle its things lie round, its plate and its bridge (world pixels).
func area_of(isle: int) -> Rect2:
	return _areas[isle]


func middle_of(isle: int) -> Vector2:
	return _middles[isle]


func plate_of(isle: int) -> Vector2:
	return _plates[isle]


func bridge_of(isle: int) -> Rect2:
	return _bridges[isle]


## Tell the view every island as it stands.
func tell_all() -> void:
	for isle in _rooms.size():
		_tell(isle)


func _tell(isle: int) -> void:
	if events != null:
		events.isle_shown.emit(isle, _rooms[isle], kinds[isle], stages[isle], _areas[isle], _middles[isle], _plates[isle], _bridges[isle])
