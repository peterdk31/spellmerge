class_name RoomWater
extends RefCounted
## The room grid's still water and its ice (open-world OW5, docs/milestones/open-world.md, "Still
## water"): which cells are water, laid from the room or the biome map (`lay`: a template's water
## bodies, `RoomBase.WATER_LAYER`, and a water gate's band across a bridge), and which of them are
## frozen, for how long. The grid's (`RoomGrid.water`), which keeps its ground grid's water bit
## (`RoomGrid.WATER_GROUND`) by what this says: open water is ground no body walks onto (a body
## stops at its edge, as at a wall's foot, and is never drowned), while ice is walked on; shots,
## sight and rays fly over both.
##
## **Ice** (a frost touch, `freeze`): the water cells within its reach freeze from the touch outward,
## a ring of cells every RING_SECONDS, each in FREEZE_FRAMES stepped frames, and is ice (walked on)
## from its last frame for ICE_SECONDS; it melts back in MELT_FRAMES stepped frames over its last
## MELT_SECONDS and is water again (a body still on it is put on the nearest dry cell by its own move:
## `Actor.move`). A touch on ice renews it (its age back to the first frame of ice); on a cell still
## freezing, the further along of the two. **A cell's age** (`ice_age`) counts the seconds from its
## being ice: negative while it waits for its ring and freezes, 0 the moment it is ice.
##
## **State** (core/sim/README.md): the frozen cells (`ice_cells`, in cell order) and their ages, a
## per-cell timer as cover's is; hashed and snapshotted with the grid. The water itself is the room's
## layer (DERIVED, as the walls and holes are), laid again by whoever lays the room.
##
## **Lightning** (the owner's second answer H): `flood` runs from the water or ice a touch reaches
## through every water and ice cell joined to it (four ways), at most ARC_CELLS_MOST cells, in a fixed
## order (the same on every machine).

## Seconds a cell stays ice once frozen (the plan's ICE_SECONDS), its melt included.
const ICE_SECONDS: float = 20.0
## The stepped frames a cell freezes in (at least 3: the plan), each FREEZE_FRAME seconds.
const FREEZE_FRAMES: int = 3
const FREEZE_FRAME: float = 0.08
## The seconds of its freezing (FREEZE_FRAMES × FREEZE_FRAME).
const FREEZE_SECONDS: float = FREEZE_FRAMES * FREEZE_FRAME
## The seconds between one ring of cells (a cell's width further from the touch) and the next.
const RING_SECONDS: float = 0.05
## The stepped frames ice melts in, over its last MELT_SECONDS (still walked on through them).
const MELT_FRAMES: int = 3
const MELT_SECONDS: float = 1.5
## The most cells a lightning arc runs through (`flood`).
const ARC_CELLS_MOST: int = 512
## A cell's look (`look_of`): open water, freezing (frame 1 to FREEZE_FRAMES), ice, melting (frame 1
## to MELT_FRAMES), as a number: LOOK_WATER, then LOOK_FREEZING + frame - 1, LOOK_ICE, LOOK_MELTING +
## frame - 1. NOT_WATER for a cell that is no water.
const NOT_WATER: int = -1
const LOOK_WATER: int = 0
const LOOK_FREEZING: int = 1
const LOOK_ICE: int = LOOK_FREEZING + FREEZE_FRAMES
const LOOK_MELTING: int = LOOK_ICE + 1
const LOOKS: int = LOOK_MELTING + MELT_FRAMES

## Not state: the laid layer (`lay`), its size and how many of its cells are water.
const DERIVED: Array[StringName] = [&"_cells", &"_w", &"_h", &"_count", &"_layings"]

## By wall cell, 1 where it is water.
var _cells: PackedByteArray = PackedByteArray()
var _w: int = 1
var _h: int = 1
var _count: int = 0
## How many times the layer changed (`layings`: a view's cache follows it).
var _layings: int = 0
## The frozen cells (or freezing, or melting), in cell order, and each one's age (see the class doc).
var ice_cells: PackedInt32Array = PackedInt32Array()
var ice_age: PackedFloat64Array = PackedFloat64Array()


## A layer of `w` × `h` cells with no water (the grid sized anew). The ice is kept: it is state, and
## a grid sized again for the same room (a restore) finds it where it was; a new world drops it
## (`RoomGrid.clear_ice`).
func resize(w: int, h: int) -> void:
	_w = maxi(w, 1)
	_h = maxi(h, 1)
	_cells.resize(_w * _h)
	_cells.fill(0)
	_count = 0
	_layings += 1


## No water laid (the ice kept, as `resize`).
func clear() -> void:
	if _count == 0:
		return
	_cells.fill(0)
	_count = 0
	_layings += 1


## The cells `cells` (each water, `RoomGrid.open_relay`'s window) no water any more; the ice kept, as
## `clear`.
func take(cells: PackedInt32Array) -> void:
	if cells.is_empty():
		return
	for cell in cells:
		_cells[cell] = 0
	_count -= cells.size()
	_layings += 1


## How many times the layer changed since it was made (a view redraws its cells when it moves on).
func layings() -> int:
	return _layings


## True while any cell is water.
func has_water() -> bool:
	return _count > 0


## How many cells are water.
func count() -> int:
	return _count


