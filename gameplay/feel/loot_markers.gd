extends Node2D
## Loot's name labels, its markers at a view's edge and its flashes (docs/milestones/run-loop.md, RL1,
## "How it lands, by tier"; the owner, 2026-12-02: "Reward chests are difficult to spot."), by the
## tier the simulation told (`LootLooks`' table):
##
## - **Labels** (the owner, 2026-12-03: "Drop the suffixes! The colors already shows the rarity. Only
##   show names for the item that is about to be picked up."): only the item of uncommon or better
##   in reach of a driven body (`item_near_changed`, the one the pickup rule would take; each seat's
##   own), in a view of that seat, has its name over it in its tier's colour (larger from very rare
##   up; the fabled's cycling), no tier name. It grows in and shrinks out over STAGES looks (its
##   letters a stage at a time, rising whole pixels). Every other lying item has none.
## - **Edge markers:** a chest (on the views holding its player only: it is that player's), and an
##   item of rare or better (on the views whose wizards are within `LootLooks.MARK_REACH` of it; a
##   fabled one on every view of this machine), out of a view, gets a small arrow at that view's edge
##   in its tier's colour pointing at it, a chest's with a lid over it; very rare and up pulse by a
##   whole pixel. At most MOST_A_VIEW a view, a chest's first.
## - **Only for rooms the party has seen** (`sight`: the held Y map's `reveals_loot`): a room entered
##   or shown by the map (`map_reveal`), a secret room only once found or sensed (`secret_sense`); the
##   dimmed unvisited rooms never give a chest or loot away. The map's icons follow the same rule.
## - **Flashes** (`flash`): a stepped brightening of the views that show it, up FLASH_LEVELS and back,
##   each held STAGE_SECONDS (at least 3 frames), in its tier's light, never a full-screen white; off
##   with the flash setting (`Feel.flash_enabled`, for photosensitivity).
##
## **Smooth** (docs/STYLE.md): a marker grows in and shrinks out over STAGES looks of whole pixels.
## Feel puts it on the marker layer, under the foes' and teammates' markers, in layout pixels
## (core/display/picture_grid.gd), so it is the same size whatever a view's zoom. It also gathers the
## loot lying this frame (`spot_*`) for the held Y map's icons. View only, on Feel's real clock:
## nothing in the game reads it, and it allocates only as loot comes and goes.

const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")
const GroundItemsScript := preload("res://gameplay/feel/ground_items.gd")
const RewardItemsScript := preload("res://gameplay/feel/reward_items.gd")

## How far inside its view's edge a marker sits, in layout pixels.
const INSET: float = 12.0
## A thing gets a marker once it is this far outside its view's cell (layout pixels), and a label
## while it is inside.
const OUT_BY: float = 8.0
## The most markers a view shows.
const MOST_A_VIEW: int = 6
## The looks a marker grows in and shrinks out by, and the least real seconds between two (3 frames
## at 60 a second; a flash's levels the same).
const STAGES: int = 3
const STAGE_SECONDS: float = 0.05
## A marker's size a stage (layout pixels: its length, tip to back, and half its width).
const LENGTH_STEP: float = 3.0
const HALF_WIDTH_STEP: float = 1.5
const WAYS: int = 16
## A label sits this far over the thing's resting place (world pixels).
const LABEL_RISE: float = 30.0
const LABEL_OUTLINE: int = 2
## A label rises this many layout pixels a look as it grows in.
const LABEL_STEP: int = 2
## A flash's levels (how much of its light is laid over the view), up and back down.
const FLASH_LEVELS: PackedFloat32Array = [0.06, 0.12, 0.18, 0.12, 0.06]
## Every seat, a bit each.
const ALL_SEATS: int = (1 << ActorsScript.SEATS) - 1
## The most things it gathers a frame (more lie unmarked: the floor's cap keeps far fewer).
const MOST_SPOTS: int = 64

## The held Y map, whose rule says which rooms give their loot away (`reveals_loot(at, seats)`; null:
## every room).
var sight: Object = null

