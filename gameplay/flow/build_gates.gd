class_name BuildGates
extends RefCounted
## A biome's band gates (open-world OW5b, docs/milestones/open-world.md, "A. Come back with the right
## build: gates"; `GateRule.BAND_GATES`): a band laid across every bridge into a room the map gates by
## one, just past the mouth of the room the bridge hangs off (`BiomeWorld.gate_band_rect`), so nobody
## walks out onto the bridge past it until it is passed:
##
## - **Thorn vines** (`GateRule.GATE_VINES`): stones on the band's floor cells (`RoomGrid.mark_cells`,
##   as a solid shot's: nothing walks, flies or finds a way through). Fire touching the floor within
##   TOUCH_REACH of them (`floor_touched`) burns them away; they stay burnt.
## - **The heavy block** (`GATE_BLOCK`): a band of rubble BLOCK_DEPTH deep with a gap BLOCK_SIDE wide in
##   its middle, the block's BLOCK_SIDE square standing in it (stones, both). A shove within SHOVE_REACH
##   of the block (`floor_shoved`: a spell that pushes, `GateRule.PUSH_BEHAVIOURS`, `PUSH_LEAST`) slides
##   it a cell along the bridge, away from the shove (toward it for a pull), when the cells it slides
##   into are open floor (no wall, stone, hole or body; a mouth's cells are floor to it), a
##   cell a step at most, and only by a shove more along the bridge than across it; passed once the
##   gap is clear (it slid BLOCK_SIDE cells or more either way), and then it stays where it is.
## - **The dark way** (`GATE_DARK`): never a wall. Its LAMPS lamps stand at the band's two sides; a
##   fire or lightning shot passing over one (`floor_passed`) or touching the floor within its reach
##   (`floor_touched`) lights it, and it stays lit. Passed once every lamp of one band is lit; the way
##   is drawn only as it is lit (the view's).
## - **The hole** (`GATE_HOLE`): holes across the band, HOLE_DEPTH deep (`RoomGrid.add_hole`): a walk
##   stops at their lip, a move or a push crosses them (a dash, a teleport, a leap: `GateRule.HOLE_TRAITS`).
##   Passed once a driven body stands in its room.
##
## Each band's state is here (`states`: the vines burnt 1; the block's cells slid, signed along the
## way; the dark's lamps lit, a bit a lamp; the hole's none), hashed and snapshotted with Flow's, and
## so are the touches queued for the next step (`queue_touch`, `queue_shove`: heard while the shots
## step, applied at Flow's). The bands are laid from the map, in its bridges' order (not state): as the
## biome begins (`begin`) and after a restore (`lay`, the stones and holes laid again as the state
## says). A gate passed is `Gates`' (`pass_room`: its Y map mark goes, for everyone, and stays gone).
##
## **The view** is told each band (`gate_band_shown`: its gate, its area, the way along the bridge, its
## state and room) as it is laid and as its state changes, band -1 of a gate as they are all forgotten.

const EventsScript := preload("res://core/events/events.gd")
const RectBuckets := preload("res://core/base/rect_buckets.gd")

## Not state: the bus, and each band as laid from the map (its room, gate, rectangle, the way along the
## bridge toward its room, its cells across and along, and the stones laid for it now), and the bands a
## step checks (`_checked`, worked out again from the state when it changes: `_checked_for`), and the
## bands by square of the world (`_buckets`, worked out again as the bands are laid) with its scratch.
const DERIVED: Array[StringName] = [&"events", &"_rooms", &"_gates", &"_rects", &"_ways", &"_stones", &"_slid_now", &"_checked", &"_checked_for", &"_buckets", &"_buckets_for", &"_found"]

