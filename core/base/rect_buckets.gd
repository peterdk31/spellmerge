extends RefCounted
## Numbered rectangles (a world's rooms, its places) by coarse square of the world (`BUCKET` px a
## side), so a question about a box asks only the rectangles it may meet, never every one of the world
## (dormant pieces, the owner, 2026-12-13: "Far away rooms should not impact performance"): the ground
## cover's touches (gameplay/cover), the places near the views (gameplay/feel/near_places.gd). Derived:
## worked out again from the rectangles whenever they change (`build`). Plain arithmetic on the
## rectangles, so every machine finds the same ones. What a span of squares holds is kept once found (the views
## and the bodies ask about the same squares frame after frame); a span asked before allocates nothing.

## The side of a square, in world pixels.
const BUCKET: float = 1024.0
## The most spans kept (all let go past it: a run walks through a world, and never needs many at once).
const SPANS_MOST: int = 256

var _origin: Vector2 = Vector2.ZERO
var _columns: int = 0
var _rows: int = 0
## By square: the rectangles meeting it, by number, lowest first.
var _buckets: Array[PackedInt32Array] = []
## By rectangle: 1 while `find` has listed it (scratch).
var _listed: PackedByteArray = PackedByteArray()
## By span of squares: the rectangles meeting one of them, lowest first.
var _spans: Dictionary[Rect2i, PackedInt32Array] = {}


## The squares worked out from `rects`, by number (an empty rectangle: none there).
func build(rects: Array[Rect2]) -> void:
	_buckets.clear()
	_spans.clear()
	_columns = 0
	_rows = 0
	_listed.resize(rects.size())
	_listed.fill(0)
	var whole := Rect2()
	var any: bool = false
	for rect: Rect2 in rects:
		if rect.has_area():
			whole = rect if not any else whole.merge(rect)
			any = true
	if not any:
		return
	_origin = whole.position
	_columns = maxi(ceili(whole.size.x / BUCKET), 1)
	_rows = maxi(ceili(whole.size.y / BUCKET), 1)
	_buckets.resize(_columns * _rows)
	for at in _buckets.size():
		_buckets[at] = PackedInt32Array()
	for number in rects.size():
		var rect: Rect2 = rects[number]
		if not rect.has_area():
			continue
		var cells: Rect2i = _cells_of(rect)
		for y in range(cells.position.y, cells.end.y):
			for x in range(cells.position.x, cells.end.x):
				_buckets[y * _columns + x].append(number)


## The rectangles that may meet `reach` (their squares do), their numbers written into `out` lowest
## first (grown when short, never shrunk); returns how many. The caller checks each rectangle itself.
func find(reach: Rect2, out: PackedInt32Array) -> int:
	if _columns == 0 or not reach.is_finite():
		return 0
	if out.size() < _listed.size():
		out.resize(_listed.size())
	var found: PackedInt32Array = _of_span(_cells_of(reach))
	for n in found.size():
		out[n] = found[n]
	return found.size()


## The rectangles meeting a square of `cells`, lowest first. Read only.
func _of_span(cells: Rect2i) -> PackedInt32Array:
	if _spans.has(cells):
		return _spans[cells]
	var found := PackedInt32Array()
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			for number: int in _buckets[y * _columns + x]:
				if _listed[number] == 0:
					_listed[number] = 1
					found.append(number)
	for number: int in found:
		_listed[number] = 0
	found.sort()
	if _spans.size() >= SPANS_MOST:
		_spans.clear()
	_spans[cells] = found
	return found


## The squares `rect` touches, clamped to the grid (end exclusive).
func _cells_of(rect: Rect2) -> Rect2i:
	var x0: int = clampi(floori((rect.position.x - _origin.x) / BUCKET), 0, _columns - 1)
	var y0: int = clampi(floori((rect.position.y - _origin.y) / BUCKET), 0, _rows - 1)
	var x1: int = clampi(floori((rect.end.x - _origin.x) / BUCKET), 0, _columns - 1)
	var y1: int = clampi(floori((rect.end.y - _origin.y) / BUCKET), 0, _rows - 1)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


## The first `count` of `out` sorted lowest first, in place (a handful: insertion).
static func sort_first(out: PackedInt32Array, count: int) -> void:
	for at in range(1, count):
		var value: int = out[at]
		var back: int = at - 1
		while back >= 0 and out[back] > value:
			out[back + 1] = out[back]
			back -= 1
		out[back + 1] = value
