class_name AIWays
extends RefCounted
## Way-finding over the room grid (the owner, 2026-12-10): the way a body walks to a goal over the
## ground it can stand on, round walls, props' ground, holes and the void, so an enemy is never pinned
## at a wide pit or in a pocket between pits where a way exists. A small A* over the room grid's cells
## taken two by two (`CELL`, 16 px, laid on the grid's own 8 px cells, so a 24 px crossing always holds
## a whole one): a cell is open when none of its four grid cells is one a walk stops at (a wall, a
## stone, a prop's ground or a hole: `RoomGrid.walk_blocked`). It answers the point to walk at now:
## the farthest cell of the way, a few ahead, that a body of its width walks to in a line
## (`walk_line`); the steering (`AIBrain`) does the rest: the last stretch, crowding, dodging, wells.
##
## **Hazards** (the owner, 2026-12-12): the lasting spells on the floor that would hurt the body asking
## (a rune, a pool, a wall: its brain's `ProjectileManager.hazards_hurting`, only those that may
## reach the ask's window: `hazard_area`, `hazards_hurting_in`) are closed cells for its
## ask, as a wall is: a cell whose middle is within a hazard's keep-out (`AISight.hazard_keep` and the
## body's reach round its middle) is written shut in the ask's memo of open cells before the search
## (`_close_hazards`), so the search itself, here and in the kernel, is untouched; and the point it
## answers is never one whose line crosses a hazard (`AISight.hazard_along`). A goal in a hazard is
## headed for at the nearest open cell (`GOAL_RINGS`), else there is no way and the brain steers.
##
## **The same on every machine** (core/sim/README.md): a way is worked out from the grid as it is now
## and nothing else: whole-number costs (`STRAIGHT`, `DIAGONAL`, an octile guess), the open cells in a
## heap ordered by weighted cost and guess, then guess, then cell number, the neighbours in one
## written order, a fixed most of cells looked at (`MOST_CELLS`). Nothing is kept from one ask to the
## next but scratch, stamped per ask, so a snapshot restored asks the same and gets the same (no
## engine navigation).
##
## **Cost:** it is asked only at a brain's decision, only when the straight walk is not clear, and a
## way found (or none found, for a while) is kept until it no longer serves (`AIBrain.walk_round`); the scratch is made once, grown
## to the largest window asked, and nothing is allocated per ask. The window is the place the body
## stands in (a biome's room or bridge), or the whole grid in a world with no places, cut round the
## body and the goal past `MOST_WINDOW` cells.
##
## **Native:** the search (`_search`, `_lay_path`) runs in the native module's `BodyKernel.way_search`
## (native/src/way_search.cpp) when it is loaded, else here: this GDScript is the reference the C++
## mirrors line by line, and the fallback (native/README.md). Both give the same way, cell for cell,
## and the same count of cells looked at (tests/gameplay/ai/test_ai_ways_native.gd); `use_native(false)`
## runs the GDScript.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const NativeScript := preload("res://core/native/native.gd")

## A way's cell: GRID_CELLS of the room grid's cells a side (`RoomGrid.WALL_CELL`, 8 px).
const GRID_CELLS: int = 2
const CELL: float = RoomGrid.WALL_CELL * GRID_CELLS
## Whole-number costs of a step straight and a step on the diagonal.
const STRAIGHT: int = 10
const DIAGONAL: int = 14
## The guess counts GUESS_WEIGHT / COST_WEIGHT times a step's cost (a weighted A*): it looks at far
## fewer cells round a moat, for a way at most that many times the shortest.
const COST_WEIGHT: int = 1
const GUESS_WEIGHT: int = 2
## The most cells one ask takes off its heap: past it, no way (the caller steers as before).
const MOST_CELLS: int = 4096
## The most cells a window holds: past it, the window is cut to the body and the goal and
## `WINDOW_MARGIN` round them.
const MOST_WINDOW: int = 16384
const WINDOW_MARGIN: float = 384.0
## How many cells of the way ahead it looks for the farthest it walks to in a line.
const LOOK_AHEAD: int = 24
## How many rings of cells round a closed goal it looks for an open one to head for.
const GOAL_RINGS: int = 3
## The neighbours, in their written order: the four straight, then the four diagonals.
const STEP_X: Array[int] = [1, 0, -1, 0, 1, -1, -1, 1]
const STEP_Y: Array[int] = [0, 1, 0, -1, 1, 1, -1, -1]
## The straight neighbours (bits of their numbers) each diagonal needs open: down-right needs right
## and down, down-left down and left, up-left left and up, up-right up and right.
const DIAGONAL_SIDES: Array[int] = [0b0011, 0b0110, 0b1100, 0b1001]
## A heap key: its cost, its guess and its cell, each in KEY_BITS bits.
const KEY_BITS: int = 20
const KEY_MASK: int = (1 << KEY_BITS) - 1

