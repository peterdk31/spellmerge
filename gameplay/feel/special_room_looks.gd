extends Node2D
## The special rooms' things as the view draws them (connected biomes CB11, decisions 19 to 21): a
## shop's items on their shelf, a fountain's pool and a key on the floor. It shows what the bus says
## (`shelf_changed`, `fountain_changed`, `key_shown`) and nothing else; nothing in the game reads it.
##
## - **A shelf item:** a stone plinth with the item over it (a staff's head, RL5b; a card's icon, else a mark of its kind:
##   a red cross for health) bobbing a pixel, and its price under it in small gold digits.
## - **A fountain:** a stone basin round its pool, the water in it a band of the water's shades whose
##   height follows the healing left, a ripple running along its top while any is left.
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
## frames each, never popping; a pool's water moves a pixel a frame to its new height. Whole pixels,
## never a fade. After a restore (-1 told for keys and fountains, then each said again; a shelf item
## said again) what is said again in the same frame keeps how far it had come in. A child of Feel, top level (world space); view only, on
## real time.

const EventsScript := preload("res://core/events/events.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")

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
const WATER: PackedColorArray = [Color("0f4a44"), Color("1e9c8c"), Color("6fdcc0")]
const OUTLINE: Color = Color("14121f")
const WOOD: PackedColorArray = [Color("3d2a2e"), Color("7a4a35"), Color("b27a4a")]
const MANA: PackedColorArray = [Color("161c55"), Color("2c3aa8"), Color("6f86f0")]
## A reroll sign's board and how high its post holds it.
const BOARD: Vector2 = Vector2(14.0, 10.0)
const POST: float = 12.0

## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: drawn
## everywhere): what lies there is left out, and drawn as it stands from the room's reveal (Feel
## draws this again whenever the mask changes).
var unseen: UnseenMaskScript = null
## Shelf items by number: [at, choice view, price, frames come in, going].
var _items: Dictionary = {}
## Fountains by room: [area, pixels of water drawn, wanted pixels, frames come in, forgotten].
var _pools: Dictionary = {}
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


func _ready() -> void:
	z_index = Z
	top_level = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind(events: EventsScript) -> void:
	if events == null:
		return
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
	queue_redraw()


func _on_merger_shown(room: int, at: Vector2, shown: bool) -> void:
	if room < 0:
		# Forgotten: those not said again by the next frame go; one said again keeps how far it came in.
		for kept: int in _stones:
			(_stones[kept] as Array)[2] = true
		queue_redraw()
		return
	if not shown:
		_stones.erase(room)
	elif _stones.has(room):
		var row: Array = _stones[room]
		row[0] = at
		row[2] = false
	else:
		_stones[room] = [at, 0.0, false]
	queue_redraw()


func _on_card_merged(_player: int, card: StringName, level: int, _coins: int, at: Vector2) -> void:
	var icon: Texture2D = icon_of.call(card) as Texture2D if icon_of.is_valid() else null
	_merges.append([at, icon, level, 0.0])
	queue_redraw()


## The pixels of water drawn in room `room`'s pool (-1: no pool; for tests).
func water_of(room: int) -> int:
	return int((_pools[room] as Array)[1]) if _pools.has(room) else -1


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
	queue_redraw()


func _on_fountain_changed(room: int, area: Rect2, left: float, most: float) -> void:
	if room < 0:
		# Forgotten (the world went, or a restore says each again): those not said again by the
		# next frame go; one said again keeps how far it had come in.
		for kept: int in _pools:
			(_pools[kept] as Array)[4] = true
		queue_redraw()
		return
	var wanted: int = _water_pixels(area, left, most)
	if _pools.has(room):
		var row: Array = _pools[room]
		row[0] = area
		row[2] = wanted
		row[4] = false
	else:
		_pools[room] = [area, wanted, wanted, 0.0, false]
	queue_redraw()


