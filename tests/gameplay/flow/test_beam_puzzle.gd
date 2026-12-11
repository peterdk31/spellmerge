extends "res://tests/support/suite.gd"
## The beam and mirrors puzzle's rules and solver (open-world OW6, gameplay/flow/beam_puzzle.gd): the
## beam followed over a board; the solver's fewest turns against every way of the mirrors; over many
## seeds every rolled board solvable, needing at least the rules' least turns, not solved at its start,
## rolled under the puzzle purpose keyed by its room (the same for a seed, another for another room);
## the hand-made board's numbers.

const COLS: int = 8
const ROWS: int = 6
## Seeds rolled over (each a room's board).
const SEEDS: int = 160


func _rules() -> PuzzleRules:
	var kind := load("res://content/room_kinds/puzzle.tres") as RoomKind
	return kind.puzzle


## A board from rows as `BeamPuzzle.HAND_MADE` writes them.
func _board(lines: PackedStringArray, pieces: PackedByteArray, ways: PackedByteArray) -> int:
	var saved: PackedStringArray = BeamPuzzle.HAND_MADE
	var cols: int = lines[0].length()
	pieces.resize(cols * lines.size())
	ways.resize(cols * lines.size())
	pieces.fill(0)
	ways.fill(0)
	for y in lines.size():
		for x in cols:
			var cell: int = y * cols + x
			match lines[y][x]:
				"C":
					pieces[cell] = PuzzleLook.CRYSTAL
				"#":
					pieces[cell] = PuzzleLook.PILLAR
				"T":
					pieces[cell] = PuzzleLook.TARGET
				"/", "\\":
					pieces[cell] = PuzzleLook.MIRROR
					ways[cell] = 1 if lines[y][x] == "\\" else 0
				"f", "b":
					pieces[cell] = PuzzleLook.FIXED
					ways[cell] = 1 if lines[y][x] == "b" else 0
	check(saved == BeamPuzzle.HAND_MADE, "the hand-made board untouched")
	return cols


func test_the_beam_turns_on_mirrors_lights_targets_and_stops_on_pillars() -> void:
	var pieces := PackedByteArray()
	var ways := PackedByteArray()
	var cols: int = _board(PackedStringArray([
		"C.T\\",
		"..#T",
		"...b",
	]), pieces, ways)
	var points := PackedVector2Array()
	var lit: int = BeamPuzzle.trace(cols, 3, pieces, ways, points)
	# East over the first target, south at the `\`, over the second target, east again at the fixed `\`.
	check_equal(lit, 3, "both targets lit")
	check(BeamPuzzle.solves(cols, 3, pieces, ways), "solved")
	check_equal(points[0], Vector2(0.5, 0.5), "from the crystal's middle")
	check_equal(points[1], Vector2(3.5, 0.5), "turned at the mirror")
	check_equal(points[2], Vector2(3.5, 2.5), "turned at the fixed mirror")
	check_equal(points[3], Vector2(4.0, 2.5), "out at the board's east edge")
	ways[3] = 0
	lit = BeamPuzzle.trace(cols, 3, pieces, ways, points)
	check_equal(lit, 1, "the mirror turned to `/`: the beam goes north off the board, one target lit")
	check_equal(points[-1], Vector2(3.5, 0.0), "out at the north edge")
	check_equal(BeamPuzzle.least_turns(cols, 3, pieces, ways), 1, "one turn back solves it")
	ways[3] = 1
	pieces[1] = PuzzleLook.PILLAR
	lit = BeamPuzzle.trace(cols, 3, pieces, ways, points)
	check_equal(lit, 0, "a pillar before the first target: nothing lit")
	check(points[-1].distance_to(Vector2(1.5 - PuzzleLook.PIECE / PuzzleLook.CELL * 0.5, 0.5)) < 0.001, "the beam ends at the pillar's face")
	check_equal(BeamPuzzle.least_turns(cols, 3, pieces, ways), BeamPuzzle.UNSOLVABLE, "and nothing solves it")


## The solver against every way of the mirrors (each a set of turns): the fewest turned of those that
## solve.
func _brute_least(pieces: PackedByteArray, ways: PackedByteArray) -> int:
	var mirrors := PackedInt32Array()
	for cell in pieces.size():
		if pieces[cell] == PuzzleLook.MIRROR:
			mirrors.append(cell)
	var best: int = BeamPuzzle.UNSOLVABLE
	var trial: PackedByteArray = ways.duplicate()
	for choice in 1 << mirrors.size():
		var turns: int = 0
		for at in mirrors.size():
			var turned: bool = (choice >> at) & 1 != 0
			trial[mirrors[at]] = (1 - ways[mirrors[at]]) if turned else ways[mirrors[at]]
			turns += 1 if turned else 0
		if BeamPuzzle.solves(COLS, ROWS, pieces, trial) and (best == BeamPuzzle.UNSOLVABLE or turns < best):
			best = turns
	return best


func test_the_solvers_count_is_the_fewest_turns_of_every_way() -> void:
	var rules: PuzzleRules = _rules()
	for room in 24:
		var pieces := PackedByteArray()
		var ways := PackedByteArray()
		BeamPuzzle.roll(PuzzleDice.of(Sim.seeded(room + 3), room), COLS, ROWS, rules, pieces, ways)
		check_equal(BeamPuzzle.least_turns(COLS, ROWS, pieces, ways), _brute_least(pieces, ways), "board %d: the solver's count is the brute force's" % room)


