class_name BeamPuzzle
extends RefCounted
## The beam and mirrors puzzle's rules (open-world OW6, docs/milestones/open-world.md, "Puzzle rooms";
## the owner, 2026-12-10): pure, no state of its own. A board of `cols` by `rows` cells
## (`PuzzleLook.CELL`), a piece a cell (`PuzzleLook`: the crystal, pillars, targets, turning and fixed
## mirrors) and each mirror's way (`ways`: 1 leaning like `\`, 0 like `/`). The crystal in the first
## column casts its beam east along the row; a mirror turns it a quarter, a pillar (or the crystal)
## stops it, a target lets it through and is lit, and it ends where it leaves the board. It is solved
## while every target is lit at once.
##
## **Rolled** (`roll`) from the way first: from the crystal a way of `PuzzleRules.beam_bends_least` to
## `beam_bends_most` mirrors that never crosses itself, ending off the board, one target on its last
## leg (so every mirror of the way counts) and the rest on its other legs; `beam_fixed` of its mirrors
## fixed, each other one turned wrong but by a share (`RIGHT_SHARE`); then `beam_decoys` turning mirrors
## and `beam_pillars` pillars off the way. **Its solver** (`least_turns`) follows the beam, trying both
## ways at each turning mirror it meets for the first time, for the fewest turns that light every
## target; a roll is kept only when that is at least `beam_turns_least` (so it is solvable and not
## solved at its start) and every turning mirror has a free side to be struck from (`mirrors_reached`). After `PuzzleRules.tries` rolls, the hand-made board (`HAND_MADE`).

## The four ways a beam runs (east, south, west, north), as cells.
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const EAST: int = 0
## Where a mirror sends a beam running each way: leaning like `/` (way 0, the first four) and like `\`
## (way 1, the next four), by the way it runs (`turned`). One flat row: a constant array of packed rows
## reads its rows wrong at run time.
const TURNS: PackedInt32Array = [3, 2, 1, 0, 1, 0, 3, 2]
## The share of the way's turning mirrors rolled already right.
const RIGHT_SHARE: float = 0.3
## The smallest board a puzzle room's zone may hold, the hand-made board's.
const LEAST_COLS: int = 8
const LEAST_ROWS: int = 6
## The hand-made board, a row a line (laid at the top left of a bigger board): `C` the crystal, `#` a
## pillar, `T` a target, `/` and `\` turning mirrors as they start, `f` and `b` fixed ones leaning like
## `/` and `\`, `.` nothing. Its fewest turns: 5 (`tests/gameplay/flow/test_beam_puzzle.gd`).
const HAND_MADE: PackedStringArray = [
	"........",
	"....#...",
	"..#.\\/..",
	"CT../...",
	"..\\/T...",
	".T\\b\\.#\\",
]
## No way found (`least_turns`).
const UNSOLVABLE: int = -1


## Roll a board of `cols` by `rows` into `pieces` and `ways` (each `cols` * `rows` long) by `rules`,
## with `dice`: true once a roll is kept; false after `rules.tries`, the hand-made board laid instead.
static func roll(dice: PuzzleDice, cols: int, rows: int, rules: PuzzleRules, pieces: PackedByteArray, ways: PackedByteArray) -> bool:
	pieces.resize(cols * rows)
	ways.resize(cols * rows)
	if rules != null and cols >= 3 and rows >= 3:
		for _try in rules.tries:
			if _roll_once(dice, cols, rows, rules, pieces, ways) and mirrors_reached(cols, rows, pieces) and least_turns(cols, rows, pieces, ways) >= rules.beam_turns_least:
				return true
	hand_made(cols, rows, pieces, ways)
	return false


## The hand-made board laid into `pieces` and `ways` (nothing where it does not reach).
static func hand_made(cols: int, rows: int, pieces: PackedByteArray, ways: PackedByteArray) -> void:
	pieces.resize(cols * rows)
	ways.resize(cols * rows)
	pieces.fill(PuzzleLook.EMPTY)
	ways.fill(0)
	for y in mini(rows, HAND_MADE.size()):
		var line: String = HAND_MADE[y]
		for x in mini(cols, line.length()):
			var cell: int = y * cols + x
			match line[x]:
				"C":
					pieces[cell] = PuzzleLook.CRYSTAL
				"#":
					pieces[cell] = PuzzleLook.PILLAR
				"T":
					pieces[cell] = PuzzleLook.TARGET
				"/", "\\":
					pieces[cell] = PuzzleLook.MIRROR
					ways[cell] = 1 if line[x] == "\\" else 0
				"f", "b":
					pieces[cell] = PuzzleLook.FIXED
					ways[cell] = 1 if line[x] == "b" else 0


