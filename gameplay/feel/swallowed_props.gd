extends Node2D
## Props a black hole swallowed (docs/milestones/black-hole-carrier.md H8; the owner, 2026-12-03: "it
## should "swallow" props on it's way"): a swallowed prop is gone from the game at once
## (`Events.prop_swallowed`), so its fall into the hole is a look Feel leaves where it stood. Its body's
## art (its `Sprite`, as it was drawn then: art, frame, place, scale) is copied and falls in to the
## hole's middle over FALL_TIME, smoothly (the owner, 2026-12-04: smooth, never in steps): it spirals in
## the hole's way (SPIRAL_TURN turns, its art turning with it), faster as it nears the middle (the
## distance left falls as the square of the time left), shrinking a little every frame to a fifth of its
## size, fading out over its last FADE_SHARE, then is gone into the core. Where it is is any part of a
## pixel: its node stands on the whole pixel (the project snaps a node's place) and the rest is its
## art's `offset` (`_show`). Its other layers go with it.
##
## View only: nothing in the game reads it; it runs on Feel's clock. A fixed pool of MOST pieces (one
## more takes the place of the oldest); nothing allocates after it is made.

## The most props falling in at once.
const MOST: int = 8
## The seconds it falls over, the turns it spirals round the middle as it falls (the hole's way: the
## angle falling, as its arms' spots, gameplay/feel/hole_arms.gd), and the share of its fall it fades
## out over at its end.
const FALL_TIME: float = 0.4
const SPIRAL_TURN: float = 0.5
const FADE_SHARE: float = 0.3
## Over the bodies while it falls (as a remnant flies: remnants.gd FLY_Z).
const FALL_Z: int = 1

var _sprites: Array[Sprite2D] = []
## Each piece: where it was, where it falls to, its scale, its art's offset, its turn and its tint as they
## were, and Feel's seconds since it fell in (below 0: none).
var _from: PackedVector2Array = PackedVector2Array()
var _to: PackedVector2Array = PackedVector2Array()
var _scale: PackedVector2Array = PackedVector2Array()
var _offset: PackedVector2Array = PackedVector2Array()
var _turn: PackedFloat32Array = PackedFloat32Array()
var _tint: PackedColorArray = PackedColorArray()
var _age: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	_from.resize(MOST)
	_to.resize(MOST)
	_scale.resize(MOST)
	_offset.resize(MOST)
	_turn.resize(MOST)
	_tint.resize(MOST)
	_age.resize(MOST)
	_age.fill(-1.0)
	for i in MOST:
		var sprite := Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.z_index = FALL_Z
		sprite.visible = false
		add_child(sprite)
		_sprites.append(sprite)


## `prop_swallowed` (heard through ViewLater, after the steps, while the prop's node is still there):
## its body's art falls into the hole's middle `position`. Nothing for a body with no art.
func on_swallowed(_caster: int, prop: Node, position: Vector2, _health: float, _tag: int, _shot: int) -> void:
	if not is_instance_valid(prop):
		return
	var art := prop.get_node_or_null("Sprite") as Sprite2D
	if art == null or art.texture == null:
		return
	var at: int = _take()
	var sprite: Sprite2D = _sprites[at]
	copy_art(art, sprite)
	_from[at] = art.global_position
	_to[at] = position
	_scale[at] = art.global_scale
	_offset[at] = art.offset
	_turn[at] = art.global_rotation
	_tint[at] = art.modulate
	_age[at] = 0.0
	_show(at)
	sprite.visible = true


## `sprite` takes the art of `art` as it is drawn now: its texture, frame, region, offset and flips.
static func copy_art(art: Sprite2D, sprite: Sprite2D) -> void:
	sprite.texture = art.texture
	sprite.hframes = art.hframes
	sprite.vframes = art.vframes
	sprite.frame = art.frame
	sprite.region_enabled = art.region_enabled
	sprite.region_rect = art.region_rect
	sprite.centered = art.centered
	sprite.offset = art.offset
	sprite.flip_h = art.flip_h
	sprite.flip_v = art.flip_v


## The pieces fall on by Feel's `delta`; one at the end of its fall is gone.
func step(delta: float) -> void:
	for i in MOST:
		if _age[i] < 0.0:
			continue
		_age[i] += delta
		if _age[i] >= FALL_TIME:
			_age[i] = -1.0
			_sprites[i].visible = false
			continue
		_show(i)


## Piece `at` as it is `_age` into its fall (`spot_of`, `size_of`, `fade_of`): its node on the whole
## pixel, the rest of its place in its art's offset (turned and scaled back into the art's own pixels).
func _show(at: int) -> void:
	var t: float = clampf(_age[at] / FALL_TIME, 0.0, 1.0)
	var sprite: Sprite2D = _sprites[at]
	var spot: Vector2 = spot_of(_from[at], _to[at], t)
	var turn: float = _turn[at] - SPIRAL_TURN * TAU * t
	var whole: Vector2 = spot.floor()
	var scale: Vector2 = _scale[at] * size_of(t)
	sprite.global_position = whole
	sprite.global_rotation = turn
	sprite.global_scale = scale
	sprite.offset = _offset[at] + (spot - whole).rotated(-turn) / scale
	var tint: Color = _tint[at]
	tint.a *= fade_of(t)
	sprite.modulate = tint
	sprite.visible = true


## Where a piece falling from `from` to the hole's middle `to` is, `t` (0 to 1) into its fall: turned
## round the middle SPIRAL_TURN turns by its end, the hole's way, its distance left falling as the
## square of the time left (faster as it nears the middle).
static func spot_of(from: Vector2, to: Vector2, t: float) -> Vector2:
	var left: float = 1.0 - clampf(t, 0.0, 1.0)
	return to + (from - to).rotated(-SPIRAL_TURN * TAU * clampf(t, 0.0, 1.0)) * left * left


## Its size `t` into its fall, a share of its own: smaller a little every frame, a fifth of it at its end.
static func size_of(t: float) -> float:
	return 1.0 - 0.8 * clampf(t, 0.0, 1.0)


## How much of it shows `t` into its fall: all of it, then fading out over its last FADE_SHARE.
static func fade_of(t: float) -> float:
	return clampf((1.0 - t) / FADE_SHARE, 0.0, 1.0)


## A free piece, or the oldest when none is.
func _take() -> int:
	var oldest: int = 0
	for i in MOST:
		if _age[i] < 0.0:
			return i
		if _age[i] > _age[oldest]:
			oldest = i
	return oldest


## Every piece gone at once (a new room).
func clear() -> void:
	for i in MOST:
		_age[i] = -1.0
		_sprites[i].visible = false


## How many props are falling in now (for tests).
func count() -> int:
	var many: int = 0
	for i in MOST:
		if _age[i] >= 0.0:
			many += 1
	return many


## Piece `at`'s sprite (for tests).
func piece(at: int) -> Sprite2D:
	return _sprites[at]
