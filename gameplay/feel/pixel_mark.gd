extends RefCounted
## A small mark as the view draws it on the held map (`party_map_view.gd`): a gate's need
## (`gate_marks.gd`), the portal home (`home_mark.gd`). A picture of a few pixels in two shades of a
## material, a dark edge round every pixel drawn; `rows` of it shown, rising out of its foot (the bottom row
## of its box): at `rows` 1 only its top row shows, at its foot, so a mark comes in and goes by rows, never at
## once (docs/STYLE.md, "Smooth"). Nothing is allocated. (A room kind's picture is its icon: `kind_icon.gd`.)

## A pixel's values: none, the material's base, its light.
const NONE: int = 0
const BASE: int = 1
const LIT: int = 2
## A pixel's four sides, where its dark edge may go.
const EDGES: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]


## Draw `pixels` (row by row, `side` a row) on `canvas` with its box's corner at `at` (whole pixels), `size`
## screen pixels a pixel, `rows` of its rows shown (0 none ... `side` all), in `shades` (shadow, base, light),
## with an edge of Palette.OUTLINE round the pixels drawn.
static func draw(canvas: CanvasItem, pixels: PackedByteArray, shades: PackedColorArray, at: Vector2, rows: int, size: int, side: int) -> void:
	if pixels.size() != side * side or rows <= 0 or shades.size() < 3:
		return
	rows = mini(rows, side)
	# Shown row r of the picture sits at row (side - rows + r) of the box.
	var top: int = side - rows
	var unit := Vector2(size, size)
	for r in rows:
		for x in side:
			if pixels[r * side + x] == NONE:
				continue
			for edge: Vector2i in EDGES:
				var ex: int = x + edge.x
				var er: int = r + edge.y
				var inside: bool = ex >= 0 and ex < side and er >= 0 and er < rows
				if not inside or pixels[er * side + ex] == NONE:
					canvas.draw_rect(Rect2(at + Vector2(ex, top + er) * size, unit), Palette.OUTLINE)
	for r in rows:
		for x in side:
			var pixel: int = pixels[r * side + x]
			if pixel != NONE:
				canvas.draw_rect(Rect2(at + Vector2(x, top + r) * size, unit), colour_of(pixel, shades))


## The colour a pixel (LIT or BASE) is drawn in, in `shades` (shadow, base, light).
static func colour_of(pixel: int, shades: PackedColorArray) -> Color:
	return shades[2] if pixel == LIT else shades[1]
