extends RefCounted
## The outline of each kind of body, measured once from its art, for what is drawn on it
## (`status_bodies.gd`): the line from its foot to its head in its sprite's own frame, and how far the
## body reaches to each side of that line at BANDS heights along it. A kind is a name its asker gives
## (`row_of`), so every body of a kind shares its row.
##
## The shaders read it from `texture`, a row a kind, everything a share of the line's length, so a grown
## body needs no row of its own: the bands from the foot up (red to the right of the line, green to the
## left), then a last texel, half its common width and its widest. View only; allocates only as a kind is
## first seen.

const BANDS: int = 16
## The most kinds; any past it wear the first row, a plain staff's, until the rows are let go (`tidy`).
const KINDS: int = 128
const ROWS_FULL: int = 96
## The most points looked at along each side of a sprite's frame.
const POINTS: int = 48
## How much of its widest a body's common half width is: arms, horns and flames reach past its shaft.
const SHAFT: float = 0.62
## A body with no art to measure (px).
const PLAIN_TALL: float = 28.0
const PLAIN_WIDE: float = 5.0

## The one texture for good: every picture handed is of one size.
var texture: ImageTexture = null
## Each kind's line in its sprite's frame, and its two widths as shares of the line's length.
var tail: PackedVector2Array = PackedVector2Array()
var head: PackedVector2Array = PackedVector2Array()
var common: PackedFloat32Array = PackedFloat32Array()
var widest: PackedFloat32Array = PackedFloat32Array()
var _row: Dictionary[int, int] = {}
var _image: Image = null
## Hands `_image` to the GPU as a copy (a separate render thread may read it later).
var _upload := TextureUpload.new()
var _points: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_image = Image.create_empty(BANDS + 1, KINDS, false, Image.FORMAT_RGH)
	texture = _upload.hand(_image)
	_add(Vector2.ZERO, Vector2(0.0, -PLAIN_TALL), PackedVector2Array([Vector2(-PLAIN_WIDE, 0.0), Vector2(PLAIN_WIDE, -PLAIN_TALL)]))


## The row of the kind `key`, or -1 if it was never measured.
func row_of(key: int) -> int:
	return _row.get(key, -1)


## Measures the kind `key` from `sprite` and its shown parts as they are now, and says its row. `along` is
## the way it points in its sprite's frame through the frame's origin (a player's staff, a frame a
## direction), zero for one that stands on its foot.
func measure(key: int, sprite: Sprite2D, along: Vector2 = Vector2.ZERO) -> int:
	var row: int = 0
	if sprite != null and common.size() < KINDS:
		_points.clear()
		_look_at(sprite, Transform2D.IDENTITY, along == Vector2.ZERO)
		row = _measure(along)
	_row[key] = row
	return row


## Lets the kinds go once their rows are nearly full; only while no row is drawn.
func tidy() -> void:
	if common.size() < ROWS_FULL:
		return
	_row.clear()
	for each: PackedVector2Array in [tail, head]:
		each.resize(1)
	for each: PackedFloat32Array in [common, widest]:
		each.resize(1)


func _measure(along: Vector2) -> int:
	if _points.is_empty():
		return 0
	if along != Vector2.ZERO:
		var low: float = INF
		var high: float = -INF
		for point in _points:
			var t: float = point.dot(along)
			low = minf(low, t)
			high = maxf(high, t)
		return _add(along * low, along * high, _points) if high - low >= 1.0 else 0
	var box := Rect2(_points[0], Vector2.ZERO)
	for point in _points:
		box = box.expand(point)
	if box.size.y < 1.0:
		return 0
	var middle: float = box.position.x + box.size.x * 0.5
	return _add(Vector2(middle, box.end.y), Vector2(middle, box.position.y), _points)


## A row: the line from `from` to `to` and how far `points` reach from it.
func _add(from: Vector2, to: Vector2, points: PackedVector2Array) -> int:
	var row: int = common.size()
	var tall: float = from.distance_to(to)
	var way: Vector2 = (to - from) / tall
	var across := Vector2(-way.y, way.x)
	var right := PackedFloat32Array()
	var left := PackedFloat32Array()
	right.resize(BANDS)
	left.resize(BANDS)
	var most: float = 0.0
	for point in points:
		var band: int = clampi(roundi((point - from).dot(way) / tall * float(BANDS - 1)), 0, BANDS - 1)
		var off: float = (point - from).dot(across) / tall
		right[band] = maxf(right[band], off)
		left[band] = maxf(left[band], -off)
		most = maxf(most, absf(off))
	# A band no point fell in is as wide as the one under it.
	for band in range(1, BANDS):
		if right[band] <= 0.0 and left[band] <= 0.0:
			right[band] = right[band - 1]
			left[band] = left[band - 1]
	for band in BANDS:
		_image.set_pixel(band, row, Color(right[band], left[band], 0.0))
	_image.set_pixel(BANDS, row, Color(most * SHAFT, most, 0.0))
	_upload.hand(_image)
	tail.append(from)
	head.append(to)
	common.append(most * SHAFT)
	widest.append(most)
	return row


## The points `sprite` and its shown parts are solid at, `place` taking its own frame to the body's. With
## `ends`, only the outermost of each row of a part that is not turned: no point between them is further from
## an upright line, and a boss of many parts is measured in the frame its first status shows in.
func _look_at(sprite: Sprite2D, place: Transform2D, ends: bool) -> void:
	if sprite.texture != null:
		var drawn: Rect2 = sprite.get_rect()
		var size := Vector2i(drawn.size)
		var first := Vector2i.ZERO
		if sprite.hframes > 1 or sprite.vframes > 1:
			first = sprite.frame_coords * size
		elif sprite.region_enabled:
			first = Vector2i(sprite.region_rect.position)
		var step: int = maxi(ceili(float(maxi(size.x, size.y)) / float(POINTS)), 1)
		var level: bool = place.x.y == 0.0 and place.y.x == 0.0
		for at in ArtPixels.shown_in(sprite.texture, Rect2i(first, size), step, ends and level):
			_points.append(place * (drawn.position + at + Vector2(0.5, 0.5)))
	for child in sprite.get_children():
		var part := child as BodyPart
		if part != null and part.visible:
			_look_at(part, place * part.get_transform(), ends)
