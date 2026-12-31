class_name PuzzleRooms
extends RefCounted
## A biome's puzzle rooms (open-world OW6, docs/milestones/open-world.md, "Puzzle rooms"; the owner,
## 2026-12-10: puzzle rooms with no enemies are the only puzzles). A room of a puzzle kind
## (`RoomKind.FILL_PUZZLE`) holds one puzzle in its template's zone (`ZONES`: `puzzle_beam` a beam and
## mirrors board, `puzzle_runes` a rune grid), a board of `PuzzleLook.CELL` cells, rolled as its biome
## begins by its kind's rules (`PuzzleRules`; `PuzzleDice`, purpose `puzzle` keyed by its room). Any
## build solves each, and one player alone, so nobody waits for anyone; others may help.
##
## - **Beam and mirrors** (`BeamPuzzle`): every piece a square of stones (`PuzzleLook.PIECE`: nothing
##   walks or flies through, so a bolt ends against it). A spell striking near a turning mirror
##   (`floor_struck`, of any element or none, within STRIKE_REACH of its square: a bolt's end, a swing's
##   tip, a blast, a dash ending against it) turns the nearest one a quarter, which then rests for
##   TURN_SECONDS (the view turns it over them). Every target lit at once solves it.
## - **Rune grid** (`RunePuzzle`): a seat's driven standing body stepping onto a rune's slab
##   (`PuzzleLook.RUNE`, its feet coming onto it) flips it and its orthogonal neighbours. The goal is
##   the pattern on the tablet (zone `puzzle_tablet`). Stepping onto the reset stone (zone
##   `puzzle_reset`, RESET_REACH round its middle) puts the grid back to its start. The grid at its
##   goal solves it.
##
## A solved puzzle stays solved and still: Flow clears its room (`Flow._clear_biome_room`), which rolls
## each player's reward from the kind's table (`room_rewards_due`: a sigil or a relic), once.
##
## **State** (hashed and snapshotted with Flow's, by puzzle in the rooms' order, each puzzle's cells
## after the last's): each cell's piece, its mirror's way or its rune's light now, a rune's start and
## goal, a mirror's rest left, each puzzle solved or not, what each seat stands on, and the strikes
## queued for Flow's next step (applied in it). The puzzles' places are laid from the map (not state): as the biome begins
## (`begin`) and after a restore (`lay`); their stones go on the grid with its other layers whenever
## it is laid anew (`relay`: a restore, a piece laid or freed, open-world OW10a).
##
## **The view** is told each puzzle (`puzzle_shown`) as it is laid and as it changes; -1 as they are all
## forgotten.

const EventsScript := preload("res://core/events/events.gd")

## Not state: the bus; each puzzle as laid from the map (its room, type, board, columns, rows, first
## cell, tablet, reset stone and altar); the beam's way as last told (scratch).
const DERIVED: Array[StringName] = [&"events", &"_rooms", &"_types", &"_boards", &"_cols", &"_rows", &"_firsts", &"_spots", &"_points"]

## The zones of a puzzle room's template: its board (one of them names its type), its tablet and its
## reset stone.
const ZONE_BEAM: StringName = &"puzzle_beam"
const ZONE_RUNES: StringName = &"puzzle_runes"
const ZONES: Array[StringName] = [ZONE_BEAM, ZONE_RUNES]
const ZONE_TABLET: StringName = &"puzzle_tablet"
const ZONE_RESET: StringName = &"puzzle_reset"
## How near a strike's circle must come to a mirror's square, in pixels (a wizard's footprint and a bit:
## a dash ending against one strikes it).
const STRIKE_REACH: float = 10.0
## Seconds a mirror rests after a turn (struck again meanwhile, nothing): the view's turn.
const TURN_SECONDS: float = 0.4
## How near a body's feet come to the reset stone's middle to step on it, in pixels.
const RESET_REACH: float = 11.0
## The seats a puzzle tracks.
const SEATS: int = 4
## No spot (the view's).
const NO_SPOT: Vector2 = Vector2.INF