## Scratch, shared by every ask and stamped per ask (core/sim/README.md: a cache, not state): one
## object of it (`_shared`, made at the first ask), whose members are quicker to reach than statics.
const DERIVED: Array[StringName] = [&"_shared", &"_stamp", &"_seen", &"_shut", &"_open_seen", &"_open", &"_cost", &"_came", &"_heap", &"_path", &"_path_count", &"_origin", &"_grid_x", &"_grid_y", &"_columns", &"_rows", &"_looked", &"looked", &"asks", &"ways_on", &"_kernel", &"_hovers", &"_hover_cells"]

static var _shared: AIWays = null


## The room grid's cells as the native search reads them (`BodyKernel.way_search`: `_wall_cells`,
## `_walk_cells`, `_wall_w`, `_wall_h`) for a body that hovers: what its walk stops at is the
## void round the room alone (`RoomGrid._floor_of`). Each is the grid's own, read as it is asked, never a copy kept; it names the grid only for
## the length of a search.
class HoverCells extends RefCounted:
	const DERIVED: Array[StringName] = [&"grid"]
	var grid: RoomGrid = null
	var _wall_cells: PackedByteArray:
		get:
			return grid._wall_cells
	var _walk_cells: PackedByteArray:
		get:
			return grid._floor_of(true, true)
	var _wall_w: int:
		get:
			return grid._wall_w
	var _wall_h: int:
		get:
			return grid._wall_h


## Per cell: the ask it was last reached in (its `_cost` and `_came` hold then), the ask it was taken
## off the heap in, the ask it was looked at in (`_open` holds then) and whether it was open.
var _stamp: int = 0
var _seen: PackedInt32Array = PackedInt32Array()
var _shut: PackedInt32Array = PackedInt32Array()
var _open_seen: PackedInt32Array = PackedInt32Array()
var _open: PackedByteArray = PackedByteArray()
var _cost: PackedInt32Array = PackedInt32Array()
var _came: PackedInt32Array = PackedInt32Array()
var _heap: PackedInt64Array = PackedInt64Array()
var _path: PackedInt32Array = PackedInt32Array()
## How many of `_path`'s first cells hold the last way found.
var _path_count: int = 0
## The window of the ask under way: its corner, the room grid's cell there, and its size in cells.
var _origin: Vector2 = Vector2.ZERO
var _grid_x: int = 0
var _grid_y: int = 0
var _columns: int = 0
var _rows: int = 0
## Whether the ask under way is a hovering body's (`Actor.hovers`: no body's ground closes a cell), and
## the grid as the kernel then reads it.
var _hovers: bool = false
var _hover_cells: HoverCells = HoverCells.new()
## How many cells the ask under way has taken off its heap.
var _looked: int = 0
## How many cells the last ask took off its heap (the tests and the benchmark read it).
static var looked: int = 0
## How many asks searched since the start (the benchmark reads it).
static var asks: int = 0
## Way-finding on (the game's, always); a benchmark turns it off to time steering alone.
static var ways_on: bool = true
## The native module's `BodyKernel`, checked to hold AIWays' numbers (`way_configure`), or null (no
## module, or switched off by a test or the benchmark): this machine's choice, never a result's.
static var _kernel: Object = _native_kernel()


## Whether the search runs in the native module's kernel.
static func native_on() -> bool:
	return _kernel != null


## Run the search in the native module's kernel (when it is loaded) or in `_search`.
static func use_native(on: bool) -> void:
	_kernel = _native_kernel() if on else null


static func _native_kernel() -> Object:
	var kernel: Object = NativeScript.body_kernel()
	# A library built before the search was added runs the GDScript, as does one whose numbers differ.
	if kernel == null or not kernel.has_method(&"way_search") or not kernel.call(&"way_configure", {"GRID_CELLS": GRID_CELLS, "STRAIGHT": STRAIGHT, "DIAGONAL": DIAGONAL, "COST_WEIGHT": COST_WEIGHT, "GUESS_WEIGHT": GUESS_WEIGHT, "MOST_CELLS": MOST_CELLS, "KEY_BITS": KEY_BITS, "STEP_X": STEP_X, "STEP_Y": STEP_Y, "DIAGONAL_SIDES": DIAGONAL_SIDES}):
		return null
	return kernel


