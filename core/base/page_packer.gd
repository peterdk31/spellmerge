class_name PagePacker
extends RefCounted
## Where pictures go on square pages of `side` pixels (the shared texture pages, `TexturePage`): the
## outline of what is placed so far (a skyline), each picture put where its top lies highest on the
## page, leftmost of equals, so short pictures fill the room beside and under tall ones. Given tallest
## first the pages are packed tightly; the same pictures in the same order are placed the same every
## time. A picture that fits no page so far starts another.
##
##     var packer := PagePacker.new(2048, 2)
##     var at: Vector3i = packer.place(Vector2i(320, 96))   # its page, and its x and y there
##     packer.height_of(at.x)                               # the rows that page takes

## No page: a picture wider or taller than a page.
const NOWHERE: Vector3i = Vector3i(-1, 0, 0)

var _side: int = 0
var _gap: int = 0
## Each page's outline, left to right with no gaps: stretches of (x, the first free row, width).
var _outlines: Array[Array] = []
var _heights: PackedInt32Array = PackedInt32Array()


## Pages of `side` pixels a side, `gap` clear pixels between two pictures.
func _init(side: int, gap: int) -> void:
	_side = side
	_gap = gap


## A place for a picture of `size`: its page, x and y (`NOWHERE`: bigger than a page).
func place(size: Vector2i) -> Vector3i:
	if size.x < 1 or size.y < 1 or size.x > _side or size.y > _side:
		return NOWHERE
	for page in _outlines.size():
		var at: Vector2i = _spot(_outlines[page], size)
		if at.x >= 0:
			return _put(page, at, size)
	# The outline is a gap wider than the page, for the gap after a picture at its right edge.
	_outlines.append([Vector3i(0, 0, _side + _gap)])
	_heights.append(0)
	return _put(_outlines.size() - 1, Vector2i.ZERO, size)


## How many pages there are.
func pages() -> int:
	return _outlines.size()


## The rows page `page` takes, from its top to its lowest picture's bottom.
func height_of(page: int) -> int:
	return _heights[page]


## The highest, then leftmost, spot on `outline` for `size` (x -1: none on the page).
func _spot(outline: Array, size: Vector2i) -> Vector2i:
	var best := Vector2i(-1, 0)
	for from in outline.size():
		var x: int = (outline[from] as Vector3i).x
		if x + size.x > _side:
			break
		var y: int = 0
		var at: int = from
		while at < outline.size() and (outline[at] as Vector3i).x < x + size.x + _gap:
			y = maxi(y, (outline[at] as Vector3i).y)
			at += 1
		if y + size.y <= _side and (best.x < 0 or y < best.y):
			best = Vector2i(x, y)
	return best


## Puts `size` at `at` on page `page`: the outline under it is its bottom now.
func _put(page: int, at: Vector2i, size: Vector2i) -> Vector3i:
	var right: int = at.x + size.x + _gap
	var outline: Array = []
	for stretch: Vector3i in _outlines[page]:
		var end: int = stretch.x + stretch.z
		if stretch.x == at.x:
			outline.append(Vector3i(at.x, at.y + size.y + _gap, size.x + _gap))
		if stretch.x < at.x or stretch.x >= right:
			outline.append(stretch)
		elif end > right:
			outline.append(Vector3i(right, stretch.y, end - right))
	_outlines[page] = outline
	_heights[page] = maxi(_heights[page], at.y + size.y)
	return Vector3i(page, at.x, at.y)