## A saved run keeps (`RunKeep`, by `KeptWorld`) each board as it stands, solved or not.
const SAVED: Array[StringName] = [&"pieces", &"ways", &"starts", &"goals", &"solved"]
const ANEW: Array[StringName] = [&"rests", &"standing", &"strike_at", &"strike_radii"]

var events: EventsScript = null
## By cell (every puzzle's cells, one after another): its beam piece (`PuzzleLook`; nothing on a rune
## grid), its mirror's way or its rune lit now (1), a rune's start and goal, a mirror's rest left.
var pieces: PackedByteArray = PackedByteArray()
var ways: PackedByteArray = PackedByteArray()
var starts: PackedByteArray = PackedByteArray()
var goals: PackedByteArray = PackedByteArray()
var rests: PackedFloat32Array = PackedFloat32Array()
## By puzzle: 1 once solved.
var solved: PackedByteArray = PackedByteArray()
## By puzzle and seat: the rune (its cell + 1) or the reset stone (-1) its body stood on at the last
## step, 0 for none.
var standing: PackedInt32Array = PackedInt32Array()
## The strikes heard since the last step (`queue_strike`), applied at the next.
var strike_at: PackedVector2Array = PackedVector2Array()
var strike_radii: PackedFloat32Array = PackedFloat32Array()

var _rooms: PackedInt32Array = PackedInt32Array()
var _types: Array[StringName] = []
var _boards: Array[Rect2] = []
var _cols: PackedInt32Array = PackedInt32Array()
var _rows: PackedInt32Array = PackedInt32Array()
var _firsts: PackedInt32Array = PackedInt32Array()
## By puzzle, three each: its tablet, its reset stone and its altar (world pixels; NO_SPOT for none).
var _spots: PackedVector2Array = PackedVector2Array()
var _points: PackedVector2Array = PackedVector2Array()


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	for piece: int in pieces:
		if piece > PuzzleLook.FIXED:
			return "a puzzle's piece that is none"
	return RunKeep.uneven(self, [[&"pieces", &"ways", &"starts", &"goals"]])


## A new biome's puzzles: `rooms` (each of a puzzle kind, with its kind's `rules`) laid from `world`
## into `grid`, each rolled by `game` (fresh, nothing stood on, nothing queued).
func begin(world: BiomeWorld, grid: RoomGrid, game: Sim, rooms: PackedInt32Array, rules: Array[PuzzleRules]) -> void:
	strike_at.resize(0)
	strike_radii.resize(0)
	_read(world, rooms)
	_fresh_state()
	for puzzle in _rooms.size():
		var at: int = rooms.find(_rooms[puzzle])
		_roll(puzzle, game, rules[at] if at >= 0 and at < rules.size() else null)
	relay(grid)
	tell_all()


## Read `rooms`' puzzles from the biome laid in `world` again (after a restore): their places from the
## map, their pieces as the state says (each hand-made where the state does not fit them). The view
## forgets the puzzles it had and is told these. Their stones go on the grid with its other layers
## (`relay`). With no world, every puzzle is forgotten.
func lay(world: BiomeWorld, rooms: PackedInt32Array) -> void:
	_read(world, rooms)
	if solved.size() != _rooms.size() or pieces.size() != _cells():
		_fresh_state()
		for puzzle in _rooms.size():
			_roll(puzzle, null, null)
	tell_all()


## Every puzzle forgotten (a run's end, a new world).
func forget() -> void:
	lay(null, PackedInt32Array())


