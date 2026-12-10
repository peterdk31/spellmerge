class_name Puzzles
extends RefCounted
## A biome's puzzle gates (open-world OW6, docs/milestones/open-world.md, "A. Come back with the right
## build: gates"; `GateRule.PUZZLE_GATES`): puzzles any build solves, and one player alone, so nobody
## ever waits for another; others may help. Each lies in the `puzzle` zone (`GateRule.PUZZLE_ZONE`) of
## the room beside its gated room that hosts it (`GateRule.puzzle_hosts`), a zone of SIZE (ZONE_CELLS
## cells), its pieces at cells of their own in it; solving it passes its room's gate (`Gates.pass_room`:
## the seal across its ways lifts, `BuildGates`, and its Y map mark goes, for everyone, for good):
##
## - **Rune order** (`GateRule.GATE_RUNES`): RUNES runes on the floor, a clue beside them showing the
##   order (rolled as the biome begins, purpose PURPOSE keyed by its gated room and counted). A seat's
##   driven body stepping onto a rune (its feet coming into its square) lights it if it is the next;
##   stepping onto any other unlit rune is a wrong step.
## - **Braziers** (`GATE_BRAZIERS`): BRAZIERS braziers, each a square of stones (nothing walks or flies
##   through, so a shot ends on it). Any spell striking near one (`floor_struck`, of any element or
##   none, within STRIKE_REACH; `floor_passed`; a dash ending against it) lights it; every one lit
##   within BRAZIER_SECONDS of the
##   first solves it, else the time running out is the wrong step.
## - **Pressure plates** (`GATE_PLATES`): PLATES plates on the floor and STONES stones (squares of
##   stones on the grid) that lie there for them, so one player alone holds them all: the stones on
##   all but one, standing on the last. A plate is held by any body's feet on it (a wizard, a foe, a
##   decoy, a familiar: Flow's `weights`) or a stone on it. A seat's driven body walking into a stone
##   (its move held toward it, its feet within PUSH_REACH of the face) for PUSH_SECONDS slides it a cell
##   that way when the cells it slides into are clear (no wall, stone, hole or water; no body's feet
##   within BODY_ROOM); a stone resting on a plate stays in it. Pushing a stone off the zone is the wrong
##   step. Every plate held at once solves it.
##
## **A wrong step** resets the puzzle over RESET_SECONDS (`resets`): its runes go dark, its braziers out,
## its stones lifted and back home (laid once nobody's feet stand there); nothing is lost, and nothing
## counts while it resets. Never a punishment.
##
## **State** (hashed and snapshotted with Flow's, by puzzle, the gated rooms in order): the runes' order,
## each puzzle's progress (runes stepped; braziers or plates as bits), its braziers' time, its reset
## left, whether it is solved, which runes are stood on, its stones' cells and their pushes, and the
## strikes queued for the next step. The puzzles are laid from the map and that state (not state): as
## the biome begins (`begin`) and after a restore (`lay`, the braziers and stones laid on the grid again).
##
## **The view** is told each puzzle (`puzzle_shown`) as it is laid and as its state changes; -1 as they
## are all forgotten.

const EventsScript := preload("res://core/events/events.gd")

## Not state: the bus; each puzzle as laid from the map (its gated room, gate, host room, zone and its
## cell origin, the cells laid on the grid for it now); Step's scratch.
const DERIVED: Array[StringName] = [&"events", &"_rooms", &"_gates", &"_hosts", &"_zones", &"_origins", &"_laid"]

