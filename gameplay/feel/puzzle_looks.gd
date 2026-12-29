extends Node2D
## The puzzle rooms as the view draws them (open-world OW6, docs/milestones/open-world.md, "Puzzle
## rooms"; Flow's `PuzzleRooms`): each board, its pieces' states and the beam's way are told by the bus
## (`puzzle_shown`); nothing in the game reads it. Drawn art (tools/room_art.py, `art/tilesets/crypt/
## puzzle/`, 2x detail at half size), with a glowing beam and glows as effects (soft, docs/STYLE.md
## "Smooth").
##
## - **Beam and mirrors:** the board's carved floor slabs, a crystal of ice in the first column, the
##   turning mirrors on their round sockets (a quarter turn over TURN_SECONDS, easing, never a jump),
##   the fixed mirrors bolted on their blocks, pillars, and targets whose lenses fill with light as the
##   beam reaches them (LIGHT_SECONDS). The beam is a soft line of ice light from the crystal: when its
##   way changes it keeps what it shares with its old way, the old rest fading and the new rest
##   growing from where they part over BEAM_SECONDS.
## - **Rune grid:** a slab a rune, each with one of four carved glyphs, crossfading to its lit look
##   with a flash as it flips (LIGHT_SECONDS), a ring rippling out from the rune stepped on; the wall
##   tablet with a gem in each socket of the goal's pattern and the rule's cross at its crown (the
##   rule, never the answer); the reset stone, whose ripple runs over the whole grid as it resets.
## - **Solved:** the board and the altar glow up over GLOW_SECONDS, the altar's glyphs alight.
##
## Redrawn 2026-12-11: light runs along the beam from the crystal in pulses and flares where it
## strikes a mirror and where it stops; a mirror's glass glints as it turns; a target rings as it
## lights. The puzzle rooms have one light, Ice's: the beam, lit targets, lit runes (their glyph's
## light, added again so it burns through the room's dim), the tablet's gems and the altar.
##
## **Each board is a canvas item of its own** (its light its child), so a view that does not see it draws
## none of it: in one item for all, whose box spans the world, every view drew every board of the biome.
## A board far from every view is not drawn again for its shimmer alone (`view_boxes`).
##
## A child of Feel, top level (world space), over the floor and under the bodies (Z); first told (a
## biome laid, a restore) a board is drawn as it stands; a board whose room is freed (`piece_unlaid`,
## open-world OW10a) is not drawn until it is laid again (`piece_laid`). View only, on real time. Allocates nothing a
## frame once warm.

const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")

## Over the floor (RoomBase.FLOOR_Z) and the water (-1's band), under the bodies (0).
const Z: int = -1
const CELL: float = PuzzleLook.CELL
## Seconds a mirror turns, a target or a rune lights, the beam re-routes, a ripple runs and a solved
## room glows up.
const TURN_SECONDS: float = 0.35
const LIGHT_SECONDS: float = 0.3
const BEAM_SECONDS: float = 0.25
const RIPPLE_SECONDS: float = 0.6
const RESET_RIPPLE_SECONDS: float = 0.9
const GLOW_SECONDS: float = 1.2
## The beam's layers, widest first: width (pixels) and strength.
const BEAM_WIDTHS: PackedFloat32Array = [12.0, 6.0, 2.5]
const BEAM_ALPHAS: PackedFloat32Array = [0.14, 0.36, 0.95]
## How much the beam shimmers, and how fast (a breath, real time).
const SHIMMER: float = 0.12
const SHIMMER_RATE: float = 3.1
## A glow's size round the crystal, a lit target, a flipped rune (pixels).
const CRYSTAL_GLOW: float = 34.0
const TARGET_GLOW: float = 26.0
const RUNE_GLOW: float = 30.0
## Light running along the beam (the redraw of 2026-12-11): a pulse every PULSE_GAP pixels from the
## crystal, moving PULSE_SPEED pixels a second, PULSE_SIZE across; a flare where it strikes a mirror
## and where it stops (BOUNCE_GLOW, END_GLOW), twinkling.
const PULSE_GAP: float = 42.0
const PULSE_SPEED: float = 70.0
const PULSE_SIZE: float = 10.0
const BOUNCE_GLOW: float = 16.0
const END_GLOW: float = 20.0
## A turning mirror's glint (its glow's size), a target's ring as it lights (how far it reaches), and
## how strongly a lit rune's glyph and a tablet's gem shine through the room's dim (added over them).
const MIRROR_GLINT: float = 22.0
const TARGET_RING: float = 18.0
const RUNE_SHINE: float = 0.55
const GEM_GLOW: float = 9.0
## How long the clock the pulses and twinkles run on goes before it wraps (seconds, a whole number of
## pulses' gaps).
const CLOCK_WRAP: float = PULSE_GAP / PULSE_SPEED * 600.0
## How fast the flares twinkle (radians a second): a whole number of twinkles in CLOCK_WRAP, so the
## clock's wrap never jumps them.
const TWINKLE_RATE: float = TAU * 401.0 / CLOCK_WRAP
## The tablet's goal is drawn for a grid this wide at most (its sockets).
const TABLET_SIDE: int = 5

