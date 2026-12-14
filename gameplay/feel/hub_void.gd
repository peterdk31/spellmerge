extends Node
## The hub's deep void, alive (hub awakening HA6, docs/milestones/hub-awakening.md, "The void"): the
## room draws its four layers (content/rooms/hub/hub.tscn's `Void`, each a `Parallax2D` at its own
## scroll: far stars, the huge slow shapes, far debris, the near motes); this gives them their slow
## life and their answer to the reveal. Made and stepped by `hub_dark.gd`, which tells it the room's
## nodes as the hub's guide is placed (`take`) and lets them go as the hub is left (`clear`).
##
## - **The huge shapes turn a step at a time:** each colossal ring (a node of the group `void_ring`:
##   its `radius`, `glyphs`, `glyph_art` and `turn` as metadata) gets a child that draws its glyphs
##   round it, upright, at whole art pixels; every STEP_SECONDS they all move one STEP_ARC along it,
##   each ring its own way. The ring's lines are a circle, the same however it turns, so only the
##   glyphs move.
## - **The debris drifts by whole pixels:** each slab (a `Sprite2D` of the group `void_slab`) bobs
##   and sways by whole art pixels (its `offset`, in its texture's pixels), each on its own period.
## - **The void answers the reveal:** as the reveal's front (`hub_dark.gd`, riding ring 3 and on into
##   the void) runs past the island's coast, the void's motes kindle outward with it: KINDLE_PER_SECOND
##   motes of `void_deep` thrown in the band just behind the front, only where the near layer's motes
##   leave from (its mask, the group `void_motes_mask`: never over the island), at most KINDLE_MOST
##   a frame, within the motes pool's rows a frame with ring 3's burst. The near layer's own stream
##   (its `MoteSource`) is hushed in the dark and given back behind the front by `SourceMotes.lit_reach`.
##   The mask is read once (its sprite's transform then), so its layer scrolls at 1, as the stream's
##   own source reads it (tests/content/rooms/test_hub_void.gd holds it).
## - **Hidden in the dark:** the layers are under the room's light (`Spectacle.set_dark`) and the
##   reveal's veil, so the dark hides them and the reveal kindles them block by block behind its front.
##
## View only: nothing in the game reads it; its clock is Feel's and its dice its own.

const MotesScript := preload("res://gameplay/feel/mote.gd")

## One art pixel at 2x detail, in world units.
const ART_PIXEL: float = 0.5
const RING_GROUP: StringName = &"void_ring"
const SLAB_GROUP: StringName = &"void_slab"
const MASK_GROUP: StringName = &"void_motes_mask"

## The rings' turn: a step of STEP_ARC world units along the ring every STEP_SECONDS.
const STEP_SECONDS: float = 1.0
const STEP_ARC: float = 1.0
## The glyphs' side in the world (24 art pixels at 2x detail: the strip's height).
const GLYPH_SIDE: float = 12.0

## The debris: how far each slab bobs (up and down) and sways (sideways), in art pixels, and over
## how long (seconds; each slab adds its own share so no two move together).
const BOB_ART_PIXELS: float = 2.0
const SWAY_ART_PIXELS: float = 3.0
const BOB_SECONDS: float = 3.2
const SWAY_SECONDS: float = 11.0

## The void's motes kindling outward behind the reveal's front: a second's worth, the most in a
## frame, how far behind the front, and how they are thrown (in the void's cool lights).
const KINDLE_KIND: StringName = &"void_deep"
const KINDLE_PER_SECOND: float = 360.0
const KINDLE_MOST: int = 8
const KINDLE_BAND: float = 24.0
const KINDLE_REACH: float = 10.0
const KINDLE_SPREAD: float = 360.0
const KINDLE_COLOURS: PackedColorArray = [Color("e08ad8"), Color("6f86f0"), Color("c4f6f2"), Color("a0309a")]


