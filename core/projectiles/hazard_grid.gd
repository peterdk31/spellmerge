class_name HazardGrid
extends RefCounted
## The hazards' rows by cell (gameplay/ai/README.md, "Hazards"; the owner, 2026-12-17: an enemy asks
## only the hazards near it): what `ProjectileManager.hazards_hurting_in` reads, so an AI's question
## of a spot or a walk looks at the few hazards whose box comes near it, not every one in the room.
##
## Each row (a hazard of the manager's list, by its index there) has a box: its middle, grown by its
## half row and its radius, as it was when the row was boxed. The rows boxed when the grid was built
## (`build`) are listed in every cell of a grid laid over the room their box touches (packed in one
## list, a cell's run of it from `_start`); a row boxed after (`add`: a hazard marked since) is in a
## short tail looked at whole. `rows_in` answers the rows whose box meets an area, in row order (the
## order marked), so an answer read through it is the full list's own, in the same order.
##
## It holds nothing that is not worked out from the manager's state (DERIVED there): the manager
## builds it again when a step has run since (`built_at`), when the list is dropped or cleared, or when
## a hazard is moved or grown outside a step (`stale`). Nothing is allocated per ask: the arrays are
## grown, never shrunk.

## A cell's side at least, in pixels, and the most cells the grid has (a wide world's cells are wider).
const CELL_MIN: float = 64.0
const MOST_CELLS: int = 4096
## Up to this many rows met, they are put in order by an insertion sort; more, by a walk of the rows.
const SORT_MOST: int = 32

var _origin: Vector2 = Vector2.ZERO
var _cell: float = CELL_MIN
var _columns: int = 1
var _rows: int = 1
## The step it was built at (-1: to build).
var _built_step: int = -1
## Rows boxed (`_count`), and of those the ones in the cells (`_indexed`): the rest are the tail.
var _count: int = 0
var _indexed: int = 0
## Each row's box and the cells it spans (first and last column and row).
var _low: PackedVector2Array = PackedVector2Array()
var _high: PackedVector2Array = PackedVector2Array()
var _span: PackedInt32Array = PackedInt32Array()
## Cell `c`'s rows are `_list[_start[c]]` to `_list[_start[c + 1] - 1]`.
var _start: PackedInt32Array = PackedInt32Array()
var _fill: PackedInt32Array = PackedInt32Array()
var _list: PackedInt32Array = PackedInt32Array()
## Per row: the ask that looked at it and the ask it met (stamps; an ask's rows are counted once).
var _seen: PackedInt32Array = PackedInt32Array()
var _met: PackedInt32Array = PackedInt32Array()
var _stamp: int = 0
## Turned by every change but an ask's stamps: what a kernel keeps of the grid between its calls is
## read again when it has turned (`ShotKernel`'s hazard questions; native/README.md, "Kept members").
var _version: int = 0


## True when it is not built for step `step` (or was made stale since).
func stale_at(step: int) -> bool:
	return _built_step != step


## To be built again before the next ask.
func stale() -> void:
	_built_step = -1
	_version += 1


## Starts a build over `bounds` for step `step`: no rows. Box each with `box`, then `index`.
func begin(bounds: Rect2, step: int) -> void:
	_version += 1
	_built_step = step
	_count = 0
	_indexed = 0
	# The asks' stamps start over at each build, so none outgrows the rows' 32-bit stamps.
	_stamp = 0
	_seen.fill(0)
	_met.fill(0)
	_origin = bounds.position if bounds.position.is_finite() else Vector2.ZERO
	var size: Vector2 = bounds.size if bounds.size.is_finite() and bounds.size.x > 0.0 and bounds.size.y > 0.0 else Vector2(CELL_MIN, CELL_MIN)
	_cell = maxf(CELL_MIN, sqrt(size.x * size.y / float(MOST_CELLS)))
	_columns = clampi(ceili(size.x / _cell), 1, MOST_CELLS)
	_rows = clampi(ceili(size.y / _cell), 1, maxi(MOST_CELLS / _columns, 1))


## Row `row` (the next: rows are boxed in order from 0) has its middle at `middle`, reaching `reach`
## either way on each axis. Before `index` it goes in the cells; after, in the tail.
func box(row: int, middle: Vector2, reach: Vector2) -> void:
	_version += 1
	if row >= _low.size():
		var grown: int = maxi(row * 2, 8)
		_low.resize(grown)
		_high.resize(grown)
		_span.resize(grown * 4)
		_seen.resize(grown)
		_met.resize(grown)
	_low[row] = middle - reach
	_high[row] = middle + reach
	_count = maxi(_count, row + 1)


