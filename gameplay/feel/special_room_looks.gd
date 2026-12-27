extends Node2D
## The special rooms' things as the view draws them (connected biomes CB11, decisions 19 to 21): a
## shop's items on their shelf, a fountain's pool and a key on the floor. It shows what the bus says
## (`shelf_changed`, `fountain_changed`, `key_shown`) and nothing else; nothing in the game reads it.
##
## - **A shelf item:** a stone plinth with the item over it (a staff's head, RL5b; a card's icon, else a mark of its kind:
##   a red cross for health) bobbing a pixel, and its price under it in small gold digits.
## - **A fountain:** a sunken stone basin with a carved rim round its pool, a glowing healing liquid
##   in it that sinks and dims with the healing left, to a dim puddle once dry (`fountain_pool.gd`, a
##   child node a pool, drawn by its shader); a room's own basin in place of the stone one (`RoomBase.basin`).
## - **A key:** a small brass key lying on the floor, bobbing a pixel.
## - **A Spellmerger's stone** (`merger_shown`; docs/milestones/run-loop.md, RL6b): an anvil-like
##   stone, a wide slab with a horn on a narrow waist and a broad foot, a mana rune on its face
##   stepping brighter and back.
## - **A merge** (`card_merged`): the two copies (the card's icon, `icon_of`) drawn over the stone
##   from either side into one by MERGE_OFFSETS, a ring bursting from where they met, the merged
##   card held with its level's gold pips, then it sinks into the stone by the stages; MERGE_FRAMES
##   frames a stage. Four players' merges at once each play their own.
## - **A shop's reroll sign** (a shelf thing of kind `SHELF_SIGN`; the owner's ask of 2026-11-19): a
##   wooden board on a post, two gold arrows chasing round on it (a reroll), and the next reroll's
##   price under it, rising with each use.
##
## **Smooth** (docs/STYLE.md): each comes in and goes by STAGES (a sliver, half, whole), STAGE_FRAMES
## frames each, never popping; a pool fades in and its level runs smoothly to the healing left
## (`fountain_pool.gd`). After a restore (-1 told for keys and fountains, then each said again; a shelf item
## said again) what is said again in the same frame keeps how far it had come in. A child of Feel, top level (world space); view only, on
## real time.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const PlaceItemsScript := preload("res://gameplay/feel/place_items.gd")
const FountainPoolScript := preload("res://gameplay/feel/fountain_pool.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")