## Each puzzle's place read from the map: the rooms of `rooms` whose template marks a puzzle zone.
func _read(world: BiomeWorld, rooms: PackedInt32Array) -> void:
	var had: bool = not _rooms.is_empty()
	_rooms.resize(0)
	_types.clear()
	_boards.clear()
	_cols.resize(0)
	_rows.resize(0)
	_firsts.resize(0)
	_spots.resize(0)
	if had and events != null:
		events.puzzle_shown.emit(-1, &"", -1, Rect2(), 0, PackedByteArray(), PackedVector2Array(), 0, PackedByteArray(), PackedVector2Array(), false, PuzzleLook.CAUSE_NONE)
	if world == null or world.map == null:
		return
	var first: int = 0
	for room in rooms:
		var places: RoomPlaces = world.room_places(room)
		if places == null:
			continue
		for zone_name: StringName in ZONES:
			var zone: Rect2 = places.zone(zone_name)
			var cols: int = floori(zone.size.x / PuzzleLook.CELL)
			var rows: int = floori(zone.size.y / PuzzleLook.CELL)
			if cols <= 0 or rows <= 0:
				continue
			if zone_name == ZONE_RUNES and cols * rows > RunePuzzle.MOST_CELLS:
				push_warning("PuzzleRooms: room %d's rune grid of %d by %d is over %d runes, so it is laid as no puzzle." % [room, cols, rows, RunePuzzle.MOST_CELLS])
				continue
			_rooms.append(room)
			_types.append(PuzzleLook.BEAM if zone_name == ZONE_BEAM else PuzzleLook.RUNES)
			_boards.append(Rect2(zone.position.floor(), Vector2(cols, rows) * PuzzleLook.CELL))
			_cols.append(cols)
			_rows.append(rows)
			_firsts.append(first)
			first += cols * rows
			_spots.append(_middle_of(places.zone(ZONE_TABLET)))
			_spots.append(_middle_of(places.zone(ZONE_RESET)))
			var reward: Rect2 = places.zone(SpecialPlaces.REWARD_ZONE)
			_spots.append(_middle_of(reward) if reward.has_area() else world.room_rect(room).get_center().floor())
			break


static func _middle_of(zone: Rect2) -> Vector2:
	return zone.get_center().floor() if zone.has_area() else NO_SPOT


## Every cell of every puzzle laid.
func _cells() -> int:
	return _firsts[-1] + _cols[-1] * _rows[-1] if not _firsts.is_empty() else 0


## Every puzzle fresh: nothing on the boards, nothing solved, nobody standing.
func _fresh_state() -> void:
	var cells: int = _cells()
	# Each its own (packed rows are values: a loop over copies would change none).
	pieces.resize(cells)
	pieces.fill(0)
	ways.resize(cells)
	ways.fill(0)
	starts.resize(cells)
	starts.fill(0)
	goals.resize(cells)
	goals.fill(0)
	rests.resize(cells)
	rests.fill(0.0)
	solved.resize(_rooms.size())
	solved.fill(0)
	standing.resize(_rooms.size() * SEATS)
	standing.fill(0)


## Roll puzzle `puzzle` by `rules` with `game` (the hand-made one with neither).
func _roll(puzzle: int, game: Sim, rules: PuzzleRules) -> void:
	var cols: int = _cols[puzzle]
	var rows: int = _rows[puzzle]
	var first: int = _firsts[puzzle]
	var dice := PuzzleDice.of(game, _rooms[puzzle])
	if _types[puzzle] == PuzzleLook.BEAM:
		var board := PackedByteArray()
		var turns := PackedByteArray()
		if game != null and rules != null:
			BeamPuzzle.roll(dice, cols, rows, rules, board, turns)
		else:
			BeamPuzzle.hand_made(cols, rows, board, turns)
		for cell in cols * rows:
			pieces[first + cell] = board[cell]
			ways[first + cell] = turns[cell]
			starts[first + cell] = turns[cell]
		return
	var grid: PackedInt64Array = RunePuzzle.roll(dice, cols, rows, rules) if game != null and rules != null else RunePuzzle.hand_made(cols, rows)
	for cell in cols * rows:
		starts[first + cell] = (grid[0] >> cell) & 1
		ways[first + cell] = starts[first + cell]
		goals[first + cell] = (grid[1] >> cell) & 1