## The loot lying this frame, for the map's icons: how many, then by spot its place (world pixels),
## its tier, whether it is a chest, its player (a chest's; -1 an item) and its item or offer number.
var spot_count: int = 0
var spot_at: PackedVector2Array = PackedVector2Array()
var spot_tier: PackedInt32Array = PackedInt32Array()
var spot_chest: PackedByteArray = PackedByteArray()
var spot_player: PackedInt32Array = PackedInt32Array()
var spot_number: PackedInt32Array = PackedInt32Array()

## The markers by key (a spot's key and its view's id): [look 0..STAGES, place, way, tier, chest,
## wanted this frame].
var _markers: Dictionary = {}
## By item number, the seats whose driven body has it in reach (`item_near_changed`), a bit a seat.
var _near_seats: Dictionary = {}
## The labels' looks by item number and view id (`number << 4 | id`): [look 0..STAGES, wanted this frame].
var _label_looks: Dictionary = {}
## Labels this frame: by label, its place (layout pixels), its tier, its text and its look.
var _label_count: int = 0
var _label_look: PackedInt32Array = PackedInt32Array()
var _label_at: PackedVector2Array = PackedVector2Array()
var _label_tier: PackedInt32Array = PackedInt32Array()
var _label_text: PackedStringArray = PackedStringArray()
## Flashes by view id: [start on `_clock`, tier].
var _flashes: Dictionary = {}
## The views as stepped last (for drawing the flashes over their cells).
var _views: ScreenViewsScript = null
var _clock: float = 0.0
var _since: float = 0.0
## Scratch, sized once.
var _items_n: PackedInt32Array = PackedInt32Array()
var _items_at: PackedVector2Array = PackedVector2Array()
var _items_tier: PackedInt32Array = PackedInt32Array()
var _chests_n: PackedInt32Array = PackedInt32Array()
var _chests_at: PackedVector2Array = PackedVector2Array()
var _chests_tier: PackedInt32Array = PackedInt32Array()
var _chests_player: PackedInt32Array = PackedInt32Array()
var _per_view: PackedInt32Array = PackedInt32Array()
var _gone: Array[int] = []
var _cell: PackedVector2Array = PackedVector2Array()
var _tones: PackedColorArray = PackedColorArray()
## The arrow heads baked at the art's detail, by look (1 ... STAGES + 1, the last a pulse's), then by way.
var _heads: Array[Array] = []


func _init() -> void:
	spot_at.resize(MOST_SPOTS)
	spot_tier.resize(MOST_SPOTS)
	spot_chest.resize(MOST_SPOTS)
	spot_player.resize(MOST_SPOTS)
	spot_number.resize(MOST_SPOTS)
	_label_at.resize(MOST_SPOTS)
	_label_tier.resize(MOST_SPOTS)
	_label_text.resize(MOST_SPOTS)
	_label_look.resize(MOST_SPOTS)
	_per_view.resize(ScreenViewsScript.VIEWS_MOST)
	var art: float = 1.0 / PixelShape.ART_PIXEL
	for stage in range(1, STAGES + 2):
		_heads.append(PixelShape.arrows(LENGTH_STEP * stage * art, HALF_WIDTH_STEP * stage * art, 0.0, WAYS))


## Hear which item each seat's driven body has in reach (`Events.item_near_changed`).
func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.item_near_changed, _on_item_near_changed)


func _on_item_near_changed(player: int, item: int, _at: Vector2, _view: Dictionary) -> void:
	for number: int in _near_seats.keys():
		var left: int = int(_near_seats[number]) & ~(1 << player)
		if left == 0:
			_near_seats.erase(number)
		else:
			_near_seats[number] = left
	if item >= 0:
		_near_seats[item] = int(_near_seats.get(item, 0)) | (1 << player)


