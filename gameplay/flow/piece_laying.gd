class_name PieceLaying
extends RefCounted
## Which of a biome's pieces are laid (open-world OW10a, docs/milestones/open-world.md, "Laid around
## the players"): Flow's, as its room life is (`RoomLife`). Pure rules on state; `BiomeWorld` lays
## and frees the pieces this says, at a tick's boundary (`TreeLater.lay`).
##
## **Three levels a piece** (a room, or a bridge after the rooms, by the grid's place numbers):
## unlaid (no layout node, no cells of its own in the grid: they read as built walls), laid (its
## layout, its cells and its look; it may sleep) and awake (laid and stepping: room life's `wake`).
##
## **One rule, by distance** (the owner, 2026-12-09): a piece is wanted while a body the party has
## (`points`: a body a seat drives or owns, standing or downed, and the wizards' side's, a decoy
## among them) is within LAY_DISTANCE of its box (its rect in the world). Plain arithmetic on the
## positions (a point against a rect, no trig), with a coarse bucket of the boxes (`BUCKET`), so
## every machine gets the same set. A bridge wanted wants both its rooms (a bridge never ends in
## nothing).
##
## **Freeing waits:** a piece out of every body's reach counts ticks (`out_ticks`), only while it
## sleeps (no body acting, no shot in it: room life's `awake`), and is freed once it has counted
## UNLAY_TICKS. An awake piece is never freed. A piece is laid while its count is below UNLAY_TICKS:
## the laid set is worked out from the state alone (`laid_set`), so a restore lays what the host has.
##
## **Laid first all at once:** a biome's whole lay (its start, a restore of another map) lays and
## announces every piece (`room_built`, once a piece), the walls' readers read the whole map, and
## only then are the pieces out of reach freed; every later laying sends `piece_laid`.
##
## **Held unlaid** (open-world OW11b, `hold`): a hidden join between two biomes is never laid while it
## is hidden (`WorldJoins.held_pieces`, from Flow's state): no body wants it, it waits for no move
## (`ready_at`), and it keeps none of its rooms laid.

## How far from a body of the party a piece is laid, in world pixels: at least what a view can show
## round its wizards, so nothing laid late is ever on screen. The picture at the farthest zoom
## (`PartyCamera.MIN_ZOOM` 0.5 over `PictureGrid.SIZE`: 1280 by 720) is 1469 across its diagonal;
## a view kept to the biome's area (its limits) may hold a wizard at its corner, so the whole
## diagonal, rounded up to the 32 px grid (tests/gameplay/flow/test_piece_laying.gd checks it).
const LAY_DISTANCE: float = 1472.0
## Ticks a piece out of reach and asleep waits before it is freed (3 s at 60 ticks a second).
const UNLAY_TICKS: int = 180
## The side of a bucket of the boxes, in world pixels.
const BUCKET: float = 1024.0
const NONE: int = -1

## Not state: the boxes and the bridges' rooms (the map's), the buckets worked out from them, and
## scratch.
## The pieces held unlaid (`hold`) are worked out from Flow's state too.
const DERIVED: Array[StringName] = [&"_rects", &"_ends", &"_rooms", &"_origin", &"_columns", &"_rows", &"_buckets", &"_near", &"_held"]

## By piece: ticks out of reach while asleep (UNLAY_TICKS or more: unlaid).
var out_ticks: PackedInt32Array = PackedInt32Array()

var _rects: Array[Rect2] = []
## By bridge (piece minus `_rooms`): its two rooms.
var _ends: PackedInt32Array = PackedInt32Array()
var _rooms: int = 0
var _origin: Vector2 = Vector2.ZERO
var _columns: int = 0
var _rows: int = 0
## By bucket: the pieces whose box grown by LAY_DISTANCE touches it.
var _buckets: Array[PackedInt32Array] = []
## By piece: 1 where a body reaches it this tick (scratch).
var _near: PackedByteArray = PackedByteArray()
## By piece: 1 where it is held unlaid (`hold`; empty: none).
var _held: PackedByteArray = PackedByteArray()


