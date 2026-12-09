class_name VoidTiles
extends Node2D
## The tiles of motes under a Void Step's wearer on the void (the owner, 2026-12-09: "When walking in the
## void, mote tiles should emerge and rise up to meet the players feet. And then disappear when walking
## out of that tile again."). View only: nothing in the game reads it; it reads each seat's own body's
## view row (`BodyView.is_on_void`, the Mover's `on_void`: the wearer standing over the void) and where
## the body is drawn (`ActorsView.place_of`).
##
## **The tiles:** the void is cut into floor tiles of TILE pixels (the rooms' tiles, `PieceShape.GRID`,
## from the world's corner). The tile under a wearer's feet gathers: its MOTES_ACROSS x MOTES_ACROSS
## motes rise from the dark below it, each from a spot of its own, and come together into a tile-shaped
## platform that meets the feet (`share` 0 to 1 over GATHER seconds). Once no wearer stands on it, it
## comes apart again over FADE seconds: the motes sink back the way they came and fade. A tile coming
## apart that a wearer steps on again gathers again from where it is. Several wearers, and the tile
## behind one that walks on, each have their own; they may overlap.
##
## **Smooth** (docs/STYLE.md, "Smooth"): every mote moves continuously from its spot below to its place
## in the tile (`SPREAD`: each starts at a delay of its own, so the tile builds up in stages, its edge
## last), eased, and fades in as it rises; coming apart is the same path run back. Its art is crisp:
## each mote a square of whole art pixels (MOTE_ART at 2x, `ArtDetail.DETAIL`) in the Void material's
## shades with Bone light's glints (docs/STYLE.md, "Palette"), its edge darker; a glow is only the
## spectacle's own motes (`throw`, its pool), a few as a tile gathers and as it sinks. The body's
## shadow and light carry over as anywhere.
##
## A child of Feel, top level (world space), on the floor under the bodies; Feel steps it once a
## frame (`step`). At most MAX_TILES; nothing is allocated once made.

const ActorsScript := preload("res://core/actors/actors.gd")

const VIEW_ONLY: bool = true

## On the floor, under the bodies, as the floor marks lie (Spectacle's MARK_Z): the body stands on it,
## and the light round its wearer lights it.
const Z: int = RoomBase.FLOOR_Z + 1
const SEATS: int = 4
## A tile's side, in pixels: the rooms' tiles (`PieceShape.GRID`), from the world's corner.
const TILE: float = 32.0
## How many motes a tile is made of along each side, and each one's side in art pixels.
const MOTES_ACROSS: int = 8
const MOTE_ART: int = 6
## Seconds a tile takes to gather under the feet, and to come apart once nobody stands on it.
const GATHER: float = 0.35
const FADE: float = 0.6
## The share of a tile's gathering each mote waits for at most before it starts (its edge waits
## longest), so the tile builds up in stages.
const SPREAD: float = 0.45
## How far below its place a mote starts, at least and at most, and how far to the side, in pixels.
const RISE_LEAST: float = 10.0
const RISE_MOST: float = 26.0
const SIDE: float = 5.0
## How bright a gathered tile is at most (the void shows through between its motes).
const BRIGHT: float = 0.9
## The spectacle's motes thrown as a tile starts gathering and as it starts sinking.
const THROWN: int = 4
## At most this many tiles at once (each wearer has the one under it and the few still sinking behind).
const MAX_TILES: int = 48
## One art pixel in world pixels (2x detail).
const ART: float = 1.0 / ArtDetail.DETAIL
## The motes' shades: the edge's, the body's and a glint's.
const EDGE: Color = Color("a0309a")
const BODY: Color = Color("e08ad8")
const GLINT: Color = Color("f4f1ea")

## Each tile: its square (by TILE from the world's corner), how far gathered (0 to 1), and whether a
## slot holds one.
var _tile: PackedVector2Array = PackedVector2Array()
var _share: PackedFloat32Array = PackedFloat32Array()
var _used: PackedByteArray = PackedByteArray()
## By slot: 1 while a wearer stands on it this frame.
var _stood: PackedByteArray = PackedByteArray()
## Each mote of a tile, worked out once: its place in the tile (from the tile's corner), where it rises
## from (an offset from its place), its delay (a share of the gathering) and its colour.
var _mote_at: PackedVector2Array = PackedVector2Array()
var _mote_from: PackedVector2Array = PackedVector2Array()
var _mote_delay: PackedFloat32Array = PackedFloat32Array()
var _mote_colour: PackedColorArray = PackedColorArray()
var _count: int = 0


func _init() -> void:
	name = "VoidTiles"
	_tile.resize(MAX_TILES)
	_share.resize(MAX_TILES)
	_used.resize(MAX_TILES)
	_stood.resize(MAX_TILES)
	var pitch: float = TILE / float(MOTES_ACROSS)
	var middle: float = (float(MOTES_ACROSS) - 1.0) * 0.5
	for y in MOTES_ACROSS:
		for x in MOTES_ACROSS:
			var n: int = y * MOTES_ACROSS + x
			# A fixed spread from the mote's number (the same every run; no dice in a view either).
			var a: float = fposmod(float(n) * 0.618034, 1.0)
			var b: float = fposmod(float(n) * 0.754878 + 0.31, 1.0)
			var edge: float = maxf(absf(float(x) - middle), absf(float(y) - middle)) / middle
			var place: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5) * pitch - Vector2(MOTE_ART, MOTE_ART) * ART * 0.5
			_mote_at.append(((place / ART).round()) * ART)
			_mote_from.append(Vector2((a - 0.5) * 2.0 * SIDE, lerpf(RISE_LEAST, RISE_MOST, b)))
			_mote_delay.append(SPREAD * clampf(edge * 0.7 + a * 0.3, 0.0, 1.0))
			var on_edge: bool = x == 0 or y == 0 or x == MOTES_ACROSS - 1 or y == MOTES_ACROSS - 1
			_mote_colour.append(EDGE if on_edge else (GLINT if (x + 2 * y) % 7 == 0 else BODY))