func _on_key_shown(key: int, at: Vector2, lying: bool) -> void:
	if key < 0:
		# Forgotten: each key goes unless said again (a restore), keeping how far it had come in.
		for kept: int in _keys:
			(_keys[kept] as Array)[3] = true
		queue_redraw()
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
	queue_redraw()


## How many pixels of water a pool of `area` holding `left` of `most` shows.
static func _water_pixels(area: Rect2, left: float, most: float) -> int:
	var depth: int = maxi(int(area.size.y) - 4, 0)
	if most <= 0.0 or depth == 0:
		return 0
	return ceili(clampf(left / most, 0.0, 1.0) * float(depth))


func _whole_frames() -> float:
	return STAGE_FRAMES * float(STAGES.size())


func _process(delta: float) -> void:
	if _items.is_empty() and _pools.is_empty() and _keys.is_empty() and _stones.is_empty() and _merges.is_empty():
		return
	_clock += delta
	var frames: float = delta * 60.0
	# What a -1 forgot and was not said again by now goes (keys back down their stages; pools at once).
	_gone.clear()
	for room: int in _pools:
		if bool((_pools[room] as Array)[4]):
			_gone.append(room)
	for room: int in _gone:
		_pools.erase(room)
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
	for room: int in _pools:
		var row: Array = _pools[room]
		row[3] = minf(float(row[3]) + frames, _whole_frames())
		var drawn: int = int(row[1])
		var wanted: int = int(row[2])
		if drawn != wanted:
			row[1] = drawn + (1 if wanted > drawn else -1)
	queue_redraw()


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


func _draw() -> void:
	for room: int in _pools:
		_draw_pool(_pools[room])
	for item: int in _items:
		_draw_item(item, _items[item])
	for key: int in _keys:
		_draw_key(key, _keys[key])
	for room: int in _stones:
		_draw_stone(_stones[room])
	for merge: Array in _merges:
		_draw_merge(merge)


func _draw_pool(row: Array) -> void:
	var area: Rect2 = (row[0] as Rect2)
	if unseen != null and unseen.hides(area.get_center()):
		return
	var share: float = _share(float(row[3]))
	var box := Rect2i(Vector2i(area.position.round()), Vector2i(area.size.round()))
	# The basin's rim comes in from the bottom up by stages; the water within it.
	var rim_h: int = maxi(roundi(float(box.size.y + 4) * share), 1)
	var outer := Rect2i(box.position - Vector2i(2, 2), box.size + Vector2i(4, 4))
	var top: int = outer.end.y - rim_h
	draw_rect(Rect2(Vector2(outer.position.x, top), Vector2(outer.size.x, rim_h)), STONE[1])
	draw_rect(Rect2(Vector2(outer.position.x, top), Vector2(outer.size.x, 1)), STONE[2])
	draw_rect(Rect2(Vector2(outer.position.x, outer.end.y - 1), Vector2(outer.size.x, 1)), STONE[0])
	var inner := Rect2i(box.position + Vector2i(1, 1), box.size - Vector2i(2, 2))
	if inner.size.x <= 0 or inner.size.y <= 0:
		return
	var inner_top: int = maxi(inner.position.y, top + 2)
	if inner_top < inner.end.y:
		draw_rect(Rect2(Vector2(inner.position.x, inner_top), Vector2(inner.size.x, inner.end.y - inner_top)), STONE[0])
	var water: int = mini(int(row[1]), inner.size.y)
	if water <= 0 or share < 1.0:
		return
	var surface: int = inner.end.y - water
	draw_rect(Rect2(Vector2(inner.position.x, surface), Vector2(inner.size.x, water)), WATER[1])
	draw_rect(Rect2(Vector2(inner.position.x, inner.end.y - maxi(water / 3, 1)), Vector2(inner.size.x, maxi(water / 3, 1))), WATER[0])
	# A ripple running along the surface.
	var phase: int = int(_clock * 8.0) % 6
	var x: int = inner.position.x + phase
	while x < inner.end.x:
		draw_rect(Rect2(Vector2(x, surface), Vector2(mini(2, inner.end.x - x), 1)), WATER[2])
		x += 6