const ROOM_FOLDER: StringName = &"rooms"
## Over the floor and its coins, under the bodies' looks.
const Z: int = 0
## The stages things come in by (the share of their height drawn), and frames each is held at 60 fps.
const STAGES: PackedFloat32Array = [0.34, 0.67, 1.0]
const STAGE_FRAMES: float = 3.0
## How far an item and a key bob, and how fast.
const BOB: float = 1.0
const BOB_RATE: float = 1.2
## An item's icon (drawn at most this big: its icon's own size, 16 world units, so at the cameras'
## resting zoom every art pixel of a 2x icon is one pixel of the picture), how high over its spot,
## and its plinth.
const ICON: float = 16.0
const ICON_LIFT: float = 22.0
const PLINTH: Vector2 = Vector2(14.0, 5.0)
## A staff's head sheet frame (world units, as the ground draws it: gameplay/feel/ground_items.gd), and
## how much bigger than an icon its frame is drawn over the plinth (the head fills about a third of it).
const HEAD_FRAME: Vector2 = Vector2(48.0, 48.0)
const HEAD_SCALE: float = 2.0
## The digits' size (3 by 5 pixels, a pixel apart).
const DIGIT: Vector2i = Vector2i(3, 5)
## Each digit's pixels, row by row (3 bits a row, the top row first).
const DIGITS: PackedInt32Array = [
	0b111101101101111, 0b010110010010111, 0b111001111100111, 0b111001111001111, 0b101101111001001,
	0b111100111001111, 0b111100111101111, 0b111001001010010, 0b111101111101111, 0b111101111001111,
]
## A Spellmerger's stone (world units, its foot's middle at its place): its slab's width, its foot's,
## and how high it stands.
const SLAB: Vector2 = Vector2(24.0, 6.0)
const FOOT: Vector2 = Vector2(18.0, 5.0)
const STONE_HEIGHT: float = 16.0
## Its parts from its place: the foot, the waist, the slab, and its horn tapering to the left.
const STONE_PARTS: Array[Rect2] = [
	Rect2(-9.0, -5.0, 18.0, 5.0),
	Rect2(-5.0, -10.0, 10.0, 5.0),
	Rect2(-10.0, -16.0, 22.0, 6.0),
	Rect2(-14.0, -15.0, 4.0, 3.0),
	Rect2(-16.0, -15.0, 2.0, 1.0),
]
## How fast the rune on a stone's face steps through MANA's shades.
const RUNE_RATE: float = 1.5
## A merge's look: where the two copies stand from the middle, stage by stage, drawn together; the
## ring's radius at each burst stage; how many stages it holds the merged card, then how it sinks
## (STAGES backwards); frames a stage, at 60 fps; how high over the stone the copies fly.
const MERGE_OFFSETS: PackedFloat32Array = [14.0, 10.0, 6.0, 3.0, 0.0]
const BURST_RINGS: PackedFloat32Array = [5.0, 9.0]
const HOLD_STAGES: int = 3
const MERGE_FRAMES: float = 3.0
const MERGE_LIFT: float = 26.0
## The colours (docs/STYLE.md): stone, the spark's gold, the fire's red, the water's shades, an outline.
const STONE: PackedColorArray = [Color("2b2840"), Color("4a4663"), Color("7a7694")]
const GOLD: PackedColorArray = [Color("b8801f"), Color("f2c230"), Color("fff3a6")]
const RED: Color = Color("e0592f")
const OUTLINE: Color = Color("14121f")
const WOOD: PackedColorArray = [Color("3d2a2e"), Color("7a4a35"), Color("b27a4a")]
const MANA: PackedColorArray = [Color("161c55"), Color("2c3aa8"), Color("6f86f0")]
## A reroll sign's board and how high its post holds it.
const BOARD: Vector2 = Vector2(14.0, 10.0)
const POST: float = 12.0

## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: drawn
## everywhere): what lies there is left out, and drawn as it stands from the room's reveal
## (near a view each is drawn again every frame).
var unseen: UnseenMaskScript = null
## Feel's view boxes, for its passes: what is far from every view is not drawn again.
var view_boxes: ViewBoxesScript:
	get:
		return _shelf_pass.view_boxes
	set(value):
		_shelf_pass.view_boxes = value
		_key_pass.view_boxes = value
		_stone_pass.view_boxes = value
		_merge_pass.view_boxes = value
## An item of its own for each, a pass a kind, the first under the next.
var _shelf_pass := PlaceItemsScript.new(&"Shelves", _on_draw_item)
var _key_pass := PlaceItemsScript.new(&"Keys", _on_draw_key)
var _stone_pass := PlaceItemsScript.new(&"Stones", _on_draw_stone)
var _merge_pass := PlaceItemsScript.new(&"Merges", _on_draw_merge)
## Shelf items by number: [at, choice view, price, frames come in, going].
var _items: Dictionary = {}
## Fountains by room: each its pool's own node (`fountain_pool.gd`).
var _pools: Dictionary = {}
## The basin each laid room with one of its own brings (`RoomBase.basin`), and how that room is laid, by room.
var _basins: Dictionary[int, RoomBasin] = {}
var _mirrors: Dictionary[int, int] = {}
## How light each laid room is (`RoomBase.ambient`), by room.
var _ambients: Dictionary[int, float] = {}
var _registry: RegistryScript = null
## Whether the pools move (the effects' row, `EffectsQuality.floor_shimmer`): at rest they lie as still as the floor's
## calm liquids.
var pools_move: bool = true:
	set(value):
		pools_move = value
		for room: int in _pools:
			(_pools[room] as FountainPoolScript).moving = value