## The rolls' purpose: the runes' order, keyed by the gated room, counted by the roll.
const PURPOSE: StringName = &"puzzle"
## A puzzle zone's size, in pixels, and in cells (`RoomGrid.WALL_CELL`).
const SIZE: Vector2 = Vector2(96.0, 64.0)
const ZONE_CELLS: Vector2i = Vector2i(12, 8)
## Every piece is a square of PIECE cells (16 pixels).
const PIECE: int = 2
## The runes, the braziers, the plates and the stones a puzzle has.
const RUNES: int = 4
const BRAZIERS: int = 3
const PLATES: int = 3
const STONES: int = 2
## Each piece's top-left cell in the zone (runes in a row under the clue; braziers in a row; plates at
## the two top corners and the bottom middle, the stones' homes between them).
const RUNE_CELLS: Array[Vector2i] = [Vector2i(1, 4), Vector2i(4, 4), Vector2i(7, 4), Vector2i(10, 4)]
const BRAZIER_CELLS: Array[Vector2i] = [Vector2i(1, 3), Vector2i(5, 3), Vector2i(9, 3)]
const PLATE_CELLS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(9, 0), Vector2i(5, 6)]
const STONE_HOMES: Array[Vector2i] = [Vector2i(3, 3), Vector2i(7, 3)]
## Where the runes' clue is drawn in the zone (cells: the view's).
const CLUE_CELLS: Rect2i = Rect2i(3, 0, 6, 3)
## Seconds every brazier must be lit within, from the first.
const BRAZIER_SECONDS: float = 8.0
## Seconds a wrong step's reset takes.
const RESET_SECONDS: float = 0.8
## How near a strike's circle must come to a brazier, in pixels (a wizard's footprint and a bit: a
## dash ending against one strikes it, the warden's way).
const STRIKE_REACH: float = 10.0
## How near a body's feet come to a stone's face to push it, in pixels (a wizard's footprint and a bit).
const PUSH_REACH: float = 10.0
## How long a push is held before the stone slides a cell, in seconds.
const PUSH_SECONDS: float = 0.15
## How much of a body's move must point at the stone (its share along the push).
const PUSH_LEAST: float = 0.6
## How far round a body's feet a stone will not slide into or come home onto, in pixels.
const BODY_ROOM: float = 6.0
## Wall-cell marks a stone will not slide into (all but a mouth's).
const STONE_STOPS: int = 255 & ~RoomGrid.MOUTH_CELL
## The four ways a stone is pushed (right, down, left, up); NONE: no push.
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const NONE: int = -1

var events: EventsScript = null
## By puzzle: the runes' order (RUNES a puzzle; the rune numbers in the order to step).
var order: PackedInt32Array = PackedInt32Array()
## By puzzle: runes stepped (a count), braziers lit or plates held (a bit each).
var progress: PackedInt32Array = PackedInt32Array()
## By puzzle: seconds since its first brazier was lit (0 while none is).
var timers: PackedFloat32Array = PackedFloat32Array()
## By puzzle: seconds of its reset left (0: none under way).
var resets: PackedFloat32Array = PackedFloat32Array()
## By puzzle: 1 once solved.
var solved: PackedByteArray = PackedByteArray()
## By puzzle: the runes a seat's driven body stood on at the last step (a bit each).
var standing: PackedInt32Array = PackedInt32Array()
## By puzzle, STONES a puzzle: each stone's top-left cell in the zone (x, y: two entries a stone), the
## way it is being pushed (NONE) and for how long.
var stones: PackedInt32Array = PackedInt32Array()
var push_ways: PackedInt32Array = PackedInt32Array()
var push_times: PackedFloat32Array = PackedFloat32Array()
## The strikes heard since the last step (`queue_strike`), applied at the next.
var strike_at: PackedVector2Array = PackedVector2Array()
var strike_radii: PackedFloat32Array = PackedFloat32Array()

var _rooms: PackedInt32Array = PackedInt32Array()
var _gates: Array[StringName] = []
var _hosts: PackedInt32Array = PackedInt32Array()
var _zones: Array[Rect2] = []
## Each puzzle's cell origin: the top-left of its zone's first cell on the grid (world pixels).
var _origins: PackedVector2Array = PackedVector2Array()
## The grid cells laid as stones for each puzzle now (its braziers, its stones), to take back.
var _laid: Array[PackedInt32Array] = []


## A new biome's puzzles laid from `world` into `grid` (`lay`), each fresh: its runes' order rolled by
## `game` (PURPOSE, keyed by its room), nothing stepped, lit or held, its stones home, nothing queued.
func begin(gates: Gates, world: BiomeWorld, grid: RoomGrid, game: Sim) -> void:
	strike_at.resize(0)
	strike_radii.resize(0)
	lay(gates, world, grid, true)
	for puzzle in _rooms.size():
		var runes: PackedInt32Array = roll_order(game, _rooms[puzzle])
		for at in RUNES:
			order[puzzle * RUNES + at] = runes[at]
	# The clue told as rolled.
	tell_all()
	# A puzzle gate with nowhere to lay its puzzle (a map made by hand) stands open: never a seal
	# nobody can lift.
	if gates != null:
		for room in gates.rooms():
			if GateRule.is_puzzle(gates.gate_of(room)) and puzzle_of(room) < 0:
				gates.pass_room(room)


