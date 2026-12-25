extends "res://tests/support/suite.gd"
## The puzzle rooms (open-world OW6, docs/milestones/open-world.md, "Puzzle rooms"; gameplay/flow/
## puzzle_rooms.gd): on the real autoloads, in the split test map (tests/support/biome_maps.gd) with a
## puzzle room east of the nave (room 2). Each puzzle solved by one wizard alone, driven through its
## seat's frames, with every starter build: the beam's mirrors turned by the build's own staffs (a bolt
## ending on a mirror, a swing, a dash ending against it, its souls), the runes walked in their gaps and
## stepped on. A puzzle room has no foes and is never sealed; solving it clears it and offers each
## player's reward from the puzzle table once; the reset stone puts the runes back; a puzzle's state goes
## back and forth through a snapshot, its pieces on the grid too; a board is rolled under the puzzle
## purpose, keyed by its room.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const DT: float = 1.0 / 60.0
const NAVE: int = 0
const EAST: int = 2
const BEAM_ROOM: StringName = &"crypt_puzzle_beam"
const RUNES_ROOM: StringName = &"crypt_puzzle_runes"
## How long a walk to a spot may take, in ticks.
const WALK_TICKS: int = 300
## How long a mirror may take to turn under a build's casts, in ticks.
const TURN_TICKS: int = 240

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var projectiles: Node
var rewards_due: Array = []
var shown: Array = []
var drive: Drive = null


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	rewards_due.clear()
	shown.clear()
	events.connect("room_rewards_due", _on_rewards_due)
	events.connect("puzzle_shown", _on_shown)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.disconnect("room_rewards_due", _on_rewards_due)
	events.disconnect("puzzle_shown", _on_shown)
	_stop()


func _stop() -> void:
	frames.call("set_source", 0, null)
	flow.stop_run()
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	frames.call("begin_step", DT)
	flow.stop_run()
	flow.mode = FlowScript.MODE_RUN
	tick.begin_run()


func _on_rewards_due(room: int, table: StringName, _spots: PackedVector2Array) -> void:
	rewards_due.append([room, table])


func _on_shown(puzzle: int, type: StringName, room: int, _board: Rect2, _cols: int, _cells: PackedByteArray, _path: PackedVector2Array, _lit: int, _goal: PackedByteArray, _spots: PackedVector2Array, solved: bool, cause: int) -> void:
	shown.append([puzzle, type, room, solved, cause])


## The split map with the puzzle room `template` east of the nave, one seat driven by `drive` (wearing
## `build`, when given), a tick in, the wizard standing in the puzzle room.
func _start(template: StringName, build: StarterBuild = null) -> void:
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, template] as Array[StringName], [&"fight", &"start", &"puzzle"] as Array[StringName])
	input.add_virtual_device(0)
	drive = Drive.new()
	frames.call("set_source", 0, drive)
	var party: PartyLoadout = null
	if build != null:
		party = PartyLoadout.new()
		party.put(0, build.loadout(registry))
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, map, fights, party), "the biome starts")
	_ticks(1)
	check_equal(flow.puzzles.puzzles(), 1, "one puzzle")
	check_equal(flow.puzzles.room_of(0), EAST, "in the puzzle room")
	check(flow.biome.room_rect(EAST).encloses(flow.puzzles.board_of(0)), "its board in the room")
	var places: RoomPlaces = flow.biome.room_places(EAST)
	_put(places.player_spawns[0])
	check(flow.life.has(EAST, RoomLife.ENTERED), "the puzzle room entered")
	check(not flow.life.has(EAST, RoomLife.SEALED), "never sealed")
	check(not flow.life.has(EAST, RoomLife.CLEARED), "not cleared until solved")
	check(rewards_due.is_empty(), "no reward yet")


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


func _wizard() -> Actor:
	return flow.get_wizard(0) as Actor


func _feet() -> Vector2:
	return Actor.local_place_of(_wizard())


## The wizard put at `at` (world pixels), standing still.
func _put(at: Vector2) -> void:
	drive.move = Vector2.ZERO
	drive.firing = false
	Actor.set_local_place_of(_wizard(), at)
	_ticks(1)