const TILE: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_tile@2x.svg")
const CRYSTAL: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_crystal@2x.svg")
const MIRROR_BASE: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_mirror_base@2x.svg")
const MIRROR: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_mirror@2x.svg")
const MIRROR_FIXED: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_mirror_fixed@2x.svg")
const PILLAR: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_pillar@2x.svg")
const TARGET: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_target@2x.svg")
const TARGET_LIT: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_target_lit@2x.svg")
const RUNE: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_rune@2x.svg")
const RUNE_LIT: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_rune_lit@2x.svg")
const TABLET: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_tablet@2x.svg")
const TABLET_MARK: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_tablet_mark@2x.svg")
const RESET: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_reset@2x.svg")
const ALTAR: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_altar@2x.svg")
const ALTAR_LIT: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_altar_lit@2x.svg")
const GLOW: GradientTexture2D = preload("res://gameplay/feel/wind_glow.tres")
## The board's art: a board draws them by turns (a mirror's base, its mirror, the next one's base), so each in
## a file of its own was a draw call a picture. They are drawn from one page (`TexturePage`), a call a board.
const BOARD_ART: Array[Texture2D] = [
	TILE, CRYSTAL, MIRROR_BASE, MIRROR, MIRROR_FIXED, PILLAR, TARGET, TARGET_LIT, RUNE, RUNE_LIT, TABLET, TABLET_MARK, RESET, ALTAR, ALTAR_LIT,
]
## The rune glyphs' frames in their strips.
const RUNE_FRAMES: int = 4
## Where a tall piece's picture lies from its cell's middle (its foot the bottom of its cell), and the
## tablet's and the altar's from their spots (their feet), in world pixels.
const TALL_AT: Vector2 = Vector2(-16.0, -32.0)
const TABLET_AT: Vector2 = Vector2(-32.0, -76.0)
const ALTAR_AT: Vector2 = Vector2(-32.0, -40.0)
## The tablet's first socket's middle and its sockets' pitch in its picture (tools/room_art.py,
## `tablet_socket`).
const TABLET_FIRST: Vector2 = Vector2(16.0, 26.0)
const TABLET_PITCH: float = 8.0
## How far past its cells and its spots what a board at rest draws reaches (its glows, its altar), in
## pixels; a ripple reaches further, and is drawn wherever it runs.
const REACH: float = 96.0

## Feel's view boxes, updated by Feel each frame before this node steps (null: every board near).
var view_boxes: ViewBoxesScript = null
var ice: PackedColorArray = Palette.shades_of(&"ice")

## Each of BOARD_ART as it is drawn: its copy on their page (made as the first puzzle is told: a world laid).
var _paged: Dictionary[Texture2D, Texture2D] = {}
## By puzzle number (empty rows for none told): its type, board, columns, cells' looks, beam way, goal,
## spots and solved.
var _types: Array[StringName] = []
var _rooms: PackedInt32Array = PackedInt32Array()
## The rooms freed (`piece_unlaid`), not drawn until laid again.
var _unlaid: PackedInt32Array = PackedInt32Array()
var _boards: Array[Rect2] = []
var _cols: PackedInt32Array = PackedInt32Array()
var _looks: Array[PackedByteArray] = []
var _goals: Array[PackedByteArray] = []
var _spots: Array[PackedVector2Array] = []
var _solved: PackedByteArray = PackedByteArray()
## How far each look has come: by puzzle, a cell's mirror's angle (radians, a quarter a turn) and the
## angle it turns to, its light (0 ... 1) and its flash; the beam's old and new ways and how far it
## has re-routed (0 ... 1); the ripple's middle, its age (seconds, -1 none) and its length; the glow.
var _angles: Array[PackedFloat32Array] = []
var _aims: Array[PackedFloat32Array] = []
var _lights: Array[PackedFloat32Array] = []
var _flashes: Array[PackedFloat32Array] = []
var _old_paths: Array[PackedVector2Array] = []
var _paths: Array[PackedVector2Array] = []
var _routed: PackedFloat32Array = PackedFloat32Array()
var _ripple_at: PackedVector2Array = PackedVector2Array()
var _ripple_age: PackedFloat32Array = PackedFloat32Array()
var _ripple_long: PackedFloat32Array = PackedFloat32Array()
var _glows: PackedFloat32Array = PackedFloat32Array()
## By puzzle number: 1 once every look of it stands as its state says, until it is told of again
## (`puzzle_shown`): nothing of it is stepped, and none of its cells are read (a world's boards are many).
var _still: PackedByteArray = PackedByteArray()
## Seconds since it began (the beam's shimmer).
var _time: float = 0.0
## The clock the beam's pulses and twinkles run on (real time, wrapping at CLOCK_WRAP).
var _clock: float = 0.0
## By puzzle number: the item its board is drawn on, and that item's child, the light drawn added over
## the art (the beam, the glows).
var _arts: Array[Node2D] = []
var _lamps: Array[Node2D] = []
var _added: CanvasItemMaterial = CanvasItemMaterial.new()
## The board's items being drawn on (one of `_arts`, one of `_lamps`), set as each draws.
var _art: Node2D = null
var _light: Node2D = null


