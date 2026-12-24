class_name FenceWays
extends RefCounted
## Whether everybody could still go everywhere in a room with fences across it (docs/milestones/
## boss-lightning-rod.md, "Fences"): asked before a fence is even warned of, so nobody is ever cut off.
##
## It knows the room as cells of CELL px: where a circle of ROOMY fits, and where a player's own (SLIM) does
## (`read`). Asked of fences (`ask`), it takes out the cells they come too near, and walks over what is left: the
## roomy cells left must still be one piece, every spot a player could stand on must reach it, and no such spot that
## was roomy may be more than NEAR cells from a roomy one now: two fences side by side leave no slit.
##
## Both are done a few cells a step (`step`), the same on every machine; what it holds between is state.

const CELL: float = 16.0
const ROOMY: float = 24.0
const SLIM: float = 10.0
## How far from the line between its feet a fence may strike (px), with a little over. It is drawn a little higher,
## as whoever it strikes is.
const THICK: float = 8.0
## How far a spot by a fence may be from the nearest roomy one (cells).
const NEAR: int = 2
## Cells read, marked or walked in one step.
const READ: int = 60
const WALK: int = 260
enum Answer { ASKING, OPEN, SHUT }
enum Stage { UNREAD, READING, WHOLE_ROOMY, WHOLE_SLIM, READY, MARKING, WALK_ROOMY, WALK_SLIM, SLITS }
## A cell's bits: such a circle fits there; the same with the fences asked of; and walked to.
const FITS_ROOMY: int = 1
const FITS_SLIM: int = 2
const LEFT_ROOMY: int = 4
const LEFT_SLIM: int = 8
const WALKED: int = 16

var stage: Stage = Stage.UNREAD
var room: Rect2 = Rect2()
var wide: int = 0
var high: int = 0
var cells: PackedByteArray = PackedByteArray()
## The fences asked of: each one's two ends.
var fences: PackedVector2Array = PackedVector2Array()
## The next cell to read or mark; the walk's cells.
var at: int = 0
var queue: PackedInt32Array = PackedInt32Array()
var head: int = 0
## Where the first walk starts (a cell), and the first cell left to walk from.
var home: int = 0
var first: int = -1


## Learn the room `inside` anew; `from` is a place in it that belongs to its floor.
func read(inside: Rect2, from: Vector2) -> void:
	room = inside
	wide = maxi(floori(inside.size.x / CELL), 1)
	high = maxi(floori(inside.size.y / CELL), 1)
	cells.resize(wide * high)
	cells.fill(0)
	var cell: Vector2i = Vector2i(((from - room.position) / CELL).floor()).clamp(Vector2i.ZERO, Vector2i(wide - 1, high - 1))
	home = cell.y * wide + cell.x
	at = 0
	stage = Stage.READING


func is_ready() -> bool:
	return stage == Stage.READY


## Ask of all the fences there would be: `ends`, two for each. Only when it is ready.
func ask(ends: PackedVector2Array) -> void:
	fences = ends
	at = 0
	first = -1
	stage = Stage.MARKING


## A few cells on. ASKING until it knows, then its answer once.
func step(grid: RoomGrid) -> Answer:
	match stage:
		Stage.READING:
			_read(grid)
		Stage.WHOLE_ROOMY:
			if _walked(FITS_ROOMY):
				_keep_walked(FITS_ROOMY)
				_walk_from(home, Stage.WHOLE_SLIM)
		Stage.WHOLE_SLIM:
			if _walked(FITS_SLIM):
				_keep_walked(FITS_SLIM)
				stage = Stage.READY
		Stage.MARKING:
			_mark()
			if stage == Stage.READY:
				return Answer.SHUT
		Stage.WALK_ROOMY:
			if _walked(LEFT_ROOMY):
				if queue.size() < _count(LEFT_ROOMY):
					return _done(Answer.SHUT)
				_forget_walk()
				_walk_from(first, Stage.WALK_SLIM)
		Stage.WALK_SLIM:
			if _walked(LEFT_SLIM):
				if queue.size() < _count(LEFT_SLIM):
					return _done(Answer.SHUT)
				_forget_walk()
				at = 0
				stage = Stage.SLITS
		Stage.SLITS:
			for n in WALK:
				if at >= cells.size():
					return _done(Answer.OPEN)
				if cells[at] & (FITS_ROOMY | LEFT_SLIM | LEFT_ROOMY) == FITS_ROOMY | LEFT_SLIM and not _roomy_near(at):
					return _done(Answer.SHUT)
				at += 1
	return Answer.ASKING


