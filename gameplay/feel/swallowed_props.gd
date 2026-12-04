extends Node2D
## Props a black hole swallowed (docs/milestones/black-hole-carrier.md H8; the owner, 2026-12-03: "it
## should "swallow" props on it's way"): a swallowed prop is gone from the game at once
## (`Events.prop_swallowed`), so its fall into the hole is a look Feel leaves where it stood. Its body's
## art (its `Sprite`, as it was drawn then: art, frame, place, scale) is copied and steps in to the
## hole's middle over FRAMES whole frames at FPS, faster as it nears it (the distance left falls as the
## square of the time left, as the hole's motes), a step smaller each frame, by whole pixels, then is
## gone into the core (docs/STYLE.md, "Smooth": never gone in one frame). Its other layers go with it.
##
## View only: nothing in the game reads it; it runs on Feel's clock. A fixed pool of MOST pieces (one
## more takes the place of the oldest); nothing allocates after it is made.

## The most props falling in at once.
const MOST: int = 8
## Its frames a second (the hole's art's, black_hole.gdshader's FPS) and the frames it falls over.
const FPS: float = 12.0
const FRAMES: int = 4
## Over the bodies while it falls (as a remnant flies: remnants.gd FLY_Z).
const FALL_Z: int = 1

var _sprites: Array[Sprite2D] = []
## Each piece: where it was, where it falls to, its scale as it was, and Feel's seconds since it fell in
## (below 0: none).
var _from: PackedVector2Array = PackedVector2Array()
var _to: PackedVector2Array = PackedVector2Array()
var _scale: PackedVector2Array = PackedVector2Array()
var _age: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	_from.resize(MOST)
	_to.resize(MOST)
	_scale.resize(MOST)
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
	_from[at] = art.global_position
	_to[at] = position
	_scale[at] = art.global_scale
	_age[at] = 0.0
	_show(at)
	sprite.visible = true


## The pieces fall on by Feel's `delta`; one past its last frame is gone.
func step(delta: float) -> void:
	for i in MOST:
		if _age[i] < 0.0:
			continue
		_age[i] += delta
		if frame_of(_age[i]) > FRAMES:
			_age[i] = -1.0
			_sprites[i].visible = false
			continue
		_show(i)


## Piece `at` as its frame shows it: `share_of` the way in, `size_of` its size, on whole pixels.
func _show(at: int) -> void:
	var frame: int = frame_of(_age[at])
	var sprite: Sprite2D = _sprites[at]
	sprite.global_position = _from[at].lerp(_to[at], share_of(frame)).round()
	sprite.global_scale = _scale[at] * size_of(frame)
	sprite.visible = frame <= FRAMES


## Its frame `age` seconds after it fell in (0 as it was, 1 to FRAMES falling, past FRAMES gone).
static func frame_of(age: float) -> int:
	return floori(age * FPS)


## How far in it is at frame `frame`, from 0 where it stood to 1 at the hole's middle: faster as it
## nears it.
static func share_of(frame: int) -> float:
	var t: float = clampf(float(frame) / FRAMES, 0.0, 1.0)
	return t * t


## Its size at frame `frame`, a share of its own: a step smaller a frame, a fifth of it at its last.
static func size_of(frame: int) -> float:
	return 1.0 - 0.8 * clampf(float(frame) / FRAMES, 0.0, 1.0)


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