func _init() -> void:
	_added.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


func _ready() -> void:
	top_level = true
	z_index = Z


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.puzzle_shown, _on_puzzle_shown)
		ViewLater.hear(events.piece_laid, _on_piece_laid)
		ViewLater.hear(events.piece_unlaid, _on_piece_unlaid)


## A room freed (open-world OW10a): its board is not drawn until it is laid again (its state, Flow's,
## comes back as it was).
func _on_piece_unlaid(room: int) -> void:
	if not _unlaid.has(room):
		_unlaid.append(room)
	_redraw_room(room)


func _on_piece_laid(_room_id: StringName, room: int, _layout_root: Node) -> void:
	var at: int = _unlaid.find(room)
	if at >= 0:
		_unlaid.remove_at(at)
	_redraw_room(room)


func _redraw_room(room: int) -> void:
	for puzzle in _rooms.size():
		if _rooms[puzzle] == room:
			_redraw(puzzle)


func _redraw(puzzle: int) -> void:
	_arts[puzzle].queue_redraw()
	_lamps[puzzle].queue_redraw()


## True while puzzle `puzzle`'s room is laid (drawn).
func is_shown(puzzle: int) -> bool:
	return _has(puzzle) and not _unlaid.has(_rooms[puzzle])


## How many puzzles it draws (tests).
func count() -> int:
	var drawn: int = 0
	for type: StringName in _types:
		if type != &"":
			drawn += 1
	return drawn


## Puzzle `puzzle`'s type as drawn, a cell's look, its mirror's angle, its light, how far its beam has
## re-routed and its glow (tests).
func type_of(puzzle: int) -> StringName:
	return _types[puzzle] if puzzle >= 0 and puzzle < _types.size() else &""


func look_of(puzzle: int, cell: int) -> int:
	return _looks[puzzle][cell] if _has(puzzle) and cell >= 0 and cell < _looks[puzzle].size() else -1


func angle_of(puzzle: int, cell: int) -> float:
	return _angles[puzzle][cell] if _has(puzzle) and cell >= 0 and cell < _angles[puzzle].size() else 0.0


func light_of(puzzle: int, cell: int) -> float:
	return _lights[puzzle][cell] if _has(puzzle) and cell >= 0 and cell < _lights[puzzle].size() else -1.0


func routed_of(puzzle: int) -> float:
	return _routed[puzzle] if _has(puzzle) else -1.0


func glow_of(puzzle: int) -> float:
	return _glows[puzzle] if _has(puzzle) else -1.0


func _has(puzzle: int) -> bool:
	return puzzle >= 0 and puzzle < _types.size() and _types[puzzle] != &""


## True while some look still moves toward its state.
func is_moving() -> bool:
	for puzzle in _types.size():
		if _moves(puzzle):
			return true
	return false


func _moves(puzzle: int) -> bool:
	if not _has(puzzle):
		return false
	if _routed[puzzle] < 1.0 or _ripple_age[puzzle] >= 0.0 or _glows[puzzle] != (1.0 if _solved[puzzle] != 0 else 0.0):
		return true
	for cell in _looks[puzzle].size():
		if _angles[puzzle][cell] != _aims[puzzle][cell] or _lights[puzzle][cell] != _light_wanted(puzzle, cell) or _flashes[puzzle][cell] > 0.0:
			return true
	return false