## The order of a puzzle's runes for gated room `room`, rolled by `game` under PURPOSE keyed by the room
## (counted: a shuffle's roll each); 0, 1, 2, 3 with no game.
static func roll_order(game: Sim, room: int) -> PackedInt32Array:
	var runes := PackedInt32Array()
	for at in RUNES:
		runes.append(at)
	if game == null:
		return runes
	for at in range(RUNES - 1, 0, -1):
		var other: int = game.chance_int(PURPOSE, room, RUNES - 1 - at, at + 1)
		var kept: int = runes[at]
		runes[at] = runes[other]
		runes[other] = kept
	return runes


## Lay every puzzle `gates` names from the biome laid in `world` into `grid` again (after a restore;
## laid after the biome's own walls): the puzzles from the map, their braziers and stones as the state
## says (each puzzle fresh where the state does not fit them, or `fresh`: a new biome). The view forgets
## the puzzles it had and is told these. With no world, every puzzle is forgotten.
func lay(gates: Gates, world: BiomeWorld, grid: RoomGrid, fresh: bool = false) -> void:
	# The grid is laid anew before this (a new biome, a restore): nothing of ours is on it to take back.
	var had: bool = not _rooms.is_empty()
	_rooms.resize(0)
	_gates.clear()
	_hosts.resize(0)
	_zones.clear()
	_origins.resize(0)
	_laid.clear()
	if had and events != null:
		events.puzzle_shown.emit(-1, &"", Rect2(), PackedVector2Array(), PackedInt32Array(), 0, 0.0, 0.0, false, -1)
	if gates == null or world == null or world.map == null:
		_fresh_state(0)
		return
	var hosts: PackedInt32Array = GateRule.puzzle_hosts(world.map, world.shapes_of(world.map))
	for room in gates.rooms():
		if not GateRule.is_puzzle(gates.gate_of(room)) or room >= hosts.size() or hosts[room] < 0:
			continue
		var places: RoomPlaces = world.room_places(hosts[room])
		var zone: Rect2 = places.zone(GateRule.PUZZLE_ZONE) if places != null else Rect2()
		if zone.size == Vector2.ZERO:
			continue
		_rooms.append(room)
		_gates.append(gates.gate_of(room))
		_hosts.append(hosts[room])
		_zones.append(zone)
		_origins.append(origin_of(zone, grid))
		_laid.append(PackedInt32Array())
	if fresh or solved.size() != _rooms.size():
		_fresh_state(_rooms.size())
	for puzzle in _rooms.size():
		_lay_puzzle(puzzle, grid)
	tell_all()


## The top-left of the grid cell under `zone`'s first cell (world pixels): the zone's place snapped to
## `grid`'s cells (its own place with no grid).
static func origin_of(zone: Rect2, grid: RoomGrid) -> Vector2:
	if grid == null:
		return zone.position
	var cell: int = grid.cell_of(zone.position + Vector2(RoomGrid.WALL_CELL, RoomGrid.WALL_CELL) * 0.5)
	return grid.cell_rect(cell).position if cell >= 0 else zone.position


## Every puzzle fresh: `count` of them, nothing stepped, lit or held, the stones home, the runes in
## their own order.
func _fresh_state(count: int) -> void:
	order.resize(count * RUNES)
	for at in order.size():
		order[at] = at % RUNES
	progress.resize(count)
	progress.fill(0)
	timers.resize(count)
	timers.fill(0.0)
	resets.resize(count)
	resets.fill(0.0)
	solved.resize(count)
	solved.fill(0)
	standing.resize(count)
	standing.fill(0)
	stones.resize(count * STONES * 2)
	push_ways.resize(count * STONES)
	push_ways.fill(NONE)
	push_times.resize(count * STONES)
	push_times.fill(0.0)
	for puzzle in count:
		_stones_home(puzzle)


func _stones_home(puzzle: int) -> void:
	for stone in STONES:
		stones[(puzzle * STONES + stone) * 2] = STONE_HOMES[stone].x
		stones[(puzzle * STONES + stone) * 2 + 1] = STONE_HOMES[stone].y
		push_ways[puzzle * STONES + stone] = NONE
		push_times[puzzle * STONES + stone] = 0.0


## How many puzzles are laid.
func puzzles() -> int:
	return _rooms.size()