## Every beam piece laid on `grid` as stones, in the rooms `laid` says are laid (by piece, a room's
## number its piece's; empty: every room; open-world OW10a: a freed room's cells go with its grid and
## come back when it is laid again). The grid's layers are laid anew before this (a biome's start, a
## restore, pieces laid or freed: `Flow._retell_grid`), so there is nothing to take back.
func relay(grid: RoomGrid, laid: PackedByteArray = PackedByteArray()) -> void:
	if grid == null:
		return
	for puzzle in _rooms.size():
		var room: int = _rooms[puzzle]
		# A board out of a laying's relay window is kept as it lies (open-world OW10c).
		if (laid.is_empty() or (room < laid.size() and laid[room] != 0)) and grid.relay_touches(board_rect(puzzle)):
			relay_room(grid, room)


## The rectangle every piece of puzzle `puzzle`'s board lies in (world pixels; empty: no cells).
func board_rect(puzzle: int) -> Rect2:
	var cells: int = _cols[puzzle] * _rows[puzzle]
	if cells <= 0:
		return Rect2()
	var board: Rect2 = piece_rect(puzzle, 0)
	for cell in range(1, cells):
		board = board.merge(piece_rect(puzzle, cell))
	return board


## Room `room`'s puzzle's stones laid on `grid` (a beam board's pieces; nothing for a rune grid or a
## room with no puzzle): one room's part of `relay`, for a grid laid again a piece at a time (its
## piece's layers laid anew before this). Rooms are numbered world-wide (open-world OW11b).
func relay_room(grid: RoomGrid, room: int) -> void:
	var puzzle: int = puzzle_of(room)
	if grid == null or puzzle < 0 or _types[puzzle] != PuzzleLook.BEAM:
		return
	var cells := PackedInt32Array()
	for cell in _cols[puzzle] * _rows[puzzle]:
		if pieces[_firsts[puzzle] + cell] != PuzzleLook.EMPTY:
			_add_cells(cells, grid, piece_rect(puzzle, cell))
	grid.relay_solid(cells)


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


## How many puzzles are laid.
func puzzles() -> int:
	return _rooms.size()


## Puzzle `puzzle`'s room, type, board, columns and rows (tests, Flow).
func room_of(puzzle: int) -> int:
	return _rooms[puzzle] if puzzle >= 0 and puzzle < _rooms.size() else -1


func type_of(puzzle: int) -> StringName:
	return _types[puzzle] if puzzle >= 0 and puzzle < _types.size() else &""


func board_of(puzzle: int) -> Rect2:
	return _boards[puzzle] if puzzle >= 0 and puzzle < _boards.size() else Rect2()


func cols_of(puzzle: int) -> int:
	return _cols[puzzle] if puzzle >= 0 and puzzle < _cols.size() else 0


func rows_of(puzzle: int) -> int:
	return _rows[puzzle] if puzzle >= 0 and puzzle < _rows.size() else 0


## The puzzle of room `room` (-1: none).
func puzzle_of(room: int) -> int:
	return _rooms.find(room)


func is_solved(puzzle: int) -> bool:
	return puzzle >= 0 and puzzle < solved.size() and solved[puzzle] != 0


## Puzzle `puzzle`'s cell `cell`'s middle (world pixels).
func cell_middle(puzzle: int, cell: int) -> Vector2:
	var cols: int = _cols[puzzle]
	return _boards[puzzle].position + (Vector2(cell % cols, cell / cols) + Vector2(0.5, 0.5)) * PuzzleLook.CELL


## The solid square of a beam piece in cell `cell` of puzzle `puzzle` (world pixels).
func piece_rect(puzzle: int, cell: int) -> Rect2:
	var half := Vector2(PuzzleLook.PIECE, PuzzleLook.PIECE) * 0.5
	return Rect2(cell_middle(puzzle, cell) - half, half * 2.0)


## A rune's slab in cell `cell` of puzzle `puzzle` (world pixels).
func rune_rect(puzzle: int, cell: int) -> Rect2:
	var half := Vector2(PuzzleLook.RUNE, PuzzleLook.RUNE) * 0.5
	return Rect2(cell_middle(puzzle, cell) - half, half * 2.0)


## Puzzle `puzzle`'s tablet, reset stone and altar (world pixels; NO_SPOT for none).
func tablet_of(puzzle: int) -> Vector2:
	return _spots[puzzle * 3]


