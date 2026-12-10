extends Node2D
## The band gates as the view draws them (open-world OW5b, docs/milestones/open-world.md, "A. Come back
## with the right build: gates"; Flow's `BuildGates`): what each band is, where, which way its bridge
## runs and its state are told by the bus (`gate_band_shown`); nothing in the game reads it.
##
## - **Thorn vines:** thorny strands in the palette's leaf over the doorway's floor; as they burn
##   (state 1) they blaze through fire's shades into ash over BURN_SECONDS and are gone.
## - **The heavy block:** rubble in stone's shades across the band, the block's square in its gap, lit
##   on top; as it slides it moves a cell over SLIDE_SECONDS, easing (sub-pixel motion, docs/STYLE.md
##   "Smooth"), never a jump.
## - **The dark way:** the band's floor under the dark (the outline's black), its two lamps at its
##   sides; a lamp lit glows in fire's shades as it lights over LIGHT_SECONDS, and the dark lifts by a
##   share a lamp lit, gone with every lamp lit.
## - **The hole:** a pit across the doorway, the void's black with a rim of stone's shadow.
## - **A puzzle's seal** (open-world OW6, `GateRule.PUZZLE_GATES`): a slab of stone's shades carved
##   with runes in mana's across the doorway; as its puzzle is solved (state 1) its runes flare and it
##   fades away over SEAL_SECONDS, and is gone.
##
## A child of Feel, top level (world space), over the floor and under the bodies (Z); after a restore
## (a band told again) its looks stand as told. Allocates nothing a frame once warm.

## Over the floor (RoomBase.FLOOR_Z) and the water (-1), under the bodies (0).
const Z: int = -1
const CELL: float = RoomGrid.WALL_CELL
## Seconds the vines take to burn away, a block to slide a cell, a lamp to light (and the dark to lift
## by its share).
const BURN_SECONDS: float = 0.6
const SLIDE_SECONDS: float = 0.2
const LIGHT_SECONDS: float = 0.5
## Seconds a puzzle's seal takes to sink away.
const SEAL_SECONDS: float = 0.8
## The lamps a dark band has (Flow's `BuildGates.LAMPS`).
const LAMPS: int = 2
## A lamp's glow's radius, in pixels.
const GLOW: float = 6.0

var leaf: PackedColorArray = Palette.shades_of(&"leaf")
var fire: PackedColorArray = Palette.shades_of(&"fire")
var stone: PackedColorArray = Palette.shades_of(&"stone")
var spark: PackedColorArray = Palette.shades_of(&"spark")
var mana: PackedColorArray = Palette.shades_of(&"mana")
var dark: Color = Palette.OUTLINE

## Bands by number in the order told (`_index_of` finds one by gate and number): its gate, number,
## area, way along the bridge, state told, and how far each look has come toward it (the vines' burn
## 0 ... 1, the block's cells slid as drawn, the lamps' light 0 ... 1 each).
var _gate: Array[StringName] = []
var _number: PackedInt32Array = PackedInt32Array()
var _area: Array[Rect2] = []
var _way: PackedVector2Array = PackedVector2Array()
var _state: PackedInt32Array = PackedInt32Array()
var _burn: PackedFloat32Array = PackedFloat32Array()
var _slid: PackedFloat32Array = PackedFloat32Array()
var _lit: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	top_level = true
	z_index = Z


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.gate_band_shown, _on_gate_band_shown)


## How many bands it draws (tests).
func count() -> int:
	return _gate.size()


## Band `at`'s gate, how far its vines have burnt, its block's cells slid as drawn and its lamp
## `lamp`'s light (tests).
func gate_of(at: int) -> StringName:
	return _gate[at] if at >= 0 and at < _gate.size() else &""


func burn_of(at: int) -> float:
	return _burn[at] if at >= 0 and at < _burn.size() else -1.0


func slid_of(at: int) -> float:
	return _slid[at] if at >= 0 and at < _slid.size() else 0.0


func light_of(at: int, lamp: int) -> float:
	var row: int = at * LAMPS + lamp
	return _lit[row] if at >= 0 and lamp >= 0 and lamp < LAMPS and row < _lit.size() else -1.0


## The band of `gate` numbered `band` (-1: none).
func index_of(gate: StringName, band: int) -> int:
	for at in _gate.size():
		if _gate[at] == gate and _number[at] == band:
			return at
	return -1


## True while some look still moves toward its state.
func is_moving() -> bool:
	for at in _gate.size():
		if _burn[at] != _burn_wanted(at) or _slid[at] != float(_state[at]):
			return true
		for lamp in LAMPS:
			if _lit[at * LAMPS + lamp] != _light_wanted(at, lamp):
				return true
	return false