## How deep the vines' and the block's bands are along the bridge, in pixels (two cells).
const BLOCK_DEPTH: float = 16.0
## The block's side, in pixels (two cells: the gap it leaves is as wide as a way, `PieceShape.WAY`).
const BLOCK_SIDE: float = 16.0
## How deep the hole is along the bridge (three cells: more than a step, less than any move's reach).
const HOLE_DEPTH: float = 24.0
## How deep the dark way's band is (its lamps stand in its middle).
const DARK_DEPTH: float = 24.0
## How near a touch's circle must come to a band (the vines) or a lamp, in pixels.
const TOUCH_REACH: float = 8.0
## How near a shove's circle must come to the block, in pixels.
const SHOVE_REACH: float = 8.0
## How far round a band's rect a touch may still reach it (its lamps lie within a mouth of its middle,
## and its block slides at most its side out of its gap; `_apply`'s squares).
const BAND_PAD: float = RoomSocket.MOUTH + BLOCK_SIDE * 2.0
## The lamps a dark band has (one each side of the way).
const LAMPS: int = 2
## How far in from the doorway's sides a lamp stands, in pixels.
const LAMP_INSET: float = 8.0
## How far round a body's feet the block will not slide into, in pixels (a wizard's footprint).
const BODY_ROOM: float = 6.0
## What a queued touch is (`touch_kinds`): fire on the floor, a light passing or touching, a shove, a
## pull.
const TOUCH_FIRE: int = 0
const TOUCH_LIGHT: int = 1
const TOUCH_SHOVE: int = 2
const TOUCH_PULL: int = 3
## Wall-cell marks that stop the block (all but a mouth's: it slides through an open doorway).
const BLOCK_STOPS: int = 255 & ~RoomGrid.MOUTH_CELL

## A saved run keeps (`RunKeep`, by `KeptWorld`) how each stands.
const SAVED: Array[StringName] = [&"states"]
const ANEW: Array[StringName] = [&"touch_kinds", &"touch_at", &"touch_radii"]

var events: EventsScript = null
## By band (the map's bridges' order, as laid): its state (the class doc).
var states: PackedInt32Array = PackedInt32Array()
## The touches heard since the last step, applied at the next (`step`).
var touch_kinds: PackedByteArray = PackedByteArray()
var touch_at: PackedVector2Array = PackedVector2Array()
var touch_radii: PackedFloat32Array = PackedFloat32Array()

var _rooms: PackedInt32Array = PackedInt32Array()
var _gates: Array[StringName] = []
var _rects: Array[Rect2] = []
var _ways: PackedVector2Array = PackedVector2Array()
## The stones laid on the grid for each band now (its vines, its rubble and block), to take back.
var _stones: Array[PackedInt32Array] = []
## Scratch of `step`: the blocks slid this step (a cell a step at most).
var _slid_now: PackedByteArray = PackedByteArray()
## The bands a step checks for passing, lowest first: those not passed that are open, or that open by
## a wizard standing in its room (a hole's). Every other band not passed opens only as `states`
## changes, so the list is worked out again whenever `states` or the gates passed change (their hashes
## and the bands' count, `_checked_for`; the performance pass of 2026-12-13: a step walks these, never
## every band of the world).
var _checked: PackedInt32Array = PackedInt32Array()
var _checked_for: PackedInt64Array = PackedInt64Array([-1, -1, -1])
## The bands' rects grown by BAND_PAD by square of the world (`RectBuckets`), so a touch asks only the
## bands it may reach, never every band; for the bands laid as `_buckets_for` counted them (-1: none).
var _buckets: RectBuckets = RectBuckets.new()
var _buckets_for: int = -1
var _found: PackedInt32Array = PackedInt32Array()


## A new biome's bands laid from `world` into `grid` (`lay`), each at rest (nothing burnt, slid or
## lit) and nothing queued.
func begin(gates: Gates, world: BiomeWorld, grid: RoomGrid) -> void:
	states.resize(0)
	touch_kinds.resize(0)
	touch_at.resize(0)
	touch_radii.resize(0)
	lay(gates, world, grid, true)


