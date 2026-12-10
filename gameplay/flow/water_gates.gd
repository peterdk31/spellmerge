class_name WaterGates
extends RefCounted
## A biome's water gates (open-world OW5, docs/milestones/open-world.md, "Still water"; OW4's
## `GateRule.GATE_WATER`): still water laid across every bridge into a room the map gates by water, a
## band on the bridge just past the mouth of the room at its other end, the one it hangs off
## (`BiomeWorld.water_gate_rect`), so nobody walks out onto it until it is frozen. Passed once any cell of its water is ice (`Gates.pass_room`: its Y map mark
## goes, for everyone, and stays gone), but **the water comes back** as its ice melts: whoever is on
## the far side freezes it again or leaves by the map's teleport.
##
## Flow's (as its `LockDoors` are). Not state: the bands are laid from the map (a laying: as the biome
## begins and after a restore, the grid's layers are not state), and whether a gate is passed is
## `Gates`'. The ice is the grid's state.

## Not state: the bus, each band's room and its world rectangle, laid from the map (`lay`).
const DERIVED: Array[StringName] = [&"events", &"_rooms", &"_bands", &"_cells"]

## The bus (set by Flow): each band told to the view as it is laid (`gate_band_shown`, for the need
## marks in the world), every one forgotten as the biome goes.
var events: EventBus = null

var _rooms: PackedInt32Array = PackedInt32Array()
var _bands: Array[Rect2] = []
## Each band's water cells in the grid (as laid), one list a band.
var _cells: Array[PackedInt32Array] = []


## Lay the water of every water gate `gates` names into `grid` from the biome laid in `world`: a band
## at each mouth where a bridge meets a gated room. Laid after the biome's own walls.
func lay(gates: Gates, world: BiomeWorld, grid: RoomGrid) -> void:
	var had: bool = not _bands.is_empty()
	_rooms.clear()
	_bands.clear()
	_cells.clear()
	if had and events != null:
		# The view forgets the bands it had (a restore onto another map lays others).
		events.gate_band_shown.emit(-1, GateRule.GATE_WATER, Rect2(), Vector2.ZERO, 0, -1)
	if gates == null or world == null or world.map == null:
		return
	var map: BiomeMap = world.map
	for bridge in map.bridges():
		for end in 2:
			var room: int = map.end_room(bridge, end)
			if gates.gate_of(room) != GateRule.GATE_WATER:
				continue
			# At the bridge's far end, past the mouth of the room it hangs off: where its wizards come
			# from, in their room's sight (the gated room is drawn dimmed until seen).
			var band: Rect2 = world.water_gate_rect(bridge, 1 - end)
			if band.size == Vector2.ZERO:
				continue
			_rooms.append(room)
			_bands.append(band)
			if events != null:
				events.gate_band_shown.emit(_bands.size() - 1, GateRule.GATE_WATER, band, world.gate_band_way(bridge, 1 - end), 0, room)
			if grid != null:
				grid.add_water(band)
				_cells.append(_water_in(grid, band))
			else:
				_cells.append(PackedInt32Array())


## How many bands are laid.
func bands() -> int:
	return _bands.size()


## Band `band`'s world rectangle and its room (tests, the view).
func band_rect(band: int) -> Rect2:
	return _bands[band] if band >= 0 and band < _bands.size() else Rect2()


func band_room(band: int) -> int:
	return _rooms[band] if band >= 0 and band < _rooms.size() else -1


## Each water gate not passed yet whose band has a cell of ice is passed now (`Gates.pass_room`).
## Returns how many were passed.
func follow(gates: Gates, grid: RoomGrid) -> int:
	if grid == null or gates == null or grid.water.ice_cells.is_empty():
		return 0
	var count: int = 0
	for band in _bands.size():
		var room: int = _rooms[band]
		if gates.is_passed(room):
			continue
		for cell in _cells[band]:
			if grid.water.is_ice(cell):
				if gates.pass_room(room):
					count += 1
				break
	return count


## The water cells of `grid` in world rectangle `rect`.
static func _water_in(grid: RoomGrid, rect: Rect2) -> PackedInt32Array:
	var found := PackedInt32Array()
	var y: float = rect.position.y + RoomGrid.WALL_CELL * 0.5
	while y < rect.end.y:
		var x: float = rect.position.x + RoomGrid.WALL_CELL * 0.5
		while x < rect.end.x:
			var cell: int = grid.cell_of(Vector2(x, y))
			if cell >= 0 and grid.water.is_water(cell) and not found.has(cell):
				found.append(cell)
			x += RoomGrid.WALL_CELL
		y += RoomGrid.WALL_CELL
	return found
