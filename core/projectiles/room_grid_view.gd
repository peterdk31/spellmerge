class_name RoomGridView
extends RefCounted
## What the views read of the room grid's live answers (perf plan change 4, T4-10f:
## docs/milestones/perf-plan.md; the owner's decision of 2026-12-01, a copy by object): which
## places are sealed (`is_sealed`) and awake (`is_awake`), and which mouths are shut
## (`is_shut_mouth`), the three things a tick's steps change that the drawn frame asks (the foes'
## edge markers, the mouths' doors, a room's music); and where a room's wall is no mouth
## (`is_void_wall`, the void's own grid, which only a laying writes: read from the grid as it
## is). Feel asks it, never the grid, so a tick on a
## thread of its own can seal a room and shut a door while a frame is drawn. The grid holds its one
## view (`RoomGrid.view`); the simulation keeps asking the grid.
##
## Two ways, as the actor table's view (core/actors/actors_view.gd):
##
##     attached  (today, and the web for good) the seals and the sleep ARE the grid's own arrays
##               (shared, nothing copied) and a shut mouth is asked of the grid as it comes: a
##               room sealed outside a tick shows at once, as it did.
##     detached  (`RoomGrid.detach_view`; for the tick's thread, perf plan T4-11) they are this
##               view's own, filled by `copy_from` and by nothing else: a frame reads what the
##               last copy held, whatever the steps wrote since.
##
## Only the small live sets are copied: a byte a place twice, and the shut mouths' cells (a few
## cells a door, which the grid keeps beside its wall grid for this: `RoomGrid._shut_cells`). The
## wall grid itself (megabytes in a biome) is never copied; what else the frame asks of the grid
## (the places, a wall's cell, a hole) is laid as a room or a biome is built and asked of the grid
## still (tests/core/test_view_reads_sim.gd holds each to a budget). The grid copies a detached
## view at each tick's end (`hand_view`, which the manager calls), and at once where its places or
## its walls are laid anew outside a tick's steps (`clear_places`, `clear_walls`). Not state
## (core/sim/README.md): the grid's DERIVED `view`.

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

## True while this view holds copies of its own (see the class doc).
var detached: bool = false

## The grid, held weakly (the grid holds this view: no cycle of counted references).
var _grid: WeakRef = null
var _sealed: PackedByteArray = PackedByteArray()
var _asleep: PackedByteArray = PackedByteArray()
## The shut mouths' cells and the wall grid's frame as the last copy held them: read only detached.
var _shut: Dictionary[int, bool] = {}
var _origin: Vector2 = Vector2.ZERO
var _wall_w: int = 1
var _wall_h: int = 1


func _init(grid: RoomGrid) -> void:
	_grid = weakref(grid)
	link(grid)


## Attached: the seals and the sleep are `grid`'s own arrays (again, should it set them anew).
## Nothing for a detached view, which holds its copies.
func link(grid: RoomGrid) -> void:
	if detached:
		return
	_sealed = grid._sealed
	_asleep = grid._asleep


## Detached from now on: sets of its own, holding `grid` as it is.
func detach(grid: RoomGrid) -> void:
	if detached:
		return
	detached = true
	_sealed = PackedByteArray()
	_asleep = PackedByteArray()
	copy_from(grid)


## Attached again: `grid`'s own (tests; the game never goes back).
func attach(grid: RoomGrid) -> void:
	detached = false
	link(grid)


## A detached view takes `grid` as it is now (the tick's end, `RoomGrid.hand_view`): each set
## filled in place. Nothing for an attached view, which is the grid's.
func copy_from(grid: RoomGrid) -> void:
	if not detached:
		return
	_sealed.clear()
	_sealed.append_array(grid._sealed)
	_asleep.clear()
	_asleep.append_array(grid._asleep)
	_shut.clear()
	_shut.merge(grid._shut_cells)
	_origin = grid._bounds.position
	_wall_w = grid._wall_w
	_wall_h = grid._wall_h


## A number that changes when the seals or the shut mouths change (a hash of both, as this view
## answers them: the grid's own while attached, the last copy's detached): a look that reads them
## (the mouths' doors, gameplay/feel/mouth_looks.gd) reads them again only when it changed. Two
## hashes of a few hundred bytes, no allocation.
func answers() -> int:
	var shut: Dictionary[int, bool] = _shut
	if not detached:
		var grid: RoomGrid = _grid.get_ref() as RoomGrid
		if grid != null:
			shut = grid._shut_cells
	return hash(_sealed) * 1000003 + hash(shut)