## The point a body of `radius` at `from` walks at now to get to `goal` over the ground: the farthest
## cell of the way, at most LOOK_AHEAD ahead, it walks to in a line (`walk_line`), else the way's next
## cell. Vector2.INF when there is no way (none within MOST_CELLS, the goal walled off or out of the
## window), no grid, or `goal` is in the body's own cell. The callers ask only when the straight walk
## is not clear (`AIBrain.walk_round`).
##
## `hazards` (its first `hazard_count`) are the slots of the hazards that would hurt the body,
## `hazard_round` how far round its middle a hit takes it and `middle` its middle from its feet (a
## way is of feet; a hazard hurts the middle): their cells are closed for this ask. A body that `hovers`
## goes over the ground of bodies.
static func toward(projectiles: ProjectilesScript, from: Vector2, goal: Vector2, radius: float, hazards: PackedInt32Array = PackedInt32Array(), hazard_count: int = 0, hazard_round: float = 0.0, middle: Vector2 = Vector2.ZERO, hovers: bool = false) -> Vector2:
	looked = 0
	if not ways_on or projectiles == null or not from.is_finite() or not goal.is_finite():
		return Vector2.INF
	if _shared == null:
		_shared = AIWays.new()
	asks += 1
	_shared._hovers = hovers
	var point: Vector2 = _shared._find(projectiles, from, goal, radius, hazards, hazard_count, maxf(radius, hazard_round), middle)
	looked = _shared._looked
	return point


## `toward` in the shared scratch.
func _find(projectiles: ProjectilesScript, from: Vector2, goal: Vector2, radius: float, hazards: PackedInt32Array, hazard_count: int, hazard_round: float, middle: Vector2) -> Vector2:
	_looked = 0
	var grid: RoomGrid = projectiles.grid()
	if not _window(grid, projectiles.bounds(), from, goal):
		return Vector2.INF
	_stamp += 1
	var start: int = _cell_of(from)
	_close_hazards(projectiles, hazards, hazard_count, hazard_round, middle, start)
	var end: int = _goal_cell(grid, _cell_of(goal))
	if start < 0 or end < 0 or start == end:
		return Vector2.INF
	# The kernel takes a window whose cells fit a heap key's cell bits (every window but a far ask's
	# in a world with no places); past that the GDScript runs, as it always has.
	var found: bool = false
	if _kernel != null and _columns * _rows <= KEY_MASK + 1:
		found = _search_native(grid, start, end)
		if _looked < 0:
			# The kernel refused the arrays: a fresh stamp (nothing it may have written counts), its
			# hazards shut again, and the search here.
			_looked = 0
			_stamp += 1
			_close_hazards(projectiles, hazards, hazard_count, hazard_round, middle, start)
			found = _search(grid, start, end)
	else:
		found = _search(grid, start, end)
	if not found:
		return Vector2.INF
	# `_path` runs from the goal (0) back to the start (last).
	var last: int = _path_count - 1
	var best: Vector2 = _middle(_path[maxi(last - 1, 0)])
	for k in range(last - 1, maxi(last - 1 - LOOK_AHEAD, -1), -1):
		var point: Vector2 = goal if k == 0 else _middle(_path[k])
		if not walk_line(projectiles, from, point, radius, _hovers):
			break
		if hazard_count > 0 and AISight.hazard_along(projectiles, hazards, hazard_count, from + middle, point + middle, hazard_round):
			break
		best = point
	return best


## True when a body of `radius` walks from `from` to `to` in a line: no wall, prop's ground or hole on
## the line through its middle nor on the two lines `radius` either side of it.
static func walk_line(projectiles: ProjectilesScript, from: Vector2, to: Vector2, radius: float, hovers: bool = false) -> bool:
	if not AISight.walk_clear(projectiles, from, to, hovers):
		return false
	var way: Vector2 = to - from
	if way == Vector2.ZERO or radius <= 0.0:
		return true
	var side: Vector2 = Vector2(-way.y, way.x).normalized() * radius
	return AISight.walk_clear(projectiles, from + side, to + side, hovers) and AISight.walk_clear(projectiles, from - side, to - side, hovers)