## The cells from (`x0`, `y0`) up to (not with) (`x1`, `y1`) water, clipped to the layer, but those
## whose byte of `walls` has a bit of `marks` (a wall laid there first: water under a wall is none);
## each cell that was not water already appended to `made` (cell order), which is returned.
func lay(x0: int, y0: int, x1: int, y1: int, made: PackedInt32Array, walls: PackedByteArray = PackedByteArray(), marks: int = 0) -> PackedInt32Array:
	var walled: bool = marks != 0 and walls.size() >= _cells.size()
	for y in range(maxi(y0, 0), mini(y1, _h)):
		for x in range(maxi(x0, 0), mini(x1, _w)):
			var cell: int = y * _w + x
			if _cells[cell] == 0 and not (walled and (walls[cell] & marks) != 0):
				_cells[cell] = 1
				_count += 1
				made.append(cell)
	if not made.is_empty():
		_layings += 1
	return made


## True when cell `cell` is water (frozen or not).
func is_water(cell: int) -> bool:
	return cell >= 0 and cell < _cells.size() and _cells[cell] != 0


## The layer, one byte a cell (read only: the views and the tests).
func cells() -> PackedByteArray:
	return _cells


## Where cell `cell` is in `ice_cells`, or -1 when it is not frozen.
func ice_index(cell: int) -> int:
	var at: int = ice_cells.bsearch(cell)
	return at if at < ice_cells.size() and ice_cells[at] == cell else -1


## True when cell `cell` is ice a body walks on: water, frozen through (its age 0 or more), not
## melted yet.
func is_ice(cell: int) -> bool:
	var at: int = ice_index(cell)
	return at >= 0 and ice_age[at] >= 0.0


## True when water cell `cell` is open water (a body stops at its edge): water and not ice.
func is_open(cell: int) -> bool:
	return is_water(cell) and not is_ice(cell)


## Cell `cell`'s look (LOOK_*; NOT_WATER for no water).
func look_of(cell: int) -> int:
	if not is_water(cell):
		return NOT_WATER
	var at: int = ice_index(cell)
	return LOOK_WATER if at < 0 else look_at_age(ice_age[at])


## The look of a frozen cell of age `age` (LOOK_WATER while it waits for its ring).
static func look_at_age(age: float) -> int:
	if age < -FREEZE_SECONDS:
		return LOOK_WATER
	if age < 0.0:
		return LOOK_FREEZING + mini(floori((age + FREEZE_SECONDS) / FREEZE_FRAME), FREEZE_FRAMES - 1)
	var melt_from: float = ICE_SECONDS - MELT_SECONDS
	if age < melt_from:
		return LOOK_ICE
	return LOOK_MELTING + mini(floori((age - melt_from) / (MELT_SECONDS / MELT_FRAMES)), MELT_FRAMES - 1)


## Freeze water cell `cell`, its freezing beginning `delay` seconds from now (its ring's); nothing for
## a cell that is no water.
func freeze(cell: int, delay: float) -> void:
	if not is_water(cell):
		return
	var start: float = -FREEZE_SECONDS - maxf(delay, 0.0)
	var at: int = ice_cells.bsearch(cell)
	if at < ice_cells.size() and ice_cells[at] == cell:
		var age: float = ice_age[at]
		# Ice renewed back to its first frame of ice; a cell still freezing goes on by the further along.
		ice_age[at] = 0.0 if age >= 0.0 else maxf(age, start)
		return
	ice_cells.insert(at, cell)
	ice_age.insert(at, start)


## Every frozen cell's age on by `delta` seconds where `awake` says so (a callable taking the cell,
## answering whether it counts; an empty one: every cell, as the grid steps it): the cells that became ice in this step are
## appended to `became_ice`, those melted back to water (dropped) to `melted`, each in cell order.
func step(delta: float, awake: Callable, became_ice: PackedInt32Array, melted: PackedInt32Array) -> void:
	if ice_cells.is_empty() or delta <= 0.0:
		return
	var at: int = 0
	while at < ice_cells.size():
		var cell: int = ice_cells[at]
		if awake.is_valid() and not bool(awake.call(cell)):
			at += 1
			continue
		var was: float = ice_age[at]
		var now: float = was + delta
		if now >= ICE_SECONDS:
			ice_cells.remove_at(at)
			ice_age.remove_at(at)
			if was >= 0.0:
				melted.append(cell)
			continue
		ice_age[at] = now
		if was < 0.0 and now >= 0.0:
			became_ice.append(cell)
		at += 1


## Every ice cell gone (a new world): the cells that were ice (walked on) appended to `thawed`.
func clear_ice(thawed: PackedInt32Array) -> PackedInt32Array:
	for at in ice_cells.size():
		if ice_age[at] >= 0.0:
			thawed.append(ice_cells[at])
	ice_cells.clear()
	ice_age.clear()
	return thawed


## The water and ice cells joined (four ways) to those of `seeds` that are water, in the order found:
## the seeds first, in their order, then a breadth-first walk (up, right, down, left), at most `most`
## cells; appended to `found`, which is returned. `seen` is scratch: a cell's mark while walked, left
## empty again (keyed by cell).
func flood(seeds: PackedInt32Array, most: int, found: PackedInt32Array, seen: Dictionary) -> PackedInt32Array:
	seen.clear()
	var first: int = found.size()
	for cell in seeds:
		if found.size() - first >= most:
			break
		if is_water(cell) and not seen.has(cell):
			seen[cell] = true
			found.append(cell)
	var next: int = first
	while next < found.size() and found.size() - first < most:
		var cell: int = found[next]
		next += 1
		var x: int = cell % _w
		var y: int = cell / _w
		for side in 4:
			var nx: int = x + (1 if side == 1 else (-1 if side == 3 else 0))
			var ny: int = y + (1 if side == 2 else (-1 if side == 0 else 0))
			if nx < 0 or ny < 0 or nx >= _w or ny >= _h:
				continue
			var other: int = ny * _w + nx
			if _cells[other] == 0 or seen.has(other):
				continue
			seen[other] = true
			found.append(other)
			if found.size() - first >= most:
				break
	seen.clear()
	return found