## Keys by number: [at, frames come in, going, forgotten].
var _keys: Dictionary = {}
## Spellmergers' stones by room: [at, frames come in, forgotten].
var _stones: Dictionary = {}
## The merges playing: each [at, icon (null: none), level, frames played].
var _merges: Array[Array] = []
## A card's icon by its id (Feel's: from Spells); unset, a merge draws its copies as plain cards.
var icon_of: Callable = Callable()
var _clock: float = 0.0
## Scratch: the things gone this frame (reused, no allocation a frame).
var _gone: Array[int] = []


func _init() -> void:
	for drawn: PlaceItemsScript in [_shelf_pass, _key_pass, _stone_pass, _merge_pass]:
		add_child(drawn)
	ShaderWarmupScript.want(FountainPoolScript.SHADER, ShaderWarmupScript.RECT)


func _ready() -> void:
	z_index = Z
	top_level = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Hear `events`; the rooms are `from`'s (null: every pool lies in cut stone).
func bind(events: EventsScript, from: RegistryScript = null) -> void:
	_registry = from
	if events == null:
		return
	ViewLater.hear(events.room_built, _on_room_built)
	ViewLater.hear(events.piece_laid, _on_room_built)
	ViewLater.hear(events.shelf_changed, _on_shelf_changed)
	ViewLater.hear(events.fountain_changed, _on_fountain_changed)
	ViewLater.hear(events.key_shown, _on_key_shown)
	ViewLater.hear(events.merger_shown, _on_merger_shown)
	ViewLater.hear(events.card_merged, _on_card_merged)


## How many shelf items, pools and keys it draws, going ones too (for tests).
func items() -> int:
	return _items.size()


func pools() -> int:
	return _pools.size()


func keys() -> int:
	return _keys.size()


## How many Spellmerger stones it draws, and merges it plays (for tests).
func stones() -> int:
	return _stones.size()


func merges() -> int:
	return _merges.size()


## Merge `at`'s stage now (0 to `merge_stages()` - 1; for tests and screenshots).
func merge_stage(at: int) -> int:
	return floori(float(_merges[at][3]) / MERGE_FRAMES) if at >= 0 and at < _merges.size() else -1


## How many stages a merge plays: the copies drawn in, the ring, the hold, the sink.
static func merge_stages() -> int:
	return MERGE_OFFSETS.size() + BURST_RINGS.size() + HOLD_STAGES + STAGES.size()


## Play every merge `frames` frames on (for screenshots: a frame of the look).
func play_merges(frames: float) -> void:
	for merge: Array in _merges:
		merge[3] = float(merge[3]) + frames
	_redraw()


func _on_merger_shown(room: int, at: Vector2, shown: bool) -> void:
	if room < 0:
		# Forgotten: those not said again by the next frame go; one said again keeps how far it came in.
		for kept: int in _stones:
			(_stones[kept] as Array)[2] = true
		_redraw()
		return
	if not shown:
		_stones.erase(room)
	elif _stones.has(room):
		var row: Array = _stones[room]
		row[0] = at
		row[2] = false
	else:
		_stones[room] = [at, 0.0, false]
	_redraw()


func _on_card_merged(_player: int, card: StringName, level: int, _coins: int, at: Vector2) -> void:
	var icon: Texture2D = icon_of.call(card) as Texture2D if icon_of.is_valid() else null
	_merges.append([at, icon, level, 0.0])
	_redraw()


## Room `room`'s pool as drawn (null: none; for tests and screenshots).
func pool_of(room: int) -> FountainPoolScript:
	return _pools.get(room) as FountainPoolScript


## How full room `room`'s pool looks (0 dry to 1 full; -1: no pool; for tests).
func fill_of(room: int) -> float:
	return (_pools[room] as FountainPoolScript).shown if _pools.has(room) else -1.0


