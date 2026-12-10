extends Node2D
## The puzzle gates' puzzles as the view draws them (open-world OW6, docs/milestones/open-world.md, "A.
## Come back with the right build: gates"; Flow's `Puzzles`): each puzzle, its zone, its pieces and its
## state are told by the bus (`puzzle_shown`); nothing in the game reads it.
##
## - **Rune order:** RUNES runes carved in the floor, each its own glyph in stone's light, and above
##   them the clue, a slab showing the glyphs in the order to step. A rune stepped in order glows in
##   mana's shades, and its glyph on the clue with it, over LIGHT_SECONDS.
## - **Braziers:** stone bowls; one lit flares up over LIGHT_SECONDS in fire's shades, its flame burning
##   down as its time runs (the view's own clock from the seconds told, `left`), never a jump.
## - **Pressure plates:** recessed squares rimmed in mana's shades, sinking and their rims glowing as they
##   are held; the stones slide from cell to cell, easing (sub-pixel, docs/STYLE.md "Smooth").
##
## **A wrong step's reset:** a line of light sweeps across the zone over the reset's seconds while the
## lit pieces fade back to dark and the stones, lifted (faded), glide back home. **Solved:** the zone's
## border glows in mana's shades over SOLVE_SECONDS and stays lit.
##
## A child of Feel, top level (world space), over the floor and under the bodies (Z); after a restore
## (a puzzle told again) its looks stand as told. Allocates nothing a frame once warm.

## Over the floor (RoomBase.FLOOR_Z), with the band gates' looks, under the bodies (0).
const Z: int = -1
const CELL: float = RoomGrid.WALL_CELL
## A piece's half side (Flow's `Puzzles.PIECE` cells).
const HALF: float = Puzzles.PIECE * RoomGrid.WALL_CELL * 0.5
## Seconds a piece takes to light (or go dark), a stone to slide a cell, a puzzle's border to glow.
const LIGHT_SECONDS: float = 0.3
const SLIDE_SECONDS: float = 0.15
const SOLVE_SECONDS: float = 0.6
## The most seconds a stone's glide takes, however far (back home after a reset).
const GLIDE_SECONDS: float = 0.5
## The most pieces a puzzle has (its own, then a plates puzzle's stones).
const PIECES: int = 5
## Each rune's glyph: strokes in a 6 by 6 box (x, y, w, h each), one glyph a rune.
const GLYPHS: Array = [
	[Rect2(2, 0, 2, 6), Rect2(0, 2, 6, 2)],
	[Rect2(0, 0, 2, 6), Rect2(2, 4, 4, 2), Rect2(4, 0, 2, 4)],
	[Rect2(0, 0, 6, 2), Rect2(2, 2, 2, 4)],
	[Rect2(0, 0, 2, 2), Rect2(4, 0, 2, 2), Rect2(2, 2, 2, 2), Rect2(0, 4, 6, 2)],
]

var stone: PackedColorArray = Palette.shades_of(&"stone")
var mana: PackedColorArray = Palette.shades_of(&"mana")
var fire: PackedColorArray = Palette.shades_of(&"fire")
var dark: Color = Palette.OUTLINE

## Puzzles by number in the order told (`index_of` finds one): its gate, number, zone, pieces' middles
## as told, the runes' order, progress, seconds left (the view's clock), reset seconds told and left,
## solved; and how far each look has come: each piece's light (0 ... 1), where each piece is drawn, the
## border's glow.
var _gate: Array[StringName] = []
var _number: PackedInt32Array = PackedInt32Array()
var _area: Array[Rect2] = []
var _pieces: Array[PackedVector2Array] = []
var _order: Array[PackedInt32Array] = []
var _progress: PackedInt32Array = PackedInt32Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _reset_told: PackedFloat32Array = PackedFloat32Array()
var _reset_left: PackedFloat32Array = PackedFloat32Array()
var _solved: PackedByteArray = PackedByteArray()
var _lit: PackedFloat32Array = PackedFloat32Array()
var _drawn: PackedVector2Array = PackedVector2Array()
var _glow: PackedFloat32Array = PackedFloat32Array()
## By puzzle: how tall its braziers' flames are drawn (0 ... 1 of their height), easing to the time left.
var _flame: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	top_level = true
	z_index = Z


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.puzzle_shown, _on_puzzle_shown)


## How many puzzles it draws (tests).
func count() -> int:
	return _gate.size()


func index_of(puzzle: int) -> int:
	return _number.find(puzzle)