## Every look `seconds` on toward its state (the frame; tests step it by hand).
func advance(seconds: float) -> void:
	_time = fmod(_time + seconds, TAU / SHIMMER_RATE)
	_clock = fmod(_clock + seconds, CLOCK_WRAP)
	for puzzle in _types.size():
		if not _has(puzzle):
			continue
		# Drawn again while something moves and as it comes to rest; under a beam's shimmer its light alone.
		if _still[puzzle] == 0 and not _moves(puzzle):
			_still[puzzle] = 1
		if _still[puzzle] == 0:
			_redraw(puzzle)
		elif _shimmers(puzzle):
			_lamps[puzzle].queue_redraw()
		if _still[puzzle] != 0:
			continue
		_routed[puzzle] = move_toward(_routed[puzzle], 1.0, seconds / BEAM_SECONDS)
		_glows[puzzle] = move_toward(_glows[puzzle], 1.0 if _solved[puzzle] != 0 else 0.0, seconds / GLOW_SECONDS)
		if _ripple_age[puzzle] >= 0.0:
			_ripple_age[puzzle] += seconds
			if _ripple_age[puzzle] >= _ripple_long[puzzle]:
				_ripple_age[puzzle] = -1.0
		for cell in _looks[puzzle].size():
			_angles[puzzle][cell] = move_toward(_angles[puzzle][cell], _aims[puzzle][cell], seconds / TURN_SECONDS * PI * 0.5)
			_lights[puzzle][cell] = move_toward(_lights[puzzle][cell], _light_wanted(puzzle, cell), seconds / LIGHT_SECONDS)
			_flashes[puzzle][cell] = move_toward(_flashes[puzzle][cell], 0.0, seconds / LIGHT_SECONDS)


## True while puzzle `puzzle` is a beam board shown near a view (its beam shimmers and its light runs,
## solved or not).
func _shimmers(puzzle: int) -> bool:
	return _types[puzzle] == PuzzleLook.BEAM and is_shown(puzzle) and is_near(puzzle)


## Whether anything of puzzle `puzzle`'s board may be near a view.
func is_near(puzzle: int) -> bool:
	if view_boxes == null or view_boxes.is_empty():
		return true
	var area: Rect2 = _boards[puzzle]
	for spot: Vector2 in _spots[puzzle]:
		if spot != Vector2.INF:
			area = area.expand(spot)
	return view_boxes.intersects(area.grow(REACH), NearPlacesScript.MARGIN)


func _process(delta: float) -> void:
	advance(delta)


func _light_wanted(puzzle: int, cell: int) -> float:
	return 1.0 if (_looks[puzzle][cell] & PuzzleLook.LIT) != 0 else 0.0


## A mirror's angle as told: a quarter turned for one leaning like `\`.
static func _angle_of_look(look: int) -> float:
	return PI * 0.5 if (look & PuzzleLook.LEANS_BACK) != 0 else 0.0