func _on_shelf_changed(item: int, at: Vector2, choice: Dictionary, price: int, lying: bool) -> void:
	if lying:
		if _items.has(item) and not bool((_items[item] as Array)[4]):
			var row: Array = _items[item]
			row[0] = at
			row[1] = choice
			row[2] = price
		else:
			_items[item] = [at, choice, price, 0.0, false]
	elif _items.has(item):
		(_items[item] as Array)[4] = true
	_redraw()


## Room `number` was laid from the template `room_id`: its basin is kept for its pool.
func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	var room: RoomBase = _registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if _registry != null else null
	_ambients[number] = room.ambient if room != null else 0.0
	if room != null and room.basin != null:
		_basins[number] = room.basin
		_mirrors[number] = PieceShape.mirror_of(layout_root)
	else:
		_basins.erase(number)
		_mirrors.erase(number)
	if _pools.has(number):
		_lay_basin(number)


## Room `room`'s pool put in the basin its room brings, in that room's light.
func _lay_basin(room: int) -> void:
	(_pools[room] as FountainPoolScript).lie_in(_basins.get(room), _mirrors.get(room, 0))
	(_pools[room] as FountainPoolScript).lie_under(_ambients.get(room, 0.0))


func _on_fountain_changed(room: int, area: Rect2, left: float, most: float) -> void:
	if room < 0:
		# Forgotten (the world went, or a restore says each again): those not said again by the
		# next frame go; one said again keeps how far it had come in.
		for kept: int in _pools:
			(_pools[kept] as FountainPoolScript).forgotten = true
		return
	var pool := _pools.get(room) as FountainPoolScript
	var first: bool = pool == null
	if first:
		pool = FountainPoolScript.new()
		pool.name = "Pool%d" % room
		pool.moving = pools_move
		add_child(pool)
		_pools[room] = pool
		_lay_basin(room)
	pool.say(area, left, most, first)
	_show_pool(pool)


func _on_key_shown(key: int, at: Vector2, lying: bool) -> void:
	if key < 0:
		# Forgotten: each key goes unless said again (a restore), keeping how far it had come in.
		for kept: int in _keys:
			(_keys[kept] as Array)[3] = true
		_redraw()
		return
	if lying:
		if _keys.has(key):
			var row: Array = _keys[key]
			row[0] = at
			row[2] = false
			row[3] = false
		else:
			_keys[key] = [at, 0.0, false, false]
	elif _keys.has(key):
		(_keys[key] as Array)[2] = true
	_redraw()


## Pool `pool` shown unless nobody has seen where it lies yet.
func _show_pool(pool: FountainPoolScript) -> void:
	pool.visible = unseen == null or not unseen.hides(pool.area.get_center())


func _whole_frames() -> float:
	return STAGE_FRAMES * float(STAGES.size())


func _process(delta: float) -> void:
	if _items.is_empty() and _pools.is_empty() and _keys.is_empty() and _stones.is_empty() and _merges.is_empty():
		return
	_clock += delta
	var frames: float = delta * 60.0
	# What a -1 forgot and was not said again by now goes (keys back down their stages; pools fade out).
	for room: int in _pools:
		var forgot := _pools[room] as FountainPoolScript
		if forgot.forgotten:
			forgot.forgotten = false
			forgot.going = true
	for key: int in _keys:
		if bool((_keys[key] as Array)[3]):
			(_keys[key] as Array)[2] = true
			(_keys[key] as Array)[3] = false
	_gone.clear()
	for room: int in _stones:
		var stone: Array = _stones[room]
		if bool(stone[2]):
			_gone.append(room)
		else:
			stone[1] = minf(float(stone[1]) + frames, _whole_frames())
	for room: int in _gone:
		_stones.erase(room)
	var at: int = _merges.size() - 1
	while at >= 0:
		var merge: Array = _merges[at]
		merge[3] = float(merge[3]) + frames
		if float(merge[3]) >= MERGE_FRAMES * float(merge_stages()):
			_merges.remove_at(at)
		at -= 1
	_step_rows(_items, 3, 4, frames)
	_step_rows(_keys, 1, 2, frames)
	_gone.clear()
	for room: int in _pools:
		var pool := _pools[room] as FountainPoolScript
		pool.step(frames, delta)
		_show_pool(pool)
		if pool.gone():
			_gone.append(room)
	for room: int in _gone:
		(_pools[room] as FountainPoolScript).queue_free()
		_pools.erase(room)
	_redraw()