## One roll of a board (false: the way ran into itself or a corner; nothing kept).
static func _roll_once(dice: PuzzleDice, cols: int, rows: int, rules: PuzzleRules, pieces: PackedByteArray, ways: PackedByteArray) -> bool:
	pieces.fill(PuzzleLook.EMPTY)
	ways.fill(0)
	var used := PackedByteArray()
	used.resize(cols * rows)
	var at := Vector2i(0, dice.below(rows))
	pieces[at.y * cols] = PuzzleLook.CRYSTAL
	used[at.y * cols] = 1
	var way: int = EAST
	var bends: int = rules.beam_bends_least + dice.below(rules.beam_bends_most - rules.beam_bends_least + 1)
	var bend_cells := PackedInt32Array()
	var bend_ways := PackedInt32Array()
	var straight := PackedInt32Array()
	var last_leg := PackedInt32Array()
	for leg in bends + 1:
		var ahead: int = _free_ahead(cols, rows, used, at, way)
		if leg == bends:
			# The last leg runs off the board, with a cell for its target at least.
			if ahead < 1 or _inside(cols, rows, at + WAYS[way] * (ahead + 1)):
				return false
			for step in range(1, ahead + 1):
				var cell: int = _cell(cols, at + WAYS[way] * step)
				last_leg.append(cell)
				used[cell] = 1
			break
		# Every bend this leg may make: how far, and which side, its next leg starting on a free cell.
		var options := PackedInt32Array()
		for length in range(1, ahead + 1):
			var bend: Vector2i = at + WAYS[way] * length
			for side: int in [1, 3]:
				var next: int = (way + side) % 4
				var first: Vector2i = bend + WAYS[next]
				if _inside(cols, rows, first) and used[_cell(cols, first)] == 0 and not _on_leg(at, way, length, first):
					options.append(length * 4 + next)
		if options.is_empty():
			return false
		var pick: int = options[dice.below(options.size())]
		var length: int = pick / 4
		var turned: int = pick % 4
		for step in range(1, length):
			var cell: int = _cell(cols, at + WAYS[way] * step)
			straight.append(cell)
			used[cell] = 1
		at += WAYS[way] * length
		var bend_cell: int = _cell(cols, at)
		used[bend_cell] = 1
		bend_cells.append(bend_cell)
		bend_ways.append(0 if turned_by(0, way) == turned else 1)
		way = turned
	# The targets: one on the last leg, the rest on the others.
	pieces[last_leg[dice.below(last_leg.size())]] = PuzzleLook.TARGET
	dice.shuffle(straight)
	var targets: int = 1
	for cell in straight:
		if targets >= rules.beam_targets:
			break
		pieces[cell] = PuzzleLook.TARGET
		targets += 1
	if targets < rules.beam_targets:
		return false
	# The way's mirrors: some fixed, the others turned wrong but by a share.
	var order := PackedInt32Array()
	for bend in bend_cells.size():
		order.append(bend)
	dice.shuffle(order)
	for at_order in order.size():
		var bend: int = order[at_order]
		var cell: int = bend_cells[bend]
		ways[cell] = bend_ways[bend]
		if at_order < rules.beam_fixed:
			pieces[cell] = PuzzleLook.FIXED
		else:
			pieces[cell] = PuzzleLook.MIRROR
			if not dice.by(RIGHT_SHARE):
				ways[cell] = 1 - ways[cell]
	# Off the way: decoy mirrors, then pillars.
	var free := PackedInt32Array()
	for cell in cols * rows:
		if used[cell] == 0:
			free.append(cell)
	dice.shuffle(free)
	for at_free in mini(free.size(), rules.beam_decoys + rules.beam_pillars):
		var cell: int = free[at_free]
		if at_free < rules.beam_decoys:
			pieces[cell] = PuzzleLook.MIRROR
			ways[cell] = dice.below(2)
		else:
			pieces[cell] = PuzzleLook.PILLAR
	return true


## How many cells from `at` running `way` are on the board and free, before the first that is not.
static func _free_ahead(cols: int, rows: int, used: PackedByteArray, at: Vector2i, way: int) -> int:
	var ahead: int = 0
	while true:
		var next: Vector2i = at + WAYS[way] * (ahead + 1)
		if not _inside(cols, rows, next) or used[_cell(cols, next)] != 0:
			return ahead
		ahead += 1
	return ahead


## True when `cell` is one of the cells between `at` and its bend `length` ahead.
static func _on_leg(at: Vector2i, way: int, length: int, cell: Vector2i) -> bool:
	for step in range(1, length):
		if at + WAYS[way] * step == cell:
			return true
	return false