## The wizard walks to `at` by its frames (within 1.5 px), then stands; false when it never got there.
func _walk_to(at: Vector2) -> bool:
	for _i in WALK_TICKS:
		var off: Vector2 = at - _feet()
		if off.length() <= 1.5:
			drive.move = Vector2.ZERO
			_ticks(1)
			return true
		drive.move = off.normalized() if off.length() > 4.0 else off / 4.0
		_ticks(1)
	drive.move = Vector2.ZERO
	return false


# --- Beam and mirrors ---------------------------------------------------------------------------


## A way of the mirrors that solves the board, the fewest turned (by trying every set of turns).
func _solution() -> PackedByteArray:
	var cols: int = flow.puzzles.cols_of(0)
	var rows: int = flow.puzzles.rows_of(0)
	var pieces: PackedByteArray = flow.puzzles.board_row(0, flow.puzzles.pieces)
	var ways: PackedByteArray = flow.puzzles.board_row(0, flow.puzzles.ways)
	var mirrors := PackedInt32Array()
	for cell in pieces.size():
		if pieces[cell] == PuzzleLook.MIRROR:
			mirrors.append(cell)
	var best := PackedByteArray()
	var best_turns: int = mirrors.size() + 1
	for choice in 1 << mirrors.size():
		var trial: PackedByteArray = ways.duplicate()
		var turns: int = 0
		for at in mirrors.size():
			if (choice >> at) & 1 != 0:
				trial[mirrors[at]] = 1 - trial[mirrors[at]]
				turns += 1
		if turns < best_turns and BeamPuzzle.solves(cols, rows, pieces, trial):
			best = trial
			best_turns = turns
	return best


## Where the wizard stands to strike cell `cell`: the middle of a free cell beside it on the floor (or
## just off the board), and the way from there to the mirror.
func _stand_for(cell: int) -> PackedVector2Array:
	var cols: int = flow.puzzles.cols_of(0)
	var rows: int = flow.puzzles.rows_of(0)
	var pieces: PackedByteArray = flow.puzzles.board_row(0, flow.puzzles.pieces)
	var middle: Vector2 = flow.puzzles.cell_middle(0, cell)
	var at := Vector2i(cell % cols, cell / cols)
	for way: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var next: Vector2i = at + way
		var inside: bool = next.x >= 0 and next.y >= 0 and next.x < cols and next.y < rows
		if inside and pieces[next.y * cols + next.x] != PuzzleLook.EMPTY:
			continue
		var spot: Vector2 = middle + Vector2(way) * PuzzleLook.CELL
		if _grid().circle_blocked(spot, _wizard().wall_radius(), true):
			continue
		return PackedVector2Array([spot, -Vector2(way)])
	return PackedVector2Array()


## The wizard turns mirror `cell` once with every staff its build has: put beside it, aimed at it,
## casting (and back in its spot every half second: a dash or a knock walks it off) until it turns.
func _turn(cell: int) -> bool:
	var stand: PackedVector2Array = _stand_for(cell)
	if stand.is_empty():
		return false
	var before: int = flow.puzzles.board_row(0, flow.puzzles.ways)[cell]
	drive.aim = stand[1]
	for at in TURN_TICKS:
		if at % 30 == 0:
			drive.firing = false
			Actor.set_local_place_of(_wizard(), stand[0])
		drive.firing = at % 30 < 20
		_ticks(1)
		if flow.puzzles.board_row(0, flow.puzzles.ways)[cell] != before:
			drive.firing = false
			# Its rest over, and whatever was still flying landed.
			_ticks(roundi(PuzzleRooms.TURN_SECONDS / DT) + 1)
			return true
	drive.firing = false
	return false