## Something of `tier` was shown at `world` (a drop landing, a chest bursting open): the views of
## `views` showing it flash (from `LootLooks.FLASH_FROM` up; `enabled` false: the flash setting is
## off). True when a view flashed.
func flash(world: Vector2, tier: int, enabled: bool) -> bool:
	if not enabled or LootLooksScript.tier_of(tier) < LootLooksScript.FLASH_FROM or _views == null:
		return false
	var any: bool = false
	for view in _views.count:
		if _views.cell_holds(view, _views.to_screen[view] * world, 0.0):
			_flashes[_views.ids[view]] = [_clock, tier]
			any = true
	return any


## Whether the view of id `view_id` is flashing now (for tests).
func flashing(view_id: int) -> bool:
	return _flashes.has(view_id)


## A drawn frame, `delta` real seconds on: gather the loot lying (`ground`'s items, `chests`), then
## label what each of `views` (in layout pixels) shows and mark what it does not, for the seats of
## this machine (`seats_here`, a bit a seat; none: the one picture shows every seat's, `_seats_of`),
## their wizards from `actor_table`.
func step(delta: float, actor_table: ActorsScript, seats_here: int, views: ScreenViewsScript, ground: GroundItemsScript, chests: RewardItemsScript) -> void:
	_clock += maxf(delta, 0.0)
	_views = views
	_gather(ground, chests)
	for key: int in _markers:
		(_markers[key] as Array)[5] = false
	for number: int in _label_looks:
		(_label_looks[number] as Array)[1] = false
	_label_count = 0
	if views != null and views.count > 0:
		_per_view.fill(0)
		# Chests first, so a chest always has its marker where a view has too many.
		for turn in 2:
			var chest_first: bool = turn == 0
			for spot in spot_count:
				if (spot_chest[spot] != 0) == chest_first:
					_place(spot, actor_table, seats_here, views, ground)
	_since += maxf(delta, 0.0)
	var change: bool = _since >= STAGE_SECONDS
	if change:
		_since = 0.0
	_gone.clear()
	for key: int in _markers:
		var row: Array = _markers[key]
		if bool(row[5]):
			if change:
				row[0] = mini(int(row[0]) + 1, STAGES)
		elif change or int(row[0]) == 0:
			row[0] = maxi(int(row[0]) - 1, 0)
			if int(row[0]) == 0:
				_gone.append(key)
	for key: int in _gone:
		_markers.erase(key)
	_gone.clear()
	_step_labels(change)
	for view_id: int in _flashes:
		if _clock - float((_flashes[view_id] as Array)[0]) >= STAGE_SECONDS * float(FLASH_LEVELS.size()):
			_gone.append(view_id)
	for view_id: int in _gone:
		_flashes.erase(view_id)
	queue_redraw()


## How many markers are drawn now, and how many labels (for tests).
func marker_count() -> int:
	return _markers.size()


func label_count() -> int:
	return _label_count


## The greatest look (0..STAGES) of item `item`'s label in any view now (0: none; for tests).
func label_look(item: int) -> int:
	var most: int = 0
	for key: int in _label_looks:
		if key >> 4 == item:
			most = maxi(most, int((_label_looks[key] as Array)[0]))
	return most


func _step_labels(change: bool) -> void:
	_gone.clear()
	for number: int in _label_looks:
		var row: Array = _label_looks[number]
		if bool(row[1]):
			if change:
				row[0] = mini(int(row[0]) + 1, STAGES)
		elif change or int(row[0]) == 0:
			row[0] = maxi(int(row[0]) - 1, 0)
			if int(row[0]) == 0:
				_gone.append(number)
	for number: int in _gone:
		_label_looks.erase(number)
	_gone.clear()


## Whether a marker of the chest of offer `offer` (`chest`) or item `item` is drawn (for tests).
func marks(number: int, chest: bool) -> bool:
	var spot_key: int = _spot_key(number, chest)
	for key: int in _markers:
		if key >> 4 == spot_key:
			return true
	return false


func _gather(ground: GroundItemsScript, chests: RewardItemsScript) -> void:
	spot_count = 0
	if chests != null:
		var found: int = chests.spots(_chests_n, _chests_at, _chests_tier, _chests_player)
		for at in found:
			_add_spot(_chests_at[at], _chests_tier[at], true, _chests_player[at], _chests_n[at])
	if ground != null:
		var found: int = ground.spots(_items_n, _items_at, _items_tier)
		for at in found:
			if _items_tier[at] >= LootLooksScript.LABEL_FROM:
				_add_spot(_items_at[at], _items_tier[at], false, -1, _items_n[at])