## The window of this ask (`_origin`, `_columns`, `_rows`), laid on the grid's cells: the place `from`
## stands in, else the whole grid; cut round `from` and `goal` past MOST_WINDOW cells. The scratch is
## grown to hold it. False when `from` is outside it.
func _window(grid: RoomGrid, bounds: Rect2, from: Vector2, goal: Vector2) -> bool:
	var area: Rect2 = _window_area(grid, bounds, from, goal)
	if not area.has_area():
		return false
	var corner: Vector2 = ((area.position - bounds.position) / CELL).floor()
	var low: Vector2 = bounds.position + corner * CELL
	_origin = low
	_grid_x = int(corner.x) * GRID_CELLS
	_grid_y = int(corner.y) * GRID_CELLS
	_columns = maxi(ceili((area.end.x - low.x) / CELL), 1)
	_rows = maxi(ceili((area.end.y - low.y) / CELL), 1)
	var cells: int = _columns * _rows
	if _seen.size() < cells:
		_seen.resize(cells)
		_shut.resize(cells)
		_open_seen.resize(cells)
		_open.resize(cells)
		_cost.resize(cells)
		_came.resize(cells)
		# A way holds each cell once at most: room for the longest (the kernel never grows it).
		_path.resize(cells)
		# Stamps start over in grown scratch, so no old stamp matches.
		_seen.fill(0)
		_shut.fill(0)
		_open_seen.fill(0)
		_stamp = 0
	if _heap.size() < MOST_CELLS * 8 + 8:
		_heap.resize(MOST_CELLS * 8 + 8)
	return _cell_of(from) >= 0


## The window's cell at `point`, -1 outside it.
func _cell_of(point: Vector2) -> int:
	var x: int = floori((point.x - _origin.x) / CELL)
	var y: int = floori((point.y - _origin.y) / CELL)
	if x < 0 or x >= _columns or y < 0 or y >= _rows:
		return -1
	return y * _columns + x


## The middle of the window's cell `cell`.
func _middle(cell: int) -> Vector2:
	return _origin + (Vector2(cell % _columns, cell / _columns) + Vector2(0.5, 0.5)) * CELL


## True when cell `cell` is open ground (looked at once an ask).
func _is_open(grid: RoomGrid, cell: int) -> bool:
	if _open_seen[cell] != _stamp:
		_open_seen[cell] = _stamp
		_open[cell] = 1 if _ground_at(grid, cell % _columns, cell / _columns) else 0
	return _open[cell] != 0


## True when the window's cell at (`x`, `y`) is open ground: none of its four grid cells is one a
## walk stops at (`RoomGrid.walk_blocked`).
func _ground_at(grid: RoomGrid, x: int, y: int) -> bool:
	var gx: int = _grid_x + x * GRID_CELLS
	var gy: int = _grid_y + y * GRID_CELLS
	return not (grid.walk_blocked(gx, gy, _hovers) or grid.walk_blocked(gx + 1, gy, _hovers) or grid.walk_blocked(gx, gy + 1, _hovers) or grid.walk_blocked(gx + 1, gy + 1, _hovers))


## The cell to head for at goal cell `cell`: itself when open, else the nearest open one within
## GOAL_RINGS rings (the first in ring order on a tie); -1 for none or outside the window.
func _goal_cell(grid: RoomGrid, cell: int) -> int:
	if cell < 0:
		return -1
	if _is_open(grid, cell):
		return cell
	var cx: int = cell % _columns
	var cy: int = cell / _columns
	for ring in range(1, GOAL_RINGS + 1):
		var best: int = -1
		var best_far: int = 1 << 30
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var x: int = cx + dx
				var y: int = cy + dy
				if x < 0 or x >= _columns or y < 0 or y >= _rows:
					continue
				var far: int = dx * dx + dy * dy
				if far < best_far and _is_open(grid, y * _columns + x):
					best_far = far
					best = y * _columns + x
		if best >= 0:
			return best
	return -1


## The area an ask from `from` to `goal` looks at (`_window`, before it is laid on cells): the place
## the body stands in, or the bounds, cut round the body and the goal when wide.
static func _window_area(grid: RoomGrid, bounds: Rect2, from: Vector2, goal: Vector2) -> Rect2:
	var area: Rect2 = bounds
	if grid.places() > 0:
		var place: int = grid.place_at(from)
		if place >= 0:
			area = grid.place_rect(place).intersection(bounds)
	if area.size.x * area.size.y > float(MOST_WINDOW) * CELL * CELL:
		var round_both: Rect2 = Rect2(from, Vector2.ZERO).expand(goal).grow(WINDOW_MARGIN)
		area = area.intersection(round_both)
	return area


