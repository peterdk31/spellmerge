class_name FloorLends
extends RefCounted
## Which floor cells of one room lend an element to the spells that cross them now (the gardens' flower
## beds, docs/milestones/castle-gardens.md; `CoverState.lends`): the cover area keeps one a room that has
## a cover kind that lends (`CoverRoom.lends`), writes it as a cell changes its state, and hands it over
## once (`Events.floor_lends_told`); core/spells reads it (`SpellBeds`). A room with no such cover has
## none, and nobody asks. Worked out from the cover's state: derived, never state of its own.

## The most elements a room's beds may lend (a cell is a byte: 0 for none).
const ELEMENTS_MOST: int = 255
## A cell's four neighbours.
const SIDES_X: PackedInt32Array = [1, -1, 0, 0]
const SIDES_Y: PackedInt32Array = [0, 0, 1, -1]

## The room's cover grid (`CoverLayout`): its corner in world pixels, its size in cells.
var origin: Vector2 = Vector2.ZERO
var columns: int = 0
var rows: int = 0
## By cell: the element it lends now, its index in `elements` plus 1; 0 for none.
var cells: PackedByteArray = PackedByteArray()
var elements: Array[StringName] = []
## How many cells lend now.
var open: int = 0
## By cell: the element that brings its flowers back sooner than they come by themselves (water on a burnt
## bed), or, where it lends now, makes it spread (water on an open one: its rim opens), its index in
## `menders` plus 1; 0 for none. How many shut cells have one, and how many open.
var mended_by: PackedByteArray = PackedByteArray()
var menders: Array[StringName] = []
var shut: int = 0
var thirsty: int = 0
## The box round every cell that may ever lend (world pixels): what misses it crosses no bed.
var bounds: Rect2 = Rect2()
## The box round each bed: the cells that may ever lend and touch (world pixels). It never changes.
var beds: Array[Rect2] = []


## The map of the room `layout` lays with nothing lent yet, for `lent` (the elements, as `cells` numbers
## them; `mend`, as `mended_by` does): null when no cell of it is of a kind that lends.
static func over(layout: CoverLayout, lent: Array[StringName], mend: Array[StringName] = []) -> FloorLends:
	var lending := PackedByteArray()
	lending.resize(layout.kinds.size())
	for k in layout.kinds.size():
		# Whether it has a cell here is asked of the whole row first: most rooms have none of any that lends.
		lending[k] = 1 if layout.kinds[k] != null and layout.kinds[k].lends() and layout.cells.has(k + 1) else 0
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
	made.lay(layout.origin, layout.columns, layout.rows)
	made.elements = lent
	made.menders = mend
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


## So many cells from `corner` (world pixels), nothing lent by any and nothing that mends one.
func lay(corner: Vector2, across: int, down: int) -> void:
	origin = corner
	columns = across
	rows = down
	cells.resize(across * down)
	mended_by.resize(across * down)


## What the rooms lend, told of one of them (`Events.floor_lends_told`): room `room`'s map is `lends` (null:
## none any more) in `rooms`, by number, and `maps` is all of them again, in the rooms' order. For whoever
## hears the event and keeps the maps.
static func tell(rooms: Dictionary[int, FloorLends], maps: Array[FloorLends], room: int, lends: FloorLends) -> void:
	if lends == null:
		rooms.erase(room)
	else:
		rooms[room] = lends
	maps.clear()
	var numbers: Array[int] = rooms.keys()
	numbers.sort()
	for number in numbers:
		maps.append(rooms[number])


## Cell `cell` lends `element` (its index in `elements` plus 1; 0 for nothing) from now on, and `mender`
## (its index in `menders` plus 1; 0 for none) brings it back or makes it spread.
func put(cell: int, element: int, mender: int = 0) -> void:
	if mended_by[cell] != 0:
		if cells[cell] == 0:
			shut -= 1
		else:
			thirsty -= 1
	if mender != 0:
		if element == 0:
			shut += 1
		else:
			thirsty += 1
	open += (1 if element != 0 else 0) - (1 if cells[cell] != 0 else 0)
	cells[cell] = element
	mended_by[cell] = mender


## Where `element`, landing `throw` pixels from where it is cast, would best bring flowers back for a body
## at `from` (`opened`: make open ones spread): the middle of such a cell nearest that far away, one amid
## others before one alone; INF for none. Walks the beds' box, so ask it now and then, not every step.
func mend_spot(element: StringName, from: Vector2, throw: float, opened: bool = false) -> Vector2:
	var number: int = menders.find(element) + 1
	if number == 0 or (thirsty if opened else shut) == 0:
		return Vector2.INF
	var size: float = float(CoverLayout.CELL)
	var best: Vector2 = Vector2.INF
	var best_off: float = INF
	var last_x: int = mini(floori((bounds.end.x - origin.x) / size), columns)
	var last_y: int = mini(floori((bounds.end.y - origin.y) / size), rows)
	for y in range(maxi(floori((bounds.position.y - origin.y) / size), 0), last_y):
		for x in range(maxi(floori((bounds.position.x - origin.x) / size), 0), last_x):
			if mended_by[y * columns + x] != number or (cells[y * columns + x] != 0) != opened:
				continue
			var middle: Vector2 = origin + Vector2(float(x) + 0.5, float(y) + 0.5) * size
			var off: float = absf(middle.distance_to(from) - throw)
			for side in 4:
				var beside: int = (y + SIDES_Y[side]) * columns + x + SIDES_X[side]
				if x + SIDES_X[side] >= 0 and x + SIDES_X[side] < columns and y + SIDES_Y[side] >= 0 and y + SIDES_Y[side] < rows and mended_by[beside] == number:
					off -= size * 0.5
			if off < best_off:
				best_off = off
				best = middle
	return best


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
