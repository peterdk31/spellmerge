class_name PieceLaying
extends RefCounted

const RectBuckets := preload("res://core/base/rect_buckets.gd")
## Which of a biome's pieces are laid (open-world OW10a, docs/milestones/open-world.md, "Laid around
## the players"): Flow's, as its room life is (`RoomLife`). Pure rules on state; `BiomeWorld` lays
## and frees the pieces this says, at a tick's boundary (`TreeLater.lay`).
##
## **Three levels a piece** (a room, or a bridge after the rooms, by the grid's place numbers):
## unlaid (no layout node, no cells of its own in the grid: they read as built walls), laid (its
## layout, its cells and its look; it may sleep) and awake (laid and stepping: room life's `wake`).
##
## **One rule, by distance** (the owner, 2026-12-09): a piece is wanted while a body the party has
## (`points`: a body a seat drives or owns, standing or downed, and the wizards' side's, a totem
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
## **Laid early, freed late, one at a time** (open-world OW10c, the crossing): each piece laid or
## freed is a laying at the tick's close (its node built, its cells laid again), and a slow frame plays
## two or three ticks, so layings close together land in one frame. So a piece is also laid a little
## before it must be: one within EARLY past LAY_DISTANCE of a body is laid, the nearest (ties by
## number), and kept laid while it stays within that reach; and a piece whose count is up is freed,
## the last by number (a bridge before its rooms, which it keeps laid: `_close_bridges`). Both only
## once SPREAD_TICKS have passed since the last laying (`wait`), one piece at a time, in stages (below);
## the rest wait (a count that is up waits at its last tick). A piece within LAY_DISTANCE is still laid
## at once, whatever else is laid, so what a view can show is laid as before; only a dash or a move past
## the early band lays several in one tick. All of it is worked out from the counts, `wait`, the stages
## and the bodies' places, so every machine, a restore and a joiner lay the same.
##
## **In stages** (open-world OW10c, the laying's dips: one laying of a piece took 3 to 7 ms on the
## desktop, 10 to 25 on the web): a piece laid early or freed is laid in stages, one a laying, each
## SPREAD_TICKS after the last (`staged`, `stage`, state). Coming: its layout built off the tree
## (STAGE_BUILT: nothing of the game sees it), then told, still off the tree (STAGE_TOLD: `piece_laid`,
## the cover bound and the views told), then placed in the world (STAGE_PLACED: its cells still read as
## built walls), then its cells laid (laid: `out_ticks` 0). Going: its cells freed first (STAGE_GOING:
## built walls again, its bodies resting), then its layout. One piece at a time; when an early lay and a
## free both wait, the kind not begun last. A staged piece wanted at once (within LAY_DISTANCE, a move's
## `want_near`) is laid whole at once, as any piece; one held (`hold`) leaves its stages. What is placed
## is `placed_set`, what is told `told`, what is laid `laid_set`; a restore places and lays them as the
## host had them.
##
## **One stage a frame** (the laying's dips, 2026-12-14: a laying's budget 2 ms on the desktop): a step
## begins at most one stage, and SPREAD_TICKS apart, so a frame that plays two ticks lays at most one
## stage. Each stage is one part of a piece's laying (built, told, placed, cells), none of them more
## than about 1.5 ms on the desktop (`BiomeWorld`'s class doc).
##
## **Held unlaid** (open-world OW11b, `hold`): a hidden join between two biomes is never laid while it
## is hidden (`WorldJoins.held_pieces`, from Flow's state): no body wants it, it waits for no move
## (`ready_at`), and it keeps none of its rooms laid.