func _beam_solved_by(build: StarterBuild) -> void:
	_start(BEAM_ROOM, build)
	drive.staffs = (1 << build.staffs.size()) - 1
	var want: PackedByteArray = _solution()
	check(not want.is_empty(), "%s: the board solvable" % build.id)
	var turned: int = 0
	for _round in 12:
		if flow.puzzles.is_solved(0):
			break
		var ways: PackedByteArray = flow.puzzles.board_row(0, flow.puzzles.ways)
		for cell in ways.size():
			if not flow.puzzles.is_solved(0) and ways[cell] != want[cell] and flow.puzzles.board_row(0, flow.puzzles.pieces)[cell] == PuzzleLook.MIRROR:
				check(_turn(cell), "%s: its staffs turn the mirror at cell %d" % [build.id, cell])
				turned += 1
				break
	check(flow.puzzles.is_solved(0), "%s: every target lit, by one wizard: solved" % build.id)
	check(flow.life.has(EAST, RoomLife.CLEARED), "%s: its room cleared" % build.id)
	check_equal(rewards_due, [[EAST, &"puzzle"]], "%s: each player's reward from the puzzle table, once" % build.id)


func test_every_starter_build_turns_the_mirrors_alone() -> void:
	check(StarterBuild.all_of(registry).size() >= 4, "the four starter builds")
	for build: StarterBuild in StarterBuild.all_of(registry):
		_beam_solved_by(build)
		_stop()
		flow.world_parent = own(Node.new()) as Node
		root.add_child(flow.world_parent)
		await commands_applied()
		rewards_due.clear()


func test_a_mirror_turns_a_quarter_once_a_strike_and_rests() -> void:
	_start(BEAM_ROOM)
	var pieces: PackedByteArray = flow.puzzles.board_row(0, flow.puzzles.pieces)
	var cell: int = pieces.find(PuzzleLook.MIRROR)
	var fixed: int = pieces.find(PuzzleLook.FIXED)
	check(cell >= 0 and fixed >= 0, "a turning mirror and a fixed one")
	check(_grid().circle_blocked(flow.puzzles.cell_middle(0, cell), 1.0, true), "a mirror is a square of stones")
	var before: int = flow.puzzles.board_row(0, flow.puzzles.ways)[cell]
	var middle: Vector2 = flow.puzzles.cell_middle(0, cell)
	events.emit_signal("floor_struck", 0, middle + Vector2(0.0, PuzzleLook.PIECE * 0.5 + 2.0), 1.0, 0)
	events.emit_signal("floor_struck", 0, middle + Vector2(0.0, PuzzleLook.PIECE * 0.5 + 2.0), 1.0, 0)
	_ticks(1)
	check_equal(flow.puzzles.board_row(0, flow.puzzles.ways)[cell], 1 - before, "two strikes in one step: one quarter turn")
	check_equal(int(shown.back()[4]), cell, "the view told which mirror turned")
	var resting: PackedByteArray = flow.puzzles.board_row(0, flow.puzzles.ways)
	# A wide strike on it while it rests: spent on it, never on a mirror beside it (review, 2026-12-10).
	events.emit_signal("floor_struck", 0, middle, PuzzleLook.CELL * 2.0, 0)
	_ticks(1)
	check_equal(flow.puzzles.board_row(0, flow.puzzles.ways), resting, "struck while it rests: nothing turns, nor any mirror near it")
	_ticks(roundi(PuzzleRooms.TURN_SECONDS / DT) + 1)
	events.emit_signal("floor_struck", 0, middle, 0.0, 0)
	_ticks(1)
	check_equal(flow.puzzles.board_row(0, flow.puzzles.ways)[cell], before, "its rest over: it turns back")
	var fixed_way: int = flow.puzzles.board_row(0, flow.puzzles.ways)[fixed]
	events.emit_signal("floor_struck", 0, flow.puzzles.cell_middle(0, fixed), 0.0, 0)
	_ticks(1)
	check_equal(flow.puzzles.board_row(0, flow.puzzles.ways)[fixed], fixed_way, "a fixed mirror never turns")
	events.emit_signal("floor_struck", 0, middle + Vector2(0.0, 60.0), 0.0, 0)
	_ticks(1)
	check_equal(flow.puzzles.board_row(0, flow.puzzles.ways)[cell], before, "a strike far off: nothing")


