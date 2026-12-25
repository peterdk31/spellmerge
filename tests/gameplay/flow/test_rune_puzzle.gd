extends "res://tests/support/suite.gd"
## The rune grid's rules and solver (open-world OW6, gameplay/flow/rune_puzzle.gd): a step flips a rune
## and its orthogonal neighbours; the solver's fewest steps against every set of steps on a small grid;
## over many seeds every rolled grid solvable, needing at least the rules' least steps, not solved at
## its start, rolled under the puzzle purpose keyed by its room; the hand-made grid's numbers.

const SIDE: int = 5
const SEEDS: int = 200


func _rules() -> PuzzleRules:
	return (load("res://content/room_kinds/puzzle.tres") as RoomKind).puzzle


func test_a_step_flips_the_rune_and_its_orthogonal_neighbours() -> void:
	check_equal(RunePuzzle.step(SIDE, SIDE, 0, 0), 1 | 2 | (1 << SIDE), "a corner: itself, east and south")
	var middle: int = 2 * SIDE + 2
	check_equal(RunePuzzle.step(SIDE, SIDE, 0, middle), (1 << middle) | (1 << (middle - 1)) | (1 << (middle + 1)) | (1 << (middle - SIDE)) | (1 << (middle + SIDE)), "the middle: a cross")
	check_equal(RunePuzzle.step(SIDE, SIDE, RunePuzzle.step(SIDE, SIDE, 77, middle), middle), 77, "a step twice is none")
	check_equal(RunePuzzle.flips_of(SIDE, SIDE, SIDE - 1) & 1, 0, "the east edge never wraps west")


## The fewest steps of every set of steps (a 3 by 3 grid: 512 sets).
func test_the_solvers_count_is_the_fewest_steps_of_every_set() -> void:
	for goal in 1 << 9:
		var best: int = RunePuzzle.UNSOLVABLE
		for steps in 1 << 9:
			var state: int = 0
			var count: int = 0
			for cell in 9:
				if (steps >> cell) & 1 != 0:
					state = RunePuzzle.step(3, 3, state, cell)
					count += 1
			if state == goal and (best == RunePuzzle.UNSOLVABLE or count < best):
				best = count
		check_equal(RunePuzzle.least_steps(3, 3, 0, goal), best, "goal %d" % goal)
	# A 4 by 4 grid has goals no steps reach.
	var unreachable: int = 0
	for goal: int in [1, 3, 5, 9]:
		if RunePuzzle.least_steps(4, 4, 0, goal) == RunePuzzle.UNSOLVABLE:
			unreachable += 1
	check(unreachable > 0, "a goal no steps reach is said to be unsolvable")


func test_every_rolled_grid_is_solvable_needs_the_least_steps_and_is_not_solved_at_start() -> void:
	var rules: PuzzleRules = _rules()
	for seed in SEEDS:
		var grid: PackedInt64Array = RunePuzzle.roll(PuzzleDice.of(Sim.seeded(seed), seed % 5), SIDE, SIDE, rules)
		var least: int = RunePuzzle.least_steps(SIDE, SIDE, grid[0], grid[1])
		check(least >= rules.rune_moves_least, "seed %d: solvable in %d steps, at least %d" % [seed, least, rules.rune_moves_least])
		check(grid[0] != grid[1], "seed %d: not solved at its start" % seed)


func test_a_grid_is_rolled_under_the_puzzle_purpose_keyed_by_its_room() -> void:
	var rules: PuzzleRules = _rules()
	var dice := PuzzleDice.of(Sim.seeded(9), 3)
	var a: PackedInt64Array = RunePuzzle.roll(dice, SIDE, SIDE, rules)
	check(dice.count > 0, "its rolls counted")
	check_equal(RunePuzzle.roll(PuzzleDice.of(Sim.seeded(9), 3), SIDE, SIDE, rules), a, "the same seed and room: the same grid")
	check(RunePuzzle.roll(PuzzleDice.of(Sim.seeded(9), 4), SIDE, SIDE, rules) != a, "another room: another grid")


func test_the_hand_made_grid_needs_six_steps() -> void:
	var grid: PackedInt64Array = RunePuzzle.hand_made(SIDE, SIDE)
	check_equal(grid[0], 0, "all dark at its start")
	check_equal(RunePuzzle.least_steps(SIDE, SIDE, grid[0], grid[1]), 6, "six steps")
	var none := PuzzleRules.new()
	none.tries = 1
	none.rune_moves_least = 32
	none.rune_steps_most = 32
	check_equal(RunePuzzle.roll(PuzzleDice.of(Sim.seeded(1), 1), SIDE, SIDE, none), grid, "no roll kept: the hand-made grid")