## How far from a body of the party a piece is laid, each way (world px, a box round it, as a picture is one):
## at least what a view can show round its wizards, so nothing laid late is ever on screen. The picture
## at the farthest zoom (`PartyCamera.MIN_ZOOM` 0.5 over `PictureGrid.SIZE`) is 1280 by 720 of the
## world, and a view kept to the biome's area (its limits) may hold a wizard at its corner, so the whole
## picture each way, and two cells more for what is drawn past a piece's box
## (tests/gameplay/flow/test_piece_laying.gd checks both). It was a circle of the picture's diagonal
## (1472 px): twice the rooms above and below, for nothing a view can show.
const LAY_DISTANCE: Vector2 = Vector2(1344.0, 784.0)
## How much farther than LAY_DISTANCE, each way, a piece is laid early, one at a time, and kept laid (world px):
## about 170 ticks of a wizard's walk, and a piece takes 8 to lay. It was 640; every room it adds costs its
## bodies' actor ids, and four players in four places filled the table (2026-12-25). On
## tests/benchmark/world_crossing.gd's walk no piece is laid whole at once at 8 px a tick (five times a
## wizard's walk), as with 640; at 16 a few are.
const EARLY: float = 256.0
## The two together: a laid piece is kept while it stays within this.
const KEEP_DISTANCE: Vector2 = LAY_DISTANCE + Vector2(EARLY, EARLY)
## Ticks between two layings of a piece laid early or freed (`wait`; the class doc): a frame at 60 plays
## one tick, and a slow one that plays two lays at most one stage (one playing three, the Tick's most,
## may lay two). At 4 a piece took 12 ticks in its stages, and tests/benchmark/world_crossing.gd's walk
## (16 px a tick) reached 29 pieces of seeds 0 to 2 before their stages were done, laid whole at once;
## at 2, 3 (the frame-dips task of 2026-12-13). A piece comes in four stages (8 ticks) and goes in two
## (4 ticks). A wizard walks 1.5 px a tick, so it takes 170 ticks to cross the early band; a dash
## (~81 px), a leap (~96 px) and a blink (96 px) are each far inside it.
const SPREAD_TICKS: int = 2
## Ticks a piece out of reach and asleep waits before it is freed (3 s at 60 ticks a second).
const UNLAY_TICKS: int = 180
const TickScript := preload("res://core/sim/tick.gd")
## A piece's stages (`stage`; the class doc): none, its layout built (coming), placed (coming), its
## cells freed with its layout still placed (going), and its layout told off the tree (coming, between
## built and placed).
const STAGE_NONE: int = 0
const STAGE_BUILT: int = 1
const STAGE_PLACED: int = 2
const STAGE_GOING: int = 3
const STAGE_TOLD: int = 4
## The side of a bucket of the boxes, in world pixels.
const BUCKET: float = 1024.0
const NONE: int = -1
## No reach (`_near_reach`): nothing was looked for yet, or what it was found for changed.
const NOT_FOUND: Vector2 = Vector2(-1.0, -1.0)

## Not state: the boxes and the bridges' rooms (the map's), the buckets worked out from them, and
## scratch.
## The pieces held unlaid (`hold`) are worked out from Flow's state too.
## The pieces laid (`_laid`) are worked out from `out_ticks`, again whenever it was written since
## (`_follow_counts`: its hash, `_counts_hash`, not the one this left), and the pieces near (`_near_list`,
## `_near_count`) with `_near`.
## `laid_whole` is a measure, never read by the game.
const DERIVED: Array[StringName] = [&"_rects", &"_ends", &"_rooms", &"_origin", &"_columns", &"_rows", &"_buckets", &"_near", &"_held", &"_kept", &"_laid", &"_counts_hash", &"_near_list", &"_near_count", &"_near_points", &"_near_reach", &"_near_inner", &"_walk", &"laid_whole"]

## By piece: ticks out of reach while asleep (UNLAY_TICKS or more: unlaid).
var out_ticks: PackedInt32Array = PackedInt32Array()
## Ticks until a piece may be laid early or freed again (0: now; SPREAD_TICKS after any laying).
var wait: int = 0
## The piece laid or freed in stages (NONE: none), and its stage (STAGE_*; the class doc).
var staged: int = NONE
var stage: int = STAGE_NONE
## True when the last piece begun in stages was freed: when an early lay and a free both wait, the
## other kind goes next, so neither keeps the other waiting.
var freed_last: bool = false
## How many unlaid pieces a step laid whole at once (wanted within LAY_DISTANCE, not laid in their
## stages first; tests/benchmark/world_crossing.gd's count). A measure: not state.
var laid_whole: int = 0