## A biome begins: every piece unlaid (`want_near` lays the party's). `rects` every piece's box (rooms, then
## bridges), `ends` each bridge's two rooms (bridge * 2 + end), `rooms` how many rooms.
func begin(rects: Array[Rect2], ends: PackedInt32Array = PackedInt32Array(), rooms: int = -1) -> void:
	out_ticks.resize(rects.size())
	out_ticks.fill(UNLAY_TICKS)
	_held = PackedByteArray()
	rebuild(rects, ends, rooms)


## No biome: nothing is laid or counted.
func clear() -> void:
	out_ticks.resize(0)
	_held = PackedByteArray()
	rebuild([] as Array[Rect2])


## The boxes and the bridges' rooms set again (the map's; after a restore), the buckets with them.
func rebuild(rects: Array[Rect2], ends: PackedInt32Array = PackedInt32Array(), rooms: int = -1) -> void:
	_rects = rects.duplicate()
	_ends = ends.duplicate()
	_rooms = rooms if rooms >= 0 else rects.size()
	_near.resize(rects.size())
	_buckets.clear()
	_columns = 0
	_rows = 0
	if rects.is_empty():
		return
	var whole: Rect2 = rects[0]
	for rect: Rect2 in rects:
		whole = whole.merge(rect)
	whole = whole.grow(LAY_DISTANCE)
	_origin = whole.position
	_columns = maxi(ceili(whole.size.x / BUCKET), 1)
	_rows = maxi(ceili(whole.size.y / BUCKET), 1)
	_buckets.resize(_columns * _rows)
	for at in _buckets.size():
		_buckets[at] = PackedInt32Array()
	for piece in rects.size():
		var grown: Rect2 = rects[piece].grow(LAY_DISTANCE)
		var x0: int = clampi(floori((grown.position.x - _origin.x) / BUCKET), 0, _columns - 1)
		var y0: int = clampi(floori((grown.position.y - _origin.y) / BUCKET), 0, _rows - 1)
		var x1: int = clampi(floori((grown.end.x - _origin.x) / BUCKET), 0, _columns - 1)
		var y1: int = clampi(floori((grown.end.y - _origin.y) / BUCKET), 0, _rows - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				_buckets[y * _columns + x].append(piece)


## The pieces `held` says (by piece, 1 held) kept unlaid from now on (see the class doc): a held
## piece's count set to unlaid. True when that unlaid a piece laid.
func hold(held: PackedByteArray) -> bool:
	_held = held.duplicate()
	var changed: bool = false
	for piece in mini(_held.size(), out_ticks.size()):
		if _held[piece] != 0 and out_ticks[piece] < UNLAY_TICKS:
			out_ticks[piece] = UNLAY_TICKS
			changed = true
	return changed


## True while piece `piece` is held unlaid.
func is_held(piece: int) -> bool:
	return piece >= 0 and piece < _held.size() and _held[piece] != 0


## How many pieces there are.
func pieces() -> int:
	return out_ticks.size()


## True while piece `piece` is laid.
func is_laid(piece: int) -> bool:
	return piece >= 0 and piece < out_ticks.size() and out_ticks[piece] < UNLAY_TICKS


## By piece, 1 where it is laid (what `BiomeWorld.lay_pieces` lays).
func laid_set() -> PackedByteArray:
	var laid := PackedByteArray()
	laid.resize(out_ticks.size())
	for piece in out_ticks.size():
		laid[piece] = 1 if out_ticks[piece] < UNLAY_TICKS else 0
	return laid


## True when `point` is within `reach` of `rect` (squared, no root: the same on every machine).
static func reaches(point: Vector2, rect: Rect2, reach: float) -> bool:
	var dx: float = maxf(maxf(rect.position.x - point.x, point.x - rect.end.x), 0.0)
	var dy: float = maxf(maxf(rect.position.y - point.y, point.y - rect.end.y), 0.0)
	return dx * dx + dy * dy <= reach * reach


## One tick's count (Flow's step, after room life's `wake`): every piece within reach of `points`
## (the first `count` of them; -1: all) wanted (its count 0, its bridges' rooms with it), every
## other laid piece asleep in `awake` (by place, room life's) counting one more. True when the laid
## set changed (to lay at the boundary).
func step(points: PackedVector2Array, awake: PackedByteArray, count: int = -1) -> bool:
	_find_near(points, LAY_DISTANCE, count)
	var changed: bool = false
	for piece in out_ticks.size():
		var ticks: int = out_ticks[piece]
		if _near[piece] != 0:
			changed = changed or ticks >= UNLAY_TICKS
			out_ticks[piece] = 0
		elif ticks < UNLAY_TICKS and not (piece < awake.size() and awake[piece] != 0):
			out_ticks[piece] = ticks + 1
			changed = changed or ticks + 1 >= UNLAY_TICKS
	return _close_bridges() or changed


## Every piece within reach of `points` wanted now (laid at the next boundary): a biome's start, and
## a move to a far place (asked when `ready_at` says no). True when the laid set changed.
func want_near(points: PackedVector2Array) -> bool:
	_find_near(points, LAY_DISTANCE)
	var changed: bool = false
	for piece in out_ticks.size():
		if _near[piece] != 0:
			changed = changed or out_ticks[piece] >= UNLAY_TICKS
			out_ticks[piece] = 0
	return _close_bridges() or changed


## True when every piece within reach of `point` is laid in `laid_now` (by piece, 1 laid: what the
## world has laid, `BiomeWorld.laid_set`, which follows this at the boundary): a body may be moved
## there now.
func ready_at(point: Vector2, laid_now: PackedByteArray) -> bool:
	_find_near(PackedVector2Array([point]), LAY_DISTANCE)
	for piece in out_ticks.size():
		if _near[piece] != 0 and (piece >= laid_now.size() or laid_now[piece] == 0):
			return false
	return true


## How many pieces lie within `reach` of `points` (a benchmark's and a test's count).
func reach_count(points: PackedVector2Array, reach: float) -> int:
	if reach != LAY_DISTANCE:
		var count: int = 0
		for rect: Rect2 in _rects:
			for point: Vector2 in points:
				if reaches(point, rect, reach):
					count += 1
					break
		return count
	_find_near(points, reach)
	return _near.count(1)


## `_near` set to the pieces within `reach` (LAY_DISTANCE: the buckets hold them) of any of the first
## `count` of `points` (-1: all).
func _find_near(points: PackedVector2Array, reach: float, count: int = -1) -> void:
	_near.fill(0)
	if _columns == 0:
		return
	for at in (points.size() if count < 0 else mini(count, points.size())):
		var point: Vector2 = points[at]
		var x: int = floori((point.x - _origin.x) / BUCKET)
		var y: int = floori((point.y - _origin.y) / BUCKET)
		if x < 0 or y < 0 or x >= _columns or y >= _rows:
			continue
		for piece: int in _buckets[y * _columns + x]:
			if _near[piece] == 0 and not is_held(piece) and reaches(point, _rects[piece], reach):
				_near[piece] = 1


## A bridge laid keeps both its rooms laid (a room's count never above its bridges'). True when a
## room was laid so.
func _close_bridges() -> bool:
	var changed: bool = false
	for bridge in mini(_ends.size() / 2, out_ticks.size() - _rooms):
		var count: int = out_ticks[_rooms + bridge]
		if count >= UNLAY_TICKS:
			continue
		for end in 2:
			var room: int = _ends[bridge * 2 + end]
			if room >= 0 and room < _rooms and out_ticks[room] > count:
				changed = changed or out_ticks[room] >= UNLAY_TICKS
				out_ticks[room] = count
	return changed