## Each row of `rows` comes in (its frames at `come`) or, going (`going`), goes; those gone are erased.
func _step_rows(rows: Dictionary, come: int, going: int, frames: float) -> void:
	_gone.clear()
	for key: int in rows:
		var row: Array = rows[key]
		if bool(row[going]):
			row[come] = float(row[come]) - frames
			if float(row[come]) < 0.0:
				_gone.append(key)
		else:
			row[come] = minf(float(row[come]) + frames, _whole_frames())
	for key: int in _gone:
		rows.erase(key)


## The share of its height a thing `come` frames in is drawn at (a stage of STAGES).
func _share(come: float) -> float:
	return STAGES[clampi(floori(come / STAGE_FRAMES), 0, STAGES.size() - 1)]


func _bob(seed_of: int) -> float:
	return roundf(sin((_clock * BOB_RATE + float(seed_of) * 0.37) * PI) * BOB)


func _redraw() -> void:
	_shelf_pass.begin()
	for item: int in _items:
		_shelf_pass.say(item, (_items[item] as Array)[0] as Vector2)
	_shelf_pass.end()
	_key_pass.begin()
	for key: int in _keys:
		_key_pass.say(key, (_keys[key] as Array)[0] as Vector2)
	_key_pass.end()
	_stone_pass.begin()
	for room: int in _stones:
		_stone_pass.say(room, (_stones[room] as Array)[0] as Vector2)
	_stone_pass.end()
	_merge_pass.begin()
	for at in _merges.size():
		_merge_pass.say(at, _merges[at][0] as Vector2)
	_merge_pass.end()


func _on_draw_item(item: int, on: Node2D) -> void:
	if _items.has(item):
		_draw_shelf_item(on, item, _items[item])


func _on_draw_key(key: int, on: Node2D) -> void:
	if _keys.has(key):
		_draw_key(on, key, _keys[key])


func _on_draw_stone(room: int, on: Node2D) -> void:
	if _stones.has(room):
		_draw_stone(on, _stones[room])


func _on_draw_merge(at: int, on: Node2D) -> void:
	if at < _merges.size():
		_draw_merge(on, _merges[at])


func _draw_shelf_item(on: Node2D, item: int, row: Array) -> void:
	var at: Vector2 = (row[0] as Vector2).round()
	if unseen != null and unseen.hides(at):
		return
	var share: float = _share(float(row[3]))
	var choice: Dictionary = row[1]
	if StringName(str(choice.get("kind", ""))) == EventsScript.SHELF_SIGN:
		_draw_sign(on, at, share, int(row[2]))
		return
	# The plinth.
	var plinth_h: float = maxf(roundf(PLINTH.y * share), 1.0)
	on.draw_rect(Rect2(at + Vector2(-PLINTH.x * 0.5, -plinth_h), Vector2(PLINTH.x, plinth_h)), STONE[1])
	on.draw_rect(Rect2(at + Vector2(-PLINTH.x * 0.5, -plinth_h), Vector2(PLINTH.x, 1.0)), STONE[2])
	# The item, coming in from a sliver to whole.
	var size: float = maxf(roundf(ICON * share), 1.0)
	var middle: Vector2 = at + Vector2(0.0, -ICON_LIFT + _bob(item))
	var icon: Texture2D = choice.get("icon") as Texture2D
	var head: Texture2D = choice.get("head") as Texture2D
	var rect := Rect2((middle - Vector2(size, size) * 0.5).round(), Vector2(size, size))
	if head != null:
		# A staff (a rolled one on the staff and sigil altar, RL5b): its head as it lies on the ground
		# (the first frame of its sheet), its frame HEAD_SCALE times the icon's, by the same stages.
		var side: float = size * HEAD_SCALE
		var box := Rect2((middle - Vector2(side, side) * 0.5).round(), Vector2(side, side))
		on.draw_texture_rect_region(head, box, Rect2(Vector2.ZERO, ArtDetail.to_art(head, HEAD_FRAME)))
	elif icon != null:
		on.draw_texture_rect(icon, rect, false)
	else:
		var kind: StringName = StringName(str(choice.get("kind", "")))
		var colour: Color = RED if kind == ItemKinds.POTION else GOLD[1]
		var arm: float = maxf(roundf(size / 3.0), 1.0)
		on.draw_rect(Rect2(rect.position + Vector2(arm, 0.0), Vector2(arm, size)), colour)
		on.draw_rect(Rect2(rect.position + Vector2(0.0, arm), Vector2(size, arm)), colour)
	if share < 1.0:
		return
	_draw_number(on, int(row[2]), at + Vector2(0.0, 3.0))