static func _inside(cols: int, rows: int, cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows


static func _cell(cols: int, at: Vector2i) -> int:
	return at.y * cols + at.x


## True when every turning mirror has a free side to be struck from: a cell beside it, across a
## side not a corner, that is empty or off the board (the room's floor round it). A mirror shut in on
## all four sides is reached only across a corner, which a dash or a swing does not reach.
static func mirrors_reached(cols: int, rows: int, pieces: PackedByteArray) -> bool:
	for cell in cols * rows:
		if pieces[cell] != PuzzleLook.MIRROR:
			continue
		var at := Vector2i(cell % cols, cell / cols)
		var free: bool = false
		for way: Vector2i in WAYS:
			var next: Vector2i = at + way
			if not _inside(cols, rows, next) or pieces[_cell(cols, next)] == PuzzleLook.EMPTY:
				free = true
				break
		if not free:
			return false
	return true


## The way a beam running `way` runs on from a mirror leaning `side` (0 like `/`, 1 like `\`).
static func turned_by(side: int, way: int) -> int:
	return TURNS[side * 4 + way]


## The crystal's cell (-1: none).
static func crystal_of(pieces: PackedByteArray) -> int:
	return pieces.find(PuzzleLook.CRYSTAL)


## Every target's bit (`trace`'s lit, all lit).
static func all_lit(pieces: PackedByteArray) -> int:
	return (1 << pieces.count(PuzzleLook.TARGET)) - 1


## Follow the beam over the board: the targets it lights (a bit each, in the cells' order). With
## `points`, its way into it in cells (the crystal's middle, each mirror it turns on, where it ends:
## against a pillar's face or the board's edge).
static func trace(cols: int, rows: int, pieces: PackedByteArray, ways: PackedByteArray, points: PackedVector2Array = PackedVector2Array()) -> int:
	points.resize(0)
	var crystal: int = crystal_of(pieces)
	if crystal < 0:
		return 0
	var at := Vector2i(crystal % cols, crystal / cols)
	var way: int = EAST
	var lit: int = 0
	points.append(Vector2(at) + Vector2(0.5, 0.5))
	for _step in cols * rows * 4:
		var next: Vector2i = at + WAYS[way]
		if not _inside(cols, rows, next):
			points.append(Vector2(at) + Vector2(0.5, 0.5) + Vector2(WAYS[way]) * 0.5)
			return lit
		at = next
		var cell: int = _cell(cols, at)
		match pieces[cell]:
			PuzzleLook.PILLAR, PuzzleLook.CRYSTAL:
				points.append(Vector2(at) + Vector2(0.5, 0.5) - Vector2(WAYS[way]) * (PuzzleLook.PIECE / PuzzleLook.CELL * 0.5))
				return lit
			PuzzleLook.TARGET:
				lit |= 1 << _target_bit(pieces, cell)
			PuzzleLook.MIRROR, PuzzleLook.FIXED:
				way = turned_by(ways[cell], way)
				points.append(Vector2(at) + Vector2(0.5, 0.5))
	# Round and round between mirrors: it ends where it is.
	points.append(Vector2(at) + Vector2(0.5, 0.5))
	return lit


## Target `cell`'s bit: how many targets come before it.
static func _target_bit(pieces: PackedByteArray, cell: int) -> int:
	var bit: int = 0
	for other in cell:
		if pieces[other] == PuzzleLook.TARGET:
			bit += 1
	return bit


## True while the beam lights every target.
static func solves(cols: int, rows: int, pieces: PackedByteArray, ways: PackedByteArray) -> bool:
	return pieces.count(PuzzleLook.TARGET) > 0 and trace(cols, rows, pieces, ways) == all_lit(pieces)


## The fewest quarter turns of the turning mirrors that light every target from `ways` (0: solved as it
## is), UNSOLVABLE when nothing does.
static func least_turns(cols: int, rows: int, pieces: PackedByteArray, ways: PackedByteArray) -> int:
	var crystal: int = crystal_of(pieces)
	if crystal < 0 or pieces.count(PuzzleLook.TARGET) == 0:
		return UNSOLVABLE
	var chosen := PackedInt32Array()
	chosen.resize(cols * rows)
	chosen.fill(-1)
	var best := PackedInt32Array([cols * rows + 1])
	_search(cols, rows, pieces, ways, chosen, Vector2i(crystal % cols, crystal / cols), EAST, 0, 0, 0, all_lit(pieces), best)
	return best[0] if best[0] <= cols * rows else UNSOLVABLE


## The beam on from `at` running `way`, `lit` so far, `turns` made and `steps` taken: each turning mirror
## met for the first time tried both ways (`chosen`), the fewest turns lighting `all` kept in `best`.
static func _search(cols: int, rows: int, pieces: PackedByteArray, ways: PackedByteArray, chosen: PackedInt32Array, at: Vector2i, way: int, lit: int, turns: int, steps: int, all: int, best: PackedInt32Array) -> void:
	var limit: int = cols * rows * 4
	while steps < limit:
		if turns >= best[0]:
			return
		steps += 1
		var next: Vector2i = at + WAYS[way]
		if not _inside(cols, rows, next):
			break
		at = next
		var cell: int = _cell(cols, at)
		var piece: int = pieces[cell]
		if piece == PuzzleLook.PILLAR or piece == PuzzleLook.CRYSTAL:
			break
		if piece == PuzzleLook.TARGET:
			lit |= 1 << _target_bit(pieces, cell)
		elif piece == PuzzleLook.FIXED:
			way = turned_by(ways[cell], way)
		elif piece == PuzzleLook.MIRROR:
			if chosen[cell] >= 0:
				way = turned_by(chosen[cell], way)
				continue
			for side: int in [ways[cell], 1 - ways[cell]]:
				chosen[cell] = side
				_search(cols, rows, pieces, ways, chosen, at, turned_by(side, way), lit, turns + (1 if side != ways[cell] else 0), steps, all, best)
			chosen[cell] = -1
			return
	if lit == all and steps < limit:
		best[0] = mini(best[0], turns)