func reset_of(puzzle: int) -> Vector2:
	return _spots[puzzle * 3 + 1]


func altar_of(puzzle: int) -> Vector2:
	return _spots[puzzle * 3 + 2]


## Puzzle `puzzle`'s cells of `row` (`pieces`, `ways`, `starts`, `goals`) as one board.
func board_row(puzzle: int, row: PackedByteArray) -> PackedByteArray:
	return row.slice(_firsts[puzzle], _firsts[puzzle] + _cols[puzzle] * _rows[puzzle])


## A rune grid's lights now, its start and its goal (bits).
func rune_bits(puzzle: int, row: PackedByteArray) -> int:
	var bits: int = 0
	for cell in _cols[puzzle] * _rows[puzzle]:
		if row[_firsts[puzzle] + cell] != 0:
			bits |= 1 << cell
	return bits


## True while some beam puzzle waits to be solved (Flow hears strikes only then).
func wants() -> bool:
	for puzzle in _types.size():
		if _types[puzzle] == PuzzleLook.BEAM and solved[puzzle] == 0:
			return true
	return false


## A spell struck at `at` within `radius` (world pixels): kept for the next step when it comes near a
## beam board waiting to be solved.
func queue_strike(at: Vector2, radius: float) -> void:
	for puzzle in _types.size():
		if _types[puzzle] == PuzzleLook.BEAM and solved[puzzle] == 0 and _near(_boards[puzzle], at, radius + STRIKE_REACH):
			strike_at.append(at)
			strike_radii.append(radius)
			return


## Every puzzle `delta` seconds on: the strikes queued turn mirrors, the seats' driven bodies `driven`
## (by seat) step on runes and reset stones. The rooms whose puzzle was solved in it, in order.
func step(delta: float, driven: Array[Node2D]) -> PackedInt32Array:
	var done := PackedInt32Array()
	for puzzle in _rooms.size():
		if solved[puzzle] != 0:
			continue
		var cause: int = PuzzleLook.CAUSE_NONE
		if _types[puzzle] == PuzzleLook.BEAM:
			cause = _step_beam(puzzle, delta)
		else:
			cause = _step_runes(puzzle, driven)
		if cause == PuzzleLook.CAUSE_NONE:
			continue
		if _is_complete(puzzle):
			solved[puzzle] = 1
			done.append(_rooms[puzzle])
		_tell(puzzle, cause)
	strike_at.resize(0)
	strike_radii.resize(0)
	return done


## A beam board's rests run down and the strikes turn its mirrors: the last mirror turned (CAUSE_NONE
## for none).
func _step_beam(puzzle: int, delta: float) -> int:
	var first: int = _firsts[puzzle]
	var count: int = _cols[puzzle] * _rows[puzzle]
	for cell in count:
		if rests[first + cell] > 0.0:
			rests[first + cell] = maxf(rests[first + cell] - delta, 0.0)
	var turned: int = PuzzleLook.CAUSE_NONE
	for strike in strike_at.size():
		# The nearest turning mirror the strike reaches; resting, the strike is spent on it (never on
		# the one beside it).
		var best: int = -1
		var best_far: float = INF
		for cell in count:
			if pieces[first + cell] != PuzzleLook.MIRROR:
				continue
			var rect: Rect2 = piece_rect(puzzle, cell)
			var far: float = strike_at[strike].clamp(rect.position, rect.end).distance_to(strike_at[strike])
			if far <= strike_radii[strike] + STRIKE_REACH and far < best_far:
				best = cell
				best_far = far
		if best >= 0 and rests[first + best] <= 0.0:
			ways[first + best] = 1 - ways[first + best]
			rests[first + best] = TURN_SECONDS
			turned = best
	return turned


