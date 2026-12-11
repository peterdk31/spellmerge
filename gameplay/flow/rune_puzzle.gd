class_name RunePuzzle
extends RefCounted
## The rune grid's rules (open-world OW6, docs/milestones/open-world.md, "Puzzle rooms"; the owner,
## 2026-12-10): pure, no state of its own. A grid of `cols` by `rows` floor runes, each lit or dark, as
## bits (cell `y * cols + x` the bit of that number). Stepping onto a rune flips it and its orthogonal
## neighbours (`step`). The goal is a pattern carved on a wall tablet: the state to reach, never the
## steps to it. A reset stone puts the grid back to its start.
##
## **Rolled** (`roll`): its start a few runes lit (`START_SHARE` each), its goal the start with
## `PuzzleRules.rune_steps_least` to `rune_steps_most` different runes stepped on. **Its solver**
## (`least_steps`) works the steps out over the field of two (a step twice is none, so a solution is a
## set of runes): the grid's equations reduced, every solution tried (one a free rune: four on a 5 by 5
## grid), the smallest kept. A roll is kept only when that is at least `rune_moves_least`. After
## `PuzzleRules.tries` rolls, the hand-made grid (`HAND_MADE_STEPS` from all dark).

## The share of runes lit at a rolled start.
const START_SHARE: float = 0.28
## The smallest grid a puzzle room's zone may hold, the hand-made grid's.
const LEAST_SIDE: int = 5
## The largest grid (its bits in one whole number, and its solver's free runes few).
const MOST_CELLS: int = 30
## The hand-made grid's goal: these runes (x, y) stepped from all dark. Its fewest steps: 6
## (`tests/gameplay/flow/test_rune_puzzle.gd`).
const HAND_MADE_STEPS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(2, 1), Vector2i(4, 1), Vector2i(1, 3), Vector2i(3, 3), Vector2i(2, 4)]
## The most runes free of the grid's equations the solver tries every choice of (a 5 by 5 grid has two,
## a 4 by 4 four).
const MOST_FREE: int = 12
## No set of steps reaches the goal (`least_steps`, `solution`).
const UNSOLVABLE: int = -1


## The runes rune `cell` flips when stepped on: itself and its orthogonal neighbours, as bits.
static func flips_of(cols: int, rows: int, cell: int) -> int:
	var x: int = cell % cols
	var y: int = cell / cols
	var bits: int = 1 << cell
	if x > 0:
		bits |= 1 << (cell - 1)
	if x < cols - 1:
		bits |= 1 << (cell + 1)
	if y > 0:
		bits |= 1 << (cell - cols)
	if y < rows - 1:
		bits |= 1 << (cell + cols)
	return bits


## `state` with rune `cell` stepped on.
static func step(cols: int, rows: int, state: int, cell: int) -> int:
	return state ^ flips_of(cols, rows, cell)


## Roll a grid of `cols` by `rows` by `rules` with `dice`: [start, goal] (bits). The hand-made grid
## after `rules.tries` rolls (all dark, `HAND_MADE_STEPS` stepped).
static func roll(dice: PuzzleDice, cols: int, rows: int, rules: PuzzleRules) -> PackedInt64Array:
	var cells: int = cols * rows
	if rules != null and cells <= MOST_CELLS and cells >= rules.rune_steps_most:
		for _try in rules.tries:
			var start: int = 0
			for cell in cells:
				if dice.by(START_SHARE):
					start |= 1 << cell
			var order := PackedInt32Array()
			for cell in cells:
				order.append(cell)
			dice.shuffle(order)
			var steps: int = rules.rune_steps_least + dice.below(rules.rune_steps_most - rules.rune_steps_least + 1)
			var goal: int = start
			for at in steps:
				goal = step(cols, rows, goal, order[at])
			if goal != start and least_steps(cols, rows, start, goal) >= rules.rune_moves_least:
				return PackedInt64Array([start, goal])
	return hand_made(cols, rows)


## The hand-made grid: [start, goal].
static func hand_made(cols: int, rows: int) -> PackedInt64Array:
	var goal: int = 0
	for at: Vector2i in HAND_MADE_STEPS:
		if at.x < cols and at.y < rows:
			goal = step(cols, rows, goal, at.y * cols + at.x)
	return PackedInt64Array([0, goal])


## The fewest steps that turn `start` into `goal` (0: it is the goal), UNSOLVABLE when none do.
static func least_steps(cols: int, rows: int, start: int, goal: int) -> int:
	var steps: int = solution(cols, rows, start, goal)
	return _bits(steps) if steps >= 0 else UNSOLVABLE


## The runes to step on (as bits; their order does not matter) that turn `start` into `goal`, the
## fewest of every solution; UNSOLVABLE when none do.
static func solution(cols: int, rows: int, start: int, goal: int) -> int:
	var cells: int = cols * rows
	if cells > MOST_CELLS:
		return UNSOLVABLE
	var want: int = start ^ goal
	# Each rune's equation: the runes stepped that flip it, as bits, its wanted flip in bit `cells`.
	var rows_of := PackedInt64Array()
	for cell in cells:
		rows_of.append(flips_of(cols, rows, cell) | (((want >> cell) & 1) << cells))
	var pivots := PackedInt32Array()
	var pivot_rows := PackedInt32Array()
	var row: int = 0
	for column in cells:
		var found: int = -1
		for at in range(row, cells):
			if (rows_of[at] >> column) & 1 != 0:
				found = at
				break
		if found < 0:
			continue
		var kept: int = rows_of[row]
		rows_of[row] = rows_of[found]
		rows_of[found] = kept
		for at in cells:
			if at != row and (rows_of[at] >> column) & 1 != 0:
				rows_of[at] ^= rows_of[row]
		pivots.append(column)
		pivot_rows.append(row)
		row += 1
	# A row left with no rune but a wanted flip: no solution.
	for at in range(row, cells):
		if (rows_of[at] >> cells) & 1 != 0:
			return UNSOLVABLE
	var free := PackedInt32Array()
	for column in cells:
		if not pivots.has(column):
			free.append(column)
	if free.size() > MOST_FREE:
		return UNSOLVABLE
	var best: int = UNSOLVABLE
	for choice in 1 << free.size():
		var steps: int = 0
		for at in free.size():
			if (choice >> at) & 1 != 0:
				steps |= 1 << free[at]
		for at in pivots.size():
			var line: int = rows_of[pivot_rows[at]]
			var bit: int = (line >> cells) & 1
			for other in free.size():
				if (choice >> other) & 1 != 0 and (line >> free[other]) & 1 != 0:
					bit ^= 1
			if bit != 0:
				steps |= 1 << pivots[at]
		if best == UNSOLVABLE or _bits(steps) < _bits(best):
			best = steps
	return best


static func _bits(value: int) -> int:
	var count: int = 0
	while value != 0:
		value &= value - 1
		count += 1
	return count