## A ring's glyphs, drawn round it upright at whole art pixels.
class Glyphs extends Node2D:
	var art: Texture2D = null
	var radius: float = 0.0
	var count: int = 0
	var shapes: int = 1
	## The step the glyphs stand at (each a STEP_ARC along the ring), its way (+1 or -1).
	var step: int = 0
	var turn: int = 1

	## Glyph `i`'s middle from the ring's at step `at`, by whole art pixels.
	func place(i: int, at: int) -> Vector2:
		var angle: float = TAU * float(i) / float(count) + float(turn * at) * STEP_ARC / radius
		return (Vector2(cos(angle), sin(angle)) * radius).snapped(Vector2.ONE * ART_PIXEL)

	func _draw() -> void:
		if art == null or count <= 0 or radius <= 0.0:
			return
		var side: float = float(art.get_height())
		var size := Vector2.ONE * GLYPH_SIDE
		for i in count:
			var region := Rect2(float(i % shapes) * side, 0.0, side, side)
			draw_texture_rect_region(art, Rect2(place(i, step) - size * 0.5, size), region)


## The kindling: motes thrown, the most in one frame, and those the pool turned away (for tests).
var kindled: int = 0
var most_a_frame: int = 0
var turned_away: int = 0
## Where the last kindled mote was thrown (for tests; INF: none yet).
var last_kindled: Vector2 = Vector2.INF
## The rings' step now (each ring's glyphs stand at it). Read only.
var step: int = 0

## The room's nodes taken (instance ids): the rings' glyph drawers and the slabs.
var _glyphs: PackedInt64Array = PackedInt64Array()
var _slabs: PackedInt64Array = PackedInt64Array()
## The motes' mask: its picture, and the world to its pixels.
var _mask: Image = null
var _to_mask: Transform2D = Transform2D.IDENTITY
var _clock: float = 0.0
var _owed: float = 0.0
var _rng: RandomNumberGenerator = FeelDice.made(0x701D)


## Take the void's nodes of `tree` (the hub's, as its guide is placed): give each ring its glyphs,
## and read the motes' mask once.
func take(tree: SceneTree) -> void:
	clear()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(RING_GROUP):
		var ring := node as Node2D
		if ring == null or ring.is_queued_for_deletion():
			continue
		var glyphs := ring.get_node_or_null(^"Glyphs") as Glyphs
		if glyphs == null:
			glyphs = Glyphs.new()
			glyphs.name = "Glyphs"
			glyphs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ring.add_child(glyphs)
		glyphs.art = ring.get_meta(&"glyph_art", null) as Texture2D
		glyphs.radius = float(ring.get_meta(&"radius", 0.0))
		glyphs.count = int(ring.get_meta(&"glyphs", 0))
		glyphs.turn = 1 if int(ring.get_meta(&"turn", 1)) >= 0 else -1
		glyphs.shapes = maxi(1, glyphs.art.get_width() / maxi(1, glyphs.art.get_height())) if glyphs.art != null else 1
		glyphs.step = step
		glyphs.queue_redraw()
		_glyphs.append(glyphs.get_instance_id())
	for node: Node in tree.get_nodes_in_group(SLAB_GROUP):
		if node is Sprite2D and not node.is_queued_for_deletion():
			_slabs.append(node.get_instance_id())
	for node: Node in tree.get_nodes_in_group(MASK_GROUP):
		var sprite := node as Sprite2D
		if sprite != null and sprite.texture != null and not sprite.is_queued_for_deletion():
			# Its own art (the same pixels as a shared page's region of it, core/base/texture_page.gd).
			_mask = TexturePage.source_of(sprite.texture).get_image()
			if _mask != null and _mask.is_compressed():
				_mask.decompress()
			_to_mask = (sprite.global_transform * Transform2D(0.0, Vector2.ZERO if not sprite.centered else -sprite.texture.get_size() * 0.5)).affine_inverse()
			break


## Let the room's nodes go (the hub left).
func clear() -> void:
	_glyphs.clear()
	_slabs.clear()
	_mask = null
	_owed = 0.0


## How many rings and slabs it moves (for tests).
func ring_count() -> int:
	return _glyphs.size()