## Where the hazards that may matter to `toward(projectiles, from, goal, radius, ..., hazard_round,
## middle)` are (world pixels, round the body's middle): its window's cells, the body and the goal,
## grown by how far a body keeps out past a hazard's radius. A brain hands `toward` only the hazards
## that meet it (`ProjectileManager.hazards_hurting_in`); the way is the same as with all of them.
static func hazard_area(projectiles: ProjectilesScript, from: Vector2, goal: Vector2, radius: float, hazard_round: float, middle: Vector2) -> Rect2:
	if projectiles == null or projectiles.grid() == null or not from.is_finite() or not goal.is_finite():
		return Rect2()
	var bounds: Rect2 = projectiles.bounds()
	var area: Rect2 = _window_area(projectiles.grid(), bounds, from, goal)
	# Laid on cells from the bounds' corner as `_window` lays it: its cells' middles are inside.
	var low: Vector2 = bounds.position + ((area.position - bounds.position) / CELL).floor() * CELL
	var cells: Rect2 = Rect2(low, Vector2.ZERO).expand(Vector2(low.x + maxi(ceili((area.end.x - low.x) / CELL), 1) * CELL, low.y + maxi(ceili((area.end.y - low.y) / CELL), 1) * CELL))
	var reach: Rect2 = cells.expand(from).expand(goal)
	return Rect2(reach.position + middle, reach.size).grow(maxf(radius, hazard_round) + AISight.HAZARD_MARGIN)


## `_search` in the native module's kernel, on this scratch in place; `_search` itself (logged by the
## kernel) when it refuses the arrays.
func _search_native(grid: RoomGrid, start: int, end: int) -> bool:
	var cells: Object = grid
	if _hovers:
		_hover_cells.grid = grid
		cells = _hover_cells
	var found: Vector2i = _kernel.call(&"way_search", cells, _grid_x, _grid_y, _columns, _rows, _stamp, start, end, _seen, _shut, _open_seen, _open, _cost, _came, _heap, _path)
	_hover_cells.grid = null
	if found.x < 0:
		# Refused (logged by the kernel): `_find` searches here.
		_looked = -1
		return false
	_looked = found.x
	_path_count = found.y
	return found.y > 0


## Shut, in this ask's memo of open cells (`_open_seen`, `_open`), every cell of the window where a
## body with its feet at the cell's middle has its middle (`body`, from its feet) within the keep-out
## of one of the first `count` hazards in `slots` (`AISight.hazard_keep` plus `round_it`, round its
## core: `AISight.hazard_core`), but `start` (the body may stand in one: it walks out by its
## steering). Only the cells round each hazard are looked at. In C++ when the module is loaded
## (`ShotKernel.close_hazards`, native/src/hazards_near.cpp: a wall's row of many cells, each measured
## here by three calls, cost the most of a brain's step among walls; the owner, 2026-12-17), else, or
## when it refuses, `_gd_close_hazards`.
func _close_hazards(projectiles: ProjectilesScript, slots: PackedInt32Array, count: int, round_it: float, body: Vector2, start: int) -> void:
	if count <= 0:
		return
	var kernel: Object = projectiles.hazard_kernel()
	if kernel != null and int(kernel.call(&"close_hazards", projectiles, slots, count, round_it, body, start, _origin, CELL, _columns, _rows, _stamp, _open_seen, _open, AISight.HAZARD_MARGIN)) != ProjectilesScript.HAZARDS_REFUSED:
		return
	_gd_close_hazards(projectiles, slots, count, round_it, body, start)


## `_close_hazards` in GDScript: the reference `ShotKernel.close_hazards` mirrors line by line, and the
## fallback.
func _gd_close_hazards(projectiles: ProjectilesScript, slots: PackedInt32Array, count: int, round_it: float, body: Vector2, start: int) -> void:
	for n in count:
		var slot: int = slots[n]
		var at_hazard: Vector2 = projectiles.hazard_position(slot)
		if not at_hazard.is_finite():
			continue
		# In feet: the hazard as far the other way as the body's middle is from its feet.
		var middle: Vector2 = at_hazard - body
		var half: Vector2 = projectiles.hazard_half(slot)
		var keep: float = AISight.hazard_keep(projectiles, slot) + round_it
		var reach: Vector2 = Vector2(absf(half.x) + keep, absf(half.y) + keep)
		var low_x: int = maxi(floori((middle.x - reach.x - _origin.x) / CELL), 0)
		var low_y: int = maxi(floori((middle.y - reach.y - _origin.y) / CELL), 0)
		var high_x: int = mini(floori((middle.x + reach.x - _origin.x) / CELL), _columns - 1)
		var high_y: int = mini(floori((middle.y + reach.y - _origin.y) / CELL), _rows - 1)
		for y in range(low_y, high_y + 1):
			for x in range(low_x, high_x + 1):
				var cell: int = y * _columns + x
				if cell == start:
					continue
				var at: Vector2 = _middle(cell) + body
				if AISight.hazard_core(projectiles, slot, at).distance_squared_to(at) < keep * keep:
					_open_seen[cell] = _stamp
					_open[cell] = 0