## Every look `seconds` on toward its state (the frame; tests step it by hand).
func advance(seconds: float) -> void:
	var moved: bool = false
	for at in _gate.size():
		var burn: float = move_toward(_burn[at], _burn_wanted(at), seconds / (SEAL_SECONDS if GateRule.is_puzzle(_gate[at]) else BURN_SECONDS))
		var slid: float = move_toward(_slid[at], float(_state[at]), seconds / SLIDE_SECONDS)
		if burn != _burn[at] or slid != _slid[at]:
			moved = true
			_burn[at] = burn
			_slid[at] = slid
		for lamp in LAMPS:
			var row: int = at * LAMPS + lamp
			var lit: float = move_toward(_lit[row], _light_wanted(at, lamp), seconds / LIGHT_SECONDS)
			if lit != _lit[row]:
				moved = true
				_lit[row] = lit
	if moved:
		queue_redraw()


func _process(delta: float) -> void:
	advance(delta)


## How far the vines have burnt, or a puzzle's seal sunk, wanted (0 ... 1).
func _burn_wanted(at: int) -> float:
	return 1.0 if (_gate[at] == GateRule.GATE_VINES or GateRule.is_puzzle(_gate[at])) and _state[at] != 0 else 0.0


func _light_wanted(at: int, lamp: int) -> float:
	return 1.0 if _gate[at] == GateRule.GATE_DARK and (_state[at] & (1 << lamp)) != 0 else 0.0


func _on_gate_band_shown(band: int, gate: StringName, area: Rect2, way: Vector2, state: int, _room: int) -> void:
	if not GateRule.BAND_GATES.has(gate) and not GateRule.is_puzzle(gate):
		return
	if band < 0:
		for at in range(_gate.size() - 1, -1, -1):
			if _gate[at] == gate:
				_remove(at)
		queue_redraw()
		return
	var at: int = index_of(gate, band)
	var fresh: bool = at < 0
	if fresh:
		at = _gate.size()
		_gate.append(gate)
		_number.append(band)
		_area.append(area)
		_way.append(way)
		_state.append(state)
		_burn.append(0.0)
		_slid.append(0.0)
		for lamp in LAMPS:
			_lit.append(0.0)
	var laid_anew: bool = fresh or _area[at] != area
	_area[at] = area
	_way[at] = way
	_state[at] = state
	if laid_anew:
		# First told (a biome laid, a restore): drawn as it stands.
		_burn[at] = _burn_wanted(at)
		_slid[at] = float(state)
		for lamp in LAMPS:
			_lit[at * LAMPS + lamp] = _light_wanted(at, lamp)
	queue_redraw()


func _remove(at: int) -> void:
	_gate.remove_at(at)
	_number.remove_at(at)
	_area.remove_at(at)
	_way.remove_at(at)
	_state.remove_at(at)
	_burn.remove_at(at)
	_slid.remove_at(at)
	for lamp in LAMPS:
		_lit.remove_at(at * LAMPS)


## The doorway's floor in band `at`: its area less the cell each side its walls keep.
func floor_of(at: int) -> Rect2:
	var across := Vector2(absf(_way[at].y), absf(_way[at].x)) * CELL
	return Rect2(_area[at].position + across, _area[at].size - across * 2.0)


func _draw() -> void:
	for at in _gate.size():
		match _gate[at]:
			GateRule.GATE_VINES:
				_draw_vines(at)
			GateRule.GATE_BLOCK:
				_draw_block(at)
			GateRule.GATE_DARK:
				_draw_dark(at)
			GateRule.GATE_HOLE:
				_draw_hole(at)
			_:
				if GateRule.is_puzzle(_gate[at]):
					_draw_seal(at)


## Strands across the doorway, a thorn each cell, blazing and fading as they burn.
func _draw_vines(at: int) -> void:
	var burn: float = _burn[at]
	if burn >= 1.0:
		return
	var rect: Rect2 = floor_of(at)
	var alpha: float = 1.0 - burn
	var ember: float = clampf(burn * 2.0, 0.0, 1.0)
	var base: Color = leaf[1].lerp(fire[1], ember)
	var shadow: Color = leaf[0].lerp(fire[0], ember)
	var light: Color = leaf[2].lerp(fire[2], ember)
	base.a *= alpha
	shadow.a *= alpha
	light.a *= alpha
	draw_rect(rect, Color(shadow, shadow.a * 0.6))
	var y: float = rect.position.y
	var row: int = 0
	while y < rect.end.y:
		var x: float = rect.position.x
		var column: int = 0
		while x < rect.end.x:
			# A strand's crook a cell, alternating so it reads as tangled growth, a thorn of light.
			var flip: bool = (row + column) % 2 == 0
			draw_rect(Rect2(x + (1.0 if flip else 4.0), y + 2.0, 3.0, 1.0), base)
			draw_rect(Rect2(x + (3.0 if flip else 2.0), y + 3.0, 1.0, 3.0), base)
			draw_rect(Rect2(x + (5.0 if flip else 1.0), y + 5.0, 1.0, 1.0), light)
			x += CELL
			column += 1
		y += CELL
		row += 1