func _add_spot(at: Vector2, tier: int, chest: bool, player: int, number: int) -> void:
	if spot_count >= MOST_SPOTS:
		return
	spot_at[spot_count] = at
	spot_tier[spot_count] = tier
	spot_chest[spot_count] = 1 if chest else 0
	spot_player[spot_count] = player
	spot_number[spot_count] = number
	spot_count += 1


static func _spot_key(number: int, chest: bool) -> int:
	return number * 2 + (1 if chest else 0)


## Label spot `spot` in the views showing it, and mark it at the edge of the views it is out of that
## want it.
func _place(spot: int, actor_table: ActorsScript, seats_here: int, views: ScreenViewsScript, ground: GroundItemsScript) -> void:
	var world: Vector2 = spot_at[spot]
	var tier: int = spot_tier[spot]
	var chest: bool = spot_chest[spot] != 0
	for view in views.count:
		var seats: int = _seats_of(views, view, seats_here)
		if seats == 0 or views.corners(view) < 3:
			continue
		if sight != null and not bool(sight.call(&"reveals_loot", world, seats)):
			continue
		var drawn: Vector2 = views.to_screen[view] * world
		if views.cell_holds(view, drawn, 0.0):
			# A label once it has landed (never left behind at its resting place mid-drop).
			if not chest and ground != null:
				_label(spot_number[spot], view, seats, world, tier, ground, views)
			continue
		if not LootLooksScript.marked(tier, chest) or views.cell_holds(view, drawn, OUT_BY):
			continue
		if not _wants(view, views, seats, world, tier, chest, spot_player[spot], actor_table):
			continue
		if _per_view[view] >= MOST_A_VIEW:
			continue
		var from: Vector2 = views.anchor[view].clamp(Vector2.ONE * INSET, views.screen - Vector2.ONE * INSET)
		var to: Vector2 = drawn - from
		if to.length_squared() < 1.0:
			continue
		var far: Vector2 = to.normalized() * maxf(to.length(), views.screen.length())
		var at: Vector2 = from + far * views.reach_inside(view, from, far, INSET)
		var key: int = (_spot_key(spot_number[spot], chest) << 4) | (views.ids[view] & 15)
		if not _markers.has(key):
			_markers[key] = [0, at, to.normalized(), tier, chest, true]
		var row: Array = _markers[key]
		row[1] = at
		row[2] = to.normalized()
		row[3] = tier
		row[5] = true
		_per_view[view] += 1


## Show item `number`'s label in view `view` while a seat of the view has it in reach (and it has
## landed), and for the looks it shrinks out by after.
func _label(number: int, view: int, seats: int, world: Vector2, tier: int, ground: GroundItemsScript, views: ScreenViewsScript) -> void:
	var near: bool = int(_near_seats.get(number, 0)) & seats != 0 and ground.has_landed(number)
	# A look by item and view: a label shows only in the views of the seat that has it in reach.
	var key: int = (number << 4) | (views.ids[view] & 15)
	var look: int = int((_label_looks[key] as Array)[0]) if _label_looks.has(key) else 0
	if near:
		if not _label_looks.has(key):
			_label_looks[key] = [0, true]
		(_label_looks[key] as Array)[1] = true
	if (look == 0 and not near) or _label_count >= MOST_SPOTS:
		return
	_label_at[_label_count] = (views.to_screen[view] * (world - Vector2(0.0, LABEL_RISE))).round()
	_label_tier[_label_count] = tier
	_label_text[_label_count] = ground.label_of(number)
	_label_look[_label_count] = look
	_label_count += 1


## The seats view `view` shows for loot: its seats played here; the one picture with no seat played
## here (bots, a benchmark, a screenshot: every seat's a virtual device) shows every seat's.
static func _seats_of(views: ScreenViewsScript, view: int, seats_here: int) -> int:
	if seats_here == 0:
		return ALL_SEATS if views.count == 1 else 0
	return views.seats[view] & seats_here