## Lay every band `gates` names from the biome laid in `world` into `grid` again (after a restore; laid
## after the biome's own walls): the bands from the map, the stones and holes as `states` says (each
## band at rest where `states` does not fit the bands: `fresh`, a new biome). The view forgets the
## bands it had and is told these. With no world, every band is forgotten.
func lay(gates: Gates, world: BiomeWorld, grid: RoomGrid, fresh: bool = false) -> void:
	var had: bool = not _rects.is_empty()
	_checked_for[0] = -1
	_buckets_for = -1
	_rooms.resize(0)
	_gates.clear()
	_rects.clear()
	_ways.resize(0)
	_stones.clear()
	if had:
		_tell_forgotten()
	if gates == null or world == null or world.map == null:
		states.resize(0)
		return
	var map: BiomeMap = world.map
	for bridge in map.bridges():
		for end in 2:
			var room: int = map.end_room(bridge, end)
			var gate: StringName = gates.gate_of(room)
			if not GateRule.BAND_GATES.has(gate):
				continue
			# At the bridge's far end, past the mouth of the room it hangs off.
			var band: Rect2 = world.gate_band_rect(bridge, 1 - end, depth_of(gate))
			if band.size == Vector2.ZERO:
				continue
			_rooms.append(room)
			_gates.append(gate)
			_rects.append(band)
			_ways.append(world.gate_band_way(bridge, 1 - end))
			_stones.append(PackedInt32Array())
	if fresh or states.size() != _rects.size():
		states.resize(_rects.size())
		states.fill(0)
	_lay_state(grid)
	tell_all()


## The bands laid as they stand again, the bands themselves kept (they are the map's, `lay`'s), nothing
## told: a laying's, its relay window open over what changed (Flow's `_retell_grid`, open-world OW10c),
## each write bound to it. The bands that reach the window (a band's rectangle and its block's) are laid
## as `lay` lays them; outside the window the grid keeps them as they were, so a band out of it is
## passed.
func relay(grid: RoomGrid) -> void:
	if states.size() != _rects.size():
		return
	for band in _rects.size():
		var reach: Rect2 = _rects[band]
		var block: Rect2 = block_rect(band)
		if block.has_area():
			reach = reach.merge(block)
		if grid.relay_touches(reach):
			_lay_band(band, grid)


## How deep a band of `gate` is along its bridge, in pixels.
static func depth_of(gate: StringName) -> float:
	match gate:
		GateRule.GATE_HOLE:
			return HOLE_DEPTH
		GateRule.GATE_DARK:
			return DARK_DEPTH
	return BLOCK_DEPTH


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	for state: int in states:
		if absi(state) >= roundi(BAND_PAD):
			return "a gate in no state"
	return ""


## How many bands are laid.
func bands() -> int:
	return _rects.size()


## Band `band`'s room, gate, rectangle, way along the bridge toward its room and state (tests, Flow).
func band_room(band: int) -> int:
	return _rooms[band] if band >= 0 and band < _rooms.size() else -1


func band_gate(band: int) -> StringName:
	return _gates[band] if band >= 0 and band < _gates.size() else &""


func band_rect(band: int) -> Rect2:
	return _rects[band] if band >= 0 and band < _rects.size() else Rect2()


func band_way(band: int) -> Vector2:
	return _ways[band] if band >= 0 and band < _ways.size() else Vector2.ZERO


func state_of(band: int) -> int:
	return states[band] if band >= 0 and band < states.size() else 0


## Where the block of band `band` stands now (world pixels; a band of no block: empty).
func block_rect(band: int) -> Rect2:
	if band_gate(band) != GateRule.GATE_BLOCK:
		return Rect2()
	return block_rect_at(_rects[band], _ways[band], states[band])


## Where the lamps of band `band` stand (world pixels; a band of no lamps: none).
func lamps_of(band: int) -> PackedVector2Array:
	if band_gate(band) != GateRule.GATE_DARK:
		return PackedVector2Array()
	return lamps_at(_rects[band], _ways[band])


## Where a block stands in band `rect` along `way`, slid `slid` cells: the gap's square in the band's
## middle, moved.
static func block_rect_at(rect: Rect2, way: Vector2, slid: int) -> Rect2:
	var middle: Vector2 = rect.get_center() + way * (BLOCK_SIDE - BLOCK_DEPTH) * 0.5
	var half := Vector2(BLOCK_SIDE, BLOCK_SIDE) * 0.5
	return Rect2(middle - half + way * RoomGrid.WALL_CELL * float(slid), half * 2.0)


