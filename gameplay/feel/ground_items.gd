extends Node2D
## The items on the ground (items I6, docs/milestones/items.md, "The ground"): each one Items says
## lies somewhere (`ground_item_changed`) is drawn there, on the floor under the bodies, with a soft
## shadow, bobbing a pixel so it reads as something to take: a staff as its head lying on its side
## (the first frame of its head sheet, pointing right, in the first ramp), a card as its icon. Gone
## (an empty view), it is drawn no more.
##
## **By its tier** (docs/milestones/run-loop.md, RL1; the view's `tier`, `LootTier`, told by Items):
## its ring on the floor, its drop (a hop up to a high arc with a hang and bounces), its
## pillar of light rising by stages and its burst as it lands are `LootLooks`' table. As it lands it
## says so (`landed`): Feel plays the tier's sound, flash and shake (`loot_landings.gd`). An item said
## again in the frame it went (a restore says everything again) lies still, with no drop. Its edge
## marker and Y map icon are `loot_markers.gd`'s and the map's, from `spots`; it has no name label: the
## pickup hint names the item in reach. **Only the item in reach is outlined** (the owner, 2026-12-03: "The colored
## squares on an item needs to go. Can it be an outline on the highlighted item instead?"), by its sprite's
## shape in the tier's colour (`LootLooks.draw_silhouette`), stepping in and out over 3 looks.
##
## Each is drawn on an item of its own (`PlaceItems`).
##
## A child of Feel, in world space. View only, on real time: never state, nothing in the game reads
## it. It allocates only as items come and go.

const EventsScript := preload("res://core/events/events.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const PlaceItemsScript := preload("res://gameplay/feel/place_items.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")

## An item of `tier` landed at `at` (world pixels) from its drop: its sound, flash and shake are
## Feel's (`loot_landings.gd`).
signal landed(tier: int, at: Vector2)

## Under the bodies (drawn before the world at the same z), over the floor's marks.
const Z: int = 0
## A frame of a staff's head sheet, and where its grip is in it (content/wizard/README.md), in world
## units (a sheet at 2x detail has twice as many of its own pixels: ArtDetail).
const HEAD_FRAME: Vector2 = Vector2(48.0, 48.0)
const HEAD_GRIP: Vector2 = Vector2(24.0, 27.0)
## A card's icon is drawn this big, in world units: its icon's own size (16 world units, 32 art pixels
## at 2x detail), so at the cameras' resting zoom every art pixel of it is one pixel of the picture
## (the owner, 2026-11-26: "draw floor cards bigger"; it was 12). Its pickup radius is the items'.
const ICON_SIZE: Vector2 = Vector2(16.0, 16.0)
## How high it floats over its shadow, how far it bobs and how fast (a second each way).
const LIFT: float = 6.0
const BOB: float = 1.0
const BOB_RATE: float = 1.2
const SHADOW: Color = Color(0.05, 0.04, 0.08, 0.35)
const SHADOW_HALF: Vector2 = Vector2(7.0, 2.5)
## The half size of a rare item's ring on the floor (world pixels), round its shadow.
const RING_HALF: Vector2 = Vector2(11.0, 4.0)

## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: drawn
## everywhere): what lies there is left out, and drawn as it stands from the room's reveal (Feel
## draws this again whenever the mask changes).
var unseen: UnseenMaskScript = null
## Feel's view boxes, for its pass: what is far from every view is not drawn again.
var view_boxes: ViewBoxesScript:
	get:
		return _drawn.view_boxes
	set(value):
		_drawn.view_boxes = value
## An item of its own for each.
var _drawn := PlaceItemsScript.new(&"Items", _draw_item)
## By item number: [where, the view, its tier, its drop's start on `_clock` (-INF: lies still), landed,
## its outline's progress (`LootLooks.outline_progress`)].
var _items: Dictionary = {}
## By seat: the item in reach (-1: none).
var _near: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _clock: float = 0.0
var _shadow: PackedVector2Array = PackedVector2Array()
## The item numbers gone this frame: one said again in the same frame (a restore) lies still.
var _gone_now: Dictionary = {}
## Scratch: the items that landed this frame (no allocation a frame).
var _landed_now: Array[int] = []


func _init() -> void:
	add_child(_drawn)


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 12:
		var turn: float = TAU * float(i) / 12.0
		_shadow.append(Vector2(cos(turn) * SHADOW_HALF.x, sin(turn) * SHADOW_HALF.y))


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.ground_item_changed, _on_ground_item_changed)
		ViewLater.hear(events.item_near_changed, _on_item_near_changed)


## The item each seat's driven body has in reach (-1: none): the one with the outline.
func _on_item_near_changed(player: int, item: int, _at: Vector2, _view: Dictionary) -> void:
	if player >= 0 and player < _near.size():
		_near[player] = item


## Item `item`'s outline look now, 0 .. LootLooks.OUTLINE_STEPS (0: none; for tests).
func outline_of(item: int) -> int:
	return LootLooksScript.outline_look(float((_items[item] as Array)[5])) if _items.has(item) else 0


## How many items it draws (for tests).
func count() -> int:
	return _items.size()


## The view it draws item `item` by, empty for none (for tests).
func view_of(item: int) -> Dictionary:
	return (_items[item] as Array)[1] if _items.has(item) else {}