func _draw_item(item: int, row: Array) -> void:
	var at: Vector2 = (row[0] as Vector2).round()
	if unseen != null and unseen.hides(at):
		return
	var share: float = _share(float(row[3]))
	var choice: Dictionary = row[1]
	if StringName(str(choice.get("kind", ""))) == EventsScript.SHELF_SIGN:
		_draw_sign(at, share, int(row[2]))
		return
	# The plinth.
	var plinth_h: float = maxf(roundf(PLINTH.y * share), 1.0)
	draw_rect(Rect2(at + Vector2(-PLINTH.x * 0.5, -plinth_h), Vector2(PLINTH.x, plinth_h)), STONE[1])
	draw_rect(Rect2(at + Vector2(-PLINTH.x * 0.5, -plinth_h), Vector2(PLINTH.x, 1.0)), STONE[2])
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
		draw_texture_rect_region(head, box, Rect2(Vector2.ZERO, ArtDetail.to_art(head, HEAD_FRAME)))
	elif icon != null:
		draw_texture_rect(icon, rect, false)
	else:
		var kind: StringName = StringName(str(choice.get("kind", "")))
		var colour: Color = RED if kind == ItemKinds.POTION else GOLD[1]
		var arm: float = maxf(roundf(size / 3.0), 1.0)
		draw_rect(Rect2(rect.position + Vector2(arm, 0.0), Vector2(arm, size)), colour)
		draw_rect(Rect2(rect.position + Vector2(0.0, arm), Vector2(size, arm)), colour)
	if share < 1.0:
		return
	_draw_number(int(row[2]), at + Vector2(0.0, 3.0))


## A shop's reroll sign standing at `at`, `share` of its height come in, its next price `price`
## under it: the post rises first, then the board, by the stages.
func _draw_sign(at: Vector2, share: float, price: int) -> void:
	var height: float = maxf(roundf((POST + BOARD.y) * share), 1.0)
	var post_h: float = minf(height, POST)
	draw_rect(Rect2(at + Vector2(-2.0, -post_h), Vector2(3.0, post_h)), OUTLINE)
	draw_rect(Rect2(at + Vector2(-1.0, -post_h), Vector2(1.0, post_h)), WOOD[1])
	var board_h: float = height - POST
	if board_h > 0.0:
		var top: Vector2 = at + Vector2(-BOARD.x * 0.5, -POST - board_h)
		draw_rect(Rect2(top - Vector2.ONE, Vector2(BOARD.x + 2.0, board_h + 2.0)), OUTLINE)
		draw_rect(Rect2(top, Vector2(BOARD.x, board_h)), WOOD[1])
		draw_rect(Rect2(top, Vector2(BOARD.x, 1.0)), WOOD[2])
		draw_rect(Rect2(top + Vector2(0.0, board_h - 1.0), Vector2(BOARD.x, 1.0)), WOOD[0])
		if share >= 1.0:
			# Two arrows chasing round: the top one going right, the bottom one going left.
			var o: Vector2 = top + Vector2(3.0, 2.0)
			draw_rect(Rect2(o + Vector2(0.0, 1.0), Vector2(1.0, 2.0)), GOLD[1])
			draw_rect(Rect2(o + Vector2(0.0, 0.0), Vector2(7.0, 1.0)), GOLD[1])
			draw_rect(Rect2(o + Vector2(5.0, -1.0), Vector2(1.0, 3.0)), GOLD[2])
			draw_rect(Rect2(o + Vector2(7.0, 3.0), Vector2(1.0, 2.0)), GOLD[1])
			draw_rect(Rect2(o + Vector2(1.0, 5.0), Vector2(7.0, 1.0)), GOLD[1])
			draw_rect(Rect2(o + Vector2(2.0, 4.0), Vector2(1.0, 3.0)), GOLD[2])
	if share < 1.0:
		return
	_draw_number(price, at + Vector2(0.0, 3.0))


