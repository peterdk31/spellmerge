extends Node2D
## The dark over a biome's rooms nobody has been in yet (connected biomes CB12, decision 30), and
## since run loop RL10 (decision 12; the owner, 2026-12-02: "Yes, dimmed") the dim over them: view
## only, nothing in the game reads it.
##
## **The dim (RL10):** a room the party has not entered is drawn, its floor, walls, props and cover,
## a shade darker and cooler: its pixels times DIM, two shades down Stone's ramp (Stone shadow over
## Stone light, docs/STYLE.md, "Palette"), by a multiply blend over its rectangle at DIM_Z (over the
## room and under the spell light, which multiplies what is under it). Whole pixels: no blur, no fade,
## no screen read of its own. What stands and lies there stays hidden one by one as before (its
## rectangle is in the `mask` while it is dim whole: foes and every body but props, lying loot,
## chests, its mist and its lights' spots), and its motes stay off (`unseen_rooms.gd`). **On first entry** the
## dim lifts from where the party came in (`_lay_lift`: the point in the room nearest the seat's
## wizard nearest it, a step in from the doorway it walked through): the room's LIFT_CELL px cells
## in bands LIFT_BAND px deep by their distance from there, each band stepping through BLOCK_SIDES'
## squares (now of DIM, not black) a frame after the band before it, so every pixel has 3 frames
## between dim and lit (Smooth).
## What stands there is drawn from the frame the lift begins, under the dim still lifting.
##
## **The void** (what is below) is now only what stays secret: a secret room not yet found
## (`KindSymbol.hidden_until_opened`, Flow's `rooms_opened`; however it is reached: by a bridge, a
## seam or a rune, which has no way at all) and the hidden way to it. Found, the room
## opens from the void into its dim by shrinking blocks, then lifts on entry as any room.
##
## What follows is the void's dark as it was before RL10, where every unvisited room was the void
## (the owner, 2026-11-19: "unseen rooms are completely covered in darkness"; 2026-11-21, hidden for
## performance before out-of-view culling existed).
##
## A room (not a walkway) is visited once the party's map says it was entered (`rooms_seen`, Flow's
## state, connected biomes CB9: a room shown on the map but never entered stays dark), so a machine
## that joins mid-run (a restore, told `again`) draws the rooms entered before it came lit, as they
## stand, never played in. An unvisited room's place is one with the void round it, and the void's
## motes drift over it as over the void (the owner, 2026-11-21: an unseen room looks like the
## background, its motes drifting about): nothing of it is drawn, and nothing over it (the owner,
## 2026-11-21, on #899): what it would cover whole is its `mask` (`unseen_mask.gd`), which every look
## asks of what it draws, so what stands there is hidden one by one (`unseen_rooms.gd`,
## `unseen_standing.gd`, the looks of what lies on a floor); and it is told to the spectacle
## (`void_covers`), which gives the void's motes off there too. Only where a neighbour's floor reaches
## into it (a bridge's end, under the room's lip once drawn) does the void's black lie, under
## everything else (`LANDING_Z`, `landing_rects`). Once visited it opens by **shrinking blocks** (docs/STYLE.md, "Smooth"): the place is cut into BLOCK px squares,
## each a black square at its middle that shrinks a stage a frame at FPS (BLOCK_SIDES: 8, 6, 4, 2,
## then none), so the room shows through a widening grid; whole pixels, never a fade or a blur. Fine
## and quick (the owner, 2026-11-20, #883: 16 px blocks at 12 fps read as a hard grid of black lines
## mid-way): 8 px blocks over `reveal_seconds()`, still 3 frames between covered and lit, and never
## more than a stage a drawn frame however slow the frame (a frame under 24 fps opens it slower). A
## stage is a tiled texture made once (the solid stage is never drawn); it lines up with the
## world's pixels, as every place stands on the 32 px grid.
##
## **A secret room's bridge** (the owner, 2026-11-20: "the bridge to a secret room is hidden until the
## secret is found"): a bridge with a secret room at an end (its kind's door `secret`,
## `KindSymbol.hidden_until_opened`) that is not opened yet (Feel's room hearing, `is_opened`: Flow's
## `rooms_opened`) is hidden whole, so it is pure void and the doorway it leaves from is the room's
## lip (its rock stands there, `LockDoors`): its rectangle is in the mask (nothing on it drawn) and
## its layout is not drawn at all (`unseen_rooms.gd`), so no black lies there either. Until found,
## the doorway looks as a socket nothing joins (the owner, 2026-12-08: "The bridge to a secret room
## should not be visible when the secret has not been found"): the room's lip whole, no floor of the
## bridge in the doorway, no black biting into the lip; only the rock's faint cracks (`lock_looks.gd`)
## hint at it. Found, it **builds** out from the room
## it hangs off (`build_of`): its BLOCK px cells in bands BAND px deep by their distance from that
## room, each band shrinking through BLOCK_SIDES a frame after the band before it, so the causeway
## lays itself toward the secret room a band a frame (3 frames and more between covered and shown for
## every pixel, whole pixels), and its layout fades in over the first band's frames (`way_shown`), so
## its floor in the doorway, short of the cells, cross-fades in over the room's lip as the rock
## breaks; then the room opens as any room, once entered. A restore or a new world draws it as it
## stands.
##
## **A hidden join between two biomes** (open-world OW11b, Feel's room hearing `is_join_hidden`, Flow's
## `world_joins_shown`) is hidden whole the same way while hidden, and builds out the same way from its
## end 0's room once shown (both its biomes' bosses down): "the bridge growing out across the dark".
##
## A child of Feel, top level (world space), its reveal's blocks over the bodies (what stands in a
## room opening is dark too as its blocks shrink) and under the screen's layers. Feel steps it once a
## frame (`step`).

