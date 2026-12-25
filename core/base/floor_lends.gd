class_name FloorLends
extends RefCounted
## Which floor cells of one room lend an element to the spells that cross them now (the gardens' flower
## beds, docs/milestones/castle-gardens.md; `CoverState.lends`): the cover area keeps one a room that has
## a cover kind that lends (`CoverRoom.lends`), writes it as a cell changes its state, and hands it over
## once (`Events.floor_lends_told`); core/spells reads it (`SpellBeds`). A room with no such cover has
## none, and nobody asks. Worked out from the cover's state: derived, never state of its own.

## The most elements a room's beds may lend (a cell is a byte: 0 for none).
const ELEMENTS_MOST: int = 255

## The room's cover grid (`CoverLayout`): its corner in world pixels, its size in cells.
var origin: Vector2 = Vector2.ZERO
var columns: int = 0
var rows: int = 0
## By cell: the element it lends now, its index in `elements` plus 1; 0 for none.
var cells: PackedByteArray = PackedByteArray()
var elements: Array[StringName] = []
## How many cells lend now.
var open: int = 0
## The box round every cell that may ever lend (world pixels): what misses it crosses no bed.
var bounds: Rect2 = Rect2()
## The box round each bed: the cells that may ever lend and touch (world pixels). It never changes.
var beds: Array[Rect2] = []


## The map of the room `layout` lays with nothing lent yet, for `lent` (the elements, as `cells` numbers
## them): null when no cell of it is of a kind that lends.
static func over(layout: CoverLayout, lent: Array[StringName]) -> FloorLends:
	var lending := PackedByteArray()
	lending.resize(layout.kinds.size())
	for k in layout.kinds.size():
		lending[k] = 1 if layout.kinds[k] != null and layout.kinds[k].lends() else 0
	var box := Rect2()
	if lending.has(1):
		for cell in layout.cells.size():
			var kind: int = layout.cells[cell] - 1
			if kind >= 0 and lending[kind] != 0:
				var rect: Rect2 = layout.cell_rect(cell)
				box = box.merge(rect) if box.has_area() else rect
	if not box.has_area():
		return null
	var made := FloorLends.new()
	made.origin = layout.origin
	made.columns = layout.columns
	made.rows = layout.rows
	made.elements = lent
	made.cells.resize(layout.cells.size())
	made.bounds = box
	made.beds = _beds_of(layout, lending)
	return made


## The boxes round the cells of `layout` whose kind lends (by `lending`), those side by side in one.
static func _beds_of(layout: CoverLayout, lending: PackedByteArray) -> Array[Rect2]:
	var found: Array[Rect2] = []
	var seen := PackedByteArray()
	seen.resize(layout.cells.size())
	var waiting: Array[int] = []
	for first in layout.cells.size():
		if seen[first] != 0 or not _may_lend(layout, lending, first):
			continue
		var box: Rect2 = layout.cell_rect(first)
		seen[first] = 1
		waiting.append(first)
		while not waiting.is_empty():
			var cell: int = waiting.pop_back()
			box = box.merge(layout.cell_rect(cell))
			var x: int = cell % layout.columns
			for next: int in [cell - 1 if x > 0 else -1, cell + 1 if x < layout.columns - 1 else -1, cell - layout.columns, cell + layout.columns]:
				if next >= 0 and next < seen.size() and seen[next] == 0 and _may_lend(layout, lending, next):
					seen[next] = 1
					waiting.append(next)
		found.append(box)
	return found


static func _may_lend(layout: CoverLayout, lending: PackedByteArray, cell: int) -> bool:
	return layout.cells[cell] != 0 and lending[layout.cells[cell] - 1] != 0


## Cell `cell` lends `element` (its index in `elements` plus 1; 0 for nothing) from now on.
func put(cell: int, element: int) -> void:
	open += (1 if element != 0 else 0) - (1 if cells[cell] != 0 else 0)
	cells[cell] = element


## The element the floor at `at` (world pixels) lends now (its index in `elements` plus 1), 0 for none.
func number_at(at: Vector2) -> int:
	if open == 0 or not bounds.has_point(at):
		return 0
	var x: int = floori((at.x - origin.x) / float(CoverLayout.CELL))
	var y: int = floori((at.y - origin.y) / float(CoverLayout.CELL))
	if x < 0 or y < 0 or x >= columns or y >= rows:
		return 0
	return cells[y * columns + x]


## `number_at`'s element, &"" for none.
func at(point: Vector2) -> StringName:
	var number: int = number_at(point)
	return elements[number - 1] if number > 0 else &""


## Where the way from `a` to `b` comes onto cells that lend another element than the cell before (the
## first cell's own too), in order along it: how far along (0 to 1) into `shares`, the element (as
## `number_at`) into `numbers`, from their start. Returns how many. Every cell the line meets is read
## (a fast shot jumps over none); a way that misses `bounds` costs a few comparisons. Allocates
## nothing once the two arrays have grown.
func crossed(a: Vector2, b: Vector2, shares: PackedFloat64Array, numbers: PackedByteArray) -> int:
	if open == 0 or not (a.is_finite() and b.is_finite()):
		return 0
	var end: Vector2 = bounds.end
	if maxf(a.x, b.x) < bounds.position.x or maxf(a.y, b.y) < bounds.position.y or minf(a.x, b.x) >= end.x or minf(a.y, b.y) >= end.y:
		return 0
	var size: float = float(CoverLayout.CELL)
	var x: int = floori((a.x - origin.x) / size)
	var y: int = floori((a.y - origin.y) / size)
	var last_x: int = floori((b.x - origin.x) / size)
	var last_y: int = floori((b.y - origin.y) / size)
	var way: Vector2 = b - a
	var step_x: int = signi(last_x - x)
	var step_y: int = signi(last_y - y)
	# The share of the way at which it leaves its column and its row, and that of a whole cell.
	var each_x: float = size / absf(way.x) if step_x != 0 else INF
	var each_y: float = size / absf(way.y) if step_y != 0 else INF
	var next_x: float = (origin.x + float(x + (1 if step_x > 0 else 0)) * size - a.x) / way.x if step_x != 0 else INF
	var next_y: float = (origin.y + float(y + (1 if step_y > 0 else 0)) * size - a.y) / way.y if step_y != 0 else INF
	var left: int = absi(last_x - x) + absi(last_y - y)
	var share: float = 0.0
	var count: int = 0
	var was: int = 0
	while true:
		var number: int = cells[y * columns + x] if x >= 0 and y >= 0 and x < columns and y < rows else 0
		if number != 0 and number != was:
			if count == shares.size():
				shares.resize(maxi(count * 2, 8))
				numbers.resize(maxi(count * 2, 8))
			shares[count] = clampf(share, 0.0, 1.0)
			numbers[count] = number
			count += 1
		was = number
		if left <= 0:
			return count
		left -= 1
		if (next_x <= next_y and x != last_x) or y == last_y:
			share = next_x
			next_x += each_x
			x += step_x
		else:
			share = next_y
			next_y += each_y
			y += step_y
	return count