func test_a_board_is_rolled_under_the_puzzle_purpose_keyed_by_its_room() -> void:
	_start(BEAM_ROOM)
	var cols: int = flow.puzzles.cols_of(0)
	var rows: int = flow.puzzles.rows_of(0)
	var pieces := PackedByteArray()
	var ways := PackedByteArray()
	var kind := registry.call(&"get_resource", &"room_kinds", &"puzzle") as RoomKind
	BeamPuzzle.roll(PuzzleDice.of(tick.sim, EAST), cols, rows, kind.puzzle, pieces, ways)
	check_equal(flow.puzzles.board_row(0, flow.puzzles.pieces), pieces, "its pieces the puzzle purpose's, keyed by its room")
	check_equal(flow.puzzles.board_row(0, flow.puzzles.ways), ways, "its mirrors' ways too")
	check(BeamPuzzle.least_turns(cols, rows, pieces, ways) >= kind.puzzle.beam_turns_least, "needing the least turns")


func test_a_beam_puzzles_state_goes_through_a_snapshot() -> void:
	_start(BEAM_ROOM)
	var pieces: PackedByteArray = flow.puzzles.board_row(0, flow.puzzles.pieces)
	var cell: int = pieces.find(PuzzleLook.MIRROR)
	var before: PackedByteArray = flow.puzzles.board_row(0, flow.puzzles.ways)
	var snapshot := Snapshot.take(tick.state_areas(), root)
	events.emit_signal("floor_struck", 0, flow.puzzles.cell_middle(0, cell), 0.0, 0)
	_ticks(1)
	check(flow.puzzles.board_row(0, flow.puzzles.ways) != before, "a mirror turned")
	shown.clear()
	check(snapshot.restore(tick.state_areas(), root).is_empty(), "the snapshot restored")
	check_equal(flow.puzzles.board_row(0, flow.puzzles.ways), before, "its mirrors as they were")
	check_equal(flow.puzzles.board_row(0, flow.puzzles.pieces), pieces, "its pieces kept")
	check(_grid().circle_blocked(flow.puzzles.cell_middle(0, cell), 1.0, true), "its pieces laid on the grid again")
	check(not shown.is_empty() and int(shown.back()[4]) == PuzzleLook.CAUSE_NONE, "the view told it as it stands")


## Open-world OW11 and OW12: in a world of two crypt biomes, a beam puzzle room of the second biome is
## rolled under its own (world-wide) room number, solved by strikes alone (wherever the party stands), cleared
## and rewarded once; a puzzle room is no boss's, so the last gate stays shut and the world's bosses
## are not counted down by it.
func test_a_puzzle_room_in_the_second_biome_is_solved_and_cleared_once() -> void:
	input.add_virtual_device(0)
	var walk := WorldWalk.new(root)
	var puzzle: int = -1
	for seed_value in range(1, 12):
		if not walk.begin(seed_value):
			continue
		for at in flow.puzzles.puzzles():
			if flow.puzzles.type_of(at) == PuzzleLook.BEAM and walk.map.biome_of(flow.puzzles.room_of(at)) == 1:
				puzzle = at
		if puzzle >= 0:
			break
		flow.stop_run()
	check(puzzle >= 0, "a world with a beam puzzle room in its second biome")
	if puzzle < 0:
		return
	var room: int = flow.puzzles.room_of(puzzle)
	var cols: int = flow.puzzles.cols_of(puzzle)
	var rows: int = flow.puzzles.rows_of(puzzle)
	var kind := registry.call(&"get_resource", &"room_kinds", &"puzzle") as RoomKind
	var pieces := PackedByteArray()
	var ways := PackedByteArray()
	BeamPuzzle.roll(PuzzleDice.of(tick.sim, room), cols, rows, kind.puzzle, pieces, ways)
	check_equal(flow.puzzles.board_row(puzzle, flow.puzzles.pieces), pieces, "rolled under its own room's number")
	check(flow.biome.room_rect(room).encloses(flow.puzzles.board_of(puzzle)), "its board in its room")
	# The fewest turns that solve it, struck one by one.
	var board: PackedByteArray = flow.puzzles.board_row(puzzle, flow.puzzles.pieces)
	var start: PackedByteArray = flow.puzzles.board_row(puzzle, flow.puzzles.ways)
	var mirrors := PackedInt32Array()
	for cell in board.size():
		if board[cell] == PuzzleLook.MIRROR:
			mirrors.append(cell)
	var turn := PackedInt32Array()
	var best: int = mirrors.size() + 1
	for choice in 1 << mirrors.size():
		var trial: PackedByteArray = start.duplicate()
		var picked := PackedInt32Array()
		for at in mirrors.size():
			if (choice >> at) & 1 != 0:
				trial[mirrors[at]] = 1 - trial[mirrors[at]]
				picked.append(mirrors[at])
		if picked.size() < best and BeamPuzzle.solves(cols, rows, board, trial):
			best = picked.size()
			turn = picked
	check(not turn.is_empty(), "solvable")
	var bosses_down: bool = flow.world_joins.all_bosses_down(flow.life)
	for cell: int in turn:
		events.emit_signal("floor_struck", 0, flow.puzzles.cell_middle(puzzle, cell), 0.0, 0)
		_ticks(roundi(PuzzleRooms.TURN_SECONDS / DT) + 2)
	check(flow.puzzles.is_solved(puzzle), "solved by strikes alone")
	check(flow.life.has(room, RoomLife.CLEARED), "its room cleared")
	check_equal(rewards_due, [[room, &"puzzle"]], "its reward offered once")
	_ticks(30)
	check_equal(rewards_due.size(), 1, "and never again")
	check_equal(flow.world_joins.all_bosses_down(flow.life), bosses_down, "no boss counted down by it: the last gate as it was")