## Item `item`'s tier as drawn (-1: not drawn; for tests).
func tier_of(item: int) -> int:
	return int((_items[item] as Array)[2]) if _items.has(item) else -1


## How high item `item` is over its resting place in its drop now (world pixels; for tests).
func lift_of(item: int) -> float:
	if not _items.has(item):
		return 0.0
	return LootLooksScript.drop_lift(int((_items[item] as Array)[2]), _clock - float((_items[item] as Array)[3]))


## Whether item `item` has landed (or lies still from the start; for tests).
func has_landed(item: int) -> bool:
	return _items.has(item) and bool((_items[item] as Array)[4])


## Every item drawn: the item numbers into `numbers`, where each lies into `places` and its tier into
## `tiers` (cleared first; no allocation once they are large enough). The markers and the map read it.
func spots(numbers: PackedInt32Array, places: PackedVector2Array, tiers: PackedInt32Array) -> int:
	var found: int = 0
	numbers.resize(maxi(numbers.size(), _items.size()))
	places.resize(maxi(places.size(), _items.size()))
	tiers.resize(maxi(tiers.size(), _items.size()))
	for item: int in _items:
		var row: Array = _items[item]
		numbers[found] = item
		places[found] = row[0]
		tiers[found] = row[2]
		found += 1
	return found


func _on_ground_item_changed(item: int, at: Vector2, view: Dictionary) -> void:
	if view.is_empty():
		if _items.erase(item):
			_gone_now[item] = true
	else:
		var tier: int = LootLooksScript.tier_of(int(view.get("tier", LootLooksScript.COMMON)))
		var still: bool = _items.has(item) or _gone_now.has(item)
		var shown: float = float((_items[item] as Array)[5]) if _items.has(item) else 0.0
		_items[item] = [at, view, tier, -INF if still else _clock, still, shown]
	_redraw()


func _process(delta: float) -> void:
	_gone_now.clear()
	if _items.is_empty():
		return
	_clock += delta
	_landed_now.clear()
	for item: int in _items:
		var row: Array = _items[item]
		row[5] = LootLooksScript.outline_progress(float(row[5]), _near.has(item), delta * 60.0)
		if not bool(row[4]) and _clock - float(row[3]) >= LootLooksScript.land_seconds(int(row[2])):
			row[4] = true
			_landed_now.append(item)
	for item: int in _landed_now:
		var row: Array = _items[item]
		landed.emit(int(row[2]), row[0] as Vector2)
	_redraw()


func _redraw() -> void:
	_drawn.begin()
	for item: int in _items:
		_drawn.say(item, (_items[item] as Array)[0] as Vector2)
	_drawn.end()


## Item `item`, on `on`.
func _draw_item(item: int, on: Node2D) -> void:
	if not _items.has(item):
		return
	var row: Array = _items[item]
	var at: Vector2 = row[0]
	if unseen != null and unseen.hides(at):
		return
	var view: Dictionary = row[1]
	var tier: int = row[2]
	var since: float = _clock - float(row[3])
	var landed_since: float = since - LootLooksScript.land_seconds(tier)
	# Each one bobs a little out of step with the next, once its drop is over.
	var lift: float = LIFT + roundf(sin((_clock * BOB_RATE + float(item) * 0.37) * PI) * BOB)
	lift += LootLooksScript.drop_lift(tier, since)
	at = at.round()
	on.draw_set_transform(at)
	LootLooksScript.draw_pillar(on, Vector2.ZERO, tier, _clock, LootLooksScript.pillar_share(tier, _pillar_seconds(row, landed_since)), item)
	LootLooksScript.draw_ring(on, Vector2.ZERO, RING_HALF, tier, _clock)
	on.draw_colored_polygon(_shadow, SHADOW)
	var look: int = LootLooksScript.outline_look(float(row[5]))
	var head: Texture2D = view.get("head") as Texture2D
	var icon: Texture2D = view.get("icon") as Texture2D
	if head != null:
		var box := Rect2(Vector2(-HEAD_GRIP.x, -HEAD_GRIP.y - lift + 4.0), HEAD_FRAME)
		var region: Rect2 = head_region(head)
		LootLooksScript.draw_silhouette(on, head, box, region, tier, _clock, look)
		on.draw_texture_rect_region(head, box, region)
	elif icon != null:
		var box := Rect2(Vector2(-ICON_SIZE.x * 0.5, -ICON_SIZE.y - lift + 4.0), ICON_SIZE)
		LootLooksScript.draw_silhouette(on, icon, box, Rect2(), tier, _clock, look)
		on.draw_texture_rect(icon, box, false)
	if float(row[3]) != -INF:
		LootLooksScript.draw_burst(on, Vector2.ZERO, tier, _clock, landed_since)


## Seconds since `row`'s item landed for its pillar: INF for one lying still from the start, below 0
## while it is still dropping.
static func _pillar_seconds(row: Array, landed_since: float) -> float:
	if float(row[3]) == -INF:
		return INF
	return landed_since if bool(row[4]) else -1.0


## The frame of `head` (a head sheet) drawn for a staff on the ground: its first, in its own pixels.
static func head_region(head: Texture2D) -> Rect2:
	return Rect2(Vector2.ZERO, ArtDetail.to_art(head, HEAD_FRAME))