## Where the LAMPS lamps of a dark band `rect` along `way` stand: one each side of the way, LAMP_INSET
## in from the doorway's sides (the band is a cell wider each side than the doorway).
static func lamps_at(rect: Rect2, way: Vector2) -> PackedVector2Array:
	var across := Vector2(absf(way.y), absf(way.x))
	var reach: float = RoomSocket.MOUTH * 0.5 - LAMP_INSET
	return PackedVector2Array([rect.get_center() - across * reach, rect.get_center() + across * reach])


## True once band `band`'s gate is passed by its own state (the vines burnt, the gap clear, every lamp
## lit; a hole by who stands where: `step`).
func is_open(band: int) -> bool:
	match band_gate(band):
		GateRule.GATE_VINES:
			return states[band] != 0
		GateRule.GATE_BLOCK:
			return absi(states[band]) * int(RoomGrid.WALL_CELL) >= int(BLOCK_SIDE)
		GateRule.GATE_DARK:
			return states[band] == (1 << LAMPS) - 1
	return false


## Fire touched the floor within `radius` of `at` (`floor_touched`; world pixels), for the next step.
func queue_fire(at: Vector2, radius: float) -> void:
	_queue(TOUCH_FIRE, at, radius)


## A light (`GateRule.LIGHT_ELEMENTS`) touched or passed over the floor within `radius` of `at`.
func queue_light(at: Vector2, radius: float) -> void:
	_queue(TOUCH_LIGHT, at, radius)


## A spell shoved within `radius` of `at` (`floor_shoved`; `pull`: toward `at`).
func queue_shove(at: Vector2, radius: float, pull: bool) -> void:
	_queue(TOUCH_PULL if pull else TOUCH_SHOVE, at, radius)


## True while any band waits on what `kind` of touch does (Flow hears only what may matter).
func wants(kind: int) -> bool:
	for band in _gates.size():
		if is_open(band):
			continue
		var gate: StringName = _gates[band]
		if (kind == TOUCH_FIRE and gate == GateRule.GATE_VINES) or (kind == TOUCH_LIGHT and gate == GateRule.GATE_DARK) or (kind >= TOUCH_SHOVE and gate == GateRule.GATE_BLOCK):
			return true
	return false


func _queue(kind: int, at: Vector2, radius: float) -> void:
	touch_kinds.append(kind)
	touch_at.append(at)
	touch_radii.append(radius)


## One step (after the doors'): the queued touches applied in the order heard, each band whose state
## opened it passed (`Gates.pass_room`), and a hole's room passed once a body of `bodies` (the driven
## ones, one that is gone too: it is nowhere yet, but the block never slides onto it) stands in it. `others` are the rest of the bodies the block will not slide onto. Returns how
## many gates were passed.
func step(gates: Gates, world: BiomeWorld, grid: RoomGrid, bodies: Array[Node2D], others: Array[Node]) -> int:
	if not touch_kinds.is_empty():
		_slid_now.resize(_rects.size())
		_slid_now.fill(0)
	for at in touch_kinds.size():
		_apply(touch_kinds[at], touch_at[at], touch_radii[at], grid, bodies, others)
	touch_kinds.resize(0)
	touch_at.resize(0)
	touch_radii.resize(0)
	var count: int = 0
	if gates == null:
		return 0
	_check_again(gates)
	for band: int in _checked:
		var room: int = _rooms[band]
		if gates.is_passed(room):
			continue
		var open: bool = is_open(band)
		if not open and _gates[band] == GateRule.GATE_HOLE and world != null:
			open = _stood_in(world.room_rect(room), bodies)
		if open and gates.pass_room(room):
			count += 1
	return count


## How many bands the last step checked for passing (for tests).
func checked() -> int:
	return _checked.size()


## `_checked` worked out again when `states`, the gates passed or the bands changed since.
func _check_again(gates: Gates) -> void:
	var passed_hash: int = hash(gates.passed)
	var states_hash: int = hash(states)
	if _checked_for[0] == _rects.size() and _checked_for[1] == states_hash and _checked_for[2] == passed_hash:
		return
	_checked_for[0] = _rects.size()
	_checked_for[1] = states_hash
	_checked_for[2] = passed_hash
	_checked.resize(0)
	for band in _rects.size():
		if not gates.is_passed(_rooms[band]) and (_gates[band] == GateRule.GATE_HOLE or is_open(band)):
			_checked.append(band)