## A shop's reroll sign standing at `at`, `share` of its height come in, its next price `price`
## under it: the post rises first, then the board, by the stages.
func _draw_sign(on: Node2D, at: Vector2, share: float, price: int) -> void:
	var height: float = maxf(roundf((POST + BOARD.y) * share), 1.0)
	var post_h: float = minf(height, POST)
	on.draw_rect(Rect2(at + Vector2(-2.0, -post_h), Vector2(3.0, post_h)), OUTLINE)
	on.draw_rect(Rect2(at + Vector2(-1.0, -post_h), Vector2(1.0, post_h)), WOOD[1])
	var board_h: float = height - POST
	if board_h > 0.0:
		var top: Vector2 = at + Vector2(-BOARD.x * 0.5, -POST - board_h)
		on.draw_rect(Rect2(top - Vector2.ONE, Vector2(BOARD.x + 2.0, board_h + 2.0)), OUTLINE)
		on.draw_rect(Rect2(top, Vector2(BOARD.x, board_h)), WOOD[1])
		on.draw_rect(Rect2(top, Vector2(BOARD.x, 1.0)), WOOD[2])
		on.draw_rect(Rect2(top + Vector2(0.0, board_h - 1.0), Vector2(BOARD.x, 1.0)), WOOD[0])
		if share >= 1.0:
			# Two arrows chasing round: the top one going right, the bottom one going left.
			var o: Vector2 = top + Vector2(3.0, 2.0)
			on.draw_rect(Rect2(o + Vector2(0.0, 1.0), Vector2(1.0, 2.0)), GOLD[1])
			on.draw_rect(Rect2(o + Vector2(0.0, 0.0), Vector2(7.0, 1.0)), GOLD[1])
			on.draw_rect(Rect2(o + Vector2(5.0, -1.0), Vector2(1.0, 3.0)), GOLD[2])
			on.draw_rect(Rect2(o + Vector2(7.0, 3.0), Vector2(1.0, 2.0)), GOLD[1])
			on.draw_rect(Rect2(o + Vector2(1.0, 5.0), Vector2(7.0, 1.0)), GOLD[1])
			on.draw_rect(Rect2(o + Vector2(2.0, 4.0), Vector2(1.0, 3.0)), GOLD[2])
	if share < 1.0:
		return
	_draw_number(on, price, at + Vector2(0.0, 3.0))


## `value` in gold digits centred on `at` (its top), with a dark outline.
func _draw_number(on: Node2D, value: int, at: Vector2) -> void:
	var text: String = str(maxi(value, 0))
	var width: int = text.length() * (DIGIT.x + 1) - 1
	var left := Vector2(at.x - float(width / 2), at.y).round()
	on.draw_rect(Rect2(left - Vector2.ONE, Vector2(width + 2, DIGIT.y + 2)), OUTLINE)
	for i in text.length():
		var bits: int = DIGITS[text.unicode_at(i) - 48]
		for y in DIGIT.y:
			for x in DIGIT.x:
				if bits & (1 << ((DIGIT.y - 1 - y) * DIGIT.x + (DIGIT.x - 1 - x))) != 0:
					on.draw_rect(Rect2(left + Vector2(i * (DIGIT.x + 1) + x, y), Vector2.ONE), GOLD[1])