## Puzzle `at`'s gate, piece `piece`'s light and where it is drawn, its border's glow and whether a
## reset is sweeping across it (tests).
func gate_of(at: int) -> StringName:
	return _gate[at] if at >= 0 and at < _gate.size() else &""


func light_of(at: int, piece: int) -> float:
	return _lit[at * PIECES + piece] if at >= 0 and at < _gate.size() and piece >= 0 and piece < PIECES else 0.0


func drawn_of(at: int, piece: int) -> Vector2:
	return _drawn[at * PIECES + piece] if at >= 0 and at < _gate.size() and piece >= 0 and piece < PIECES else Vector2.ZERO


func glow_of(at: int) -> float:
	return _glow[at] if at >= 0 and at < _glow.size() else 0.0


func is_resetting(at: int) -> bool:
	return at >= 0 and at < _reset_left.size() and _reset_left[at] > 0.0


## True while some look still moves toward its state.
func is_moving() -> bool:
	for at in _gate.size():
		if _glow[at] != (1.0 if _solved[at] != 0 else 0.0) or _reset_left[at] > 0.0 or _flame[at] != _flame_wanted(at):
			return true
		var pieces: PackedVector2Array = _pieces[at]
		for piece in mini(pieces.size(), PIECES):
			if _lit[at * PIECES + piece] != _light_wanted(at, piece) or _drawn[at * PIECES + piece] != pieces[piece]:
				return true
	return false


## Every look `seconds` on toward its state (the frame; tests step it by hand).
func advance(seconds: float) -> void:
	var moved: bool = false
	for at in _gate.size():
		var glow: float = move_toward(_glow[at], 1.0 if _solved[at] != 0 else 0.0, seconds / SOLVE_SECONDS)
		if glow != _glow[at]:
			_glow[at] = glow
			moved = true
		if _reset_left[at] > 0.0:
			_reset_left[at] = maxf(_reset_left[at] - seconds, 0.0)
			moved = true
		if _left[at] > 0.0 and _solved[at] == 0:
			_left[at] = maxf(_left[at] - seconds, 0.0)
			moved = true
		var flame: float = move_toward(_flame[at], _flame_wanted(at), seconds / LIGHT_SECONDS)
		if flame != _flame[at]:
			_flame[at] = flame
			moved = true
		var pieces: PackedVector2Array = _pieces[at]
		for piece in mini(pieces.size(), PIECES):
			var row: int = at * PIECES + piece
			var lit: float = move_toward(_lit[row], _light_wanted(at, piece), seconds / LIGHT_SECONDS)
			var far: float = _drawn[row].distance_to(pieces[piece])
			var speed: float = maxf(CELL / SLIDE_SECONDS, far / GLIDE_SECONDS)
			var drawn: Vector2 = _drawn[row].move_toward(pieces[piece], speed * seconds)
			if lit != _lit[row] or drawn != _drawn[row]:
				_lit[row] = lit
				_drawn[row] = drawn
				moved = true
	if moved:
		queue_redraw()


func _process(delta: float) -> void:
	advance(delta)


## How tall puzzle `at`'s flames are wanted: their share of the time left while it runs, full once
## solved; held as they were while they go out (a reset), so they shrink and fade, never jump.
func _flame_wanted(at: int) -> float:
	if _solved[at] != 0:
		return 1.0
	if _left[at] > 0.0:
		return clampf(_left[at] / Puzzles.BRAZIER_SECONDS, 0.0, 1.0)
	return _flame[at] if _progress[at] == 0 else 1.0


## How lit piece `piece` of puzzle `at` is wanted (0 ... 1): a rune stepped, a brazier lit, a plate
## held; a stone, lifted while its puzzle resets (0) and set down (1).
func _light_wanted(at: int, piece: int) -> float:
	var progress: int = _progress[at]
	match _gate[at]:
		GateRule.GATE_RUNES:
			var order: PackedInt32Array = _order[at]
			for step in mini(progress, order.size()):
				if order[step] == piece:
					return 1.0
			return 0.0
		GateRule.GATE_PLATES:
			if piece >= Puzzles.PLATES:
				return 0.0 if _reset_told[at] > 0.0 else 1.0
	return 1.0 if (progress & (1 << piece)) != 0 else 0.0