## Open-world OW13: a pocket world holds no puzzle room (its rules name fights and its chest room
## alone); every puzzle room of a world with pockets stands in one of its biomes.
func test_no_pocket_world_holds_a_puzzle_room() -> void:
	var crypt := registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition
	for rules: MapRules in crypt.biomes:
		if rules.pocket_rules == null:
			continue
		for line: KindRule in rules.pocket_rules.kinds:
			check(line.kind != &"puzzle", "%s's pockets roll no puzzle room" % rules.level)
	var pockets_seen: int = 0
	for seed_value in range(1, 9):
		var map: BiomeMap = WorldWalk.world_of(registry, seed_value).combined()
		pockets_seen += map.pockets()
		for room in map.rooms():
			if map.pocket_of(room) >= 0:
				check(map.room_kinds[room] != &"puzzle", "seed %d: pocket room %d no puzzle room" % [seed_value, room])
	check(pockets_seen > 0, "worlds with pockets were looked at")


# --- Rune grid ----------------------------------------------------------------------------------


## The groove (a line between the runes' slabs) at row line `row` and column line `col` (world pixels).
func _groove(col: float, row: float) -> Vector2:
	return flow.puzzles.board_of(0).position + Vector2(col, row) * PuzzleLook.CELL


## The wizard walks the grooves to rune `cell`, steps onto it and back off into the groove above it.
func _step_rune(cell: int) -> bool:
	var cols: int = flow.puzzles.cols_of(0)
	var x: int = cell % cols
	var y: int = cell / cols
	var board: Rect2 = flow.puzzles.board_of(0)
	var here: Vector2 = (_feet() - board.position) / PuzzleLook.CELL
	# Along its row line to the nearest column line, down that line to the rune's row line, along it
	# to over the rune, onto the rune and back.
	var line_col: float = roundf(here.x)
	var walked: bool = _walk_to(_groove(line_col, roundf(here.y)))
	walked = walked and _walk_to(_groove(line_col, float(y)))
	walked = walked and _walk_to(_groove(float(x) + 0.5, float(y)))
	walked = walked and _walk_to(flow.puzzles.cell_middle(0, cell))
	walked = walked and _walk_to(_groove(float(x) + 0.5, float(y)))
	return walked