func test_every_rolled_board_is_solvable_needs_the_least_turns_and_is_not_solved_at_start() -> void:
	var rules: PuzzleRules = _rules()
	var fell_back: int = 0
	for seed in SEEDS:
		var pieces := PackedByteArray()
		var ways := PackedByteArray()
		var rolled: bool = BeamPuzzle.roll(PuzzleDice.of(Sim.seeded(seed), seed % 7), COLS, ROWS, rules, pieces, ways)
		fell_back += 0 if rolled else 1
		var least: int = BeamPuzzle.least_turns(COLS, ROWS, pieces, ways)
		check(least >= rules.beam_turns_least, "seed %d: solvable in %d turns, at least %d" % [seed, least, rules.beam_turns_least])
		check(not BeamPuzzle.solves(COLS, ROWS, pieces, ways), "seed %d: not solved at its start" % seed)
		check(BeamPuzzle.mirrors_reached(COLS, ROWS, pieces), "seed %d: every turning mirror has a free side to be struck from" % seed)
		check_equal(pieces.count(PuzzleLook.TARGET), rules.beam_targets if rolled else 3, "seed %d: its targets" % seed)
		check_equal(pieces.count(PuzzleLook.CRYSTAL), 1, "seed %d: one crystal" % seed)
		check(pieces.count(PuzzleLook.MIRROR) <= rules.beam_bends_most - rules.beam_fixed + rules.beam_decoys, "seed %d: its turning mirrors" % seed)
		if rolled:
			check_equal(pieces.count(PuzzleLook.FIXED), rules.beam_fixed, "seed %d: its fixed mirrors" % seed)
			check_equal(pieces.count(PuzzleLook.PILLAR), rules.beam_pillars, "seed %d: its pillars" % seed)
	check(fell_back * 20 < SEEDS, "the hand-made board seldom (%d of %d)" % [fell_back, SEEDS])


func test_a_board_is_rolled_under_the_puzzle_purpose_keyed_by_its_room() -> void:
	var rules: PuzzleRules = _rules()
	var a := PackedByteArray()
	var a_ways := PackedByteArray()
	var b := PackedByteArray()
	var b_ways := PackedByteArray()
	var dice := PuzzleDice.of(Sim.seeded(11), 4)
	BeamPuzzle.roll(dice, COLS, ROWS, rules, a, a_ways)
	check(dice.count > 0, "its rolls counted")
	BeamPuzzle.roll(PuzzleDice.of(Sim.seeded(11), 4), COLS, ROWS, rules, b, b_ways)
	check(a == b and a_ways == b_ways, "the same seed and room: the same board")
	var c := PackedByteArray()
	var c_ways := PackedByteArray()
	BeamPuzzle.roll(PuzzleDice.of(Sim.seeded(11), 5), COLS, ROWS, rules, c, c_ways)
	check(a != c or a_ways != c_ways, "another room: another board")
	var game: Sim = Sim.seeded(11)
	var bits: int = game.bits(PuzzleDice.PURPOSE, 4, 0)
	check_equal(Sim.seeded(11).bits(PuzzleDice.PURPOSE, 4, 0), bits, "the puzzle purpose's roll is the run's chance")


func test_the_hand_made_board_needs_five_turns() -> void:
	var pieces := PackedByteArray()
	var ways := PackedByteArray()
	BeamPuzzle.hand_made(COLS, ROWS, pieces, ways)
	check_equal(BeamPuzzle.least_turns(COLS, ROWS, pieces, ways), 5, "five turns")
	check(not BeamPuzzle.solves(COLS, ROWS, pieces, ways), "not solved at its start")
	check(BeamPuzzle.mirrors_reached(COLS, ROWS, pieces), "every turning mirror has a free side")
	check_equal(BeamPuzzle.LEAST_COLS * BeamPuzzle.LEAST_ROWS, COLS * ROWS, "the smallest board's size")
	var none := PuzzleRules.new()
	none.tries = 1
	none.beam_turns_least = 32
	check(not BeamPuzzle.roll(PuzzleDice.of(Sim.seeded(2), 1), COLS, ROWS, none, pieces, ways), "no roll kept: the hand-made board")
	check_equal(BeamPuzzle.least_turns(COLS, ROWS, pieces, ways), 5, "laid instead")


## A turning mirror shut in on all four sides (pieces, no edge) is no roll kept: a dash or a swing could
## not reach it (found 2026-12-11: a stormcaller could not turn one).
func test_a_mirror_shut_in_on_every_side_is_not_reached() -> void:
	var pieces := PackedByteArray()
	pieces.resize(9)
	pieces.fill(PuzzleLook.EMPTY)
	pieces[4] = PuzzleLook.MIRROR
	check(BeamPuzzle.mirrors_reached(3, 3, pieces), "a mirror with free sides")
	for side: int in [1, 3, 5, 7]:
		pieces[side] = PuzzleLook.PILLAR
	check(not BeamPuzzle.mirrors_reached(3, 3, pieces), "shut in on all four sides: not reached")
	pieces[1] = PuzzleLook.EMPTY
	check(BeamPuzzle.mirrors_reached(3, 3, pieces), "one side free: reached")
	pieces[1] = PuzzleLook.PILLAR
	pieces.resize(6)
	check(BeamPuzzle.mirrors_reached(3, 2, PackedByteArray([0, 2, 0, 2, 4, 2])), "beside the board's edge: reached from the floor off it")