func _on_puzzle_shown(puzzle: int, type: StringName, room: int, board: Rect2, cols: int, cells: PackedByteArray, path: PackedVector2Array, _lit: int, goal: PackedByteArray, spots: PackedVector2Array, solved: bool, cause: int) -> void:
	if puzzle < 0:
		_types.clear()
		_rooms.resize(0)
		_unlaid.resize(0)
		_boards.clear()
		_cols.resize(0)
		_looks.clear()
		_goals.clear()
		_spots.clear()
		_solved.resize(0)
		_still.resize(0)
		_angles.clear()
		_aims.clear()
		_lights.clear()
		_flashes.clear()
		_old_paths.clear()
		_paths.clear()
		_routed.resize(0)
		_ripple_at.resize(0)
		_ripple_age.resize(0)
		_ripple_long.resize(0)
		_glows.resize(0)
		for art: Node2D in _arts:
			art.free()
		_arts.clear()
		_lamps.clear()
		return
	if _paged.is_empty():
		_page_art()
	while _types.size() <= puzzle:
		_grow()
	var fresh: bool = _types[puzzle] != type or _boards[puzzle] != board or _looks[puzzle].size() != cells.size() or cause == PuzzleLook.CAUSE_NONE
	var was: PackedByteArray = _looks[puzzle]
	_types[puzzle] = type
	_rooms[puzzle] = room
	_boards[puzzle] = board
	_cols[puzzle] = cols
	_looks[puzzle] = cells
	_goals[puzzle] = goal
	_spots[puzzle] = spots
	_solved[puzzle] = 1 if solved else 0
	_still[puzzle] = 0
	if fresh:
		# First told (laid, restored): drawn as it stands.
		var angles := PackedFloat32Array()
		var lights := PackedFloat32Array()
		var flashes := PackedFloat32Array()
		angles.resize(cells.size())
		lights.resize(cells.size())
		flashes.resize(cells.size())
		for cell in cells.size():
			angles[cell] = _angle_of_look(cells[cell])
			lights[cell] = 1.0 if (cells[cell] & PuzzleLook.LIT) != 0 else 0.0
		_angles[puzzle] = angles
		_aims[puzzle] = angles.duplicate()
		_lights[puzzle] = lights
		_flashes[puzzle] = flashes
		_old_paths[puzzle] = path
		_paths[puzzle] = path
		_routed[puzzle] = 1.0
		_ripple_age[puzzle] = -1.0
		_glows[puzzle] = 1.0 if solved else 0.0
	else:
		for cell in cells.size():
			if was[cell] != cells[cell] and PuzzleLook.piece_of(cells[cell]) == PuzzleLook.MIRROR:
				# A quarter turn on from where it stands, the same way always.
				_aims[puzzle][cell] += PI * 0.5
			if (was[cell] & PuzzleLook.LIT) != (cells[cell] & PuzzleLook.LIT):
				# A rune flipped either way, or a target lit (its ring; one going dark just fades).
				if type == PuzzleLook.RUNES or (cells[cell] & PuzzleLook.LIT) != 0:
					_flashes[puzzle][cell] = 1.0
		if path != _paths[puzzle]:
			_old_paths[puzzle] = _paths[puzzle]
			_paths[puzzle] = path
			_routed[puzzle] = 0.0
		if type == PuzzleLook.RUNES:
			_ripple_age[puzzle] = 0.0
			if cause == PuzzleLook.CAUSE_RESET:
				_ripple_at[puzzle] = spots[1] if spots.size() > 1 and spots[1] != Vector2.INF else board.get_center()
				_ripple_long[puzzle] = RESET_RIPPLE_SECONDS
			else:
				_ripple_at[puzzle] = _cell_middle(puzzle, cause)
				_ripple_long[puzzle] = RIPPLE_SECONDS
	_redraw(puzzle)


func _page_art() -> void:
	var regions: Array[Texture2D] = TexturePage.regions_of(BOARD_ART)
	for i in BOARD_ART.size():
		_paged[BOARD_ART[i]] = regions[i]


func _grow() -> void:
	_types.append(&"")
	_still.append(0)
	_rooms.append(-1)
	_boards.append(Rect2())
	_cols.append(0)
	_looks.append(PackedByteArray())
	_goals.append(PackedByteArray())
	_spots.append(PackedVector2Array())
	_solved.append(0)
	_angles.append(PackedFloat32Array())
	_aims.append(PackedFloat32Array())
	_lights.append(PackedFloat32Array())
	_flashes.append(PackedFloat32Array())
	_old_paths.append(PackedVector2Array())
	_paths.append(PackedVector2Array())
	_routed.append(1.0)
	_ripple_at.append(Vector2.ZERO)
	_ripple_age.append(-1.0)
	_ripple_long.append(RIPPLE_SECONDS)
	_glows.append(0.0)
	var puzzle: int = _arts.size()
	var art := Node2D.new()
	art.name = "Board%d" % puzzle
	var lamp := Node2D.new()
	lamp.name = "Light"
	lamp.material = _added
	art.add_child(lamp)
	art.draw.connect(_draw_board.bind(puzzle, art))
	lamp.draw.connect(_draw_light.bind(puzzle, lamp))
	_arts.append(art)
	_lamps.append(lamp)
	add_child(art)


func _cell_middle(puzzle: int, cell: int) -> Vector2:
	var cols: int = maxi(_cols[puzzle], 1)
	return _boards[puzzle].position + (Vector2(cell % cols, cell / cols) + Vector2(0.5, 0.5)) * CELL


func _spot(puzzle: int, at: int) -> Vector2:
	return _spots[puzzle][at] if at < _spots[puzzle].size() else Vector2.INF


## Puzzle `puzzle`'s altar and board, on `art`, its item (as that draws).
func _draw_board(puzzle: int, art: Node2D) -> void:
	if not is_shown(puzzle):
		return
	_art = art
	var altar: Vector2 = _spot(puzzle, 2)
	if altar != Vector2.INF:
		_art.draw_texture_rect(_paged[ALTAR], Rect2(altar + ALTAR_AT, Vector2(64.0, 48.0)), false)
		if _glows[puzzle] > 0.0:
			_art.draw_texture_rect(_paged[ALTAR_LIT], Rect2(altar + ALTAR_AT, Vector2(64.0, 48.0)), false, Color(1.0, 1.0, 1.0, _glows[puzzle]))
	if _types[puzzle] == PuzzleLook.BEAM:
		_draw_beam_board(puzzle)
	else:
		_draw_rune_grid(puzzle)