func _apply(kind: int, at: Vector2, radius: float, grid: RoomGrid, bodies: Array[Node2D], others: Array[Node]) -> void:
	if _buckets_for != _rects.size():
		_buckets_for = _rects.size()
		var grown: Array[Rect2] = []
		grown.resize(_rects.size())
		for band in _rects.size():
			grown[band] = _rects[band].grow(BAND_PAD)
		_buckets.build(grown)
	# Only the bands by the touch's square of the world, lowest first (as every band was walked).
	var reach: float = radius + maxf(TOUCH_REACH, SHOVE_REACH)
	var found: int = _buckets.find(Rect2(at - Vector2(reach, reach), Vector2(reach, reach) * 2.0), _found)
	for n in found:
		var band: int = _found[n]
		match _gates[band]:
			GateRule.GATE_VINES:
				if kind == TOUCH_FIRE and states[band] == 0 and _near(_rects[band], at, radius + TOUCH_REACH):
					states[band] = 1
					_take_stones(band, grid)
					_tell(band)
			GateRule.GATE_DARK:
				if kind != TOUCH_LIGHT:
					continue
				var lamps: PackedVector2Array = lamps_of(band)
				for lamp in lamps.size():
					var bit: int = 1 << lamp
					if (states[band] & bit) == 0 and lamps[lamp].distance_to(at) <= radius + TOUCH_REACH:
						states[band] |= bit
						_tell(band)
			GateRule.GATE_BLOCK:
				# A cell a step at most, and never once its gap is clear (it stays out of the way).
				if kind >= TOUCH_SHOVE and _slid_now[band] == 0 and not is_open(band):
					_shove(band, at, radius, kind == TOUCH_PULL, grid, bodies, others)


## Band `band`'s block shoved from `at` (pulled toward it): a cell along the way, when it may go.
func _shove(band: int, at: Vector2, radius: float, pull: bool, grid: RoomGrid, bodies: Array[Node2D], others: Array[Node]) -> void:
	var block: Rect2 = block_rect(band)
	if not _near(block, at, radius + SHOVE_REACH):
		return
	var off: Vector2 = block.get_center() - at
	var along: float = off.dot(_ways[band])
	# Only a shove more along the bridge than across it moves it (one from its side does not).
	if is_zero_approx(along) or absf(along) < absf(off.dot(Vector2(_ways[band].y, -_ways[band].x))):
		return
	var step: int = 1 if (along > 0.0) != pull else -1
	var to: Rect2 = block_rect_at(_rects[band], _ways[band], states[band] + step)
	# Only the row it slides into is asked of: the rest is its own.
	var lead: Rect2 = _row_ahead(to, _ways[band] * float(step))
	if not _free(lead, grid, bodies, others):
		return
	_take_stones(band, grid)
	states[band] += step
	_slid_now[band] = 1
	_lay_band(band, grid)
	_tell(band)


## The row of cells `rect` leads with going `way` (one cell deep).
static func _row_ahead(rect: Rect2, way: Vector2) -> Rect2:
	var cell: float = RoomGrid.WALL_CELL
	if way.x > 0.0:
		return Rect2(rect.end.x - cell, rect.position.y, cell, rect.size.y)
	if way.x < 0.0:
		return Rect2(rect.position.x, rect.position.y, cell, rect.size.y)
	if way.y > 0.0:
		return Rect2(rect.position.x, rect.end.y - cell, rect.size.x, cell)
	return Rect2(rect.position.x, rect.position.y, rect.size.x, cell)