var _rects: Array[Rect2] = []
## By bridge (piece minus `_rooms`): its two rooms.
var _ends: PackedInt32Array = PackedInt32Array()
var _rooms: int = 0
var _origin: Vector2 = Vector2.ZERO
var _columns: int = 0
var _rows: int = 0
## By bucket: the pieces whose box grown by LAY_DISTANCE and EARLY touches it.
var _buckets: Array[PackedInt32Array] = []
## By piece: 1 where a body reaches it this tick (scratch), 2 where one is within LAY_DISTANCE of it
## (`step`'s: the rest are within the early band).
var _near: PackedByteArray = PackedByteArray()
## By room: 1 where a laid bridge keeps it laid this tick (`step`'s scratch: never a room to free).
var _kept: PackedByteArray = PackedByteArray()
## By piece: 1 where it is held unlaid (`hold`; empty: none).
var _held: PackedByteArray = PackedByteArray()
## The pieces laid now (count below UNLAY_TICKS), lowest first: a step walks these and the pieces near
## the party alone, never every piece of the world (dormant pieces, the owner, 2026-12-13: "Far away
## rooms should not impact performance"). Worked out again only as the laid set changes, or when
## `out_ticks` was written from outside (a restore, a test), as its hash tells (`_follow_counts`).
var _laid: PackedInt32Array = PackedInt32Array()
var _counts_hash: int = 0
## The pieces `_find_near` marked in `_near` (`_near_count` of them, in no set order), and a step's
## walk (the laid and the near, lowest first).
var _near_list: PackedInt32Array = PackedInt32Array()
var _near_count: int = 0
## What `_find_near` last looked for (the points, the reaches; `_near_reach` NOT_FOUND: nothing): the
## same asked again, a party standing still, is answered already.
var _near_points: PackedVector2Array = PackedVector2Array()
var _near_reach: Vector2 = NOT_FOUND
var _near_inner: Vector2 = Vector2.ZERO
var _walk: PackedInt32Array = PackedInt32Array()


## A biome begins: every piece unlaid (`want_near` lays the party's). `rects` every piece's box (rooms, then
## bridges), `ends` each bridge's two rooms (bridge * 2 + end), `rooms` how many rooms.
func begin(rects: Array[Rect2], ends: PackedInt32Array = PackedInt32Array(), rooms: int = -1) -> void:
	out_ticks.resize(rects.size())
	out_ticks.fill(UNLAY_TICKS)
	wait = 0
	freed_last = false
	_unstage()
	_held = PackedByteArray()
	rebuild(rects, ends, rooms)


## No biome: nothing is laid or counted.
func clear() -> void:
	out_ticks.resize(0)
	wait = 0
	freed_last = false
	_unstage()
	_held = PackedByteArray()
	rebuild([] as Array[Rect2])


