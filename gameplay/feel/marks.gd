extends Node2D
## Floor marks (docs/milestones/spell-spectacle.md, P2): the room's mark layer, a texture over the
## floor and under every body that cues stamp scorches, cracks and frost into and that is never
## cleared until the room ends. A stamp is drawn once, the frame it lands, and then costs
## nothing: a frame with no new stamps renders nothing.
##
## **The layer** covers the room's bounds (the projectile manager's `bounds()`) at DETAIL texels a
## world pixel each way (the art's detail, ArtDetail; ART3: the stamps are placed in world pixels
## and worked out at art pixels, and shown at 1 / DETAIL). **It is cut into tiles** (the owner's
## report of 2026-12-14, the hub with many marks; the orchestrator's decision of 2026-12-14): squares
## of TILE world pixels (TILE x DETAIL texels) from the layer's corner, the last row and column cut
## to the layer. Each tile is a `SubViewport` of its own with `CLEAR_MODE_NEVER` and
## `UPDATE_DISABLED`; a frame with stamps in it sets `UPDATE_ONCE`, so it renders that frame alone.
## Its canvas is the layer's, scaled by DETAIL and moved by the tile's corner (`_tile_canvas`), so a
## stamp's row is the same in every tile and the shader works each texel out from the layer's
## world pixels alone: a stamp across a tile's edge is drawn into each tile it reaches and the
## halves meet with no seam (`test_marks.gd`, `test_a_stamp_across_a_tile_edge_is_seamless`). Each
## tile's texture is shown by its own `Sprite2D` at its corner, at `z` (Feel's MARK_Z: over the
## room's floor, which is at `RoomBase.FLOOR_Z`, and under the bodies at 0), culled by Godot out of
## the view.
##
## **A tile is made when its first mark lands** (ART3 part 4, the orchestrator's decision of
## 2026-11-27, and the tiles of 2026-12-14): `enter` and `enter_places` only say where each layer
## lies and what masks it; the frame a stamp first reaches a tile, `step` makes its viewport, sprite
## and batch (`_make_tile`), cleared, and draws into it; a layer's mask is made with its first tile.
## So the video memory and the fill are only the marked tiles', never the whole room's (the hub's
## one 3328 x 2304 target, 58.5 MB from its first mark, was the first cost). Once made a tile is
## kept: a single room's tiles are kept for the next room of its size, and a new biome frees the
## last one's layers (`enter_places`); a room left and come back to shows the marks it was left with.
##
## **A sprite shows only the marked part of its tile** (the owner's report of 2026-12-14): its region
## is the box of every stamp drawn into the tile since its last wipe (`marked`), grown as each lands,
## and a tile wiped shows nothing (hidden). The texels outside it are clear, so the picture is the
## same. An idle frame costs the same however many marks lie: a sprite a marked tile in view, its
## region, no render (`tests/gameplay/feel/test_marks.gd`, `tests/benchmark/hub_marks.gd`).
##
## **A biome's layers, one a room** (the performance pass, the owner's decision of 2026-11-20;
## `enter_places`): a biome is laid out over a world far bigger than a room, so each of its places
## (each room and bridge of the grid, `RoomGrid.place_rect`) has a layer of its own, its tiles,
## material and mask, the size of its place (at most MAX_SIDE each way, past any room): a view draws
## only the tiles it shows (a sprite out of the view is culled), and no layer is a world wide. A
## stamp is drawn into every layer its circle reaches, and each layer draws only the floor its own
## place holds (`place_at`, the grid's rule: a bridge's lip over a room's edge is the
## bridge's), masked as the walls are, so a mark across a mouth is one mark, drawn once.
##
## **Stamps** go into a queue (`stamp`); `step`, once a frame, writes up to STAMPS_PER_FRAME of
## them into the batch inside each tile they reach (made by `Batches.multimesh()`), drawn by
## `gameplay/feel/mark.gdshader`, and the rest wait for the next frame (a flood is spread over
## frames, never dropped, up to PENDING_MAX waiting; past that a stamp is left out and counted).
## A batch shows only the rows of its frame (`visible_instance_count`), so a later render
## (another frame's stamps, a clear) never draws them twice.
##
## **Kinds are data** (`MarkKind`, content/marks): their forms and numbers go to the shader as
## `kind_form` and `kind_colour`, so a new mark is a new file. **Colours are never here:** the
## floor's are the room's own art (`set_floor_colors`, from `RoomBase.floor_colors`), a spell's the
## shot's own ramp, picked in the shader as the motes pick theirs (`Motes.spell_source`).
##
## **Off the walls:** the stamp shader is clipped by the walls and the holes (`floor_mask`, one texel a
## wall cell of the projectile manager's grid, `set_walls`, and its holes, hub rework HR-H2: no mark
## over a hole), built once a room.
##
## **Settled motes** (P2b): a mote of a kind that settles (`MoteKind.settles`) is handed over when
## it is thrown, with where and when it comes to rest (`settle`, from `Motes.mote_land`). It waits
## in a wheel of SETTLE_SLOTS time slots, each SETTLE_SLOT long, and is stamped once its slot is
## past (never before it lies still; up to a slot late, under the still mote). At most
## SETTLED_PER_FRAME are stamped a frame and at most SETTLE_SLOT_ROWS wait in a slot; the rest
## just fade with their motes (`settles_faded`). A settle may carry its mote's serial: once the
## motes say that mote is gone (`forget_settles_before`, the ring wrote over it before it rested)
## it fades too, so no mark is left where nothing was seen to land. Their colours, and a surface's (`surface`), are
## the ramp table's that the motes use (`set_ramp_table`).