## Puzzle `puzzle`'s gated room, gate, host room and zone (tests, the view).
func room_of(puzzle: int) -> int:
	return _rooms[puzzle] if puzzle >= 0 and puzzle < _rooms.size() else -1


func gate_of(puzzle: int) -> StringName:
	return _gates[puzzle] if puzzle >= 0 and puzzle < _gates.size() else &""


func host_of(puzzle: int) -> int:
	return _hosts[puzzle] if puzzle >= 0 and puzzle < _hosts.size() else -1


func zone_of(puzzle: int) -> Rect2:
	return _zones[puzzle] if puzzle >= 0 and puzzle < _zones.size() else Rect2()


## The puzzle of gated room `room` (-1: none).
func puzzle_of(room: int) -> int:
	return _rooms.find(room)


## True once puzzle `puzzle` is solved, and while it resets.
func is_solved(puzzle: int) -> bool:
	return puzzle >= 0 and puzzle < solved.size() and solved[puzzle] != 0


func is_resetting(puzzle: int) -> bool:
	return puzzle >= 0 and puzzle < resets.size() and resets[puzzle] > 0.0


## The world rectangle of piece `cell` (its top-left cell in the zone) of puzzle `puzzle`.
func piece_rect(puzzle: int, cell: Vector2i) -> Rect2:
	return Rect2(_origins[puzzle] + Vector2(cell) * RoomGrid.WALL_CELL, Vector2(PIECE, PIECE) * RoomGrid.WALL_CELL)


## Puzzle `puzzle`'s pieces' rectangles: its runes, braziers or plates, then (plates) its stones where
## they lie.
func pieces_of(puzzle: int) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for cell: Vector2i in _cells_of(_gates[puzzle]):
		found.append(piece_rect(puzzle, cell))
	if _gates[puzzle] == GateRule.GATE_PLATES:
		for stone in STONES:
			found.append(piece_rect(puzzle, stone_cell(puzzle, stone)))
	return found


## Stone `stone` of puzzle `puzzle`'s top-left cell in its zone.
func stone_cell(puzzle: int, stone: int) -> Vector2i:
	var at: int = (puzzle * STONES + stone) * 2
	return Vector2i(stones[at], stones[at + 1])


## The cells of a puzzle of `gate`'s own pieces (runes, braziers, plates).
static func _cells_of(gate: StringName) -> Array[Vector2i]:
	match gate:
		GateRule.GATE_RUNES:
			return RUNE_CELLS
		GateRule.GATE_BRAZIERS:
			return BRAZIER_CELLS
		GateRule.GATE_PLATES:
			return PLATE_CELLS
	return []


## True while some puzzle not solved is a puzzle of `gate` (Flow hears and gathers only what matters).
func wants(gate: StringName) -> bool:
	for puzzle in _gates.size():
		if _gates[puzzle] == gate and solved[puzzle] == 0:
			return true
	return false


## A spell struck within `radius` of `at` (`floor_struck`, `floor_passed`; world pixels), for the next
## step.
func queue_strike(at: Vector2, radius: float) -> void:
	# Only near a braziers puzzle waiting to be solved (a shot anywhere else is nothing to it).
	var near: bool = false
	for puzzle in _gates.size():
		if _gates[puzzle] == GateRule.GATE_BRAZIERS and solved[puzzle] == 0 and _near(Rect2(_origins[puzzle], SIZE), at, radius + STRIKE_REACH):
			near = true
			break
	if not near:
		return
	strike_at.append(at)
	strike_radii.append(radius)


## One step (`delta` seconds): each puzzle not solved resets on, or hears its seats' driven bodies
## (`driven`: their runes stepped, their stones pushed), the strikes queued and what weighs on its plates
## (`weights`: every body's feet, world pixels); one solved passes its gate (`Gates.pass_room`). Returns
## how many were solved.
func step(delta: float, gates: Gates, grid: RoomGrid, driven: Array[Node2D], weights: PackedVector2Array) -> int:
	var count: int = 0
	for puzzle in _rooms.size():
		if solved[puzzle] != 0:
			continue
		if resets[puzzle] > 0.0:
			_reset_on(puzzle, delta, grid, weights)
			continue
		var was: int = progress[puzzle]
		match _gates[puzzle]:
			GateRule.GATE_RUNES:
				_step_runes(puzzle, driven)
			GateRule.GATE_BRAZIERS:
				_step_braziers(puzzle, delta)
			GateRule.GATE_PLATES:
				_step_plates(puzzle, delta, grid, driven, weights)
		if resets[puzzle] > 0.0:
			continue
		if _complete(puzzle):
			solved[puzzle] = 1
			_tell(puzzle)
			if gates != null and gates.pass_room(_rooms[puzzle]):
				count += 1
		elif progress[puzzle] != was:
			_tell(puzzle)
	strike_at.resize(0)
	strike_radii.resize(0)
	return count