func _draw_beam_board(puzzle: int) -> void:
	var looks: PackedByteArray = _looks[puzzle]
	var half := Vector2(CELL, CELL) * 0.5
	for cell in looks.size():
		_art.draw_texture_rect(_paged[TILE], Rect2(_cell_middle(puzzle, cell) - half, Vector2(CELL, CELL)), false)
	# Row by row, so a piece's top lies over the one behind it.
	for cell in looks.size():
		var middle: Vector2 = _cell_middle(puzzle, cell)
		match PuzzleLook.piece_of(looks[cell]):
			PuzzleLook.CRYSTAL:
				_art.draw_texture_rect(_paged[CRYSTAL], Rect2(middle + TALL_AT, Vector2(32.0, 48.0)), false)
			PuzzleLook.PILLAR:
				_art.draw_texture_rect(_paged[PILLAR], Rect2(middle + TALL_AT, Vector2(32.0, 48.0)), false)
			PuzzleLook.TARGET:
				_art.draw_texture_rect(_paged[TARGET], Rect2(middle - half, Vector2(CELL, CELL)), false)
				var lit: float = _lights[puzzle][cell]
				if lit > 0.0:
					_art.draw_texture_rect(_paged[TARGET_LIT], Rect2(middle - half, Vector2(CELL, CELL)), false, Color(1.0, 1.0, 1.0, lit))
			PuzzleLook.MIRROR:
				_art.draw_texture_rect(_paged[MIRROR_BASE], Rect2(middle - half, Vector2(CELL, CELL)), false)
				_art.draw_set_transform(middle, _angles[puzzle][cell], Vector2.ONE)
				_art.draw_texture_rect(_paged[MIRROR], Rect2(-half, Vector2(CELL, CELL)), false)
				_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			PuzzleLook.FIXED:
				_art.draw_set_transform(middle, _angle_of_look(looks[cell]), Vector2.ONE)
				_art.draw_texture_rect(_paged[MIRROR_FIXED], Rect2(-half, Vector2(CELL, CELL)), false)
				_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_rune_grid(puzzle: int) -> void:
	var looks: PackedByteArray = _looks[puzzle]
	var half := Vector2(CELL, CELL) * 0.5
	var frame := Vector2(CELL, CELL) * ArtDetail.DETAIL
	for cell in looks.size():
		var rect := Rect2(_cell_middle(puzzle, cell) - half, Vector2(CELL, CELL))
		var source := Rect2(Vector2(_glyph_of(cell, maxi(_cols[puzzle], 1)), 0.0) * frame, frame)
		_art.draw_texture_rect_region(_paged[RUNE], rect, source)
		var lit: float = _lights[puzzle][cell]
		if lit > 0.0:
			_art.draw_texture_rect_region(_paged[RUNE_LIT], rect, source, Color(1.0, 1.0, 1.0, lit))
	var tablet: Vector2 = _spot(puzzle, 0)
	if tablet != Vector2.INF:
		_art.draw_texture_rect(_paged[TABLET], Rect2(tablet + TABLET_AT, Vector2(64.0, 80.0)), false)
		var goal: PackedByteArray = _goals[puzzle]
		var cols: int = maxi(_cols[puzzle], 1)
		for cell in goal.size():
			var col: int = cell % cols
			var row: int = cell / cols
			if goal[cell] != 0 and col < TABLET_SIDE and row < TABLET_SIDE:
				var socket: Vector2 = tablet + TABLET_AT + TABLET_FIRST + Vector2(col, row) * TABLET_PITCH
				_art.draw_texture_rect(_paged[TABLET_MARK], Rect2(socket - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), false)
	var reset: Vector2 = _spot(puzzle, 1)
	if reset != Vector2.INF:
		_art.draw_texture_rect(_paged[RESET], Rect2(reset - half, Vector2(CELL, CELL)), false)


## Which of the four glyphs rune `cell` of a grid `cols` wide carries: mixed so no row or column
## repeats one.
static func _glyph_of(cell: int, cols: int) -> int:
	var x: int = cell % cols
	var y: int = cell / cols
	return (x * 3 + y * 2 + (x * y) % 3) % RUNE_FRAMES