const SHADER: Shader = preload("res://gameplay/feel/mark.gdshader")
const CrackTreeScript := preload("res://core/projectiles/crack_tree.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const RectBuckets := preload("res://core/base/rect_buckets.gd")

## Floats in a row: the transform (8), the colour (4) and the custom data (4).
const DRAW_STRIDE: int = 16
## The most stamps drawn in one frame (the batch's rows); more wait for the next.
const STAMPS_PER_FRAME: int = 512
## The most stamps waiting at once; past that a new one is left out (`left_out`).
const PENDING_MAX: int = STAMPS_PER_FRAME * 8
## The most kinds the shader holds (its `kind_form` and `kind_colour` arrays).
const MAX_KINDS: int = 16
## What a row's colour channels are divided by (the shader's KIND_CODE and SOURCE_CODE).
const KIND_CODE: float = 16.0
const SOURCE_CODE: float = 128.0
## Settled motes stamped in one frame at most; the rest fade with their motes.
const SETTLED_PER_FRAME: int = 512
## The settle wheel: its slots' length (s), how many (past Motes.LIFE_MAX), the most a slot holds
## and the floats a settled mote takes (where, its kind, its source, its core colour).
const SETTLE_SLOT: float = 1.0 / 30.0
const SETTLE_SLOTS: int = 128
const SETTLE_SLOT_ROWS: int = 256
const SETTLE_STRIDE: int = 8
## Texels a world pixel each way (the art's detail: ArtDetail.DETAIL, the shader's ART_DETAIL).
const DETAIL: int = ArtDetail.DETAIL
## The longest side of a layer, in world pixels: a bigger room's layer covers its first MAX_SIDE
## pixels across and down (rooms are at most 1,344 px across today, the hub 1,664; a biome has a
## layer a room).
const MAX_SIDE: int = 2048
## A tile's side, in world pixels (TILE x DETAIL texels, 512): a marked tile holds 1 MB, the hub's
## floor is 7 x 5 of them, and a 1280 x 720 picture (640 x 360 world pixels at the camera's zoom of
## 2) meets at most 4 x 3 of them (6 x 4 at a zoom of 1). A stamp as big as many tiles makes each one
## its box reaches, walls and all (no cue makes one so big today).
const TILE: int = 256
## How far past a stamp's radius it may draw (px): what a layer near it takes it for.
const STAMP_PAD: float = 4.0

## Seconds the marks a wave washes away take to go (`wash`), and how much of a layer it must cover.
const WASHES: float = 0.7
const WASHED: float = 0.5

## Whether the floor at a world point is under water: (at: Vector2) -> bool (`CoverRooms.water_at`). Water
## takes no mark: nothing burns or cracks it, and what falls on it sinks.
var water_at: Callable = Callable()
## Renders of the viewport asked for (a frame with stamps, or a clear; for tests).
var renders: int = 0
## Stamps taken since the layer was made (`stamp`; for tests and the benchmarks).
var stamped: int = 0
## Stamps left out because PENDING_MAX were waiting (for tests and the benchmarks).
var left_out: int = 0
## Settled motes that faded with no stamp (past SETTLED_PER_FRAME, or a full slot; for tests).
var settles_faded: int = 0

var _kinds: Array[MarkKind] = []
var _layer_kinds: Array[PackedInt32Array] = []
## The kinds that name each card by id (`MarkKind.cards`; spell-spectacle-2.md, S2).
var _card_kinds: Dictionary[StringName, PackedInt32Array] = {}
## The layers: one over the room's bounds (`enter`), or one a place of a biome (`enter_places`).
var _pieces: Array[Piece] = []
## The tiles `step` has work on: a stamp drawn into it this frame, asked to render, or live (the
## performance pass of 2026-12-13: a world of many biomes has a layer a place, and a frame walks only
## these, never every layer). Each listed once (`Tile.busy`).
var _busy: Array[Tile] = []
## The layers' rects by square of the world (`RectBuckets`), so a stamp asks only the layers it may
## reach; worked out again when the layers move (`_buckets_due`).
var _buckets: RectBuckets = RectBuckets.new()
var _buckets_due: bool = true
var _found: PackedInt32Array = PackedInt32Array()
## Whether a room or biome has been entered (`enter`, `enter_places`): stamps are taken from then on.
var _entered: bool = false
## The stamps' material: the first layer's, and the one every other layer's copies its numbers from.
var _material: ShaderMaterial = null
## Stamps the last `step` drew into at least one tile (for tests).
var _drawn: int = 0
## The waiting stamps: a ring of PENDING_MAX rows, its oldest and how many.
var _pending: PackedFloat32Array = PackedFloat32Array()
var _pending_head: int = 0
var _pending_count: int = 0
## The corner the waiting stamps are kept from (the bounds').
var _origin: Vector2 = Vector2.ZERO
## What a biome's layers are masked by as each is made (`enter_places`): the walls' image, its
## squares' side, and the grid whose places they are (fixed for the world).
var _mask_walls: Image = null
var _mask_step: float = 1.0
var _mask_grid: RoomGrid = null
var _z: int = 0
## The settle wheel: per slot its motes and how many; the last slot stamped (a slot number since
## the clock's start), and whether the clock is known yet (the first `step` with one).
var _settle: PackedFloat32Array = PackedFloat32Array()
var _settle_count: PackedInt32Array = PackedInt32Array()
var _settle_serial: PackedInt64Array = PackedInt64Array()
var _settle_done: int = -1
var _settle_started: bool = false
## Settles whose serial is below this are gone (`forget_settles_before`).
var _settle_forget: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The layers a wave washes now.
var _washing: Array[Piece] = []


## One tile of a layer: its viewport, sprite and batch, its corner from the layer's and size in world
## pixels, the rows it draws this frame, and whether a render was asked (a clear) or is due.
class Tile:
	extends RefCounted
	var viewport: SubViewport = null
	var sprite: Sprite2D = null
	var batch: MultiMeshInstance2D = null
	## Its layer's index (`_pieces`), its corner from the layer's and size, in world pixels.
	var layer: int = 0
	var from: Vector2i = Vector2i.ZERO
	var size: Vector2i = Vector2i.ZERO
	var rows: PackedFloat32Array = PackedFloat32Array()
	var count: int = 0
	var asked: bool = false
	var live: bool = false
	## Listed in `_busy`.
	var busy: bool = false
	## The box of the stamps drawn into it since its last wipe, in its texels (empty: none), which
	## its sprite's region shows.
	var marked: Rect2i = Rect2i()


## One layer: its tiles (by row, null for one not made), material and mask, its corner in the world
## and size in world pixels.
class Piece:
	extends RefCounted
	var tiles: Array[Tile] = []
	var columns: int = 0
	var material: ShaderMaterial = null
	var origin: Vector2 = Vector2.ZERO
	var size: Vector2i = Vector2i.ZERO
	## Drawn on the screen (`set_layer_shown`), kept while no tile is made yet.
	var shown: bool = true
	## The box of the stamps drawn into it since its last wipe, in its texels (empty: none).
	var marked: Rect2i = Rect2i()
	## How much of its marks a wave has left (1: all of it).
	var left: float = 1.0
	## A biome's place whose mask is made with its layer (`enter_places`; -1: none waits), and its
	## corner's square on the walls' image.
	var mask_place: int = -1
	var mask_from: Vector2i = Vector2i.ZERO

	## Its rect in the world.
	func rect() -> Rect2:
		return Rect2(origin, Vector2(size))

	## How many tiles it has made.
	func made() -> int:
		var n: int = 0
		for tile in tiles:
			if tile != null and tile.viewport != null:
				n += 1
		return n


## A layer of the kinds `kinds` (at most MAX_KINDS; a kind with problems is left out), shown at
## `z`. It has no viewport until `enter` gives it a room.
func _init(z: int, kinds: Array[MarkKind]) -> void:
	top_level = true
	_z = z
	_rng.seed = 11
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_pending.resize(PENDING_MAX * DRAW_STRIDE)
	_settle.resize(SETTLE_SLOTS * SETTLE_SLOT_ROWS * SETTLE_STRIDE)
	_settle_count.resize(SETTLE_SLOTS)
	_settle_serial.resize(SETTLE_SLOTS * SETTLE_SLOT_ROWS)
	_take_kinds(kinds)


## The kinds, in the order the rows name them.
func kinds() -> Array[MarkKind]:
	return _kinds


## The index of the kind `id`, or -1.
func kind_index(id: StringName) -> int:
	for i in _kinds.size():
		if _kinds[i].id == id:
			return i
	return -1


## The kinds of the cards of the look `look` (LOOK_* bits, layer n is bit n - 1): every kind
## that names one of its layers; empty when none does.
func kinds_of_look(look: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for layer in range(1, _layer_kinds.size()):
		if (look >> (layer - 1)) & 1 == 1:
			for k in _layer_kinds[layer]:
				if not found.has(k):
					found.append(k)
	return found


## The kinds that name the card `card` by id (`MarkKind.cards`); empty for none. Kept: read it,
## never change it.
func kinds_of_card(card: StringName) -> PackedInt32Array:
	var found: Variant = _card_kinds.get(card)
	return found if found != null else PackedInt32Array()


## Whether any kind names a card by id.
func has_card_kinds() -> bool:
	return not _card_kinds.is_empty()


## The kinds that name look layer `layer` (1 to LOOK_LAYERS). Kept: read it, never change it.
func kinds_named_by_layer(layer: int) -> PackedInt32Array:
	return _layer_kinds[layer] if layer >= 0 and layer < _layer_kinds.size() else PackedInt32Array()


## Make the layer cover `bounds` (the room's, in world pixels; at most MAX_SIDE across and down)
## with the walls of `walls` (one pixel a `cell`-pixel square from the corner of `bounds`, white
## for a wall; null for none), and wipe it. Each tile is made at its first mark (`step`), and kept
## for the next room of its size.
func enter(bounds: Rect2, walls: Image, cell: float) -> void:
	_entered = true
	_origin = bounds.position.floor()
	var size := Vector2i(clampi(ceili(bounds.size.x), 1, MAX_SIDE), clampi(ceili(bounds.size.y), 1, MAX_SIDE))
	_fit_pieces(1)
	var piece: Piece = _pieces[0]
	if size != piece.size:
		_free_layer(piece)
		_size_tiles(piece, size)
	piece.origin = _origin
	_buckets_due = true
	for tile in piece.tiles:
		if tile != null and tile.sprite != null:
			tile.sprite.position = _origin + Vector2(tile.from)
	piece.mask_place = -1
	_mask_walls = null
	_mask_grid = null
	_mask(piece, walls, cell, walls != null and not walls.is_empty())
	clear()


## A biome (`enter_places`): a layer a place of `grid` (its rect, at most MAX_SIDE each way, its
## corner on the `cell` squares of `walls` from the corner of `bounds`), each masked by the walls and
## by the floor its place does not hold (`grid.place_at` of each square's middle), and wipe them all.
## With no place it is `enter`. The last biome's layers are freed; each is made at its first mark, and
## its mask with it (`_mask_waiting`: a world's hundred places masked at once took most of a run's
## start's room entry, open-world OW10c), from `walls` and the grid's places, both fixed for the world.
func enter_places(bounds: Rect2, walls: Image, cell: float, grid: RoomGrid) -> void:
	if grid == null or grid.places() == 0:
		enter(bounds, walls, cell)
		return
	_entered = true
	_origin = bounds.position.floor()
	var count: int = grid.places()
	_fit_pieces(count)
	var step: float = maxf(cell, 1.0)
	_mask_walls = walls
	_mask_step = step
	_mask_grid = grid
	for place in count:
		var rect: Rect2 = grid.place_rect(place)
		# On the walls' squares from the bounds' corner, so a layer's mask texel is a wall cell.
		var low := Vector2(floorf((rect.position.x - _origin.x) / step), floorf((rect.position.y - _origin.y) / step))
		var high := Vector2(ceilf((rect.end.x - _origin.x) / step), ceilf((rect.end.y - _origin.y) / step))
		var corner: Vector2 = _origin + low * step
		var size := Vector2i(clampi(ceili((high.x - low.x) * step), 1, MAX_SIDE), clampi(ceili((high.y - low.y) * step), 1, MAX_SIDE))
		var piece: Piece = _pieces[place]
		_free_layer(piece)
		_size_tiles(piece, size)
		piece.origin = corner
		piece.shown = true
		piece.mask_place = place
		piece.mask_from = Vector2i(low)
	_buckets_due = true
	clear()


## How many layers there are (1 for a room, one a place for a biome; 0 before a room), made or not.
func layer_count() -> int:
	return _pieces.size() if _entered else 0


## How many layers have a tile made (a mark since they were entered, or kept from the last room).
func layers_made() -> int:
	var made: int = 0
	for piece in _pieces:
		if piece.made() > 0:
			made += 1
	return made


## How many tiles are made, in every layer (or in layer `k`).
func tiles_made(k: int = -1) -> int:
	var made: int = 0
	for at in _pieces.size():
		if k < 0 or k == at:
			made += _pieces[at].made()
	return made


## How many tiles layer `k` is cut into, made or not.
func tile_count(k: int) -> int:
	return _pieces[k].tiles.size() if k >= 0 and k < _pieces.size() else 0


## The tile of layer `k` that holds the world point `at` (-1 for none).
func tile_at(k: int, at: Vector2) -> int:
	if k < 0 or k >= _pieces.size():
		return -1
	var piece: Piece = _pieces[k]
	var local: Vector2 = at - piece.origin
	if local.x < 0.0 or local.y < 0.0 or local.x >= float(piece.size.x) or local.y >= float(piece.size.y):
		return -1
	return floori(local.y / TILE) * piece.columns + floori(local.x / TILE)


## Tile `t` of layer `k` (null for none or not made).
func _tile(k: int, t: int) -> Tile:
	if k < 0 or k >= _pieces.size() or t < 0 or t >= _pieces[k].tiles.size():
		return null
	return _pieces[k].tiles[t]


## Tile `t` of layer `k`: its viewport, sprite and batch (null for none or not made; for tests).
func tile_viewport(k: int, t: int) -> SubViewport:
	var tile: Tile = _tile(k, t)
	return tile.viewport if tile != null else null


## Tile `t` of layer `k`'s sprite (null for none or not made).
func tile_sprite(k: int, t: int) -> Sprite2D:
	var tile: Tile = _tile(k, t)
	return tile.sprite if tile != null else null


## Tile `t` of layer `k`'s batch (null for none or not made).
func tile_batch(k: int, t: int) -> MultiMeshInstance2D:
	var tile: Tile = _tile(k, t)
	return tile.batch if tile != null else null


## Tile `t` of layer `k`'s rect in the world, made or not (empty for none).
func tile_rect(k: int, t: int) -> Rect2:
	if k < 0 or k >= _pieces.size() or t < 0 or t >= _pieces[k].tiles.size():
		return Rect2()
	var piece: Piece = _pieces[k]
	var from := Vector2i((t % piece.columns) * TILE, (t / piece.columns) * TILE)
	return Rect2(piece.origin + Vector2(from), Vector2(_tile_size(piece, from)))


## Rows tile `t` of layer `k` draws this frame (for tests).
func tile_drawn(k: int, t: int) -> int:
	var tile: Tile = _tile(k, t)
	return tile.count if tile != null and tile.viewport != null else 0


## Every made tile's viewport, in every layer (for the benchmarks).
func tile_viewports() -> Array[SubViewport]:
	var found: Array[SubViewport] = []
	for piece in _pieces:
		for tile in piece.tiles:
			if tile != null and tile.viewport != null:
				found.append(tile.viewport)
	return found


## Every made tile's sprite, in every layer (for the benchmarks).
func tile_sprites() -> Array[Sprite2D]:
	var found: Array[Sprite2D] = []
	for piece in _pieces:
		for tile in piece.tiles:
			if tile != null and tile.sprite != null:
				found.append(tile.sprite)
	return found


## Layer `k`'s rect in the world (empty for none; for tests).
func layer_rect(k: int) -> Rect2:
	return _pieces[k].rect() if k >= 0 and k < _pieces.size() else Rect2()


## Rows layer `k`'s tiles draw this frame, a stamp in two tiles counted twice (for tests).
func layer_drawn(k: int) -> int:
	var rows: int = 0
	for t in tile_count(k):
		rows += tile_drawn(k, t)
	return rows


## Whether layer `k` is drawn on the screen (`set_layer_shown`; a layer not made yet says what it
## will be).
func layer_shown(k: int) -> bool:
	return k >= 0 and k < _pieces.size() and _entered and _pieces[k].shown


## Layer `k` drawn on the screen (`shown`) or not (a room nobody has entered, under the void's dark:
## unseen_rooms.gd). Its stamps are still drawn into it, so shown again it is as it stands; a layer
## made later takes it.
func set_layer_shown(k: int, shown: bool) -> void:
	if k < 0 or k >= _pieces.size():
		return
	var piece: Piece = _pieces[k]
	piece.shown = shown
	for tile in piece.tiles:
		if tile != null:
			_show_marked(piece, tile)


## Layer `k`'s stamps' material (null for none; for tests).
func layer_material(k: int) -> ShaderMaterial:
	return _pieces[k].material if k >= 0 and k < _pieces.size() else null


## Exactly `count` layers: more made empty (their tiles at `_make_tile`), the rest freed.
func _fit_pieces(count: int) -> void:
	_buckets_due = true
	while _pieces.size() > count:
		_free_layer(_pieces.pop_back())
	while _pieces.size() < count:
		var piece := Piece.new()
		# The first layer draws with the material the kinds and colours are set on; the others with
		# copies of it, which every later setting reaches too (`_set_all`).
		piece.material = _material if _pieces.is_empty() else _material.duplicate() as ShaderMaterial
		_pieces.append(piece)


## `piece` cut into tiles for a layer `size` world pixels big, none made (its old ones freed first).
func _size_tiles(piece: Piece, size: Vector2i) -> void:
	piece.size = size
	piece.columns = ceili(float(size.x) / TILE)
	piece.tiles.clear()
	piece.tiles.resize(piece.columns * ceili(float(size.y) / TILE))


## The size in world pixels of `piece`'s tile at `from` (its corner from the layer's): TILE, cut to
## the layer at its last row and column.
static func _tile_size(piece: Piece, from: Vector2i) -> Vector2i:
	return Vector2i(mini(TILE, piece.size.x - from.x), mini(TILE, piece.size.y - from.y))


## `piece`'s mask `mask` (a texel a `cell` square from its corner, white where no mark is drawn; null
## or empty: none, when `known` is false).
func _mask(piece: Piece, mask: Image, cell: float, known: bool) -> void:
	var shown: Image = mask
	if shown == null or shown.is_empty():
		shown = Image.create_empty(1, 1, false, Image.FORMAT_L8)
		known = false
	piece.material.set_shader_parameter(&"floor_mask", ImageTexture.create_from_image(shown))
	piece.material.set_shader_parameter(&"mask_size", Vector2(shown.get_width(), shown.get_height()) if known else Vector2(1.0e6, 1.0e6))
	piece.material.set_shader_parameter(&"mask_cell", cell)


## `piece`'s mask made, if it waits for its layer (`enter_places`).
func _mask_waiting(piece: Piece) -> void:
	if piece.mask_place < 0 or _mask_grid == null:
		return
	_mask(piece, _place_mask(_mask_walls, piece.mask_from, piece.size, _mask_step, _mask_grid, piece.mask_place, piece.origin), _mask_step, true)
	piece.mask_place = -1


## The mask of place `place`'s layer: `size` world pixels at `corner` (the `walls` square `from`, each
## `step` px), white for a wall (and a hole) of `walls` and for each square whose middle `grid` says
## is not in `place`.
static func _place_mask(walls: Image, from: Vector2i, size: Vector2i, step: float, grid: RoomGrid, place: int, corner: Vector2) -> Image:
	var columns: int = maxi(ceili(float(size.x) / step), 1)
	var lines: int = maxi(ceili(float(size.y) / step), 1)
	var bytes := PackedByteArray()
	bytes.resize(columns * lines)
	var has_walls: bool = walls != null and not walls.is_empty() and walls.get_format() == Image.FORMAT_L8
	var wall_bytes: PackedByteArray = walls.get_data() if has_walls else PackedByteArray()
	var wall_w: int = walls.get_width() if has_walls else 0
	var wall_h: int = walls.get_height() if has_walls else 0
	# The grid's squares answer most points at once (`whole_places`); `place_at` only the rest.
	var whole: PackedByteArray = grid.whole_places()
	var origin: Vector2 = grid.place_origin()
	var square_columns: int = grid.place_columns()
	var square_rows: int = grid.place_rows()
	for y in lines:
		for x in columns:
			var wall: bool = false
			if has_walls:
				var wx: int = from.x + x
				var wy: int = from.y + y
				wall = wx < 0 or wy < 0 or wx >= wall_w or wy >= wall_h or wall_bytes[wy * wall_w + wx] > 127
			if not wall:
				var middle: Vector2 = corner + (Vector2(x, y) + Vector2(0.5, 0.5)) * step
				var sx: int = floori((middle.x - origin.x) / RoomGrid.PLACE_CELL)
				var sy: int = floori((middle.y - origin.y) / RoomGrid.PLACE_CELL)
				var code: int = whole[sy * square_columns + sx] if sx >= 0 and sy >= 0 and sx < square_columns and sy < square_rows else RoomGrid.WHOLE_ASK
				var held: int = grid.place_at(middle) if code == RoomGrid.WHOLE_ASK else code - 1
				wall = held != place
			bytes[y * columns + x] = 255 if wall else 0
	return Image.create_from_data(columns, lines, false, Image.FORMAT_L8, bytes)


## `value` for the stamps' shader parameter `name` on every layer's material.
func _set_all(name: StringName, value: Variant) -> void:
	_material.set_shader_parameter(name, value)
	for piece in _pieces:
		if piece.material != _material:
			piece.material.set_shader_parameter(name, value)


## The floor's colours (light, base, shadow; `RoomBase.floor_colors`); empty for unknown, and then
## no part coloured from the floor is drawn.
func set_floor_colors(colours: PackedColorArray) -> void:
	var ramp := PackedVector3Array()
	ramp.resize(3)
	for i in 3:
		var c: Color = colours[mini(i, colours.size() - 1)] if not colours.is_empty() else Color.BLACK
		ramp[i] = Vector3(c.r, c.g, c.b)
	_set_all(&"floor_ramp", ramp)
	_set_all(&"floor_known", 0.0 if colours.is_empty() else 1.0)


## The ramp table's texture (`ramp_table.gd`, the one the motes use) that `surface` colours, and
## a settled mote's own, are read from; null for none, and then such a part is not drawn.
func set_ramp_table(texture: Texture2D) -> void:
	_set_all(&"ramp_table", texture)
	_set_all(&"table_rows", float(texture.get_height()) if texture != null else 0.0)


## Wipe every mark: the layer renders once more, cleared, with nothing drawn; the waiting stamps
## and settled motes go.
func clear() -> void:
	_pending_head = 0
	_pending_count = 0
	_settle_count.fill(0)
	_drawn = 0
	_washing.clear()
	for piece in _pieces:
		_wipe(piece)


## `piece`'s marks are gone: its tiles render once more, cleared, with nothing drawn.
func _wipe(piece: Piece) -> void:
	piece.marked = Rect2i()
	piece.left = 1.0
	_show_left(piece)
	for tile in piece.tiles:
		if tile == null or tile.viewport == null:
			continue
		tile.marked = Rect2i()
		tile.batch.multimesh.visible_instance_count = 0
		_show_marked(piece, tile)
		tile.viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
		tile.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		tile.asked = true
		_list_busy(tile)
		renders += 1


## A wave goes over `over` (world pixels): each marked layer it covers most of fades over WASHES seconds
## (`step_washed`), and is wiped.
func wash(over: Rect2) -> void:
	for piece in _pieces:
		if piece.marked.size == Vector2i.ZERO or _washing.has(piece):
			continue
		var all: Rect2 = piece.rect()
		if over.intersection(all).get_area() >= all.get_area() * WASHED:
			_washing.append(piece)


## Once a frame: the layers being washed fade by `delta` seconds.
func step_washed(delta: float) -> void:
	for at in range(_washing.size() - 1, -1, -1):
		var piece: Piece = _washing[at]
		piece.left -= delta / WASHES
		if piece.left <= 0.0:
			_washing.remove_at(at)
			_wipe(piece)
		else:
			_show_left(piece)


## Its marks as faded as they are (`Piece.left`).
static func _show_left(piece: Piece) -> void:
	for tile in piece.tiles:
		if tile != null and tile.sprite != null:
			tile.sprite.modulate.a = piece.left


## Stamp a mark of kind `k` at `at` (world pixels), `radius` pixels round, turned by `turn`
## radians, in the colours of `source` (`Motes.spell_source`, or a ramp table row) with the core
## colour `core` for the parts coloured from the spell, and of `surface` (a ramp table row; -1 for
## none) for those coloured from the surface. It is drawn at the next `step`.
func stamp(k: int, at: Vector2, radius: float, turn: float, source: int, core: Color, surface: int = -1) -> void:
	if k < 0 or k >= _kinds.size() or not at.is_finite() or radius <= 0.0 or not _entered:
		return
	if water_at.is_valid() and bool(water_at.call(at)):
		return
	if _pending_count >= PENDING_MAX:
		left_out += 1
		return
	var i: int = ((_pending_head + _pending_count) % PENDING_MAX) * DRAW_STRIDE
	_pending_count += 1
	stamped += 1
	var middle: Vector2 = (at - _origin).round()
	# As big as it is asked to be (the owner, 2026-11-09: no cue is capped in size).
	_pending[i] = roundf(radius)
	# A crack's pattern is its place's (core/projectiles/crack_tree.gd): the quake flash over it draws
	# the same lines, cooling into it.
	_pending[i + 1] = CrackTreeScript.seed_at(at) if _kinds[k].form == "crack" else _rng.randf()
	_pending[i + 3] = middle.x
	_pending[i + 4] = turn
	_pending[i + 7] = middle.y
	_pending[i + 8] = float(k) / KIND_CODE
	_pending[i + 9] = float(maxi(source, 0)) / SOURCE_CODE
	_pending[i + 10] = float(maxi(surface, 0)) / SOURCE_CODE
	_pending[i + 11] = 1.0
	_pending[i + 12] = core.r
	_pending[i + 13] = core.g
	_pending[i + 14] = core.b


## A mote that comes to rest at `at` at the clock time `when` leaves the mark of kind `k` there,
## in its own colours (`source`, a spell's or a ramp table row, with the core colour `core`),
## stamped once the clock is past `when`'s slot (`step`). `serial` names the mote (its row's
## serial, `forget_settles_before`; -1 for one never forgotten). Nothing before the first `step`
## with a clock, or with no room.
func settle(k: int, at: Vector2, when: float, source: int, core: Color, serial: int = -1) -> void:
	if not _settle_started or not _entered or k < 0 or k >= _kinds.size() or not at.is_finite() or not is_finite(when):
		return
	var slot: int = clampi(floori(when / SETTLE_SLOT), _settle_done + 1, _settle_done + SETTLE_SLOTS)
	var ring: int = slot % SETTLE_SLOTS
	var n: int = _settle_count[ring]
	if n >= SETTLE_SLOT_ROWS:
		settles_faded += 1
		return
	_settle_count[ring] = n + 1
	_settle_serial[ring * SETTLE_SLOT_ROWS + n] = serial
	var i: int = (ring * SETTLE_SLOT_ROWS + n) * SETTLE_STRIDE
	_settle[i] = at.x
	_settle[i + 1] = at.y
	_settle[i + 2] = float(k)
	_settle[i + 3] = float(source)
	_settle[i + 4] = core.r
	_settle[i + 5] = core.g
	_settle[i + 6] = core.b


## The motes of serials below `serial` are gone (overwritten in their ring): their settles fade.
func forget_settles_before(serial: int) -> void:
	_settle_forget = serial


## Settled motes waiting for their slot (for tests).
func settling() -> int:
	var n: int = 0
	for count in _settle_count:
		n += count
	return n


## A turn picked at random for a stamp (its shape is its own either way).
func random_turn() -> float:
	return _rng.randf() * TAU


## Once a frame, at the clock time `now` (below 0 for none): stamp the settled motes whose slot
## is past, then draw up to STAMPS_PER_FRAME waiting stamps into the tiles they reach (one upload
## and one render a tile); a frame with none renders nothing, and a tile's viewport reads
## UPDATE_DISABLED again once the render asked for the frame before is done.
func step(now: float = -1.0) -> void:
	# The clock is learnt even with no room yet, so a room's first frame can settle motes.
	if now >= 0.0:
		settle_due(now)
	if not _entered:
		return
	# Only a busy tile can have a count from the last frame (a stamp lists its tile).
	for tile in _busy:
		tile.count = 0
	var n: int = mini(_pending_count, STAMPS_PER_FRAME)
	_drawn = 0
	for s in n:
		if _draw_stamp(((_pending_head + s) % PENDING_MAX) * DRAW_STRIDE):
			_drawn += 1
	_pending_head = (_pending_head + n) % PENDING_MAX
	_pending_count -= n
	# The busy tiles alone: every other one has no stamp, is not asked and is not live, so it would
	# do nothing. One that stays live stays listed, to be switched off the frame it is not wanted.
	var kept: int = 0
	for at in _busy.size():
		var tile: Tile = _busy[at]
		_step_tile(tile)
		if tile.live and tile.viewport != null:
			_busy[kept] = tile
			kept += 1
		else:
			tile.busy = false
	_busy.resize(kept)


## `tile`'s frame: rendered once when it has stamps or was asked, switched off the frame after (it is
## made by its first stamp's `_stamp_into`, the frame it lands).
func _step_tile(tile: Tile) -> void:
	if tile.viewport == null:
		tile.live = false
		tile.asked = false
		return
	var want: bool = tile.asked or tile.count > 0
	if tile.live and not want:
		tile.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	tile.live = want
	tile.asked = false
	if tile.count == 0:
		return
	tile.batch.multimesh.buffer = tile.rows
	tile.batch.multimesh.visible_instance_count = tile.count
	tile.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_show_marked(_pieces[tile.layer], tile)
	renders += 1


## How many tiles the next `step` walks (the busy ones; for tests).
func busy_tiles() -> int:
	return _busy.size()


## `tile` listed for the next `step` (once).
func _list_busy(tile: Tile) -> void:
	if not tile.busy:
		tile.busy = true
		_busy.append(tile)


## `box` (texels from a corner) grown by a stamp at `at` (world pixels from that corner) `reach`
## round, on whole texels and within `size` world pixels; `box` itself when the stamp misses it.
static func _grown_box(box: Rect2i, at: Vector2, reach: float, size: Vector2i) -> Rect2i:
	var low := Vector2i(maxi(floori((at.x - reach) * DETAIL), 0), maxi(floori((at.y - reach) * DETAIL), 0))
	var high := Vector2i(mini(ceili((at.x + reach) * DETAIL), size.x * DETAIL), mini(ceili((at.y + reach) * DETAIL), size.y * DETAIL))
	if high.x <= low.x or high.y <= low.y:
		return box
	var grown := Rect2i(low, high - low)
	return grown if box.size == Vector2i.ZERO else box.merge(grown)


## `tile`'s sprite shows its marked box alone (its texels where they lie), and nothing with none or
## while `piece` is hidden.
func _show_marked(piece: Piece, tile: Tile) -> void:
	if tile.sprite == null:
		return
	var any: bool = tile.marked.size != Vector2i.ZERO
	tile.sprite.visible = piece.shown and any
	if any:
		tile.sprite.region_rect = Rect2(tile.marked)
		tile.sprite.offset = Vector2(tile.marked.position)


## Layer `k`'s marked box, in world pixels (empty: none; for tests and the benchmarks).
func layer_marked(k: int) -> Rect2:
	if k < 0 or k >= _pieces.size() or _pieces[k].marked.size == Vector2i.ZERO:
		return Rect2()
	var box: Rect2i = _pieces[k].marked
	return Rect2(_pieces[k].origin + Vector2(box.position) / float(DETAIL), Vector2(box.size) / float(DETAIL))


## The waiting stamp at `from` (its row's first float in `_pending`) written into the rows of every
## layer its circle reaches, its middle from that layer's corner (one layer: the room's); whether
## any tile took it.
func _draw_stamp(from: int) -> bool:
	var middle := Vector2(_pending[from + 3], _pending[from + 7])
	var reach: float = _pending[from] + STAMP_PAD
	if _pieces.size() == 1:
		return _stamp_into(_pieces[0], from, middle, reach)
	if _buckets_due:
		_buckets_due = false
		var rects: Array[Rect2] = []
		rects.resize(_pieces.size())
		for k in _pieces.size():
			rects[k] = _pieces[k].rect()
		_buckets.build(rects)
	# Only the layers whose squares the circle's box meets, lowest first (as every layer was walked).
	var found: int = _buckets.find(Rect2(middle + _origin - Vector2(reach, reach), Vector2(reach, reach) * 2.0), _found)
	var taken: bool = false
	for k in found:
		taken = _stamp_into(_pieces[_found[k]], from, middle, reach) or taken
	return taken


## The waiting stamp at `from` (its middle `middle` from the layers' corner, `reach` round) into
## the rows of each of `piece`'s tiles its box reaches (its quad's, radius + 3, and a pixel more:
## every tile its quad can draw in), its middle from the layer's corner in every one (each tile's
## canvas is moved by its corner). A tile it first reaches is made now, the frame it lands. Whether
## any tile took it.
func _stamp_into(piece: Piece, from: int, middle: Vector2, reach: float) -> bool:
	var shift: Vector2 = _origin - piece.origin
	var at: Vector2 = middle + shift
	if at.x + reach < 0.0 or at.y + reach < 0.0 or at.x - reach > float(piece.size.x) or at.y - reach > float(piece.size.y):
		return false
	var taken: bool = false
	piece.marked = _grown_box(piece.marked, at, reach, piece.size)
	var rows: int = piece.tiles.size() / maxi(piece.columns, 1)
	var low := Vector2i(clampi(floori((at.x - reach) / TILE), 0, piece.columns - 1), clampi(floori((at.y - reach) / TILE), 0, rows - 1))
	var high := Vector2i(clampi(floori((at.x + reach) / TILE), 0, piece.columns - 1), clampi(floori((at.y + reach) / TILE), 0, rows - 1))
	for ty in range(low.y, high.y + 1):
		for tx in range(low.x, high.x + 1):
			var t: int = ty * piece.columns + tx
			var tile: Tile = piece.tiles[t]
			var tile_from := Vector2i(tx * TILE, ty * TILE)
			var local: Vector2 = at - Vector2(tile_from)
			var box: Rect2i = _grown_box(Rect2i(), local, reach, _tile_size(piece, tile_from))
			if box.size == Vector2i.ZERO:
				continue
			if tile == null or tile.viewport == null:
				tile = _make_tile(piece, t)
			if tile.count >= STAMPS_PER_FRAME:
				continue
			var to: int = tile.count * DRAW_STRIDE
			for f in DRAW_STRIDE:
				tile.rows[to + f] = _pending[from + f]
			tile.rows[to + 3] = at.x
			tile.rows[to + 7] = at.y
			tile.count += 1
			tile.marked = box if tile.marked.size == Vector2i.ZERO else tile.marked.merge(box)
			_list_busy(tile)
			taken = true
	return taken


## Queue the stamps of the settled motes whose slot is past at the clock time `now` and not
## stamped yet (SETTLED_PER_FRAME at most; the rest fade); `step` draws them. The first call only
## learns the clock.
func settle_due(now: float) -> void:
	var due: int = floori(now / SETTLE_SLOT) - 1
	if not _settle_started:
		_settle_started = true
		_settle_done = due
		return
	if due <= _settle_done:
		return
	var budget: int = SETTLED_PER_FRAME
	for slot in range(maxi(_settle_done + 1, due - SETTLE_SLOTS + 1), due + 1):
		var ring: int = slot % SETTLE_SLOTS
		var n: int = _settle_count[ring]
		_settle_count[ring] = 0
		var drawn_here: int = mini(n, budget)
		settles_faded += n - drawn_here
		budget -= drawn_here
		for m in drawn_here:
			var serial: int = _settle_serial[ring * SETTLE_SLOT_ROWS + m]
			if serial >= 0 and serial < _settle_forget:
				settles_faded += 1
				continue
			var i: int = (ring * SETTLE_SLOT_ROWS + m) * SETTLE_STRIDE
			var source: int = int(_settle[i + 3])
			stamp(int(_settle[i + 2]), Vector2(_settle[i], _settle[i + 1]), 1.0, 0.0, source, Color(_settle[i + 4], _settle[i + 5], _settle[i + 6]), source)
	_settle_done = due


## Stamps waiting for a frame (for tests).
func pending() -> int:
	return _pending_count


## Waiting stamp `n` (0 the oldest) as the shader reads its row (a copy, for tests).
func pending_row(n: int) -> PackedFloat32Array:
	var i: int = ((_pending_head + n) % PENDING_MAX) * DRAW_STRIDE
	return _pending.slice(i, i + DRAW_STRIDE)


## Stamps the last `step` drew, each once however many tiles it reached (0 after a wipe; for tests).
func drawn() -> int:
	return _drawn


## The first layer's first tile's viewport, sprite and batch (null before it is made; for tests).
func viewport() -> SubViewport:
	return tile_viewport(0, 0)


func sprite() -> Sprite2D:
	return tile_sprite(0, 0)


func batch() -> MultiMeshInstance2D:
	return tile_batch(0, 0)


## The layer's corner in the world, and its size in world pixels (DETAIL texels each; for tests).
func origin() -> Vector2:
	return _origin


func layer_size() -> Vector2i:
	return _pieces[0].size if not _pieces.is_empty() else Vector2i.ZERO


## The textures' bytes (RGBA8, DETAIL x DETAIL texels a world pixel; every made tile's), for the
## measurements.
func texture_bytes() -> int:
	var bytes: int = 0
	for piece in _pieces:
		for tile in piece.tiles:
			if tile != null and tile.viewport != null:
				bytes += tile.size.x * tile.size.y * 4 * DETAIL * DETAIL
	return bytes


## The z every layer's sprite is shown at (Feel's MARK_Z).
func layer_z() -> int:
	return _z


## A shader parameter of the stamps' material (for tests).
func shader_parameter(name: StringName) -> Variant:
	return _material.get_shader_parameter(name)


## Keep the kinds with no problems (MAX_KINDS at most), index them by look layer and hand their
## numbers to the shader.
func _take_kinds(kinds: Array[MarkKind]) -> void:
	_layer_kinds.resize(MoteKind.LOOK_LAYERS + 1)
	for layer in _layer_kinds.size():
		_layer_kinds[layer] = PackedInt32Array()
	var forms := PackedVector4Array()
	var colours := PackedVector4Array()
	forms.resize(MAX_KINDS)
	colours.resize(MAX_KINDS)
	for kind in kinds:
		if kind == null or not kind.problems().is_empty():
			continue
		if _kinds.size() >= MAX_KINDS:
			push_warning("Marks: more than %d mark kinds; '%s' is left out" % [MAX_KINDS, kind.id])
			continue
		var k: int = _kinds.size()
		_kinds.append(kind)
		forms[k] = Vector4(float(MarkKind.FORMS.find(kind.form)), kind.rough, kind.fill, float(kind.lines))
		colours[k] = Vector4(float(MarkKind.SOURCES.find(kind.body_from)), float(MarkKind.SHADES.find(kind.body_shade)), float(MarkKind.SOURCES.find(kind.edge_from)), float(MarkKind.SHADES.find(kind.edge_shade)))
		for layer in kind.look_layers:
			_layer_kinds[layer].append(k)
		for card in kind.cards:
			if not _card_kinds.has(card):
				_card_kinds[card] = PackedInt32Array()
			_card_kinds[card].append(k)
	_set_all(&"kind_form", forms)
	_set_all(&"kind_colour", colours)
	var earth: PackedColorArray = Palette.shades_of(&"wood")
	_set_all(&"earth_ramp", PackedVector3Array([_rgb(earth[2]), _rgb(earth[1]), _rgb(earth[0])]))
	set_floor_colors(PackedColorArray())


static func _rgb(colour: Color) -> Vector3:
	return Vector3(colour.r, colour.g, colour.b)


## Tile `t` of `piece` made: its viewport TILE x DETAIL texels big at most that holds its marks, the
## batch drawing into it and the sprite showing it (the layer's mask made with its first tile).
func _make_tile(piece: Piece, t: int) -> Tile:
	_mask_waiting(piece)
	var tile := Tile.new()
	tile.layer = _pieces.find(piece)
	tile.from = Vector2i((t % piece.columns) * TILE, (t / piece.columns) * TILE)
	tile.size = _tile_size(piece, tile.from)
	tile.rows.resize(STAMPS_PER_FRAME * DRAW_STRIDE)
	var named: String = ("" if tile.layer <= 0 else str(tile.layer)) + "_" + str(t)
	var viewport := SubViewport.new()
	viewport.name = "Layer" + named
	viewport.size = tile.size * DETAIL
	viewport.transparent_bg = true
	viewport.disable_3d = true
	# Cleared at its first render (a new render target holds nothing known), then never.
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _quad()
	multimesh.instance_count = STAMPS_PER_FRAME
	multimesh.visible_instance_count = 0
	var batch := MultiMeshInstance2D.new()
	batch.name = "Stamps"
	batch.multimesh = multimesh
	batch.material = piece.material
	viewport.add_child(batch)
	# The stamps are placed in the layer's world pixels; the canvas makes each DETAIL texels and moves
	# the tile's corner to the viewport's (set whenever the viewport enters the tree, where its canvas is).
	viewport.tree_entered.connect(_tile_canvas.bind(viewport, tile.from))
	add_child(viewport)
	var sprite := Sprite2D.new()
	sprite.name = "Marks" + named
	sprite.texture = viewport.get_texture()
	sprite.centered = false
	sprite.position = piece.origin + Vector2(tile.from)
	sprite.region_enabled = true
	sprite.scale = Vector2.ONE / float(DETAIL)
	sprite.top_level = true
	sprite.z_index = _z
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	tile.viewport = viewport
	tile.sprite = sprite
	tile.batch = batch
	piece.tiles[t] = tile
	_show_marked(piece, tile)
	return tile


## `viewport`'s canvas: the layer's world pixels, DETAIL texels each, with the tile's corner `from`
## (world pixels from the layer's) at its own (once it is in the tree).
static func _tile_canvas(viewport: SubViewport, from: Vector2i) -> void:
	viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(DETAIL, DETAIL)).translated(-Vector2(from * DETAIL))


## `piece`'s tiles freed (none: nothing); its place, size and mask are kept, and its tiles wait to be
## made again.
func _free_layer(piece: Piece) -> void:
	for t in piece.tiles.size():
		var tile: Tile = piece.tiles[t]
		if tile != null and tile.busy:
			_busy.erase(tile)
			tile.busy = false
		if tile != null and tile.viewport != null:
			tile.viewport.queue_free()
			tile.sprite.queue_free()
			tile.viewport = null
			tile.sprite = null
			tile.batch = null
		piece.tiles[t] = null


## One quad: the shader places its corners (a vertex's UV is its corner).
static func _quad() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