## Rubble across the band, its gap and the block in it where it has slid to (easing).
func _draw_block(at: int) -> void:
	var area: Rect2 = _area[at]
	var way: Vector2 = _way[at]
	var gap: Rect2 = BuildGates.block_rect_at(area, way, 0)
	var rect: Rect2 = floor_of(at)
	# The rubble: the band's floor less the gap, in stones a cell each.
	var y: float = rect.position.y
	while y < rect.end.y:
		var x: float = rect.position.x
		while x < rect.end.x:
			var cell := Rect2(x, y, CELL, CELL)
			if not gap.has_point(cell.get_center()):
				draw_rect(cell.grow(-0.5), stone[1])
				draw_rect(Rect2(x + 1.0, y + 1.0, CELL - 3.0, 2.0), stone[2])
				draw_rect(Rect2(x, y + CELL - 1.0, CELL, 1.0), stone[0])
			x += CELL
		y += CELL
	var slid: float = _slid[at]
	var eased: float = floorf(slid) + _ease(slid - floorf(slid))
	var block: Rect2 = BuildGates.block_rect_at(area, way, 0)
	block.position += way * CELL * eased
	draw_rect(block, stone[0])
	draw_rect(block.grow(-1.0), stone[1])
	draw_rect(Rect2(block.position + Vector2(2.0, 2.0), Vector2(block.size.x - 4.0, 3.0)), stone[2])


## The dark over the band's floor (lifting by a share a lamp lit) and its lamps.
func _draw_dark(at: int) -> void:
	var rect: Rect2 = floor_of(at)
	var lit: float = 0.0
	for lamp in LAMPS:
		lit += _lit[at * LAMPS + lamp]
	var shade: float = 1.0 - lit / float(LAMPS)
	if shade > 0.0:
		draw_rect(rect, Color(dark, dark.a * 0.92 * shade))
	var lamps: PackedVector2Array = BuildGates.lamps_at(_area[at], _way[at])
	for lamp in lamps.size():
		var light: float = _lit[at * LAMPS + lamp]
		var at_lamp: Vector2 = lamps[lamp].round()
		if light > 0.0:
			draw_circle(at_lamp, GLOW, Color(fire[2], 0.25 * light))
		draw_rect(Rect2(at_lamp - Vector2(2.0, 3.0), Vector2(4.0, 6.0)), stone[0])
		draw_rect(Rect2(at_lamp - Vector2(1.0, 2.0), Vector2(2.0, 3.0)), stone[1].lerp(spark[1], light))
		draw_rect(Rect2(at_lamp - Vector2(1.0, 2.0), Vector2(1.0, 1.0)), stone[2].lerp(spark[2], light))


## The pit: the void's black with a rim of stone's shadow on its two long edges.
func _draw_hole(at: int) -> void:
	var rect: Rect2 = floor_of(at)
	draw_rect(rect, dark)
	var across := Vector2(absf(_way[at].y), absf(_way[at].x))
	var along := Vector2(absf(_way[at].x), absf(_way[at].y))
	var rim: Vector2 = across * rect.size + along
	draw_rect(Rect2(rect.position, rim), stone[0])
	draw_rect(Rect2(rect.end - rim, rim), stone[0])


## A puzzle's seal: a slab across the doorway carved with a rune a cell, flaring and sinking away as
## its puzzle is solved (its burn 0 ... 1: the runes flare as the slab fades).
func _draw_seal(at: int) -> void:
	var sunk: float = _ease(_burn[at])
	if sunk >= 1.0:
		return
	var rect: Rect2 = floor_of(at)
	var alpha: float = 1.0 - sunk
	var flare: float = clampf(_burn[at] * 3.0, 0.0, 1.0) * alpha
	draw_rect(rect, Color(stone[0], alpha))
	draw_rect(rect.grow(-1.0), Color(stone[1], alpha))
	draw_rect(Rect2(rect.position + Vector2(1.0, 1.0), Vector2(rect.size.x - 2.0, 1.0)), Color(stone[2], alpha))
	var rune: Color = mana[1].lerp(mana[2], flare)
	rune.a = alpha
	var y: float = rect.position.y
	var row: int = 0
	while y + CELL <= rect.end.y + 0.5:
		var x: float = rect.position.x
		var column: int = 0
		while x + CELL <= rect.end.x + 0.5:
			# A rune a cell: a stroke and a dot, turned by its place so the row reads as writing.
			var turn: bool = (row + column) % 2 == 0
			draw_rect(Rect2(x + 3.0, y + 2.0, 1.0, 4.0) if turn else Rect2(x + 2.0, y + 3.0, 4.0, 1.0), rune)
			draw_rect(Rect2(x + (5.0 if turn else 3.0), y + (3.0 if turn else 5.0), 1.0, 1.0), rune)
			x += CELL
			column += 1
		y += CELL
		row += 1


## Ease in and out (0 ... 1).
static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)