## The light added over puzzle `puzzle`'s board, on `lamp`, its item (as that draws): the beam and the
## glows of the crystal, lit targets, flipped runes, ripples and a solved room.
func _draw_light(puzzle: int, lamp: Node2D) -> void:
	if not is_shown(puzzle):
		return
	_light = lamp
	if _types[puzzle] == PuzzleLook.BEAM:
		_light_beam(puzzle)
	else:
		_light_runes(puzzle)
	var glow: float = _glows[puzzle]
	if glow > 0.0:
		var board: Rect2 = _boards[puzzle].grow(CELL)
		_glow_at(board.get_center(), maxf(board.size.x, board.size.y) * 1.2, ice[1], 0.22 * glow)
		var altar: Vector2 = _spot(puzzle, 2)
		if altar != Vector2.INF:
			_glow_at(altar + Vector2(0.0, -20.0), 80.0, ice[2], 0.35 * glow)


func _light_beam(puzzle: int) -> void:
	var looks: PackedByteArray = _looks[puzzle]
	var shimmer: float = 1.0 - SHIMMER + SHIMMER * sin(_time * SHIMMER_RATE)
	var path: PackedVector2Array = _paths[puzzle]
	var old: PackedVector2Array = _old_paths[puzzle]
	var t: float = ease(_routed[puzzle], -1.6)
	# The points the two ways share, the last of them where they part.
	var shared: int = 0
	while shared < mini(path.size(), old.size()) and path[shared].is_equal_approx(old[shared]):
		shared += 1
	if t < 1.0 and shared > 0:
		_beam_part(old, shared - 1, 1.0, shimmer * (1.0 - t))
		_beam_part(path, shared - 1, t, shimmer)
		_beam_line(path, 0, shared - 1, 1.0, shimmer)
	else:
		_beam_line(path, 0, path.size() - 1, 1.0, shimmer)
	for cell in looks.size():
		var piece: int = PuzzleLook.piece_of(looks[cell])
		if piece == PuzzleLook.CRYSTAL:
			_glow_at(_cell_middle(puzzle, cell) + Vector2(0.0, -6.0), CRYSTAL_GLOW, ice[1], 0.55 * shimmer)
		elif piece == PuzzleLook.TARGET and (_lights[puzzle][cell] > 0.0 or _flashes[puzzle][cell] > 0.0):
			var middle: Vector2 = _cell_middle(puzzle, cell)
			_glow_at(middle, TARGET_GLOW, ice[2], 0.6 * _lights[puzzle][cell])
			_ring(middle, TARGET_RING, ice[2], _flashes[puzzle][cell])
		elif piece == PuzzleLook.MIRROR and _angles[puzzle][cell] != _aims[puzzle][cell]:
			# A glint off the glass as it turns, brightest halfway.
			var turned: float = 1.0 - absf(_aims[puzzle][cell] - _angles[puzzle][cell]) / (PI * 0.5)
			_glow_at(_cell_middle(puzzle, cell), MIRROR_GLINT, ice[2], 0.7 * sin(PI * clampf(turned, 0.0, 1.0)))
	# The running light crossfades with the beam as it re-routes, never popping out and back in.
	if t < 1.0:
		_beam_pulses(old, shimmer * (1.0 - t))
	_beam_pulses(path, shimmer * t)


## Light running along the beam from the crystal: pulses every PULSE_GAP pixels, a flare at each
## mirror it strikes (its way's inner points) and at its end, each twinkling on its own beat.
func _beam_pulses(path: PackedVector2Array, strength: float) -> void:
	if path.size() < 2 or strength <= 0.0:
		return
	var offset: float = fposmod(_clock * PULSE_SPEED, PULSE_GAP)
	var walked: float = 0.0
	for at in path.size() - 1:
		var a: Vector2 = path[at]
		var b: Vector2 = path[at + 1]
		var far: float = a.distance_to(b)
		var along: float = fposmod(offset - walked, PULSE_GAP)
		while along < far:
			_glow_at(a + (b - a) * (along / far), PULSE_SIZE, ice[2], 0.5 * strength)
			along += PULSE_GAP
		walked += far
	for at in range(1, path.size()):
		var twinkle: float = 0.75 + 0.25 * sin(_clock * TWINKLE_RATE + float(at) * 1.7)
		var end: bool = at == path.size() - 1
		_glow_at(path[at], END_GLOW if end else BOUNCE_GLOW, ice[2], (0.55 if end else 0.45) * twinkle * strength)
		_star(path[at], (3.0 if end else 2.5) * twinkle, ice[2], 0.8 * twinkle * strength)