const EventsScript := preload("res://core/events/events.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const VoidBackdropScript := preload("res://gameplay/feel/void_backdrop.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const KindSymbolScript := preload("res://gameplay/feel/kind_symbol.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")

## Over the bodies and the world's looks, under the labels (22) and the screen's layers.
const Z: int = 20
## The dim's z: over the room, its floor marks and cover and what lies on its floor (all hidden or
## dimmed alike), under the spell light (Spectacle.LIGHT_Z, 15: it multiplies what is under it, the
## dim included) and the motes and shots above it.
const DIM_Z: int = 14
## What an unvisited room's pixels are multiplied by: two shades down Stone's ramp, its light drawn
## as its shadow (Stone shadow #2b2840 over Stone light #7a7694, channel by channel): darker, and
## leaning to Stone's cool grey (docs/STYLE.md, "Palette").
const DIM: Color = Color(43.0 / 122.0, 40.0 / 118.0, 64.0 / 148.0, 1.0)
## The cells the dim lifts by on entry (pixels: the 32 px grid, a whole number of BLOCKs), and how
## deep a band of them lifts a frame after the band before (pixels from where the party came in).
const LIFT_CELL: int = 32
const LIFT_BAND: float = 64.0
## Frames a second it lightens at.
const FPS: float = 24.0
## The side of the blocks a room's dark opens by (pixels; a whole number of them on the 32 px grid).
const BLOCK: int = 8
## Each stage's black square at a block's middle, from lit (0) to unvisited (the last: BLOCK, solid).
const BLOCK_SIDES: PackedInt32Array = [0, 2, 4, 6, 8]
## A stage's side in the picture of them all: the largest cell drawn from it.
const STAGE_SIDE: int = LIFT_CELL
## How deep a band of a secret room's bridge builds in at a time (pixels from the room it leaves).
const BAND: float = 32.0
## The black over a neighbour's floor in what it covers whole (`_landing_rects`): over the pieces'
## floors (`RoomBase.FLOOR_Z` and the layers on it, under 0) and under every body, look and mote,
## which are hidden there one by one (`mask`), so the void's motes drift over it as over the void.
const LANDING_Z: int = 0
## A bridge's build when hidden (none of it shown).
const HIDDEN: int = -1
## How far out of the room it leaves a hidden bridge's dark begins (pixels past the socket: the
## room's lip there is held within it, `PieceShape.LANDING`).
const LANDING: float = PieceShape.LANDING

## A room's level in `rooms_seen` once it was entered (0 unseen, 1 only shown on the map).
const ENTERED: int = 2
## The dark: the void's black.
const DARK: Color = VoidBackdropScript.COLOUR

## The pieces (Feel's room hearing: which places are walkways).
var pieces: RoomHearingScript = null
## The places near what this machine shows (Feel's, `near_places.gd`; null: every place is near). A
## near place's dark and dim step at FPS as below; a far one's only on its turn (once in
## `NearPlaces.EVERY` frames), a stage a turn, so a world's far rooms cost a frame almost nothing (the
## owner, 2026-12-13: "Far away rooms should not impact performance"). A place that comes near steps
## on from the stage it stands at, a stage a frame at most: nothing jumps (docs/STYLE.md, "Smooth").
var near_places: NearPlacesScript = null
## Where nothing is drawn now (what it covers whole: `void_covers`), which every look asks of what
## it draws (`unseen_mask.gd`). Read only.
var mask: UnseenMaskScript = UnseenMaskScript.new()

## By place: its rectangle, whether it is a room, the stage drawn (0 lit ... the last).
var _rects: Array[Rect2] = []
var _room: PackedByteArray = PackedByteArray()
var _stage: PackedInt32Array = PackedInt32Array()
## The party's map as told last (`rooms_seen`: by room number, which is its place's), and whether it
## was told again after a restore (drawn as it stands at the next step).
var _seen: PackedByteArray = PackedByteArray()
## Settled (the performance pass of 2026-12-14, "work only on change"): the far places' turns
## (`NearPlaces.turn`, a bit each) on which no place was found changing since what the places want
## last changed (`_quiet_key`: the rooms told and the party's map told, `_seen_told`). With every turn
## quiet, nothing changes until those do, and `step` looks at no place. A test sets
## `asks_every_frame` to look every frame as before.
var _seen_told: int = 0
var _quiet_key: int = -1
var _quiet_turns: int = 0
var asks_every_frame: bool = false
var _as_stands: bool = false
var _textures: Array[ImageTexture] = []
## Every stage in one picture (`stages_texture`), the void's black and the dim.
var _dark_stages: ImageTexture = null
var _dim_stages: ImageTexture = null
## By place: whether it is a secret room (a hidden way's far end: the void until opened).
var _secret_room: PackedByteArray = PackedByteArray()
## By place (rooms only): its dim's lift (HIDDEN: dim whole; else frames since it began, up to
## `_lift_at`: lit), its LIFT_CELL cells' bands and how many columns of them.
var _lift: PackedInt32Array = PackedInt32Array()
var _lift_at: PackedInt32Array = PackedInt32Array()
var _lift_bands: Array[PackedInt32Array] = []
var _lift_columns: PackedInt32Array = PackedInt32Array()
## What the mask hides, by place: what the void covers, and each room dim whole (written in place).
var _hidden_rects: Array[Rect2] = []
## The actor table's view this frame (`step`; null: none), for where the party came in, and its ids.
var _table: ActorsView = null
var _ids: PackedInt32Array = PackedInt32Array()
var _dim: Node2D = null
## By place (bridges only; -1 elsewhere): the room its secret room is (-1: none), what its dark
## covers (`_covers`: the bridge's rectangle short of the room it leaves), its build (HIDDEN, or
## frames since it was found, up to `_built_at`) and its cells' bands.
var _secret_of: PackedInt32Array = PackedInt32Array()
## By place: 1 for a hidden join between two biomes laid as such (open-world OW11b), and the joins'
## telling again laid last (`RoomHearing.joins_again`).
var _join_way: PackedByteArray = PackedByteArray()
var _laid_joins: int = -1
var _covers: Array[Rect2] = []
var _build: PackedInt32Array = PackedInt32Array()
var _built_at: PackedInt32Array = PackedInt32Array()
var _bands: Array[PackedInt32Array] = []
## The room hearing's `done_again` read last (a restore: drawn as it stands).
var _read_again: int = 0
## What it covers whole now, one rectangle a place (`void_covers`; none: an empty one): the void shows
## there, so the void's motes are given off over them too (the owner, 2026-11-21). The one
## array, sized with the places and written in place only when a stage changes; how many times it
## was (`void_changes`).
var _void_rects: Array[Rect2] = []
var _void_changes: int = 0
var _laid_places: int = -1
var _laid_world: int = -1
var _clock: float = 0.0
## Where a neighbour's floor reaches into what it covers whole (each bridge's end inside an unvisited
## room's rectangle, under the room's lip once it is drawn): those pieces are drawn, so the void's
## black lies over them there, under everything else (`LANDING_Z`), written with the covers
## (`_changed`), drawn by `_landings`. Never over a hidden secret way: its layout is not drawn, and a
## black there would bite into the lip of the room it leaves, round its doorway.
var _landing_rects: Array[Rect2] = []
var _landings: Node2D = null


func _ready() -> void:
	top_level = true
	z_index = Z
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for stage in BLOCK_SIDES.size():
		_textures.append(block_texture(BLOCK_SIDES[stage]))
	_landings = Node2D.new()
	_landings.name = "Landings"
	_landings.z_as_relative = false
	_landings.z_index = LANDING_Z
	_landings.draw.connect(_draw_landings)
	add_child(_landings)
	_dark_stages = stages_texture(DARK, Color(0, 0, 0, 0))
	_dim_stages = stages_texture(DIM, Color.WHITE)
	_dim = Node2D.new()
	_dim.name = "Dim"
	_dim.z_as_relative = false
	_dim.z_index = DIM_Z
	_dim.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_dim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var multiply := CanvasItemMaterial.new()
	multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_dim.material = multiply
	_dim.draw.connect(_draw_dim)
	add_child(_dim)


## How long a room's dark takes to open, from covered to lit (seconds): a stage a frame at FPS.
static func reveal_seconds() -> float:
	return float(BLOCK_SIDES.size() - 1) / FPS


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.rooms_seen, _on_rooms_seen)