func _complete(puzzle: int) -> bool:
	match _gates[puzzle]:
		GateRule.GATE_RUNES:
			return progress[puzzle] >= RUNES
		GateRule.GATE_BRAZIERS:
			return progress[puzzle] == (1 << BRAZIERS) - 1
		GateRule.GATE_PLATES:
			return progress[puzzle] == (1 << PLATES) - 1
	return false


## The runes a seat's driven body stepped onto since the last step, in rune order: the next lights; any
## other unlit is a wrong step.
func _step_runes(puzzle: int, driven: Array[Node2D]) -> void:
	var on: int = 0
	for rune in RUNES:
		if _stood_on(piece_rect(puzzle, RUNE_CELLS[rune]), driven):
			on |= 1 << rune
	var onto: int = on & ~standing[puzzle]
	standing[puzzle] = on
	if onto == 0:
		return
	# Taken in the clue's order (two seats stepping the next two in one step both count).
	while progress[puzzle] < RUNES and (onto & (1 << order[puzzle * RUNES + progress[puzzle]])) != 0:
		onto &= ~(1 << order[puzzle * RUNES + progress[puzzle]])
		progress[puzzle] += 1
	for rune in RUNES:
		if (onto & (1 << rune)) != 0 and not _stepped(puzzle, rune):
			_start_reset(puzzle)
			return


## True when rune `rune` of puzzle `puzzle` is lit (among the runes stepped in order so far).
func _stepped(puzzle: int, rune: int) -> bool:
	for at in progress[puzzle]:
		if order[puzzle * RUNES + at] == rune:
			return true
	return false


## The strikes queued light the braziers they come near; the time runs from the first, and out.
func _step_braziers(puzzle: int, delta: float) -> void:
	var lit: int = progress[puzzle]
	for at in strike_at.size():
		for brazier in BRAZIERS:
			if (lit & (1 << brazier)) == 0 and _near(piece_rect(puzzle, BRAZIER_CELLS[brazier]), strike_at[at], strike_radii[at] + STRIKE_REACH):
				lit |= 1 << brazier
	var first: bool = progress[puzzle] == 0 and lit != 0
	progress[puzzle] = lit
	if lit == 0 or lit == (1 << BRAZIERS) - 1:
		return
	if not first:
		timers[puzzle] += delta
	if timers[puzzle] >= BRAZIER_SECONDS:
		_start_reset(puzzle)


## The seats' driven bodies push the stones, and the plates are held by what weighs on them.
func _step_plates(puzzle: int, delta: float, grid: RoomGrid, driven: Array[Node2D], weights: PackedVector2Array) -> void:
	for stone in STONES:
		_push(puzzle, stone, delta, grid, driven, weights)
		if resets[puzzle] > 0.0:
			return
	var held: int = 0
	for plate in PLATES:
		var rect: Rect2 = piece_rect(puzzle, PLATE_CELLS[plate])
		var on: bool = _on_plate(puzzle, PLATE_CELLS[plate]) != NONE
		if not on:
			for weight: Vector2 in weights:
				if rect.has_point(weight):
					on = true
					break
		if on:
			held |= 1 << plate
	progress[puzzle] = held


## The stone of puzzle `puzzle` on the plate at `cell` (NONE: none).
func _on_plate(puzzle: int, cell: Vector2i) -> int:
	for stone in STONES:
		if stone_cell(puzzle, stone) == cell:
			return stone
	return NONE