## A small four-pointed star of light at `at`, its arms `reach` pixels, its centre on a whole pixel.
func _star(at: Vector2, reach: float, colour: Color, strength: float) -> void:
	var tint: Color = colour
	tint.a = strength
	var centre: Vector2 = at.round()
	_light.draw_rect(Rect2(centre - Vector2(reach, 0.5), Vector2(reach * 2.0, 1.0)), tint)
	_light.draw_rect(Rect2(centre - Vector2(0.5, reach), Vector2(1.0, reach * 2.0)), tint)


## A ring of light spreading from `at` out to `reach` pixels as `flash` falls from 1 to 0, fading.
func _ring(at: Vector2, reach: float, colour: Color, flash: float) -> void:
	if flash <= 0.0:
		return
	var tint: Color = colour
	tint.a = 0.7 * flash
	_light.draw_arc(at, maxf(reach * (1.0 - flash * flash), 1.0), 0.0, TAU, 32, tint, 1.5, true)


## The beam along `points` from point `first` to point `last` (whole segments), drawn `share` of its
## length, at `strength`.
func _beam_line(points: PackedVector2Array, first: int, last: int, share: float, strength: float) -> void:
	if last <= first:
		return
	var length: float = 0.0
	for at in range(first, last):
		length += points[at].distance_to(points[at + 1])
	var left: float = length * share
	for at in range(first, last):
		var a: Vector2 = points[at]
		var b: Vector2 = points[at + 1]
		var far: float = a.distance_to(b)
		if left <= 0.0:
			return
		if far > left:
			b = a + (b - a) * (left / far)
		_beam_segment(a, b, strength)
		left -= far


## The beam's way from point `from` to its end, `share` of it drawn.
func _beam_part(points: PackedVector2Array, from: int, share: float, strength: float) -> void:
	_beam_line(points, from, points.size() - 1, share, strength)


func _beam_segment(a: Vector2, b: Vector2, strength: float) -> void:
	for layer in BEAM_WIDTHS.size():
		var colour: Color = ice[2] if layer == BEAM_WIDTHS.size() - 1 else ice[1]
		colour.a = BEAM_ALPHAS[layer] * strength
		_light.draw_line(a, b, colour, BEAM_WIDTHS[layer], true)


func _light_runes(puzzle: int) -> void:
	var looks: PackedByteArray = _looks[puzzle]
	for cell in looks.size():
		var lit: float = _lights[puzzle][cell]
		var flash: float = _flashes[puzzle][cell]
		if lit > 0.0 or flash > 0.0:
			var middle: Vector2 = _cell_middle(puzzle, cell)
			_glow_at(middle, RUNE_GLOW * (1.0 + flash * 0.5), ice[1], 0.2 * lit + 0.45 * flash)
			# The lit glyph's light added again over it, so it burns through the room's dim.
			var frame := Vector2(CELL, CELL) * ArtDetail.DETAIL
			var source := Rect2(Vector2(_glyph_of(cell, maxi(_cols[puzzle], 1)), 0.0) * frame, frame)
			_light.draw_texture_rect_region(RUNE_LIT, Rect2(middle - Vector2(CELL, CELL) * 0.5, Vector2(CELL, CELL)), source, Color(1.0, 1.0, 1.0, RUNE_SHINE * lit))
	# The tablet's gems glow as the lit runes do, so the goal reads as the grid's own light.
	var tablet: Vector2 = _spot(puzzle, 0)
	if tablet != Vector2.INF:
		var goal: PackedByteArray = _goals[puzzle]
		var cols: int = maxi(_cols[puzzle], 1)
		for cell in goal.size():
			var col: int = cell % cols
			var row: int = cell / cols
			if goal[cell] != 0 and col < TABLET_SIDE and row < TABLET_SIDE:
				_glow_at(tablet + TABLET_AT + TABLET_FIRST + Vector2(col, row) * TABLET_PITCH, GEM_GLOW, ice[1], 0.5)
	var age: float = _ripple_age[puzzle]
	if age >= 0.0:
		var share: float = age / _ripple_long[puzzle]
		var reach: float = CELL * (5.0 if _ripple_long[puzzle] == RESET_RIPPLE_SECONDS else 1.6) * ease(share, 0.5)
		var colour: Color = ice[2]
		colour.a = 0.5 * (1.0 - share)
		_light.draw_arc(_ripple_at[puzzle], maxf(reach, 1.0), 0.0, TAU, 40, colour, 2.5, true)
		colour.a *= 0.4
		_light.draw_arc(_ripple_at[puzzle], maxf(reach * 0.8, 1.0), 0.0, TAU, 40, colour, 6.0, true)


func _glow_at(at: Vector2, size: float, colour: Color, strength: float) -> void:
	var tint: Color = colour
	tint.a = strength
	_light.draw_texture_rect(GLOW, Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), false, tint)