## A* from `start` to `end` over the open cells (the start may be closed: a body at a lip). True with
## the way in `_path` (from `end` back to `start`); false when none is found within MOST_CELLS. The
## heap's pushes and pops and the open cells' memo are written out in the loop (it is the hot part).
func _search(grid: RoomGrid, start: int, end: int) -> bool:
	var columns: int = _columns
	var rows: int = _rows
	var stamp: int = _stamp
	var room: int = _heap.size()
	var gx: int = end % columns
	var gy: int = end / columns
	var size: int = 1
	_seen[start] = stamp
	_cost[start] = 0
	_came[start] = -1
	_heap[0] = start
	while size > 0:
		# Pop the least key.
		var cell: int = _heap[0] & KEY_MASK
		size -= 1
		if size > 0:
			var last_key: int = _heap[size]
			var at: int = 0
			while true:
				var down: int = at * 2 + 1
				if down >= size:
					break
				if down + 1 < size and _heap[down + 1] < _heap[down]:
					down += 1
				if _heap[down] >= last_key:
					break
				_heap[at] = _heap[down]
				at = down
			_heap[at] = last_key
		if _shut[cell] == stamp:
			continue
		_shut[cell] = stamp
		_looked += 1
		if cell == end:
			_lay_path(end)
			return true
		if _looked >= MOST_CELLS:
			return false
		var x: int = cell % columns
		var y: int = cell / columns
		var here: int = _cost[cell]
		# The four straight cells' openness, for the diagonals beside them (-1: outside the window).
		var side_open: int = 0
		for n in 8:
			var nx: int = x + STEP_X[n]
			var ny: int = y + STEP_Y[n]
			if nx < 0 or nx >= columns or ny < 0 or ny >= rows:
				continue
			var next: int = ny * columns + nx
			if _open_seen[next] != stamp:
				_open_seen[next] = stamp
				_open[next] = 1 if _ground_at(grid, nx, ny) else 0
			if _open[next] == 0:
				continue
			var cost: int = here + STRAIGHT
			if n < 4:
				side_open |= 1 << n
			else:
				# No corner is cut: a diagonal step needs both straight cells beside it open (the
				# straight neighbours come first: right, down, left, up; a diagonal n sits between
				# n - 4 and n - 3, wrapping).
				if (side_open & DIAGONAL_SIDES[n - 4]) != DIAGONAL_SIDES[n - 4]:
					continue
				cost = here + DIAGONAL
			if _shut[next] == stamp or (_seen[next] == stamp and _cost[next] <= cost):
				continue
			_seen[next] = stamp
			_cost[next] = cost
			_came[next] = cell
			# Never met: at most 8 pushes a cell taken off, MOST_CELLS of them, and room for more.
			if size >= room:
				continue
			var dx: int = absi(nx - gx)
			var dy: int = absi(ny - gy)
			var guess: int = STRAIGHT * maxi(dx, dy) + (DIAGONAL - STRAIGHT) * mini(dx, dy)
			# Push it: least weighted total, then least guess, then lowest cell first.
			var key: int = (mini(cost * COST_WEIGHT + guess * GUESS_WEIGHT, KEY_MASK) << (KEY_BITS * 2)) | (mini(guess, KEY_MASK) << KEY_BITS) | next
			var up_at: int = size
			size += 1
			while up_at > 0:
				var up: int = (up_at - 1) >> 1
				if _heap[up] <= key:
					break
				_heap[up_at] = _heap[up]
				up_at = up
			_heap[up_at] = key
	return false


## The way into `_path`, from `end` back along `_came` to the start.
func _lay_path(end: int) -> void:
	var count: int = 0
	var cell: int = end
	while cell >= 0:
		count += 1
		cell = _came[cell]
	if _path.size() < count:
		_path.resize(count)
	cell = end
	for k in count:
		_path[k] = cell
		cell = _came[cell]
	_path_count = count
