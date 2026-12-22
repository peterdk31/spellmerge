extends RefCounted
## Which room each part of a laid world is nearest to, a square cell of CELL px at a time (more for a
## world wider than MOST cells): what gives a bridge, and the void beside a room, the look of the room
## it lies by. A cell in a room is that room's; one outside is that of the room whose rectangle it is
## nearest, within REACH; past every room's reach, the first's. Worked out once a world laid, by filled
## rectangles alone (`Image.fill_rect`: no walk of the cells). It knows only rectangles and numbers;
## `room_lights.gd` gives it a world's rooms, with the number of each one's look.

const CELL: float = 64.0
const MOST: int = 256
## How far from a room its neighbourhood is told apart (px), a ring of a cell at a time.
const REACH: float = 512.0
## The numbers a cell can hold (one byte).
const NUMBERS: int = 255

## The cells: their first one's corner, their size (world px), their columns and rows, and each one's
## number, row by row. Read only.
var corner: Vector2 = Vector2.ZERO
var cell: float = CELL
var columns: int = 0
var rows: int = 0
var numbers: PackedByteArray = PackedByteArray()


## The cells over `rects` (world px, at least one) and REACH round them, `number_of` each one's number
## (0 ... NUMBERS - 1). The columns and rows are even, so `softened` halves them whole.
func _init(rects: Array[Rect2], number_of: PackedInt32Array) -> void:
	var all: Rect2 = rects[0]
	for rect: Rect2 in rects:
		all = all.merge(rect)
	all = all.grow(REACH)
	while maxf(all.size.x, all.size.y) / cell > float(MOST):
		cell *= 2.0
	corner = (all.position / cell).floor() * cell
	columns = _even(ceili((all.end.x - corner.x) / cell))
	rows = _even(ceili((all.end.y - corner.y) / cell))
	var image: Image = Image.create_empty(columns, rows, false, Image.FORMAT_R8)
	image.fill(_as_colour(number_of[0]))
	# The widest ring first, so a nearer room's lies over a farther one's; two past REACH, for the cells
	# added to come out even.
	for ring in range(ceili(REACH / cell) + 2, -1, -1):
		for i in rects.size():
			image.fill_rect(_cells_of(rects[i].grow(float(ring) * cell)), _as_colour(number_of[i]))
	numbers = image.get_data()


## The number at world point `at` (past the cells: the nearest cell's).
func at(point: Vector2) -> int:
	var x: int = clampi(floori((point.x - corner.x) / cell), 0, columns - 1)
	var y: int = clampi(floori((point.y - corner.y) / cell), 0, rows - 1)
	return numbers[y * columns + x]


## The world the cells cover.
func covers() -> Rect2:
	return Rect2(corner, Vector2(columns, rows) * cell)


## A picture of the cells, a pixel each, by the colour of each number (`colours`), one running softly
## into the next over about three cells (the picture halved and doubled again, each pixel the mean of
## those round it), and unchanged farther from where two meet.
func softened(colours: PackedColorArray) -> Image:
	var pixels := PackedColorArray()
	pixels.resize(numbers.size())
	for i in numbers.size():
		pixels[i] = colours[numbers[i]]
	var image: Image = Image.create_from_data(columns, rows, false, Image.FORMAT_RGBAF, pixels.to_byte_array())
	image.resize(columns >> 1, rows >> 1, Image.INTERPOLATE_BILINEAR)
	image.resize(columns, rows, Image.INTERPOLATE_BILINEAR)
	# Half floats: every GPU filters them (a web one need not filter whole ones).
	image.convert(Image.FORMAT_RGBAH)
	return image


## The cells whose middles lie in `rect`.
func _cells_of(rect: Rect2) -> Rect2i:
	var from := Vector2i(((rect.position - corner) / cell).round())
	return Rect2i(from, Vector2i(((rect.end - corner) / cell).round()) - from)


## The red an R8 picture stores as the byte `number` (it cuts, so half a step over).
static func _as_colour(number: int) -> Color:
	return Color((float(number) + 0.5) / 255.0, 0.0, 0.0)


static func _even(count: int) -> int:
	return count + (count & 1)