## Stone `stone` pushed by whichever of `driven` presses into it (the first in seat order): its push
## held, and once held PUSH_SECONDS, a cell that way (off the zone: the wrong step).
func _push(puzzle: int, stone: int, delta: float, grid: RoomGrid, driven: Array[Node2D], weights: PackedVector2Array) -> void:
	var row: int = puzzle * STONES + stone
	var cell: Vector2i = stone_cell(puzzle, stone)
	var way: int = NONE
	if PLATE_CELLS.find(cell) < 0:
		way = _pressed_way(piece_rect(puzzle, cell), driven)
	if way == NONE or way != push_ways[row]:
		push_ways[row] = way
		push_times[row] = 0.0
		return
	push_times[row] += delta
	if push_times[row] < PUSH_SECONDS:
		return
	push_times[row] = 0.0
	var to: Vector2i = cell + WAYS[way]
	if to.x < 0 or to.y < 0 or to.x + PIECE > ZONE_CELLS.x or to.y + PIECE > ZONE_CELLS.y:
		_start_reset(puzzle, grid)
		return
	if not _free(_lead_rect(piece_rect(puzzle, to), WAYS[way]), grid, weights):
		return
	_take(puzzle, grid)
	stones[row * 2] = to.x
	stones[row * 2 + 1] = to.y
	_lay_puzzle(puzzle, grid)
	_tell(puzzle)


## The way (an index of WAYS) the first of `driven` pressing into `rect` pushes it, or NONE: its feet
## within PUSH_REACH of a face and across it, its move pointing into it.
static func _pressed_way(rect: Rect2, driven: Array[Node2D]) -> int:
	for body: Node2D in driven:
		var actor := body as Actor
		if actor == null or not is_instance_valid(actor) or actor.is_down():
			continue
		var move: Vector2 = actor.intent.move
		if move.length_squared() < 0.01:
			continue
		var feet: Vector2 = Actor.local_place_of(actor)
		if not rect.grow(PUSH_REACH).has_point(feet) or rect.has_point(feet):
			continue
		var dir: Vector2 = move.normalized()
		for way in WAYS.size():
			var push := Vector2(WAYS[way])
			if dir.dot(push) < PUSH_LEAST:
				continue
			# Its feet behind the face it pushes, and across the stone (not past its corner).
			var behind: float = (rect.get_center() - feet).dot(push)
			var across: float = absf((feet - rect.get_center()).dot(Vector2(push.y, push.x)))
			if behind > 0.0 and across < rect.size.x * 0.5:
				return way
	return NONE


## The row of cells `rect` leads with going `way` (a cell deep).
static func _lead_rect(rect: Rect2, way: Vector2i) -> Rect2:
	var cell: float = RoomGrid.WALL_CELL
	if way.x > 0:
		return Rect2(rect.end.x - cell, rect.position.y, cell, rect.size.y)
	if way.x < 0:
		return Rect2(rect.position.x, rect.position.y, cell, rect.size.y)
	if way.y > 0:
		return Rect2(rect.position.x, rect.end.y - cell, rect.size.x, cell)
	return Rect2(rect.position.x, rect.position.y, rect.size.x, cell)


## True when every cell of `rect` is open floor to a stone (no wall but a mouth, no stone, hole or
## water) and no weight (a body's feet) stands within BODY_ROOM of it.
static func _free(rect: Rect2, grid: RoomGrid, weights: PackedVector2Array) -> bool:
	if grid != null:
		var half: float = RoomGrid.WALL_CELL * 0.5
		var y: float = rect.position.y + half
		while y < rect.end.y:
			var x: float = rect.position.x + half
			while x < rect.end.x:
				var point := Vector2(x, y)
				if (grid.cell_at(point) & STONE_STOPS) != 0 or grid.is_hole(point) or grid.is_water(point):
					return false
				x += RoomGrid.WALL_CELL
			y += RoomGrid.WALL_CELL
	var room: Rect2 = rect.grow(BODY_ROOM)
	for weight: Vector2 in weights:
		if room.has_point(weight):
			return false
	return true


## A wrong step: the puzzle resets over RESET_SECONDS (its stones lifted at once, home at its end).
func _start_reset(puzzle: int, grid: RoomGrid = null) -> void:
	resets[puzzle] = RESET_SECONDS
	progress[puzzle] = 0
	timers[puzzle] = 0.0
	if _gates[puzzle] == GateRule.GATE_PLATES:
		_take(puzzle, grid)
		for stone in STONES:
			push_ways[puzzle * STONES + stone] = NONE
			push_times[puzzle * STONES + stone] = 0.0
	_tell(puzzle)


