class_name CombatWater
extends RefCounted
## Frost and lightning on the room grid's still water (open-world OW5, docs/milestones/open-world.md,
## "Still water"; `RoomGrid.water`, a `RoomWater`), Combat's as its stagger meter is (`Combat.water`):
##
## - **Frost freezes it:** a floor touch of frost (`floor_touched`, and a frost shot passing over a
##   cell, `floor_passed`: the floor's touches, as the cover hears them) freezes the water within its
##   reach, at least FROST_REACH_LEAST, from the touch outward (`RoomGrid.freeze`).
## - **The ice melts:** each step the grid's ice counts on (`RoomGrid.step_ice`); a body left over open
##   water is put on the nearest dry cell by its own move (`Actor.move`), never drowned.
## - **Lightning arcs along it** (the owner's second answer H): a lightning touch (`floor_touched`
##   only: a hit, never a shot passing) on water runs through every water and ice cell joined to it
##   (`RoomGrid.water_flood`, at most `RoomWater.ARC_CELLS_MOST`) and strikes each body within one cell
##   of that water (its hurt circle within WALL_CELL of a water cell's square) or standing on its ice
##   (its feet in an ice cell of it), once: a step's arcs of one spell on one body are one hit, struck
##   as the floor's lightning (`ARC_DAMAGE`, Combat's floor strike: its reactions, its kill). The arc is
##   told to the view (`water_arced`, the cells' middles in the order it ran), which draws it in steps.
##
## Touches are queued as they are heard (in Spells' step) and applied at Combat's next step, never in
## the middle of the shots' step. State: the queue (a touch heard after Combat stepped waits for the
## next tick, through a snapshot too); the scratch is DERIVED. Allocates nothing a step once warm.

## The least reach of a frost touch, in pixels: a shot's end (radius 0) still freezes a few cells
## round it, and a frost shot passing over water freezes a way a wizard walks (16 px wide).
const FROST_REACH_LEAST: float = 12.0
## A lightning arc's damage to each body it strikes (the floor's live water's, content/cover/floor).
const ARC_DAMAGE: float = 4.0
## The rows a strike's key leaves room for beside its tag (more than `Actors.ACTORS`).
const ROW_KEYS: int = 1 << 16
const FROST: StringName = &"frost"
const LIGHTNING: StringName = &"lightning"

## Not state: the scratch of a step.
const DERIVED: Array[StringName] = [&"_cells", &"_points", &"_struck"]

## The touches heard since the last step, in the order heard: element, place, reach, caster, tag.
var _elements: Array[StringName] = []
var _at: PackedVector2Array = PackedVector2Array()
var _reach: PackedFloat64Array = PackedFloat64Array()
var _casters: PackedInt32Array = PackedInt32Array()
var _tags: PackedInt64Array = PackedInt64Array()

var _cells: PackedInt32Array = PackedInt32Array()
var _points: PackedVector2Array = PackedVector2Array()
## This step's strikes, keyed by the spell's tag and the row (one hit a spell a body a step).
var _struck: Dictionary = {}


## A touch of `element` at `at` reaching `reach` by `caster` with the spell of `tag`: queued when it
## is frost or lightning (`passing`: a shot over the floor, which only frost minds).
func hear(caster: int, element: StringName, at: Vector2, reach: float, tag: int, passing: bool = false) -> void:
	if not (element == FROST or (element == LIGHTNING and not passing)) or not at.is_finite():
		return
	_elements.append(element)
	_at.append(at)
	_reach.append(maxf(reach, 0.0))
	_casters.append(caster)
	_tags.append(tag)


## How many touches wait for the next step.
func queued() -> int:
	return _elements.size()


## One step on `grid` (null: the queue dropped): the queued touches applied in the order heard, then
## the ice counted on by `delta`. Each lightning arc calls `strike(caster, row, damage, tag)` for each
## body it strikes, a row of `rows` (the bodies' rows in id order), at `places[i]` with the hurt
## radius `radii[i]` and on the ground (`grounded[i]` true), and `arced(caster, points)` with the
## cells' middles it ran through.
func step(delta: float, grid: RoomGrid, rows: PackedInt32Array, places: PackedVector2Array, radii: PackedFloat32Array, grounded: PackedByteArray, strike: Callable, arced: Callable) -> void:
	if grid == null or not grid.has_water():
		_drop_queue()
		if grid != null:
			grid.step_ice(delta)
		return
	_struck.clear()
	for n in _elements.size():
		if _elements[n] == FROST:
			grid.freeze(_at[n], maxf(_reach[n], FROST_REACH_LEAST))
		else:
			_arc(grid, n, rows, places, radii, grounded, strike, arced)
	_drop_queue()
	grid.step_ice(delta)


## The lightning touch `n` of the queue arcs along the water it reaches (the class doc).
func _arc(grid: RoomGrid, n: int, rows: PackedInt32Array, places: PackedVector2Array, radii: PackedFloat32Array, grounded: PackedByteArray, strike: Callable, arced: Callable) -> void:
	_cells.clear()
	grid.water_flood(_at[n], _reach[n], _cells)
	if _cells.is_empty():
		return
	_points.clear()
	for cell in _cells:
		_points.append(grid.cell_middle(cell))
	if arced.is_valid():
		arced.call(_casters[n], _points)
	for i in rows.size():
		if grounded[i] == 0 or not _arc_reaches(grid, places[i], radii[i]):
			continue
		var key: int = _tags[n] * ROW_KEYS + rows[i]
		if _struck.has(key):
			continue
		_struck[key] = true
		strike.call(_casters[n], rows[i], ARC_DAMAGE, _tags[n])


## True when a body at `at` of hurt radius `radius` is within one cell of a water cell of this arc,
## or stands on an ice cell of it (its feet in the cell).
func _arc_reaches(grid: RoomGrid, at: Vector2, radius: float) -> bool:
	var feet: int = grid.cell_of(at)
	var near: float = radius + RoomGrid.WALL_CELL
	for cell in _cells:
		if grid.water.is_ice(cell):
			if cell == feet:
				return true
			continue
		var box: Rect2 = grid.cell_rect(cell)
		if at.distance_squared_to(at.clamp(box.position, box.end)) <= near * near:
			return true
	return false


func _drop_queue() -> void:
	_elements.clear()
	_at.clear()
	_reach.clear()
	_casters.clear()
	_tags.clear()
