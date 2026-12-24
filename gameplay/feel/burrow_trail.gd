extends RefCounted
## The ridge a body steered under the ground leaves behind it (`Tunnel`; the owner, 2026-12-24): the floor heaves up as
## it passes below, stands a moment and settles again, in the floor's own shades. A laid floor's slabs lift out of
## their beds, one each side; a loose one (earth, sand) heaps up. The light of the body's own colour shows through the
## cracks while they are fresh, so a friend knows whose way it is.
##
## `BurrowLook` keeps one for each such body. Fixed arrays, nothing made as it goes on. View only.

const VIEW_ONLY: bool = true
## A heave every STEP px, MOST of them kept; more than FAR px at once is no way walked.
const STEP: float = 9.0
const MOST: int = 56
const FAR: float = 60.0
## Seconds a heave takes to rise, the age it starts to settle at and the one it is gone at, and its light's.
const RISES: float = 0.1
const SETTLES_FROM: float = 0.3
const GONE_AT: float = 1.15
const LIT: float = 0.42
## How high a slab lifts and a heap stands (px).
const LIFT: float = 4.0
## A slab is drawn in so many strips, each a little higher than the last.
const STRIPS: int = 3
## The columns a heap is drawn in.
const COLUMNS: int = 7
const HEAP: float = 5.0

var shades: PackedColorArray = SpawnLook.NO_FLOOR
var slabs: bool = false
var tint: Color = Color.WHITE
var _at: PackedVector2Array = PackedVector2Array()
var _side: PackedVector2Array = PackedVector2Array()
var _born: PackedFloat32Array = PackedFloat32Array()
## How many heaves it ever had, the ones gone from its tail, and its clock.
var _count: int = 0
var _gone: int = 0
var _clock: float = 0.0
var _last: Vector2 = Vector2.INF


func _init() -> void:
	_at.resize(MOST)
	_side.resize(MOST)
	_born.resize(MOST)


## The body is under `place` now.
func pass_under(place: Vector2) -> void:
	if not _last.is_finite() or _last.distance_squared_to(place) > FAR * FAR:
		_last = place
		return
	var way: Vector2 = _last.direction_to(place)
	while _last.distance_squared_to(place) >= STEP * STEP:
		_last += way * STEP
		var slot: int = _count % MOST
		_at[slot] = _last
		_side[slot] = Vector2(-way.y, way.x * 0.7)
		_born[slot] = _clock
		_count += 1


## False once nothing of it is left.
func step(delta: float) -> bool:
	_clock += delta
	_gone = maxi(_gone, _count - MOST)
	while _gone < _count and _clock - _born[_gone % MOST] >= GONE_AT:
		_gone += 1
	return _gone < _count


## How many heaves of it show (tests).
func heaves() -> int:
	return _count - _gone


## How far up a heave `age` seconds old stands (0 to 1).
static func height_at(age: float) -> float:
	return smoothstep(0.0, RISES, age) * (1.0 - smoothstep(SETTLES_FROM, GONE_AT, age))


## The farthest up the picture first, so a nearer one lies over it.
func draw_on(on: CanvasItem) -> void:
	if _gone >= _count:
		return
	var down: bool = _at[(_count - 1) % MOST].y >= _at[_gone % MOST].y
	for i in _count - _gone:
		var n: int = _gone + i if down else _count - 1 - i
		var slot: int = n % MOST
		var age: float = _clock - _born[slot]
		var high: float = height_at(age)
		if high <= 0.0:
			continue
		if slabs:
			# The side farther up the picture first.
			var first: float = -signf(_side[slot].y) if _side[slot].y != 0.0 else 1.0
			_slab(on, slot, n * 2, first, high)
			_slab(on, slot, n * 2 + 1, -first, high)
		else:
			_heap(on, slot, n, high)
		_light(on, slot, n, age, high)