func slab_count() -> int:
	return _slabs.size()


## Glyph `i` of ring `r`'s middle in the ring's space now (for tests; INF: none).
func glyph_place(r: int, i: int) -> Vector2:
	var glyphs := instance_from_id(_glyphs[r]) as Glyphs if r >= 0 and r < _glyphs.size() else null
	return glyphs.place(i, glyphs.step) if glyphs != null else Vector2.INF


## True where the void's motes may leave from: the mask's lit pixels (none taken: nowhere).
func in_void(at: Vector2) -> bool:
	if _mask == null:
		return false
	var p: Vector2 = _to_mask * at
	var x: int = floori(p.x)
	var y: int = floori(p.y)
	return x >= 0 and y >= 0 and x < _mask.get_width() and y < _mask.get_height() and _mask.get_pixel(x, y).a >= 0.5


## A frame: `delta` seconds of Feel's clock; `revealing` while the reveal's front runs, `front` its
## radius from `origin`; the motes' pool for the kindling (null: the motes are off).
func step_void(delta: float, revealing: bool, front: float, origin: Vector2, pool: MotesScript) -> void:
	_clock += delta
	_turn()
	_drift()
	if revealing:
		_kindle(delta, front, origin, pool)
	else:
		_owed = 0.0


## Every STEP_SECONDS the rings' glyphs move one step (each drawer drawn again only then).
func _turn() -> void:
	var now: int = floori(_clock / STEP_SECONDS)
	if now == step:
		return
	step = now
	for id: int in _glyphs:
		var glyphs := instance_from_id(id) as Glyphs
		if glyphs != null and glyphs.is_inside_tree():
			glyphs.step = step
			glyphs.queue_redraw()


## Each slab's bob and sway this frame, by whole art pixels (its offset, in its texture's pixels:
## one is an art pixel), written only when it changes.
func _drift() -> void:
	for i in _slabs.size():
		var slab := instance_from_id(_slabs[i]) as Sprite2D
		if slab == null:
			continue
		var bob_period: float = BOB_SECONDS + float(i % 4) * 0.7
		var sway_period: float = SWAY_SECONDS + float(i % 3) * 2.3
		var phase: float = float(i) * 1.7
		var at := Vector2(roundf(sin(_clock * TAU / sway_period + phase) * SWAY_ART_PIXELS), roundf(sin(_clock * TAU / bob_period + phase * 0.6) * BOB_ART_PIXELS))
		if slab.offset != at:
			slab.offset = at


## The void's motes kindling just behind the front, only in the void.
func _kindle(delta: float, front: float, origin: Vector2, pool: MotesScript) -> void:
	if pool == null or _mask == null or front <= 0.0:
		return
	var k: int = pool.kind_index(KINDLE_KIND)
	if k < 0:
		return
	_owed = minf(_owed + KINDLE_PER_SECOND * clampf(delta, 0.0, 0.1), float(KINDLE_MOST))
	var source: int = MotesScript.spell_source(0, MotesScript.LOOK_EXACT)
	var cut_was: int = pool.cut
	var now: int = 0
	var tries: int = 0
	while _owed >= 1.0 and tries < KINDLE_MOST * 4:
		tries += 1
		var angle: float = _rng.randf() * TAU
		var out := Vector2(cos(angle), sin(angle))
		var at: Vector2 = (origin + out * maxf(front - _rng.randf() * KINDLE_BAND, 0.0)).snapped(Vector2.ONE * ART_PIXEL)
		if not in_void(at):
			continue
		_owed -= 1.0
		pool.throw_part(k, at, out, source, KINDLE_COLOURS[_rng.randi() % KINDLE_COLOURS.size()], 1, KINDLE_REACH, KINDLE_SPREAD, 1.0, false, true)
		kindled += 1
		now += 1
		last_kindled = at
	if now == 0:
		# The front still over the island: nothing owed builds up into a burst at the coast.
		_owed = minf(_owed, 1.0)
	most_a_frame = maxi(most_a_frame, now)
	turned_away += pool.cut - cut_was