func _on_puzzle_shown(puzzle: int, gate: StringName, area: Rect2, pieces: PackedVector2Array, order: PackedInt32Array, progress: int, left: float, resetting: float, solved: bool, _room: int) -> void:
	if puzzle < 0:
		while not _gate.is_empty():
			_remove(_gate.size() - 1)
		queue_redraw()
		return
	var at: int = index_of(puzzle)
	var fresh: bool = at < 0
	if fresh:
		at = _gate.size()
		_gate.append(gate)
		_number.append(puzzle)
		_area.append(area)
		_pieces.append(PackedVector2Array())
		_order.append(PackedInt32Array())
		_progress.append(0)
		_left.append(0.0)
		_reset_told.append(0.0)
		_reset_left.append(0.0)
		_solved.append(0)
		_glow.append(0.0)
		_flame.append(1.0)
		for piece in PIECES:
			_lit.append(0.0)
			_drawn.append(Vector2.ZERO)
	var laid_anew: bool = fresh or _area[at] != area or _gate[at] != gate
	_gate[at] = gate
	_area[at] = area
	_pieces[at] = pieces
	_order[at] = order
	_progress[at] = progress
	_left[at] = left
	if resetting > 0.0 and _reset_told[at] <= 0.0:
		# A wrong step: the sweep starts.
		_reset_left[at] = resetting
	_reset_told[at] = resetting
	_solved[at] = 1 if solved else 0
	if laid_anew:
		# First told (a biome laid, a restore): drawn as it stands.
		_glow[at] = 1.0 if solved else 0.0
		_reset_left[at] = resetting
		_flame[at] = 1.0 if solved or left <= 0.0 else clampf(left / Puzzles.BRAZIER_SECONDS, 0.0, 1.0)
		for piece in mini(pieces.size(), PIECES):
			_lit[at * PIECES + piece] = _light_wanted(at, piece)
			_drawn[at * PIECES + piece] = pieces[piece]
	queue_redraw()


func _remove(at: int) -> void:
	_gate.remove_at(at)
	_number.remove_at(at)
	_area.remove_at(at)
	_pieces.remove_at(at)
	_order.remove_at(at)
	_progress.remove_at(at)
	_left.remove_at(at)
	_reset_told.remove_at(at)
	_reset_left.remove_at(at)
	_solved.remove_at(at)
	_glow.remove_at(at)
	_flame.remove_at(at)
	for piece in PIECES:
		_lit.remove_at(at * PIECES)
		_drawn.remove_at(at * PIECES)


func _draw() -> void:
	for at in _gate.size():
		_draw_border(at)
		match _gate[at]:
			GateRule.GATE_RUNES:
				_draw_runes(at)
			GateRule.GATE_BRAZIERS:
				_draw_braziers(at)
			GateRule.GATE_PLATES:
				_draw_plates(at)
		_draw_sweep(at)


## The zone's carved border: stone's shadow, glowing in mana's shades as it is solved.
func _draw_border(at: int) -> void:
	var rect: Rect2 = _area[at].grow(-1.0)
	var glow: float = _ease(_glow[at])
	var line: Color = stone[0].lerp(mana[2], glow)
	draw_rect(rect, Color(line, 0.55 + 0.45 * glow), false, 1.0)
	if glow > 0.0:
		draw_rect(rect.grow(1.0), Color(mana[2], 0.25 * glow), false, 1.0)


## A wrong step's sweep: a line of light across the zone as its reset runs.
func _draw_sweep(at: int) -> void:
	if _reset_left[at] <= 0.0:
		return
	var t: float = 1.0 - _reset_left[at] / Puzzles.RESET_SECONDS
	var area: Rect2 = _area[at]
	var x: float = area.position.x + area.size.x * clampf(t, 0.0, 1.0)
	var fade: float = sin(clampf(t, 0.0, 1.0) * PI)
	draw_rect(Rect2(x - 1.0, area.position.y, 2.0, area.size.y), Color(mana[2], 0.8 * fade))
	draw_rect(Rect2(x - 4.0, area.position.y, 8.0, area.size.y), Color(mana[1], 0.25 * fade))