## `value` in gold digits centred on `at` (its top), with a dark outline.
func _draw_number(value: int, at: Vector2) -> void:
	var text: String = str(maxi(value, 0))
	var width: int = text.length() * (DIGIT.x + 1) - 1
	var left := Vector2(at.x - float(width / 2), at.y).round()
	draw_rect(Rect2(left - Vector2.ONE, Vector2(width + 2, DIGIT.y + 2)), OUTLINE)
	for i in text.length():
		var bits: int = DIGITS[text.unicode_at(i) - 48]
		for y in DIGIT.y:
			for x in DIGIT.x:
				if bits & (1 << ((DIGIT.y - 1 - y) * DIGIT.x + (DIGIT.x - 1 - x))) != 0:
					draw_rect(Rect2(left + Vector2(i * (DIGIT.x + 1) + x, y), Vector2.ONE), GOLD[1])


func _draw_key(key: int, row: Array) -> void:
	var at: Vector2 = (row[0] as Vector2).round()
	if unseen != null and unseen.hides(at):
		return
	var share: float = _share(float(row[1]))
	var lift: float = 4.0 + _bob(key)
	draw_rect(Rect2(at + Vector2(-3.0, 0.0), Vector2(7.0, 1.0)), Color(0.05, 0.04, 0.08, 0.35))
	var top: Vector2 = at + Vector2(0.0, -lift)
	var length: float = maxf(roundf(8.0 * share), 1.0)
	# Its bow (a ring), its shaft and its bit, in brass with a dark edge.
	draw_rect(Rect2(top + Vector2(-5.0, -2.0), Vector2(4.0, 4.0)), GOLD[0])
	draw_rect(Rect2(top + Vector2(-4.0, -1.0), Vector2(2.0, 2.0)), OUTLINE)
	draw_rect(Rect2(top + Vector2(-1.0, 0.0), Vector2(length, 1.0)), GOLD[1])
	draw_rect(Rect2(top + Vector2(-1.0, -1.0), Vector2(length, 1.0)), GOLD[2])
	if share >= 1.0:
		draw_rect(Rect2(top + Vector2(length - 3.0, 1.0), Vector2(1.0, 2.0)), GOLD[0])
		draw_rect(Rect2(top + Vector2(length - 1.0, 1.0), Vector2(1.0, 2.0)), GOLD[0])


## A Spellmerger's stone (`row`: its place, frames come in), coming in from its foot up by the stages.
func _draw_stone(row: Array) -> void:
	var at: Vector2 = (row[0] as Vector2).round()
	if unseen != null and unseen.hides(at):
		return
	var share: float = _share(float(row[1]))
	var shown: float = maxf(roundf(STONE_HEIGHT * share), 1.0)
	var top: float = at.y - shown
	draw_rect(Rect2(at + Vector2(-FOOT.x * 0.5 - 1.0, 0.0), Vector2(FOOT.x + 2.0, 1.0)), Color(0.05, 0.04, 0.08, 0.35))
	# Each part clipped to what has come in (from its foot up), outlined.
	for part: Rect2 in STONE_PARTS:
		var cut: Rect2 = _below(Rect2(part.position + at, part.size), top)
		if cut.has_area():
			draw_rect(cut.grow(1.0), OUTLINE)
	for at_part in STONE_PARTS.size():
		var part: Rect2 = Rect2(STONE_PARTS[at_part].position + at, STONE_PARTS[at_part].size)
		var cut: Rect2 = _below(part, top)
		if not cut.has_area():
			continue
		draw_rect(cut, STONE[0] if at_part == 0 else STONE[1])
		if cut.position.y == part.position.y:
			draw_rect(Rect2(cut.position, Vector2(cut.size.x, 1.0)), STONE[2])
	if share < 1.0:
		return
	# The slab's face: a dark band and a mana rune on it, stepping through its shades.
	var face := Rect2(at + Vector2(-SLAB.x * 0.5 + 3.0, -STONE_HEIGHT + 3.0), Vector2(SLAB.x - 4.0, 2.0))
	draw_rect(face, STONE[0])
	var shade: int = int(_clock * RUNE_RATE * 4.0) % 4
	var glow: Color = MANA[mini(shade, 2) if shade < 3 else 1]
	var middle: Vector2 = Vector2(at.x, face.position.y)
	draw_rect(Rect2(middle + Vector2(-4.0, 0.0), Vector2(3.0, 1.0)), glow)
	draw_rect(Rect2(middle + Vector2(1.0, 0.0), Vector2(3.0, 1.0)), glow)
	draw_rect(Rect2(middle + Vector2(-1.0, 1.0), Vector2(2.0, 1.0)), glow)