## The boxes and the bridges' rooms set again (the map's; after a restore), the buckets with them.
func rebuild(rects: Array[Rect2], ends: PackedInt32Array = PackedInt32Array(), rooms: int = -1) -> void:
	_rects = rects.duplicate()
	_ends = ends.duplicate()
	_rooms = rooms if rooms >= 0 else rects.size()
	_near.resize(rects.size())
	_near.fill(0)
	_near_list.resize(rects.size())
	_near_count = 0
	_near_reach = NOT_FOUND
	_walk.resize(rects.size())
	_relist()
	_buckets.clear()
	_columns = 0
	_rows = 0
	if rects.is_empty():
		return
	var whole: Rect2 = rects[0]
	for rect: Rect2 in rects:
		whole = whole.merge(rect)
	whole = grown(whole, KEEP_DISTANCE)
	_origin = whole.position
	_columns = maxi(ceili(whole.size.x / BUCKET), 1)
	_rows = maxi(ceili(whole.size.y / BUCKET), 1)
	_buckets.resize(_columns * _rows)
	for at in _buckets.size():
		_buckets[at] = PackedInt32Array()
	for piece in rects.size():
		var reach: Rect2 = grown(rects[piece], KEEP_DISTANCE)
		var x0: int = clampi(floori((reach.position.x - _origin.x) / BUCKET), 0, _columns - 1)
		var y0: int = clampi(floori((reach.position.y - _origin.y) / BUCKET), 0, _rows - 1)
		var x1: int = clampi(floori((reach.end.x - _origin.x) / BUCKET), 0, _columns - 1)
		var y1: int = clampi(floori((reach.end.y - _origin.y) / BUCKET), 0, _rows - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				_buckets[y * _columns + x].append(piece)


## The pieces `held` says (by piece, 1 held) kept unlaid from now on (see the class doc): a held
## piece's count set to unlaid, and a staged one leaves its stages. True when that unlaid a piece laid,
## placed, told or built ahead (a laying lets its layout go).
func hold(held: PackedByteArray) -> bool:
	_held = held.duplicate()
	_near_reach = NOT_FOUND
	var changed: bool = false
	for piece in mini(_held.size(), out_ticks.size()):
		if _held[piece] != 0 and out_ticks[piece] < unlay_ticks():
			out_ticks[piece] = UNLAY_TICKS
			changed = true
	if is_held(staged):
		# Placed, told or built ahead: its layout goes at the next laying.
		changed = true
		_unstage()
	return changed


## True while piece `piece` is held unlaid.
func is_held(piece: int) -> bool:
	return piece >= 0 and piece < _held.size() and _held[piece] != 0


## How many pieces there are.
func pieces() -> int:
	return out_ticks.size()


## True while piece `piece` is laid.
func is_laid(piece: int) -> bool:
	return piece >= 0 and piece < out_ticks.size() and out_ticks[piece] < unlay_ticks()


## By piece, 1 where it is laid (what `BiomeWorld.lay_pieces` lays).
func laid_set() -> PackedByteArray:
	var laid := PackedByteArray()
	laid.resize(out_ticks.size())
	for piece in out_ticks.size():
		laid[piece] = 1 if out_ticks[piece] < unlay_ticks() else 0
	return laid


## By piece, 1 where its layout is placed: the laid ones, and the staged one placed but not laid
## (STAGE_PLACED, STAGE_GOING; the class doc).
func placed_set() -> PackedByteArray:
	var placed: PackedByteArray = laid_set()
	if staged >= 0 and staged < placed.size() and (stage == STAGE_PLACED or stage == STAGE_GOING):
		placed[staged] = 1
	return placed


## The piece whose layout is built ahead, off the tree (STAGE_BUILT), or NONE.
func building() -> int:
	return staged if stage == STAGE_BUILT else NONE


## The piece whose layout is told (`piece_laid`) and not yet placed in the world (STAGE_TOLD), or NONE.
func told() -> int:
	return staged if stage == STAGE_TOLD else NONE


## No piece in stages.
func _unstage() -> void:
	staged = NONE
	stage = STAGE_NONE


## The staged piece laid whole another way (wanted at once): it leaves its stages.
func _follow_staged() -> void:
	if staged >= 0 and staged < out_ticks.size() and out_ticks[staged] < unlay_ticks():
		_unstage()


## True when `point` is within `reach` of `rect`, each way (plain arithmetic: the same on every machine).
static func reaches(point: Vector2, rect: Rect2, reach: Vector2) -> bool:
	return past(point, rect, reach) <= 0.0


## How far `rect` lies out of the box `reach` each way round `point` (0 or less: it touches it).
static func past(point: Vector2, rect: Rect2, reach: Vector2) -> float:
	var dx: float = maxf(rect.position.x - point.x, point.x - rect.end.x)
	var dy: float = maxf(rect.position.y - point.y, point.y - rect.end.y)
	return maxf(dx - reach.x, dy - reach.y)


## `rect` with `reach` more on each side.
static func grown(rect: Rect2, reach: Vector2) -> Rect2:
	return rect.grow_individual(reach.x, reach.y, reach.x, reach.y)


## One tick's count (Flow's step, after room life's `wake`): every piece within reach of `points`
## (the first `count` of them; -1: all) wanted (its count 0, its bridges' rooms with it); every other
## laid piece asleep in `awake` (by place, room life's) counting one more; and once `wait` is out,
## the staged piece's next stage, or else the nearest piece in the early band begun or one whose
## count is up begun to be freed (the class doc). True when what is laid, placed or built changed (to
## lay at the boundary).
func step(points: PackedVector2Array, awake: PackedByteArray, count: int = -1) -> bool:
	_follow_counts()
	_find_near(points, KEEP_DISTANCE, count, LAY_DISTANCE)
	var changed: bool = false
	var early: int = NONE
	var early_far: float = INF
	var freed: int = NONE
	# A room a laid bridge keeps is never the one freed (`_close_bridges` would lay it again, and a
	# bridge kept awake would keep it chosen, every other free waiting behind it).
	_kept.resize(_rooms)
	_kept.fill(0)
	var bridges: int = mini(_ends.size() / 2, out_ticks.size() - _rooms)
	for piece: int in _laid:
		var bridge: int = piece - _rooms
		if bridge >= 0 and bridge < bridges:
			for end in 2:
				var room: int = _ends[bridge * 2 + end]
				if room >= 0 and room < _rooms:
					_kept[room] = 1
	# The laid pieces and the near ones, lowest first: a piece neither laid nor near has nothing to do.
	var walked: int = _merge_walk()
	for at in walked:
		var piece: int = _walk[at]
		var ticks: int = out_ticks[piece]
		if _near[piece] == 2 or (_near[piece] != 0 and ticks < unlay_ticks()):
			if ticks >= unlay_ticks():
				changed = true
				laid_whole += 1
			out_ticks[piece] = 0
		elif _near[piece] != 0:
			if piece == staged:
				continue
			var far: float = _farness(points, count, piece)
			if far < early_far:
				early_far = far
				early = piece
		elif ticks < unlay_ticks() and not (piece < awake.size() and awake[piece] != 0):
			if ticks + 1 < unlay_ticks():
				out_ticks[piece] = ticks + 1
			elif (piece >= _rooms or _kept[piece] == 0) and piece != staged:
				# Its count is up: the last such piece by number may be freed (below).
				freed = piece
	wait = maxi(wait - 1, 0)
	_follow_staged()
	if not changed and wait == 0:
		# One stage of one piece a laying: the staged piece's next, else an early lay or a free begun
		# (when both wait, the kind not begun last).
		if staged == NONE and early != NONE and freed != NONE:
			if freed_last:
				freed = NONE
			else:
				early = NONE
		if staged != NONE:
			if stage == STAGE_BUILT:
				stage = STAGE_TOLD
			elif stage == STAGE_TOLD:
				stage = STAGE_PLACED
			elif stage == STAGE_PLACED:
				out_ticks[staged] = 0
				_unstage()
			else:
				_unstage()
			changed = true
		elif early != NONE:
			staged = _early_piece(early)
			stage = STAGE_BUILT
			freed_last = false
			changed = true
		elif freed != NONE:
			out_ticks[freed] = UNLAY_TICKS
			staged = freed
			stage = STAGE_GOING
			freed_last = true
			changed = true
	if changed:
		_relist()
	changed = _close_bridges() or changed
	_follow_staged()
	if changed:
		wait = TickScript.at_rate(SPREAD_TICKS)
	_counted()
	return changed


## The laid pieces and the near ones (`_near_list`) into `_walk`, lowest first, once each; how many.
func _merge_walk() -> int:
	RectBuckets.sort_first(_near_list, _near_count)
	var laid: int = 0
	var near: int = 0
	var count: int = 0
	while laid < _laid.size() or near < _near_count:
		var next: int
		if near >= _near_count or (laid < _laid.size() and _laid[laid] <= _near_list[near]):
			next = _laid[laid]
			laid += 1
			if near < _near_count and _near_list[near] == next:
				near += 1
		else:
			next = _near_list[near]
			near += 1
		_walk[count] = next
		count += 1
	return count


## `_laid` worked out again from `out_ticks` (as the laid set changed, or it was written from outside).
func _relist() -> void:
	_laid.resize(0)
	for piece in out_ticks.size():
		if out_ticks[piece] < unlay_ticks():
			_laid.append(piece)
	_counted()


## `out_ticks` as this left it (its hash): written from outside since, `_follow_counts` lists again.
func _counted() -> void:
	_counts_hash = hash(out_ticks)


## `_laid` worked out again when `out_ticks` was written from outside since this last left it.
func _follow_counts() -> void:
	if hash(out_ticks) != _counts_hash or _walk.size() < out_ticks.size():
		if _walk.size() < out_ticks.size():
			_walk.resize(out_ticks.size())
			_near_list.resize(out_ticks.size())
		_relist()


## The piece laid for `piece`, the nearest in the early band: itself, or for a bridge one of its rooms
## not laid yet (the first by end; a bridge is laid only with both its rooms, `_close_bridges`, and
## laying both with it would be three in one tick).
func _early_piece(piece: int) -> int:
	if piece < _rooms or (piece - _rooms) * 2 + 1 >= _ends.size():
		return piece
	for end in 2:
		var room: int = _ends[(piece - _rooms) * 2 + end]
		if room >= 0 and room < _rooms and out_ticks[room] >= unlay_ticks():
			return room
	return piece


## How far piece `piece`'s box is from being wanted at once by the nearest of the first `count` of `points`
## (-1: all): the first a view could show is the first laid.
func _farness(points: PackedVector2Array, count: int, piece: int) -> float:
	var nearest: float = INF
	for at in (points.size() if count < 0 else mini(count, points.size())):
		nearest = minf(nearest, past(points[at], _rects[piece], LAY_DISTANCE))
	return nearest


## Every piece within reach of `points` wanted now (laid at the next boundary): a biome's start, and
## a move to a far place (asked when `ready_at` says no). True when the laid set changed.
func want_near(points: PackedVector2Array) -> bool:
	_follow_counts()
	_find_near(points, LAY_DISTANCE)
	var changed: bool = false
	for at in _near_count:
		var piece: int = _near_list[at]
		changed = changed or out_ticks[piece] >= unlay_ticks()
		out_ticks[piece] = 0
	if changed:
		_relist()
	changed = _close_bridges() or changed
	_follow_staged()
	_counted()
	return changed


## True when every piece within reach of `point` is laid in `laid_now` (by piece, 1 laid: what the
## world has laid, `BiomeWorld.laid_set`, which follows this at the boundary): a body may be moved
## there now.
func ready_at(point: Vector2, laid_now: PackedByteArray) -> bool:
	_find_near(PackedVector2Array([point]), LAY_DISTANCE)
	for at in _near_count:
		var piece: int = _near_list[at]
		if piece >= laid_now.size() or laid_now[piece] == 0:
			return false
	return true


## True when one of the first `count` of `points` is within `reach` of piece `piece`.
func is_within(piece: int, points: PackedVector2Array, count: int, reach: Vector2) -> bool:
	for at in mini(count, points.size()):
		if reaches(points[at], _rects[piece], reach):
			return true
	return false


## How many pieces lie within `reach` of `points` (a benchmark's and a test's count).
func reach_count(points: PackedVector2Array, reach: Vector2) -> int:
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


## `_near` set to the pieces within `reach` (at most LAY_DISTANCE and EARLY: the buckets hold them) of
## any of the first `count` of `points` (-1: all): 1, or 2 where one is within `inner` too (0: none).
func _find_near(points: PackedVector2Array, reach: Vector2, count: int = -1, inner: Vector2 = Vector2.ZERO) -> void:
	var asked: int = points.size() if count < 0 else mini(count, points.size())
	if _found_already(points, asked, reach, inner):
		return
	for at in _near_count:
		_near[_near_list[at]] = 0
	_near_count = 0
	if _columns == 0:
		return
	for at in asked:
		var point: Vector2 = points[at]
		var x: int = floori((point.x - _origin.x) / BUCKET)
		var y: int = floori((point.y - _origin.y) / BUCKET)
		if x < 0 or y < 0 or x >= _columns or y >= _rows:
			continue
		for piece: int in _buckets[y * _columns + x]:
			if _near[piece] == 2 or (_near[piece] != 0 and inner == Vector2.ZERO) or is_held(piece) or not reaches(point, _rects[piece], reach):
				continue
			if _near[piece] == 0:
				_near_list[_near_count] = piece
				_near_count += 1
			_near[piece] = 2 if inner != Vector2.ZERO and reaches(point, _rects[piece], inner) else 1


## True when `_near` answers this already: the same `asked` first `points` and the same reaches as it
## was last found for; else they are kept as what it is found for now.
func _found_already(points: PackedVector2Array, asked: int, reach: Vector2, inner: Vector2) -> bool:
	var same: bool = _near_reach == reach and _near_inner == inner and _near_points.size() == asked
	for at in asked:
		if not same:
			break
		same = _near_points[at] == points[at]
	if not same:
		_near_points.resize(asked)
		for at in asked:
			_near_points[at] = points[at]
		_near_reach = reach
		_near_inner = inner
	return same


## A bridge laid keeps both its rooms laid (a room's count never above its bridges'). True when a
## room was laid so.
func _close_bridges() -> bool:
	var changed: bool = false
	var bridges: int = mini(_ends.size() / 2, out_ticks.size() - _rooms)
	for piece: int in _laid:
		var bridge: int = piece - _rooms
		if bridge < 0 or bridge >= bridges:
			continue
		var count: int = out_ticks[piece]
		for end in 2:
			var room: int = _ends[bridge * 2 + end]
			if room >= 0 and room < _rooms and out_ticks[room] > count:
				changed = changed or out_ticks[room] >= unlay_ticks()
				out_ticks[room] = count
	if changed:
		# A room laid with its bridge: listed (a laid room's count lowered changes no list).
		_relist()
	return changed


## UNLAY_TICKS (tuned at 60 ticks a second) at the run's tick rate (`Tick.at_rate`): the same 3 s.
## A freed piece's count is written as UNLAY_TICKS itself, at every rate (never less than this): so the
## state holds no number of the rate, and a count reads as freed at any rate.
static func unlay_ticks() -> int:
	return TickScript.at_rate(UNLAY_TICKS)