## The runes on the floor and their clue above them.
func _draw_runes(at: int) -> void:
	var pieces: PackedVector2Array = _pieces[at]
	for rune in mini(pieces.size(), Puzzles.RUNES):
		var middle: Vector2 = _drawn[at * PIECES + rune].round()
		var lit: float = _ease(_lit[at * PIECES + rune])
		if lit > 0.0:
			draw_circle(middle, HALF + 3.0, Color(mana[2], 0.22 * lit))
		draw_rect(Rect2(middle - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0).grow(-1.0), stone[0])
		draw_rect(Rect2(middle - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0).grow(-2.0), stone[1].darkened(0.15))
		_draw_glyph(rune, middle, stone[2].lerp(mana[2], lit))
	# The clue: a slab with the glyphs in the order to step, each lighting with its rune.
	var clue := Rect2(_area[at].position + Vector2(Puzzles.CLUE_CELLS.position) * CELL, Vector2(Puzzles.CLUE_CELLS.size) * CELL)
	draw_rect(clue.grow(-1.0), stone[0])
	draw_rect(clue.grow(-2.0), stone[1])
	draw_rect(Rect2(clue.position + Vector2(2.0, 2.0), Vector2(clue.size.x - 4.0, 1.0)), stone[2])
	var order: PackedInt32Array = _order[at]
	var space: float = clue.size.x / float(maxi(order.size(), 1))
	for step in order.size():
		var rune: int = order[step]
		var middle := Vector2(clue.position.x + space * (float(step) + 0.5), clue.get_center().y + 1.0).round()
		var lit: float = _ease(_lit[at * PIECES + rune]) if rune >= 0 and rune < PIECES else 0.0
		_draw_glyph(rune, middle, stone[2].lerp(mana[2], lit))


## Rune `rune`'s glyph round `middle` in `color`.
func _draw_glyph(rune: int, middle: Vector2, color: Color) -> void:
	if rune < 0 or rune >= GLYPHS.size():
		return
	var corner: Vector2 = middle - Vector2(3.0, 3.0)
	for stroke: Rect2 in GLYPHS[rune]:
		draw_rect(Rect2(corner + stroke.position, stroke.size), color)


## The braziers: stone bowls, a flame in each one lit, burning down with the time left.
func _draw_braziers(at: int) -> void:
	var pieces: PackedVector2Array = _pieces[at]
	var share: float = _flame[at]
	for brazier in mini(pieces.size(), Puzzles.BRAZIERS):
		var middle: Vector2 = _drawn[at * PIECES + brazier].round()
		var box := Rect2(middle - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0)
		draw_rect(box.grow(-1.0), stone[0])
		draw_rect(Rect2(box.position + Vector2(2.0, 6.0), Vector2(box.size.x - 4.0, box.size.y - 8.0)), stone[1])
		draw_rect(Rect2(box.position + Vector2(2.0, 6.0), Vector2(box.size.x - 4.0, 1.0)), stone[2])
		var lit: float = _ease(_lit[at * PIECES + brazier])
		if lit <= 0.0:
			continue
		var height: float = (4.0 + 8.0 * share) * lit
		draw_circle(middle + Vector2(0.0, -2.0), HALF + 2.0, Color(fire[2], 0.18 * lit))
		draw_rect(Rect2(middle.x - 3.0, middle.y + 2.0 - height, 6.0, height), Color(fire[1], lit))
		draw_rect(Rect2(middle.x - 1.0, middle.y + 2.0 - height * 0.7, 2.0, height * 0.7), Color(fire[2], lit))


## The plates (sinking and glowing as held), then the stones where they are drawn.
func _draw_plates(at: int) -> void:
	var pieces: PackedVector2Array = _pieces[at]
	for plate in mini(pieces.size(), Puzzles.PLATES):
		var middle: Vector2 = _drawn[at * PIECES + plate].round()
		var held: float = _ease(_lit[at * PIECES + plate])
		var box := Rect2(middle - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0)
		draw_rect(box, mana[0].lerp(mana[2], held))
		draw_rect(box.grow(-2.0), stone[1].lerp(stone[0], 0.5 * held))
		draw_rect(Rect2(box.position + Vector2(2.0, 2.0), Vector2(box.size.x - 4.0, 1.0)), stone[2].lerp(stone[0], held))
	for stone_at in range(Puzzles.PLATES, mini(pieces.size(), PIECES)):
		var middle: Vector2 = _drawn[at * PIECES + stone_at]
		var set_down: float = _ease(_lit[at * PIECES + stone_at])
		var alpha: float = 0.45 + 0.55 * set_down
		var box := Rect2(middle - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0)
		draw_rect(Rect2(box.position + Vector2(1.0, 2.0), box.size), Color(dark, 0.35 * alpha))
		draw_rect(box, Color(stone[0], alpha))
		draw_rect(box.grow(-1.0), Color(stone[1], alpha))
		draw_rect(Rect2(box.position + Vector2(2.0, 2.0), Vector2(box.size.x - 4.0, 3.0)), Color(stone[2], alpha))


## Ease in and out (0 ... 1).
static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)