## `box` of rows 0 to `count` - 1 and `index`, in C++ (`ShotKernel.hazard_grid_build`,
## native/src/hazards_near.cpp: each row boxed from `manager`'s hazard rows as its `_box_hazard` boxes it,
## then laid in the cells; a build a step cost the most of a brain's step among many walls, profiled
## 2026-12-17), on the arrays sized here as `box` and `index` grow them. False when the kernel refused
## (logged nothing, wrote nothing): the caller boxes and indexes here.
func build_native(kernel: Object, manager: Object, count: int) -> bool:
	var size: int = _low.size()
	while size < count:
		size = maxi(size * 2, 8)
	if size > _low.size():
		_low.resize(size)
		_high.resize(size)
		_span.resize(size * 4)
		_seen.resize(size)
		_met.resize(size)
	var cells: int = _columns * _rows
	if _start.size() < cells + 1:
		_start.resize(cells + 1)
		_fill.resize(cells + 1)
	_version += 1
	var total: int = kernel.call(&"hazard_grid_build", manager, self, count)
	if total >= 0 and _list.size() < total:
		_list.resize(total)
		total = kernel.call(&"hazard_grid_build", manager, self, count)
	_version += 1
	return total >= 0


## Lays the rows boxed so far in the cells.
func index() -> void:
	_version += 1
	var cells: int = _columns * _rows
	if _start.size() < cells + 1:
		_start.resize(cells + 1)
		_fill.resize(cells + 1)
	for c in cells + 1:
		_start[c] = 0
	var total: int = 0
	for row in _count:
		var lx: int = _column_of(_low[row].x)
		var ly: int = _row_of(_low[row].y)
		var hx: int = _column_of(_high[row].x)
		var hy: int = _row_of(_high[row].y)
		_span[row * 4] = lx
		_span[row * 4 + 1] = ly
		_span[row * 4 + 2] = hx
		_span[row * 4 + 3] = hy
		for y in range(ly, hy + 1):
			for x in range(lx, hx + 1):
				_start[y * _columns + x + 1] += 1
		total += (hx - lx + 1) * (hy - ly + 1)
	for c in cells:
		_start[c + 1] += _start[c]
		_fill[c] = _start[c]
	if _list.size() < total:
		_list.resize(total)
	for row in _count:
		for y in range(_span[row * 4 + 1], _span[row * 4 + 3] + 1):
			for x in range(_span[row * 4], _span[row * 4 + 2] + 1):
				var c: int = y * _columns + x
				_list[_fill[c]] = row
				_fill[c] += 1
	_indexed = _count


## The rows whose box meets `area` (edges touching count), written to `out` (grown when needed) in
## row order: how many. The rows met are gathered from the cells the area spans and the tail; up to
## SORT_MOST are put in order there, more (a wide area's) by a walk of every row.
func rows_in(area: Rect2, out: PackedInt32Array) -> int:
	_stamp += 1
	var stamp: int = _stamp
	var low: Vector2 = area.position
	var high: Vector2 = area.end
	var found: int = 0
	if _indexed > 0:
		for y in range(_row_of(low.y), _row_of(high.y) + 1):
			for x in range(_column_of(low.x), _column_of(high.x) + 1):
				var c: int = y * _columns + x
				for k in range(_start[c], _start[c + 1]):
					var row: int = _list[k]
					if _seen[row] == stamp:
						continue
					_seen[row] = stamp
					if _meets(row, low, high):
						found = _gather(row, stamp, found, out)
	for row in range(_indexed, _count):
		if _meets(row, low, high):
			found = _gather(row, stamp, found, out)
	if found <= SORT_MOST:
		for i in range(1, found):
			var row: int = out[i]
			var j: int = i - 1
			while j >= 0 and out[j] > row:
				out[j + 1] = out[j]
				j -= 1
			out[j + 1] = row
		return found
	var written: int = 0
	for row in _count:
		if _met[row] == stamp:
			out[written] = row
			written += 1
	return written


## Notes `row` met in ask `stamp`, written to `out` at `found` (grown when needed): the count after.
func _gather(row: int, stamp: int, found: int, out: PackedInt32Array) -> int:
	_met[row] = stamp
	if found == out.size():
		out.resize(maxi(found * 2, 8))
	out[found] = row
	return found + 1


func _meets(row: int, low: Vector2, high: Vector2) -> bool:
	var a: Vector2 = _low[row]
	var b: Vector2 = _high[row]
	return a.x <= high.x and b.x >= low.x and a.y <= high.y and b.y >= low.y


func _column_of(x: float) -> int:
	return clampi(floori((x - _origin.x) / _cell), 0, _columns - 1)


func _row_of(y: float) -> int:
	return clampi(floori((y - _origin.y) / _cell), 0, _rows - 1)