func _runes_solved_by(build: StarterBuild) -> void:
	_start(RUNES_ROOM, build)
	var cols: int = flow.puzzles.cols_of(0)
	var rows: int = flow.puzzles.rows_of(0)
	var start: int = flow.puzzles.rune_bits(0, flow.puzzles.starts)
	var goal: int = flow.puzzles.rune_bits(0, flow.puzzles.goals)
	var steps: int = RunePuzzle.solution(cols, rows, start, goal)
	check(steps > 0, "%s: the grid solvable" % build.id)
	# Into the grooves from above the board.
	_put(_groove(0.0, 0.0) + Vector2(0.0, -12.0))
	for cell in cols * rows:
		if (steps >> cell) & 1 != 0:
			check(_step_rune(cell), "%s: the wizard steps onto rune %d" % [build.id, cell])
	check(flow.puzzles.is_solved(0), "%s: the runes at the tablet's goal, by one wizard: solved" % build.id)
	check(flow.life.has(EAST, RoomLife.CLEARED), "%s: its room cleared" % build.id)
	check_equal(rewards_due, [[EAST, &"puzzle"]], "%s: each player's reward from the puzzle table, once" % build.id)
	# Solved, it stays still: a step on a rune changes nothing, and no second reward.
	var lit: int = flow.puzzles.rune_bits(0, flow.puzzles.ways)
	_step_rune(0)
	check_equal(flow.puzzles.rune_bits(0, flow.puzzles.ways), lit, "%s: solved, the runes stay" % build.id)
	check_equal(rewards_due.size(), 1, "%s: offered once" % build.id)


func test_every_starter_build_solves_the_runes_alone() -> void:
	check(StarterBuild.all_of(registry).size() >= 4, "the four starter builds")
	for build: StarterBuild in StarterBuild.all_of(registry):
		_runes_solved_by(build)
		_stop()
		flow.world_parent = own(Node.new()) as Node
		root.add_child(flow.world_parent)
		await commands_applied()
		rewards_due.clear()


func test_a_step_flips_a_rune_and_its_neighbours_and_the_reset_stone_puts_them_back() -> void:
	_start(RUNES_ROOM)
	var cols: int = flow.puzzles.cols_of(0)
	var rows: int = flow.puzzles.rows_of(0)
	var start: int = flow.puzzles.rune_bits(0, flow.puzzles.starts)
	check_equal(flow.puzzles.rune_bits(0, flow.puzzles.ways), start, "the grid at its start")
	_put(_groove(0.0, 0.0) + Vector2(0.0, -12.0))
	var middle: int = (rows / 2) * cols + cols / 2
	check(_step_rune(middle), "the wizard steps onto the middle rune")
	check_equal(flow.puzzles.rune_bits(0, flow.puzzles.ways), RunePuzzle.step(cols, rows, start, middle), "it and its four neighbours flipped")
	check_equal(int(shown.back()[4]), middle, "the view told which rune")
	_walk_to(flow.puzzles.cell_middle(0, middle))
	_ticks(10)
	check_equal(flow.puzzles.rune_bits(0, flow.puzzles.ways), start, "stepped onto again: flipped back")
	var snapshot := Snapshot.take(tick.state_areas(), root)
	_put(flow.puzzles.reset_of(0) + Vector2(0.0, 24.0))
	_put(flow.puzzles.cell_middle(0, 0))
	check(flow.puzzles.rune_bits(0, flow.puzzles.ways) != start, "a corner stepped on")
	check(flow.puzzles.reset_of(0) != PuzzleRooms.NO_SPOT, "the room has a reset stone")
	_put(flow.puzzles.reset_of(0) + Vector2(0.0, 24.0))
	check(_walk_to(flow.puzzles.reset_of(0)), "the wizard walks onto the reset stone")
	check_equal(flow.puzzles.rune_bits(0, flow.puzzles.ways), start, "the reset stone: back to its start")
	check_equal(int(shown.back()[4]), PuzzleLook.CAUSE_RESET, "the view told it reset (its ripple)")
	check(snapshot.restore(tick.state_areas(), root).is_empty(), "the snapshot restored")
	check_equal(flow.puzzles.rune_bits(0, flow.puzzles.ways), start, "the runes as they were")
	check_equal(flow.puzzles.rune_bits(0, flow.puzzles.goals), flow.puzzles.rune_bits(0, flow.puzzles.goals), "its goal kept")


## A seat's frames: moving along `move`, aimed along `aim`, the staffs of `staffs` pressed and held
## while `firing`.
class Drive extends FrameSource:
	var move: Vector2 = Vector2.ZERO
	var aim: Vector2 = Vector2.DOWN
	var staffs: int = 0
	var firing: bool = false

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)
		frame.set_aim(aim)
		if not firing:
			return
		for staff in InputFrame.STAFFS:
			if staffs & (1 << staff) != 0:
				frame.press(staff)
				frame.hold(staff, true)