## True while place `place` is sealed (`RoomGrid.is_sealed`).
func is_sealed(place: int) -> bool:
	return place >= 0 and place < _sealed.size() and _sealed[place] != 0


## True while place `place` is awake (`RoomGrid.is_awake`: always for a place out of them all).
func is_awake(place: int) -> bool:
	return place < 0 or place >= _asleep.size() or _asleep[place] == 0


## True when the cell at `point` is a room's wall that is no mouth (`RoomGrid.is_void_wall`): where a
## laid piece shows the void (gameplay/feel/void_edges.gd). Asked of the grid's own void grid,
## attached or detached: only a laying writes it (perf plan T4-11i; core/sim/README.md, "Laying"),
## which runs on the main thread with the tick parked, never beside a drawn frame, so nothing is
## copied.
func is_void_wall(point: Vector2) -> bool:
	var grid: RoomGrid = _grid.get_ref() as RoomGrid
	return grid != null and grid.is_void_wall(point)


## `to`, or where the way there from `from` first meets a room's wall that is no mouth (as `is_void_wall`, and
## asked the same way).
func clip_to_void_walls(from: Vector2, to: Vector2) -> Vector2:
	var grid: RoomGrid = _grid.get_ref() as RoomGrid
	var hit: float = grid.void_wall_hit(from, to) if grid != null else -1.0
	return to if hit < 0.0 else from.lerp(to, hit)


## `to`, or where the way there from `from` first meets a room's wall or a shut mouth: where a shot or a beam in the
## room ends, but for what stands in it.
func clip_to_room(from: Vector2, to: Vector2) -> Vector2:
	var end: Vector2 = clip_to_void_walls(from, to)
	var grid: RoomGrid = _grid.get_ref() as RoomGrid
	var shut_cells: Dictionary[int, bool] = _shut if detached or grid == null else grid._shut_cells
	if shut_cells.is_empty():
		return end
	# (No step is longer than a cell, so none passes a door but over a corner of it.)
	var steps: int = maxi(ceili(from.distance_to(end) / RoomGrid.WALL_CELL), 1)
	var corner: Vector2 = origin()
	var wide: int = columns()
	var at: Vector2 = (from - corner) / RoomGrid.WALL_CELL
	var step: Vector2 = (end - from) / (RoomGrid.WALL_CELL * steps)
	if shut_cells.has(floori(at.y) * wide + floori(at.x)):
		return from
	for n in range(1, steps + 1):
		at += step
		if shut_cells.has(floori(at.y) * wide + floori(at.x)):
			# Its edge lies in this step: by halves.
			var clear: float = float(n - 1) / steps
			var shut: float = float(n) / steps
			for half in 5:
				var middle: float = (clear + shut) * 0.5
				if is_shut_mouth(from.lerp(end, middle)):
					shut = middle
				else:
					clear = middle
			return from.lerp(end, shut)
	return end


## True when the cell at `point` is a shut mouth (`RoomGrid.is_shut_mouth`).
func is_shut_mouth(point: Vector2) -> bool:
	if not detached:
		var grid: RoomGrid = _grid.get_ref() as RoomGrid
		return grid != null and grid.is_shut_mouth(point)
	if _shut.is_empty():
		return false
	var x: int = floori((point.x - _origin.x) / RoomGrid.WALL_CELL)
	var y: int = floori((point.y - _origin.y) / RoomGrid.WALL_CELL)
	return x >= 0 and x < _wall_w and y >= 0 and y < _wall_h and _shut.has(y * _wall_w + x)


## The wall grid's corner and its columns and rows, for a view that draws by cell.
func origin() -> Vector2:
	var grid: RoomGrid = _grid.get_ref() as RoomGrid
	return grid._bounds.position if grid != null and not detached else _origin


func columns() -> int:
	var grid: RoomGrid = _grid.get_ref() as RoomGrid
	return grid._wall_w if grid != null and not detached else _wall_w


func rows() -> int:
	var grid: RoomGrid = _grid.get_ref() as RoomGrid
	return grid._wall_h if grid != null and not detached else _wall_h