## A BLOCK × BLOCK texture to tile, a black square of side `side` at its middle (null for none, and
## for a solid block: that stage is drawn as a plain rectangle).
static func block_texture(side: int) -> ImageTexture:
	if side <= 0 or side >= BLOCK:
		return null
	var image := Image.create(BLOCK, BLOCK, false, Image.FORMAT_RGBA8)
	var low: int = (BLOCK - side) / 2
	for y in BLOCK:
		for x in BLOCK:
			var inside: bool = x >= low and x < low + side and y >= low and y < low + side
			image.set_pixel(x, y, DARK if inside else Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(image)


## Every stage side by side, each STAGE_SIDE square: BLOCK px blocks, a `block`-coloured square of the
## stage's side at each one's middle on `ground`.
static func stages_texture(block: Color, ground: Color) -> ImageTexture:
	var image := Image.create(STAGE_SIDE * BLOCK_SIDES.size(), STAGE_SIDE, false, Image.FORMAT_RGBA8)
	image.fill(ground)
	# The nearest colour a picture holds (it cuts off what is over a 255th), as a plain rectangle's is.
	var nearest := Color8(roundi(block.r * 255.0), roundi(block.g * 255.0), roundi(block.b * 255.0), roundi(block.a * 255.0))
	for stage in BLOCK_SIDES.size():
		var side: int = BLOCK_SIDES[stage]
		var low: int = (BLOCK - side) / 2
		for y in range(0, STAGE_SIDE, BLOCK):
			for x in range(0, STAGE_SIDE, BLOCK):
				image.fill_rect(Rect2i(stage * STAGE_SIDE + x + low, y + low, side, side), nearest)
	return ImageTexture.create_from_image(image)


## How many places it knows, and place `place`'s stage (0 lit ... BLOCK_SIDES.size() - 1; -1: none).
func places() -> int:
	return _rects.size()


func stage_of(place: int) -> int:
	return _stage[place] if place >= 0 and place < _stage.size() else -1


## The dark pixels of a block's BLOCK × BLOCK drawn over place `place` now (BLOCK × BLOCK: covered).
func dark_of(place: int) -> int:
	var stage: int = stage_of(place)
	return BLOCK_SIDES[stage] * BLOCK_SIDES[stage] if stage >= 0 else 0


## The rectangle place `place`'s dark covers whole, the void (a secret room's while not found, its
## bridge's while hidden; none else).
func covered_of(place: int) -> Rect2:
	var stage: int = stage_of(place)
	if stage >= 0 and BLOCK_SIDES[stage] >= BLOCK:
		return _rects[place]
	return _covers[place] if build_of(place) == HIDDEN else Rect2()


## Whether room `place` is covered whole by the void now (a secret room not found, or its reveal
## not begun): nothing of it is drawn (unseen_rooms.gd switches its own drawing off; what stands in
## it is hidden by the `mask`). A secret room's hidden bridge is not (its hidden part is a part of
## its place).
func covers_whole(place: int) -> bool:
	var stage: int = stage_of(place)
	return stage >= 0 and BLOCK_SIDES[stage] >= BLOCK


## Whether room `place` is dim whole now (not entered, its lift not begun): drawn dimmed, what
## stands and lies there hidden by the `mask`.
func is_dim(place: int) -> bool:
	return place >= 0 and place < _lift.size() and _room[place] != 0 and _lift[place] == HIDDEN


## Room `place`'s lift (HIDDEN while dim whole, else frames since it began, `lift_at` once lit); 0
## for any other place.
func lift_of(place: int) -> int:
	return _lift[place] if place >= 0 and place < _lift.size() else 0


## The lift at which room `place` is lit (0 for any other place, and for a room lit as it stands).
func lift_at(place: int) -> int:
	return _lift_at[place] if place >= 0 and place < _lift_at.size() else 0


## The dim's stage at world point `at` of room `place` now (0 lit ... the last: dim).
func dim_stage_at(place: int, at: Vector2) -> int:
	if place < 0 or place >= _lift.size() or _room[place] == 0 or not _rects[place].has_point(at):
		return 0
	var last: int = BLOCK_SIDES.size() - 1
	if _lift[place] == HIDDEN:
		return last
	var bands: PackedInt32Array = _lift_bands[place]
	var cell: Vector2i = Vector2i(((at - _rects[place].position) / float(LIFT_CELL)).floor())
	var index: int = cell.y * _lift_columns[place] + cell.x
	if index < 0 or index >= bands.size():
		return 0
	return clampi(last - (_lift[place] - bands[index]), 0, last)


## Bridge `place`'s build (a secret room's bridge: HIDDEN, or frames since found, `built_at` once
## whole); 0 for any other place.
func build_of(place: int) -> int:
	return _build[place] if place >= 0 and place < _build.size() else 0


## The build at which secret room bridge `place` is whole (0 for any other place).
func built_at(place: int) -> int:
	return _built_at[place] if place >= 0 and place < _built_at.size() else 0


## How much of secret room bridge `place`'s layout is drawn (0: none, while hidden; 1: whole, and for
## any other place): found, it fades in over its build's first frames, as its nearest band's cells
## open (`BLOCK_SIDES`), so its floor in the doorway, inside the room's lip where the dark's cells stop
## short (LANDING), cross-fades in over that lip as the rock breaks, never in one jump (Smooth).
func way_shown(place: int) -> float:
	if place < 0 or place >= _secret_of.size() or _secret_of[place] < 0:
		return 1.0
	var build: int = _build[place]
	if build == HIDDEN:
		return 0.0
	var frames: int = BLOCK_SIDES.size() - 1
	return float(mini(build, frames)) / float(frames)


## The dark stage of the cell of bridge `place` at world point `at` now (0 shown ... the last).
func cell_stage_at(place: int, at: Vector2) -> int:
	if place < 0 or place >= _rects.size() or _secret_of[place] < 0:
		return 0
	var cover: Rect2 = _covers[place]
	if not cover.has_point(at):
		return 0
	var cell: Vector2i = Vector2i(((at - cover.position) / float(BLOCK)).floor())
	var columns: int = ceili(cover.size.x / float(BLOCK))
	var bands: PackedInt32Array = _bands[place]
	var index: int = cell.y * columns + cell.x
	return _cell_stage(place, bands[index]) if index >= 0 and index < bands.size() else 0


## A cell of band `band` of bridge `place`: its dark stage at the bridge's build now.
func _cell_stage(place: int, band: int) -> int:
	var last: int = BLOCK_SIDES.size() - 1
	if _build[place] == HIDDEN:
		return last
	return clampi(last - (_build[place] - band), 0, last)


func _on_rooms_seen(seen: PackedByteArray, again: bool) -> void:
	_seen = seen
	_seen_told += 1
	_as_stands = _as_stands or again


## Once a frame, `delta` real seconds on, from `grid` (null: no places) and the actor table's view
## `table` (null: none; where the party came in from, for a lift): the places read again for a new
## biome, and each room's dark and dim stepped toward what the party's map wants at FPS (drawn as it
## stands after a restore).
func step(delta: float, grid: RoomGrid, table: ActorsView = null) -> void:
	_table = table
	var places: int = grid.places() if grid != null else 0
	if places != _laid_places or _laid_world != _world_now() or (pieces != null and _laid_joins != pieces.joins_again()):
		_lay(grid, places)
		_quiet_turns = 0
	var again: int = pieces.done_again() if pieces != null else 0
	if again != _read_again:
		# Told again after a restore (the rooms opened among them): drawn as it stands.
		_read_again = again
		_as_stands = true
	if _as_stands:
		_as_stands = false
		_quiet_turns = 0
		for place in _rects.size():
			_stage[place] = _wanted(place)
			_build[place] = _build_wanted(place)
			_lift_as_stands(place)
		_changed()
	if _rects.is_empty():
		return
	if near_places != null and near_places.near.size() == _rects.size():
		var key: int = (pieces.told() if pieces != null else 0) * 1000003 + _seen_told
		if key != _quiet_key:
			_quiet_key = key
			_quiet_turns = 0
		if not asks_every_frame and _quiet_turns == (1 << NearPlacesScript.EVERY) - 1:
			_clock = 0.0
			return
		if _step_near_first(delta):
			_quiet_turns = 0
		else:
			_quiet_turns |= 1 << near_places.turn
		return
	if not is_moving():
		_clock = 0.0
		return
	_clock += delta
	var change: float = 1.0 / FPS
	if _clock >= change:
		# At most a stage a drawn frame: a slow frame never skips one (Smooth's 3 frames between).
		_clock = minf(_clock - change, change)
		advance()


## `step`'s stages with `near_places`: each far place on its turn a stage on, when it still changes;
## the near places at FPS, as every place without it. Walks the near places and a share of the far
## ones a frame, never every place. True when a place looked at still changes.
func _step_near_first(delta: float) -> bool:
	var moved: bool = false
	var near: PackedByteArray = near_places.near
	for place in range(near_places.turn, _rects.size(), NearPlacesScript.EVERY):
		if near[place] == 0 and _moving(place):
			_advance_place(place)
			moved = true
	var listed: PackedInt32Array = near_places.near_list
	var count: int = near_places.near_count
	var near_moving: bool = false
	for at in count:
		if _moving(listed[at]):
			near_moving = true
			break
	if not near_moving:
		_clock = 0.0
	else:
		_clock += delta
		var change: float = 1.0 / FPS
		if _clock >= change:
			# At most a stage a drawn frame: a slow frame never skips one (Smooth's 3 frames between).
			_clock = minf(_clock - change, change)
			for at in count:
				_advance_place(listed[at])
			moved = true
	if moved:
		_changed()
	return moved or near_moving


## True while a room's dark or dim still changes, or a secret room's bridge still builds.
func is_moving() -> bool:
	for place in _rects.size():
		if _moving(place):
			return true
	return false


## True while place `place`'s dark or dim still changes, or its secret room's bridge still builds.
func _moving(place: int) -> bool:
	return _stage[place] != _wanted(place) or _build[place] != _build_wanted(place) or _lifting(place)


## Whether room `place`'s dim is not yet what the party's map wants.
func _lifting(place: int) -> bool:
	if _room[place] == 0:
		return false
	if _dim_wanted(place):
		return _lift[place] != HIDDEN
	return _lift[place] == HIDDEN or _lift[place] < _lift_at[place]


## One stage of every change (a frame at FPS): a bridge found builds a band on, one hidden again (a
## new world's) is covered at once.
func advance() -> void:
	for place in _rects.size():
		_advance_place(place)
	_changed()


## One stage of place `place`'s change (`advance`'s, for one place).
func _advance_place(place: int) -> void:
	_stage[place] += signi(_wanted(place) - _stage[place])
	var wanted: int = _build_wanted(place)
	# Frames since found: the first frame after it is frame 1 (its nearest band a stage in).
	_build[place] = HIDDEN if wanted == HIDDEN else mini(maxi(_build[place], 0) + 1, wanted)
	_advance_lift(place)


## One frame of room `place`'s dim: entered, it lifts a band on (its bands laid from where the party
## came in on the first frame); one dim again (a new world's) is dim whole at once.
func _advance_lift(place: int) -> void:
	if _room[place] == 0:
		return
	if _dim_wanted(place):
		_lift[place] = HIDDEN
		return
	if _lift[place] == HIDDEN:
		_lay_lift(place)
		_lift[place] = 0
	# Frames since entered: the first frame after it is frame 1 (its nearest band a stage in).
	_lift[place] = mini(_lift[place] + 1, _lift_at[place])


## Room `place`'s dim as it stands (a new world, a restore): dim whole, or lit.
func _lift_as_stands(place: int) -> void:
	_lift[place] = HIDDEN if _room[place] != 0 and _dim_wanted(place) else 0
	_lift_at[place] = 0
	_lift_bands[place] = PackedInt32Array()


## Room `place`'s cells' bands for its lift, from where the party came in: the point in its rectangle
## nearest the seat's wizard nearest it (its middle with none): by the doorway just walked through,
## the wizard a step or two in.
func _lay_lift(place: int) -> void:
	var rect: Rect2 = _rects[place]
	var from: Vector2 = rect.get_center()
	var nearest: float = INF
	if _table != null and _table.alive():
		var open: int = _table.open_ids(_ids)
		for at in open:
			var id: int = _ids[at]
			if _table.seat_of(id) < 0:
				continue
			var body := _table.node_of(id) as Node2D
			if body == null:
				continue
			var drawn: Vector2 = _table.place_of(body)
			var point: Vector2 = drawn.clamp(rect.position, rect.end)
			var away: float = point.distance_squared_to(drawn)
			if away < nearest:
				nearest = away
				from = point
	var columns: int = ceili(rect.size.x / float(LIFT_CELL))
	var rows: int = ceili(rect.size.y / float(LIFT_CELL))
	var bands: PackedInt32Array = _lift_bands[place]
	bands.resize(columns * rows)
	var most: int = 0
	for y in rows:
		for x in columns:
			var middle: Vector2 = rect.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * float(LIFT_CELL)
			var band: int = floori((absf(middle.x - from.x) + absf(middle.y - from.y)) / LIFT_BAND)
			bands[y * columns + x] = band
			most = maxi(most, band)
	_lift_bands[place] = bands
	_lift_columns[place] = columns
	_lift_at[place] = most + BLOCK_SIDES.size() - 1


## A secret room's bridge's build wanted: HIDDEN while its room is not opened, else whole.
func _build_wanted(place: int) -> int:
	if _secret_of[place] < 0:
		return 0
	if _join_way[place] != 0:
		return HIDDEN if pieces != null and pieces.is_join_hidden(place) else _built_at[place]
	return _built_at[place] if pieces != null and pieces.is_opened(_secret_of[place]) else HIDDEN


## Room `place`'s void wanted: the darkest stage for a secret room not found (nor entered), else none.
func _wanted(place: int) -> int:
	if _room[place] == 0 or _entered(place) or _secret_room[place] == 0:
		return 0
	return 0 if pieces != null and pieces.is_opened(place) else BLOCK_SIDES.size() - 1


## Whether room `place`'s dim is wanted: a room the party's map has not entered.
func _dim_wanted(place: int) -> bool:
	return _room[place] != 0 and not _entered(place)


func _entered(place: int) -> bool:
	return place < _seen.size() and _seen[place] >= ENTERED


## A new biome's places, every room dark but those entered already (drawn as it stands: a new world
## is never played in).
func _lay(grid: RoomGrid, places: int) -> void:
	_laid_places = places
	_laid_world = _world_now()
	_rects.clear()
	_bands.clear()
	_room.resize(places)
	_stage.resize(places)
	_secret_of.resize(places)
	_secret_of.fill(-1)
	_join_way.resize(places)
	_join_way.fill(0)
	_laid_joins = pieces.joins_again() if pieces != null else 0
	_covers.clear()
	_build.resize(places)
	_built_at.resize(places)
	_built_at.fill(0)
	_secret_room.resize(places)
	_secret_room.fill(0)
	_lift.resize(places)
	_lift_at.resize(places)
	_lift_at.fill(0)
	_lift_columns.resize(places)
	_lift_columns.fill(0)
	_lift_bands.clear()
	_read_again = pieces.done_again() if pieces != null else 0
	for place in places:
		_rects.append(grid.place_rect(place))
		_room[place] = 0 if pieces != null and pieces.is_walkway(place) else 1
		if _room[place] != 0 and pieces != null and KindSymbolScript.hidden_until_opened(pieces.kind_of(place)):
			_secret_room[place] = 1
		_lift_bands.append(PackedInt32Array())
	for place in places:
		_bands.append(PackedInt32Array())
		_covers.append(Rect2())
		if _room[place] == 0:
			_lay_secret_bridge(place)
		_build[place] = _build_wanted(place)
	for place in places:
		_stage[place] = _wanted(place)
		_lift_as_stands(place)
	_changed()


## The rectangles the dark covers whole now, by place (each secret room's not found, each hidden
## secret room's bridge's: `covered_of`; an empty one for a place it does not), where it is the
## void itself: nothing is drawn there (`mask`) and the spectacle gives the void's motes off over them
## (`Spectacle.void_air`, `void_pool`). The same array every call, written in place when a stage
## changes (`void_changes` counts the writes); read only.
func void_covers() -> Array[Rect2]:
	return _void_rects


func void_changes() -> int:
	return _void_changes


## A stage changed: drawn again, and what it covers whole read again (in place: nothing is made).
## The mask hides the void's covers and each room dim whole.
func _changed() -> void:
	if _void_rects.size() != _rects.size():
		_void_rects.resize(_rects.size())
		_hidden_rects.resize(_rects.size())
	for place in _rects.size():
		_void_rects[place] = covered_of(place)
		_hidden_rects[place] = _rects[place] if is_dim(place) and not _void_rects[place].has_area() else _void_rects[place]
	_void_changes += 1
	mask.lay(_hidden_rects, _void_rects)
	_lay_landings()
	queue_redraw()
	if _dim != null:
		_dim.queue_redraw()


## The neighbours' floors in what it covers whole, from the covers now (in place).
func _lay_landings() -> void:
	_landing_rects.clear()
	for place in _rects.size():
		if covers_whole(place):
			for other in _rects.size():
				if _room[other] == 0:
					var inside: Rect2 = _rects[place].intersection(_rects[other])
					if inside.has_area():
						_landing_rects.append(inside)
	if _landings != null:
		_landings.queue_redraw()


## The rectangles of black under everything over the neighbours' floors (for tests).
func landing_rects() -> Array[Rect2]:
	return _landing_rects


func _draw_landings() -> void:
	for rect in _landing_rects:
		_landings.draw_rect(rect, DARK)


## Bridge `place`, when a secret room stands at an end (its real ends, as Flow put them on its layout:
## the room hearing's `secret_end`): that room, what its dark covers (the bridge's rectangle, its
## edge on the room it leaves pulled back to LANDING px out of that room's socket, so the black never
## bites into that room's slab or lip round the doorway, and the doorway is the room's lip), and each
## BLOCK px cell's band (its distance from that socket, along and across, in BAND steps: a corner
## walkway builds round its turn).
func _lay_secret_bridge(place: int) -> void:
	var secret_end: int = pieces.secret_end(place) if pieces != null else -1
	if secret_end < 0 and pieces != null and pieces.is_join_hidden(place):
		# A hidden join between biomes: built out from its end 0's room once shown.
		secret_end = 1
		_join_way[place] = 1
	if secret_end < 0:
		return
	_secret_of[place] = pieces.end_room(place, secret_end)
	var from: int = 1 - secret_end
	var at: Vector2 = pieces.end_at(place, from)
	var cover: Rect2 = _rects[place]
	match pieces.end_facing(place, from):
		RoomSocket.Facing.NORTH:
			cover.end = Vector2(cover.end.x, minf(cover.end.y, at.y - LANDING))
		RoomSocket.Facing.SOUTH:
			cover = Rect2(Vector2(cover.position.x, maxf(cover.position.y, at.y + LANDING)), Vector2(cover.size.x, cover.end.y - maxf(cover.position.y, at.y + LANDING)))
		RoomSocket.Facing.EAST:
			cover = Rect2(Vector2(maxf(cover.position.x, at.x + LANDING), cover.position.y), Vector2(cover.end.x - maxf(cover.position.x, at.x + LANDING), cover.size.y))
		RoomSocket.Facing.WEST:
			cover.end = Vector2(minf(cover.end.x, at.x - LANDING), cover.end.y)
	_covers[place] = cover
	var columns: int = ceili(cover.size.x / float(BLOCK))
	var rows: int = ceili(cover.size.y / float(BLOCK))
	var bands := PackedInt32Array()
	bands.resize(columns * rows)
	var most: int = 0
	for y in rows:
		for x in columns:
			var middle: Vector2 = cover.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * float(BLOCK)
			var band: int = floori((absf(middle.x - at.x) + absf(middle.y - at.y)) / BAND)
			bands[y * columns + x] = band
			most = maxi(most, band)
	_bands[place] = bands
	_built_at[place] = most + BLOCK_SIDES.size() - 1


func _draw() -> void:
	for place in _rects.size():
		if _secret_of[place] >= 0 and _build[place] < _built_at[place]:
			_draw_bridge(place)
			continue
		var stage: int = _stage[place]
		# Covered whole, nothing is drawn: what the room holds is hidden one by one (`mask`), and the
		# void shows through.
		if stage <= 0 or BLOCK_SIDES[stage] >= BLOCK:
			continue
		var texture: ImageTexture = _textures[stage] if stage < _textures.size() else null
		if texture != null:
			draw_texture_rect(texture, _rects[place], true)


## The dim over each room not entered: its rectangle whole, or its cells as it lifts (multiplied).
func _draw_dim() -> void:
	var last: int = BLOCK_SIDES.size() - 1
	for place in _rects.size():
		if _room[place] != 0 and _lift[place] == HIDDEN and not covers_whole(place):
			_dim.draw_rect(_rects[place], DIM)
	for place in _rects.size():
		var lift: int = _lift[place]
		if _room[place] == 0 or lift == HIDDEN or lift >= _lift_at[place] or covers_whole(place):
			continue
		var rect: Rect2 = _rects[place]
		var columns: int = _lift_columns[place]
		var bands: PackedInt32Array = _lift_bands[place]
		for index in bands.size():
			var stage: int = clampi(last - (lift - bands[index]), 0, last)
			if stage > 0:
				_draw_cell(_dim, _dim_stages, stage, Rect2(rect.position + Vector2(index % columns, index / columns) * float(LIFT_CELL), Vector2(LIFT_CELL, LIFT_CELL)).intersection(rect))


## `cell` (at most STAGE_SIDE square) at stage `stage`, out of the picture of every stage: cells of
## all stages are one draw call, where a plain rectangle beside a texture's is one each.
static func _draw_cell(on: Node2D, stages: Texture2D, stage: int, cell: Rect2) -> void:
	on.draw_texture_rect_region(stages, cell, Rect2(Vector2(stage * STAGE_SIDE, 0.0), cell.size))


## A secret room's bridge: whole while hidden, else cell by cell as it builds.
func _draw_bridge(place: int) -> void:
	var rect: Rect2 = _covers[place]
	if _build[place] == HIDDEN:
		return
	var columns: int = ceili(rect.size.x / float(BLOCK))
	var bands: PackedInt32Array = _bands[place]
	for index in bands.size():
		var stage: int = _cell_stage(place, bands[index])
		if stage <= 0:
			continue
		var cell := Rect2(rect.position + Vector2(index % columns, index / columns) * float(BLOCK), Vector2(BLOCK, BLOCK)).intersection(rect)
		_draw_cell(self, _dark_stages, stage, cell)


## The world laid last (Feel's room hearing's count; 0 without it).
func _world_now() -> int:
	return pieces.world() if pieces != null else 0