func _draw_key(on: Node2D, key: int, row: Array) -> void:
	var at: Vector2 = (row[0] as Vector2).round()
	if unseen != null and unseen.hides(at):
		return
	var share: float = _share(float(row[1]))
	var lift: float = 4.0 + _bob(key)
	on.draw_rect(Rect2(at + Vector2(-3.0, 0.0), Vector2(7.0, 1.0)), Color(0.05, 0.04, 0.08, 0.35))
	var top: Vector2 = at + Vector2(0.0, -lift)
	var length: float = maxf(roundf(8.0 * share), 1.0)
	# Its bow (a ring), its shaft and its bit, in brass with a dark edge.
	on.draw_rect(Rect2(top + Vector2(-5.0, -2.0), Vector2(4.0, 4.0)), GOLD[0])
	on.draw_rect(Rect2(top + Vector2(-4.0, -1.0), Vector2(2.0, 2.0)), OUTLINE)
	on.draw_rect(Rect2(top + Vector2(-1.0, 0.0), Vector2(length, 1.0)), GOLD[1])
	on.draw_rect(Rect2(top + Vector2(-1.0, -1.0), Vector2(length, 1.0)), GOLD[2])
	if share >= 1.0:
		on.draw_rect(Rect2(top + Vector2(length - 3.0, 1.0), Vector2(1.0, 2.0)), GOLD[0])
		on.draw_rect(Rect2(top + Vector2(length - 1.0, 1.0), Vector2(1.0, 2.0)), GOLD[0])


## A Spellmerger's stone (`row`: its place, frames come in), coming in from its foot up by the stages.
func _draw_stone(on: Node2D, row: Array) -> void:
	var at: Vector2 = (row[0] as Vector2).round()
	if unseen != null and unseen.hides(at):
		return
	var share: float = _share(float(row[1]))
	var shown: float = maxf(roundf(STONE_HEIGHT * share), 1.0)
	var top: float = at.y - shown
	on.draw_rect(Rect2(at + Vector2(-FOOT.x * 0.5 - 1.0, 0.0), Vector2(FOOT.x + 2.0, 1.0)), Color(0.05, 0.04, 0.08, 0.35))
	# Each part clipped to what has come in (from its foot up), outlined.
	for part: Rect2 in STONE_PARTS:
		var cut: Rect2 = _below(Rect2(part.position + at, part.size), top)
		if cut.has_area():
			on.draw_rect(cut.grow(1.0), OUTLINE)
	for at_part in STONE_PARTS.size():
		var part: Rect2 = Rect2(STONE_PARTS[at_part].position + at, STONE_PARTS[at_part].size)
		var cut: Rect2 = _below(part, top)
		if not cut.has_area():
			continue
		on.draw_rect(cut, STONE[0] if at_part == 0 else STONE[1])
		if cut.position.y == part.position.y:
			on.draw_rect(Rect2(cut.position, Vector2(cut.size.x, 1.0)), STONE[2])
	if share < 1.0:
		return
	# The slab's face: a dark band and a mana rune on it, stepping through its shades.
	var face := Rect2(at + Vector2(-SLAB.x * 0.5 + 3.0, -STONE_HEIGHT + 3.0), Vector2(SLAB.x - 4.0, 2.0))
	on.draw_rect(face, STONE[0])
	var shade: int = int(_clock * RUNE_RATE * 4.0) % 4
	var glow: Color = MANA[mini(shade, 2) if shade < 3 else 1]
	var middle: Vector2 = Vector2(at.x, face.position.y)
	on.draw_rect(Rect2(middle + Vector2(-4.0, 0.0), Vector2(3.0, 1.0)), glow)
	on.draw_rect(Rect2(middle + Vector2(1.0, 0.0), Vector2(3.0, 1.0)), glow)
	on.draw_rect(Rect2(middle + Vector2(-1.0, 1.0), Vector2(2.0, 1.0)), glow)