## Whether view `view` (its seats here `seats`) wants a marker for a thing of `tier` at `world`: a
## chest only its player's views; fabled every view; the rest the views whose wizards are near.
func _wants(view: int, views: ScreenViewsScript, seats: int, world: Vector2, tier: int, chest: bool, player: int, actor_table: ActorsScript) -> bool:
	if chest:
		return player >= 0 and seats & (1 << player) != 0
	if tier >= LootLooksScript.EVERY_VIEW_FROM:
		return true
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table == null:
		return false
	for seat in ActorsScript.SEATS:
		if seats & (1 << seat) == 0:
			continue
		var body := table.node_of(table.actor_of_seat(seat)) as Node2D
		if body != null and body.is_inside_tree() and body.global_position.distance_squared_to(world) <= LootLooksScript.MARK_REACH * LootLooksScript.MARK_REACH:
			return true
	return false


func _draw() -> void:
	_draw_flashes()
	for key: int in _markers:
		var row: Array = _markers[key]
		var stage: int = int(row[0])
		if stage <= 0:
			continue
		var tier: int = int(row[3])
		if stage == STAGES and tier >= LootLooksScript.PULSE_FROM and LootLooksScript.pulse(_clock) == 1:
			stage = STAGES + 1
		var way: Vector2 = row[2]
		var at: Vector2 = (row[1] as Vector2).round()
		var head: PixelShape = (_heads[stage - 1] as Array)[PixelShape.way_index(way, WAYS)]
		head.draw(self, at, LootLooksScript.shape_tones(tier, _clock, _tones))
		if bool(row[4]) and stage >= STAGES:
			# A chest's: a small chest behind the arrow, so it reads as one.
			var chest_at: Vector2 = (at - way * (LENGTH_STEP * float(STAGES) + 3.0)).round()
			draw_rect(Rect2(chest_at - Vector2(3.5, 2.5), Vector2(7.0, 5.0)), LootLooksScript.OUTLINE)
			draw_rect(Rect2(chest_at - Vector2(3.0, 2.0), Vector2(6.0, 4.0)), _tones[2])
			draw_rect(Rect2(chest_at - Vector2(3.0, 2.0), Vector2(6.0, 1.0)), _tones[1])
			draw_rect(Rect2(chest_at - Vector2(0.5, 1.0), Vector2(1.0, 1.0)), LootLooksScript.OUTLINE)
	var font: Font = PixelFont.font()
	for at in _label_count:
		var tier: int = _label_tier[at]
		var size: int = LootLooksScript.LABEL_SIZE[LootLooksScript.tier_of(tier)]
		var text: String = _label_text[at]
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var look: int = _label_look[at]
		if look <= 0:
			continue
		# Grown in by looks: the letters a stage at a time, rising a whole pixel step a stage.
		text = text.substr(0, ceili(float(text.length() * look) / float(STAGES)))
		var corner: Vector2 = (_label_at[at] - Vector2(width * 0.5, -float((STAGES - look) * LABEL_STEP))).round()
		draw_string_outline(font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, LABEL_OUTLINE, LootLooksScript.OUTLINE)
		draw_string(font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, LootLooksScript.base(tier, _clock))


func _draw_flashes() -> void:
	if _views == null:
		return
	for view in _views.count:
		var id: int = _views.ids[view]
		if not _flashes.has(id):
			continue
		var row: Array = _flashes[id]
		var level: int = floori((_clock - float(row[0])) / STAGE_SECONDS)
		if level < 0 or level >= FLASH_LEVELS.size():
			continue
		var corners: int = _views.corners(view)
		if corners < 3:
			continue
		_cell.resize(corners)
		for corner in corners:
			_cell[corner] = _views.corner(view, corner)
		var light: Color = LootLooksScript.ramp(int(row[1]), _clock)[2]
		draw_colored_polygon(_cell, Color(light, FLASH_LEVELS[level]))