## One slab, tipped up out of its bed: its edge at the crack stands highest.
func _slab(on: CanvasItem, slot: int, n: int, side: float, high: float) -> void:
	var wide: float = roundf(lerpf(6.0, 11.0, EntranceLook.roll(n, 11)))
	var deep: float = roundf(lerpf(3.0, 6.0, EntranceLook.roll(n, 12)))
	var along := Vector2(_side[slot].y / 0.7, -_side[slot].x) * lerpf(-3.0, 3.0, EntranceLook.roll(n, 16))
	var middle: Vector2 = _at[slot] + _side[slot] * side * lerpf(4.0, 8.0, EntranceLook.roll(n, 13)) + along
	var at: Vector2 = _snap(middle - Vector2(wide, deep) * 0.5)
	var lift: float = LIFT * lerpf(0.4, 1.0, EntranceLook.roll(n, 14)) * high
	var lean: float = (1.0 if middle.x < _at[slot].x else -1.0) * lerpf(0.3, 0.9, EntranceLook.roll(n, 17))
	# It comes out of its bed as it lifts, and is the floor again as it lies down.
	var there: float = smoothstep(0.0, 0.35, high)
	on.draw_rect(Rect2(at.x - 0.5, at.y - 0.5, wide + 1.0, deep + 1.0), _faint(shades[2].darkened(0.5), there))
	var top: Color = _faint(shades[1].lerp(shades[0], EntranceLook.roll(n, 18)).lightened(0.1), there)
	var strip: float = wide / STRIPS
	for k in STRIPS:
		var x: float = at.x + strip * k
		var up: float = _half(lift * (1.0 + lean * (k - 1.0)))
		if up > 0.0:
			on.draw_rect(Rect2(x, at.y - up + deep, strip, up), _faint(shades[2], there))
		on.draw_rect(Rect2(x, at.y - up, strip, deep), top)
		on.draw_rect(Rect2(x, at.y - up, strip, 0.5), _faint(shades[0].lightened(0.22), there))


## One mound of loose earth, round and uneven, column by column: the ones after it lie into it.
func _heap(on: CanvasItem, slot: int, n: int, high: float) -> void:
	var half: float = lerpf(6.0, 8.5, EntranceLook.roll(n, 11))
	var tall: float = HEAP * lerpf(0.75, 1.15, EntranceLook.roll(n, 12)) * high
	var at: Vector2 = _snap(_at[slot] + _side[slot] * lerpf(-1.5, 1.5, EntranceLook.roll(n, 13)))
	var there: float = smoothstep(0.0, 0.35, high)
	var column: float = half * 2.0 / COLUMNS
	for k in COLUMNS:
		var out: float = (float(k) + 0.5) / COLUMNS * 2.0 - 1.0
		var round_off: float = sqrt(1.0 - out * out)
		var up: float = _half(tall * round_off * lerpf(0.75, 1.0, EntranceLook.roll(n * COLUMNS + k, 19)))
		var low: float = _half(2.5 * round_off * there)
		var x: float = at.x - half + column * k
		on.draw_rect(Rect2(x, at.y - up, column, up + low), _faint(shades[1] if out < 0.45 else shades[1].lerp(shades[2], 0.5), there))
		on.draw_rect(Rect2(x, at.y - up, column, 1.0), _faint(shades[0].lightened(0.12 if out < 0.2 else 0.0), there))
		on.draw_rect(Rect2(x, at.y + low - 0.5, column, 0.5), _faint(shades[2], there))


func _light(on: CanvasItem, slot: int, n: int, age: float, high: float) -> void:
	var lit: float = 1.0 - smoothstep(0.0, LIT, age)
	if lit <= 0.0:
		return
	var at: Vector2 = _snap(_at[slot] - Vector2(0.0, 0.0 if slabs else HEAP * high))
	var wide: float = lerpf(2.0, 4.0, EntranceLook.roll(n, 15))
	on.draw_rect(Rect2(at.x - wide * 0.5, at.y, wide, 1.0), _faint(tint, lit * minf(high * 2.0, 1.0)))


static func _faint(colour: Color, share: float) -> Color:
	return Color(colour.r, colour.g, colour.b, colour.a * share)


static func _half(value: float) -> float:
	return roundf(value * 2.0) * 0.5


static func _snap(at: Vector2) -> Vector2:
	return (at * 2.0).round() * 0.5