## The part of `rect` at or below `top`.
static func _below(rect: Rect2, top: float) -> Rect2:
	var from: float = maxf(rect.position.y, top)
	if from >= rect.end.y:
		return Rect2()
	return Rect2(Vector2(rect.position.x, from), Vector2(rect.size.x, rect.end.y - from))


## A merge (`row`: the stone's place, the card's icon, its new level, frames played), by its stage.
func _draw_merge(row: Array) -> void:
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
			_draw_card(middle + Vector2(-offset, 0.0), icon, 1.0)
			_draw_card(middle + Vector2(offset, 0.0), icon, 1.0)
		else:
			_draw_card(middle, icon, 1.0)
		return
	if stage < burst:
		var ring: float = BURST_RINGS[stage - drawing_in] + ICON * 0.5
		_draw_ring(middle, ring)
		_draw_card(middle, icon, 1.0)
		return
	if stage < held:
		_draw_card(middle, icon, 1.0)
		_draw_pips(middle + Vector2(0.0, ICON * 0.5 + 2.0), int(row[2]))
		return
	# It sinks into the stone, a stage smaller each.
	var sink: int = clampi(stage - held, 0, STAGES.size() - 1)
	var share: float = STAGES[STAGES.size() - 1 - sink]
	_draw_card(middle + Vector2(0.0, float(sink) * 4.0), icon, share)


## One copy at `middle`, `share` of its size: the card's icon, else a plain card in mana's shades.
func _draw_card(middle: Vector2, icon: Texture2D, share: float) -> void:
	var size: float = maxf(roundf(ICON * share), 1.0)
	var rect := Rect2((middle - Vector2(size, size) * 0.5).round(), Vector2(size, size))
	draw_rect(rect.grow(1.0), OUTLINE)
	if icon != null:
		draw_texture_rect(icon, rect, false)
	else:
		draw_rect(rect, MANA[1])
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1.0)), MANA[2])


## A square ring of gold `radius` round `middle`, a pixel wide.
func _draw_ring(middle: Vector2, radius: float) -> void:
	var box := Rect2((middle - Vector2(radius, radius)).round(), Vector2(radius, radius) * 2.0)
	draw_rect(box, GOLD[2], false, 1.0)
	draw_rect(box.grow(-1.0), GOLD[1], false, 1.0)


## `level` gold pips centred under `at`, two pixels each a pixel apart.
func _draw_pips(at: Vector2, level: int) -> void:
	var width: float = float(level) * 3.0 - 1.0
	var left: Vector2 = Vector2(at.x - floorf(width * 0.5), at.y).round()
	draw_rect(Rect2(left - Vector2.ONE, Vector2(width + 2.0, 4.0)), OUTLINE)
	for pip in level:
		draw_rect(Rect2(left + Vector2(float(pip) * 3.0, 0.0), Vector2(2.0, 2.0)), GOLD[1])