func _ready() -> void:
	top_level = true
	z_index = Z


## How many tiles show now (gathering, gathered or coming apart; for tests).
func count() -> int:
	return _count


## The share gathered of the tile whose square holds `point` (world pixels): 0 for none (for tests).
func share_at(point: Vector2) -> float:
	var slot: int = _slot_of(_square_of(point))
	return _share[slot] if slot >= 0 else 0.0


## Where mote `mote` of a tile at `share` is drawn, from the tile's corner, and how bright (for tests).
func mote_place(mote: int, share: float) -> Vector2:
	return _mote_at[mote] + _mote_from[mote] * (1.0 - _eased(mote, share))


func mote_alpha(mote: int, share: float) -> float:
	return _eased(mote, share) * BRIGHT


## How many motes a tile has.
func motes() -> int:
	return _mote_at.size()


## Every tile gone at once (a new world: nothing of the last one stays).
func clear() -> void:
	_used.fill(0)
	_share.fill(0.0)
	_count = 0
	queue_redraw()


## Once a frame, `real_delta` real seconds on: the tile under each wearer on the void gathers, every
## other comes apart. `throw` (`throw.call(at, count)`, unset: none) throws the spectacle's motes.
func step(actor_table: ActorsScript, real_delta: float, throw: Callable = Callable()) -> void:
	var dt: float = maxf(real_delta, 0.0)
	_stood.fill(0)
	var table: ActorsView = actor_table.view if actor_table != null else null
	for seat in SEATS:
		var body: Actor = null
		if table != null:
			var id: int = table.home_of_seat(seat)
			body = table.node_of(id) as Actor if id != ActorsScript.NONE else null
		if body == null or not body.is_inside_tree() or body.seen == null or not body.seen.is_on_void():
			continue
		var square: Vector2 = _square_of(table.place_of(body))
		var slot: int = _slot_of(square)
		if slot < 0:
			slot = _new_slot(square)
			if throw.is_valid():
				throw.call(_middle_of(square) + Vector2(0.0, RISE_MOST * 0.5), THROWN)
		_stood[slot] = 1
	var drawn: bool = _count > 0
	for slot in MAX_TILES:
		if _used[slot] == 0:
			continue
		if _stood[slot] != 0:
			_share[slot] = minf(_share[slot] + dt / GATHER, 1.0)
			continue
		var was: float = _share[slot]
		_share[slot] -= dt / FADE
		if was >= 1.0 and throw.is_valid():
			throw.call(_middle_of(_tile[slot]), THROWN)
		if _share[slot] <= 0.0:
			_used[slot] = 0
			_share[slot] = 0.0
			_count -= 1
	if drawn:
		queue_redraw()


## Mote `mote`'s progress at a tile's `share`: 0 at its spot below, 1 in its place, after its delay, eased.
func _eased(mote: int, share: float) -> float:
	var delay: float = _mote_delay[mote]
	var t: float = clampf((share - delay) / maxf(1.0 - delay, 0.001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## The corner of the tile square holding `point`.
func _square_of(point: Vector2) -> Vector2:
	return (point / TILE).floor() * TILE


func _middle_of(square: Vector2) -> Vector2:
	return square + Vector2(TILE, TILE) * 0.5


## The slot showing square `square`, -1 for none.
func _slot_of(square: Vector2) -> int:
	for slot in MAX_TILES:
		if _used[slot] != 0 and _tile[slot] == square:
			return slot
	return -1


## A slot for square `square`, starting from nothing: a free one, else the least gathered one nobody
## stands on.
func _new_slot(square: Vector2) -> int:
	var pick: int = -1
	for slot in MAX_TILES:
		if _used[slot] == 0:
			pick = slot
			break
		if _stood[slot] == 0 and (pick < 0 or _share[slot] < _share[pick]):
			pick = slot
	if pick < 0:
		pick = 0
	if _used[pick] == 0:
		_count += 1
	_used[pick] = 1
	_tile[pick] = square
	_share[pick] = 0.0
	return pick


func _draw() -> void:
	var size := Vector2(MOTE_ART, MOTE_ART) * ART
	for slot in MAX_TILES:
		if _used[slot] == 0 or _share[slot] <= 0.0:
			continue
		var share: float = _share[slot]
		for mote in _mote_at.size():
			var progress: float = _eased(mote, share)
			if progress <= 0.0:
				continue
			var colour: Color = _mote_colour[mote]
			colour.a = progress * BRIGHT
			# Each mote on the art grid as it moves, so it stays crisp.
			var at: Vector2 = ((_tile[slot] + _mote_at[mote] + _mote_from[mote] * (1.0 - progress)) / ART).round() * ART
			draw_rect(Rect2(at, size), colour)