func _done(answer: Answer) -> Answer:
	_forget_walk()
	stage = Stage.READY
	return answer


func middle(cell: int) -> Vector2:
	@warning_ignore("integer_division")
	return room.position + (Vector2(cell % wide, cell / wide) + Vector2(0.5, 0.5)) * CELL


func _read(grid: RoomGrid) -> void:
	for n in READ:
		if at >= cells.size():
			break
		var here: Vector2 = middle(at)
		if not grid.circle_blocked(here, SLIM, true):
			cells[at] = FITS_SLIM | (0 if grid.circle_blocked(here, ROOMY, true) else FITS_ROOMY)
		at += 1
	if at < cells.size():
		return
	home = _nearest(home, FITS_ROOMY)
	if home < 0:
		# No room for anything here: no fence ever.
		cells.fill(0)
		stage = Stage.READY
		return
	_walk_from(home, Stage.WHOLE_ROOMY)


func _mark() -> void:
	for n in WALK:
		if at >= cells.size():
			break
		var bits: int = cells[at] & (FITS_ROOMY | FITS_SLIM)
		if bits != 0:
			var far: float = _from_fences(middle(at))
			if bits & FITS_ROOMY != 0 and far >= ROOMY + THICK:
				bits |= LEFT_ROOMY
				if first < 0:
					first = at
			if bits & FITS_SLIM != 0 and far >= SLIM + THICK:
				bits |= LEFT_SLIM
		cells[at] = bits
		at += 1
	if at < cells.size():
		return
	if first < 0:
		stage = Stage.READY
	else:
		_walk_from(first, Stage.WALK_ROOMY)


func _from_fences(point: Vector2) -> float:
	var least: float = INF
	for n in range(0, fences.size() - 1, 2):
		least = minf(least, point.distance_to(Geometry2D.get_closest_point_to_segment(point, fences[n], fences[n + 1])))
	return least


func _walk_from(cell: int, next: Stage) -> void:
	queue.clear()
	queue.append(cell)
	cells[cell] |= WALKED
	head = 0
	stage = next


## Walks on over the cells with `bit`; whether it has been everywhere it can.
func _walked(bit: int) -> bool:
	for n in WALK:
		if head >= queue.size():
			return true
		var cell: int = queue[head]
		head += 1
		var x: int = cell % wide
		if x > 0:
			_reach(cell - 1, bit)
		if x < wide - 1:
			_reach(cell + 1, bit)
		if cell >= wide:
			_reach(cell - wide, bit)
		if cell + wide < cells.size():
			_reach(cell + wide, bit)
	return head >= queue.size()


func _reach(cell: int, bit: int) -> void:
	if cells[cell] & (bit | WALKED) == bit:
		cells[cell] |= WALKED
		queue.append(cell)


## What was not walked to has not `bit`: it is no part of this floor.
func _keep_walked(bit: int) -> void:
	for cell in cells.size():
		if cells[cell] & WALKED == 0:
			cells[cell] &= ~bit
		cells[cell] &= ~WALKED


func _roomy_near(cell: int) -> bool:
	var x: int = cell % wide
	@warning_ignore("integer_division")
	var y: int = cell / wide
	for v in range(maxi(y - NEAR, 0), mini(y + NEAR, high - 1) + 1):
		for u in range(maxi(x - NEAR, 0), mini(x + NEAR, wide - 1) + 1):
			if cells[v * wide + u] & LEFT_ROOMY != 0:
				return true
	return false


func _forget_walk() -> void:
	for cell in queue:
		cells[cell] &= ~WALKED
	queue.clear()


func _count(bit: int) -> int:
	var found: int = 0
	for bits in cells:
		if bits & bit != 0:
			found += 1
	return found


## The cell with `bit` nearest `cell`, -1 for none.
func _nearest(cell: int, bit: int) -> int:
	var found: int = -1
	var best: float = INF
	for n in cells.size():
		if cells[n] & bit != 0:
			var far: float = middle(n).distance_squared_to(middle(cell))
			if far < best:
				best = far
				found = n
	return found