## True when every cell of `rect` is open floor to the block (no wall but a mouth, no stone or hole)
## and no body's feet stand within BODY_ROOM of it.
func _free(rect: Rect2, grid: RoomGrid, bodies: Array[Node2D], others: Array[Node]) -> bool:
	if grid == null:
		return false
	for cell in _cells_in(grid, rect):
		var point: Vector2 = grid.cell_middle(cell)
		if (grid.cell_at(point) & BLOCK_STOPS) != 0 or grid.is_hole(point):
			return false
	var room: Rect2 = rect.grow(BODY_ROOM)
	for body: Node2D in bodies:
		if body != null and is_instance_valid(body) and room.has_point(Actor.local_place_of(body)):
			return false
	for node: Node in others:
		var other := node as Node2D if is_instance_valid(node) else null
		if other != null and room.has_point(Actor.local_place_of(other)):
			return false
	return true


## Lay every band's stones and holes as `states` says (after the biome's walls).
func _lay_state(grid: RoomGrid) -> void:
	for band in _rects.size():
		_lay_band(band, grid)


## Lay band `band` as it stands: the vines' stones (unburnt), the rubble and the block's stones, the
## holes.
func _lay_band(band: int, grid: RoomGrid) -> void:
	if grid == null:
		return
	var rect: Rect2 = _rects[band]
	var stones := PackedInt32Array()
	match _gates[band]:
		GateRule.GATE_VINES:
			if states[band] == 0:
				stones = _floor_cells(grid, rect)
		GateRule.GATE_BLOCK:
			var gap: Rect2 = block_rect_at(rect, _ways[band], 0)
			for cell in _floor_cells(grid, rect):
				if not gap.has_point(grid.cell_middle(cell)):
					stones.append(cell)
			for cell in _floor_cells(grid, block_rect(band), true):
				if not stones.has(cell):
					stones.append(cell)
		GateRule.GATE_HOLE:
			grid.add_hole(rect)
	grid.relay_solid(stones)
	_stones[band] = stones


## Take back band `band`'s stones.
func _take_stones(band: int, grid: RoomGrid) -> void:
	if grid != null and not _stones[band].is_empty():
		grid.mark_cells(_stones[band], -1)
	_stones[band] = PackedInt32Array()


## The cells of `grid` whose middle is in `rect` that are no room wall (the band's floor; with
## `mouths`, a mouth's cells too), in cell order.
static func _floor_cells(grid: RoomGrid, rect: Rect2, mouths: bool = false) -> PackedInt32Array:
	var found := PackedInt32Array()
	for cell in _cells_in(grid, rect):
		var marks: int = grid.cell_at(grid.cell_middle(cell))
		if (marks & RoomGrid.ROOM_CELL) == 0 and (mouths or (marks & RoomGrid.MOUTH_CELL) == 0):
			found.append(cell)
	return found


## The cells of `grid` whose middle lies in `rect`, in cell order.
static func _cells_in(grid: RoomGrid, rect: Rect2) -> PackedInt32Array:
	var found := PackedInt32Array()
	var half: float = RoomGrid.WALL_CELL * 0.5
	var y: float = rect.position.y + half
	while y < rect.end.y:
		var x: float = rect.position.x + half
		while x < rect.end.x:
			var cell: int = grid.cell_of(Vector2(x, y))
			if cell >= 0:
				found.append(cell)
			x += RoomGrid.WALL_CELL
		y += RoomGrid.WALL_CELL
	return found


## True when a circle of `reach` round `at` comes to `rect`.
static func _near(rect: Rect2, at: Vector2, reach: float) -> bool:
	var nearest: Vector2 = at.clamp(rect.position, rect.end)
	return nearest.distance_to(at) <= reach


static func _stood_in(rect: Rect2, bodies: Array[Node2D]) -> bool:
	if rect.size == Vector2.ZERO:
		return false
	for body: Node2D in bodies:
		if body != null and is_instance_valid(body) and rect.has_point(Actor.local_place_of(body)) and not (body is Actor and (body as Actor).is_gone()):
			return true
	return false


## Tell the view every band as it stands.
func tell_all() -> void:
	for band in _rects.size():
		_tell(band)


func _tell(band: int) -> void:
	if events != null:
		events.gate_band_shown.emit(band, _gates[band], _rects[band], _ways[band], states[band], _rooms[band])


func _tell_forgotten() -> void:
	if events == null:
		return
	for gate: StringName in GateRule.BAND_GATES:
		events.gate_band_shown.emit(-1, gate, Rect2(), Vector2.ZERO, 0, -1)