## A reset `delta` seconds on: once over, its stones home (laid once no body's feet stand there).
func _reset_on(puzzle: int, delta: float, grid: RoomGrid, weights: PackedVector2Array) -> void:
	resets[puzzle] = maxf(resets[puzzle] - delta, 0.0)
	if resets[puzzle] > 0.0:
		return
	if _gates[puzzle] == GateRule.GATE_PLATES:
		var homes_free: bool = true
		for stone in STONES:
			homes_free = homes_free and _free_of_weights(piece_rect(puzzle, STONE_HOMES[stone]), weights)
		if not homes_free:
			# Somebody stands where a stone comes home: it waits for them, still resetting.
			resets[puzzle] = minf(delta, RESET_SECONDS) if delta > 0.0 else RESET_SECONDS
			return
		_take(puzzle, grid)
		_stones_home(puzzle)
		_lay_puzzle(puzzle, grid)
	_tell(puzzle)


static func _free_of_weights(rect: Rect2, weights: PackedVector2Array) -> bool:
	var room: Rect2 = rect.grow(BODY_ROOM)
	for weight: Vector2 in weights:
		if room.has_point(weight):
			return false
	return true


## Lay puzzle `puzzle`'s solid pieces on `grid` as they stand: its braziers, its stones (not while it
## resets: they are lifted).
func _lay_puzzle(puzzle: int, grid: RoomGrid) -> void:
	if grid == null:
		return
	var cells := PackedInt32Array()
	if _gates[puzzle] == GateRule.GATE_BRAZIERS:
		for cell: Vector2i in BRAZIER_CELLS:
			_add_cells(cells, grid, piece_rect(puzzle, cell))
	elif _gates[puzzle] == GateRule.GATE_PLATES and resets[puzzle] <= 0.0:
		for stone in STONES:
			_add_cells(cells, grid, piece_rect(puzzle, stone_cell(puzzle, stone)))
	grid.relay_solid(cells)
	_laid[puzzle] = cells


## The cells of `grid` whose middle lies in `rect`, added to `cells`.
static func _add_cells(cells: PackedInt32Array, grid: RoomGrid, rect: Rect2) -> void:
	var half: float = RoomGrid.WALL_CELL * 0.5
	var y: float = rect.position.y + half
	while y < rect.end.y:
		var x: float = rect.position.x + half
		while x < rect.end.x:
			var cell: int = grid.cell_of(Vector2(x, y))
			if cell >= 0 and not cells.has(cell):
				cells.append(cell)
			x += RoomGrid.WALL_CELL
		y += RoomGrid.WALL_CELL


## Take back puzzle `puzzle`'s cells from `grid`.
func _take(puzzle: int, grid: RoomGrid) -> void:
	if grid == null:
		return
	if not _laid[puzzle].is_empty():
		grid.mark_cells(_laid[puzzle], -1)
	_laid[puzzle] = PackedInt32Array()


## True when a seat's driven body (standing) has its feet in `rect`.
static func _stood_on(rect: Rect2, driven: Array[Node2D]) -> bool:
	for body: Node2D in driven:
		if body == null or not is_instance_valid(body):
			continue
		var actor := body as Actor
		if actor != null and actor.is_down():
			continue
		if rect.has_point(Actor.local_place_of(body)):
			return true
	return false


## True when a circle of `reach` round `at` comes to `rect`.
static func _near(rect: Rect2, at: Vector2, reach: float) -> bool:
	return at.clamp(rect.position, rect.end).distance_to(at) <= reach


## Tell the view every puzzle as it stands.
func tell_all() -> void:
	for puzzle in _rooms.size():
		_tell(puzzle)


func _tell(puzzle: int) -> void:
	if events == null:
		return
	var centres := PackedVector2Array()
	for rect: Rect2 in pieces_of(puzzle):
		centres.append(rect.get_center())
	var runes := PackedInt32Array()
	if _gates[puzzle] == GateRule.GATE_RUNES:
		runes = order.slice(puzzle * RUNES, puzzle * RUNES + RUNES)
	var left: float = 0.0
	if _gates[puzzle] == GateRule.GATE_BRAZIERS and progress[puzzle] != 0 and solved[puzzle] == 0:
		left = maxf(BRAZIER_SECONDS - timers[puzzle], 0.0)
	events.puzzle_shown.emit(puzzle, _gates[puzzle], Rect2(_origins[puzzle], SIZE), centres, runes, progress[puzzle], left, resets[puzzle], solved[puzzle] != 0, _rooms[puzzle])