## The part of `rect` at or below `top`.
static func _below(rect: Rect2, top: float) -> Rect2:
	var from: float = maxf(rect.position.y, top)
	if from >= rect.end.y:
		return Rect2()
	return Rect2(Vector2(rect.position.x, from), Vector2(rect.size.x, rect.end.y - from))


## A merge (`row`: the stone's place, the card's icon, its new level, frames played), by its stage.
func _draw_merge(on: Node2D, row: Array) -> void:
	var at: Vector2 = (row[0] as Vector2).round()
	if unseen != null and unseen.hides(at):
		return
	var stage: int = floori(float(row[3]) / MERGE_FRAMES)
	var icon: Texture2D = row[1] as Texture2D
	var middle: Vector2 = at + Vector2(0.0, -MERGE_LIFT)
	var drawing_in: int = MERGE_OFFSETS.size()
	var burst: int = drawing_in + BURST_RINGS.size()
	var held: int = burst + HOLD_STAGES
	if stage < drawing_in:
		# The two copies, from either side, drawn together a step a stage.
		var offset: float = MERGE_OFFSETS[stage]
		if offset > 0.0:
			_draw_card(on, middle + Vector2(-offset, 0.0), icon, 1.0)
			_draw_card(on, middle + Vector2(offset, 0.0), icon, 1.0)
		else:
			_draw_card(on, middle, icon, 1.0)
		return
	if stage < burst:
		var ring: float = BURST_RINGS[stage - drawing_in] + ICON * 0.5
		_draw_ring(on, middle, ring)
		_draw_card(on, middle, icon, 1.0)
		return
	if stage < held:
		_draw_card(on, middle, icon, 1.0)
		_draw_pips(on, middle + Vector2(0.0, ICON * 0.5 + 2.0), int(row[2]))
		return
	# It sinks into the stone, a stage smaller each.
	var sink: int = clampi(stage - held, 0, STAGES.size() - 1)
	var share: float = STAGES[STAGES.size() - 1 - sink]
	_draw_card(on, middle + Vector2(0.0, float(sink) * 4.0), icon, share)


## One copy at `middle`, `share` of its size: the card's icon, else a plain card in mana's shades.
func _draw_card(on: Node2D, middle: Vector2, icon: Texture2D, share: float) -> void:
	var size: float = maxf(roundf(ICON * share), 1.0)
	var rect := Rect2((middle - Vector2(size, size) * 0.5).round(), Vector2(size, size))
	on.draw_rect(rect.grow(1.0), OUTLINE)
	if icon != null:
		on.draw_texture_rect(icon, rect, false)
	else:
		on.draw_rect(rect, MANA[1])
		on.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1.0)), MANA[2])


## A square ring of gold `radius` round `middle`, a pixel wide.
func _draw_ring(on: Node2D, middle: Vector2, radius: float) -> void:
	var box := Rect2((middle - Vector2(radius, radius)).round(), Vector2(radius, radius) * 2.0)
	on.draw_rect(box, GOLD[2], false, 1.0)
	on.draw_rect(box.grow(-1.0), GOLD[1], false, 1.0)


## `level` gold pips centred under `at`, two pixels each a pixel apart.
func _draw_pips(on: Node2D, at: Vector2, level: int) -> void:
	var width: float = float(level) * 3.0 - 1.0
	var left: Vector2 = Vector2(at.x - floorf(width * 0.5), at.y).round()
	on.draw_rect(Rect2(left - Vector2.ONE, Vector2(width + 2.0, 4.0)), OUTLINE)
	for pip in level:
		on.draw_rect(Rect2(left + Vector2(float(pip) * 3.0, 0.0), Vector2(2.0, 2.0)), GOLD[1])