## The seats' bodies on a rune grid: each coming onto a rune steps it, onto the reset stone resets the
## grid. What changed it last (CAUSE_NONE: nothing).
func _step_runes(puzzle: int, driven: Array[Node2D]) -> int:
	var cause: int = PuzzleLook.CAUSE_NONE
	var board: Rect2 = _boards[puzzle]
	var cols: int = _cols[puzzle]
	var reset: Vector2 = reset_of(puzzle)
	for seat in mini(SEATS, driven.size()):
		var on: int = 0
		var body: Node2D = driven[seat]
		var actor := body as Actor if body != null and is_instance_valid(body) else null
		if actor != null and not actor.is_down():
			var feet: Vector2 = Actor.local_place_of(actor)
			if reset != NO_SPOT and feet.distance_to(reset) <= RESET_REACH:
				on = -1
			elif board.has_point(feet):
				var cell: int = floori((feet.y - board.position.y) / PuzzleLook.CELL) * cols + floori((feet.x - board.position.x) / PuzzleLook.CELL)
				if rune_rect(puzzle, cell).has_point(feet):
					on = cell + 1
		var row: int = puzzle * SEATS + seat
		if on == standing[row]:
			continue
		standing[row] = on
		if on > 0:
			_flip(puzzle, on - 1)
			cause = on - 1
		elif on < 0:
			var first: int = _firsts[puzzle]
			for cell in cols * _rows[puzzle]:
				ways[first + cell] = starts[first + cell]
			cause = PuzzleLook.CAUSE_RESET
	return cause


## Rune `cell` of puzzle `puzzle` and its orthogonal neighbours flipped.
func _flip(puzzle: int, cell: int) -> void:
	var cols: int = _cols[puzzle]
	var rows: int = _rows[puzzle]
	var flips: int = RunePuzzle.flips_of(cols, rows, cell)
	for other in cols * rows:
		if (flips >> other) & 1 != 0:
			ways[_firsts[puzzle] + other] ^= 1


## True when puzzle `puzzle` stands solved: every target lit, the runes at the tablet's goal.
func _is_complete(puzzle: int) -> bool:
	if _types[puzzle] == PuzzleLook.BEAM:
		return BeamPuzzle.solves(_cols[puzzle], _rows[puzzle], board_row(puzzle, pieces), board_row(puzzle, ways))
	return rune_bits(puzzle, ways) == rune_bits(puzzle, goals)


static func _near(rect: Rect2, at: Vector2, reach: float) -> bool:
	return at.clamp(rect.position, rect.end).distance_to(at) <= reach


## Tell the view every puzzle as it stands.
func tell_all() -> void:
	for puzzle in _rooms.size():
		_tell(puzzle, PuzzleLook.CAUSE_NONE)


func _tell(puzzle: int, cause: int) -> void:
	if events == null:
		return
	var cols: int = _cols[puzzle]
	var count: int = cols * _rows[puzzle]
	var first: int = _firsts[puzzle]
	var looks := PackedByteArray()
	looks.resize(count)
	var lit: int = 0
	var goal := PackedByteArray()
	var path := PackedVector2Array()
	if _types[puzzle] == PuzzleLook.BEAM:
		var board: PackedByteArray = board_row(puzzle, pieces)
		lit = BeamPuzzle.trace(cols, _rows[puzzle], board, board_row(puzzle, ways), _points)
		var target: int = 0
		for cell in count:
			var look: int = board[cell]
			if (look == PuzzleLook.MIRROR or look == PuzzleLook.FIXED) and ways[first + cell] != 0:
				look |= PuzzleLook.LEANS_BACK
			if look == PuzzleLook.TARGET:
				if (lit >> target) & 1 != 0:
					look |= PuzzleLook.LIT
				target += 1
			looks[cell] = look
		for point: Vector2 in _points:
			path.append(_boards[puzzle].position + point * PuzzleLook.CELL)
	else:
		goal = board_row(puzzle, goals)
		for cell in count:
			looks[cell] = PuzzleLook.LIT if ways[first + cell] != 0 else 0
	events.puzzle_shown.emit(puzzle, _types[puzzle], _rooms[puzzle], _boards[puzzle], cols, looks, path, lit, goal, _spots.slice(puzzle * 3, puzzle * 3 + 3), solved[puzzle] != 0, cause)
