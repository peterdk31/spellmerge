extends RefCounted
## The heavy block and its rubble, as `gate_band_looks.gd` draws them (open-world OW5b; the redraw of
## 2026-12-11).
##
## - **The rubble:** broken stones piled across the doorway but for the block's gap, each outlined and
##   lit from the top-left, the ones behind darker, with pebbles between them.
## - **The block:** a carved stone cube with weight: a shadow cast down and right, its top face with a
##   bevelled panel, a carved double arrow along the bridge (it can be pushed either way), worn and
##   chipped corners, a crack and moss at its foot; its front face, darker, under it (a raised prop,
##   docs/STYLE.md "The view").
## - **Moving** (a cell over `GateBandLooks.SLIDE_SECONDS`, eased): grooves scraped into the floor
##   behind it (kept once it stops), and dust thrown from its trailing foot and its sides.
## - **Settling** (`settle` 1 ... 0 as it stops): a last heave up an art pixel and back down onto
##   the floor, with a puff of dust round its foot.
##
## Drawn in world space; every piece is an axis-aligned rectangle of whole art pixels at rest (2x
## detail), moving by sub-pixels as it slides (docs/STYLE.md, "Smooth"). Laid once from the band's
## number; nothing is allocated a frame.

const LookNoise := preload("res://gameplay/feel/gate_look_noise.gd")

## One art pixel in world pixels (2x detail).
const ART: float = 1.0 / float(ArtDetail.DETAIL)
## The block's front face's height (world pixels): the top face is the rest.
const FRONT: float = 3.0
## The rubble's cell pitch (a stone laid somewhere in each), and the pebbles between (world pixels).
const RUBBLE_CELL: float = 5.0
const PEBBLES: int = 10
## The glyph's arrows: each half of the shaft and the barbs of each head (art pixels).
const SHAFT: int = 9
const BARBS: int = 3
## The glyph's two arrows' ways.
const SIDES: PackedFloat32Array = [-1.0, 1.0]
## Dust motes a slide throws, and how far (world pixels).
const DUST: int = 12
const DUST_REACH: float = 6.0

var stone: PackedColorArray = Palette.shades_of(&"stone")
var bone: PackedColorArray = Palette.shades_of(&"bone")
var leaf: PackedColorArray = Palette.shades_of(&"leaf")
var outline: Color = Palette.OUTLINE

## The band's floor (the doorway), the gap the block stands in, the way along the bridge.
var _floor: Rect2 = Rect2()
var _gap: Rect2 = Rect2()
var _way: Vector2 = Vector2.RIGHT
## The rubble's stones (rectangles, back to front) and their shade (0 shadow ... 2 light), pebbles.
var _stones: Array[Rect2] = []
var _stone_shade: PackedInt32Array = PackedInt32Array()
var _pebbles: PackedVector2Array = PackedVector2Array()


## Lays the rubble on `floor` (the doorway's floor) round the block's `gap`, along `way`, from `seed`.
func lay(doorway: Rect2, gap: Rect2, way: Vector2, noise_seed: int) -> void:
	_floor = doorway
	_gap = gap
	_way = way
	_stones.clear()
	_stone_shade.clear()
	# A stone a cell, rows staggered, each its own size and shade and laid anywhere in its cell (and a
	# little past it, so they pile); a few cells left for pebbles.
	var y: float = doorway.position.y - 1.0
	var row: int = 0
	while y < doorway.end.y:
		var x: float = doorway.position.x - (RUBBLE_CELL * 0.5 if row % 2 == 1 else 1.0)
		var column: int = 0
		while x < doorway.end.x:
			var roll: float = LookNoise.unit(noise_seed, row, column * 5 + 4)
			if roll > 0.12:
				var w: float = snappedf(lerpf(3.0, 6.5, LookNoise.unit(noise_seed, row, column * 5)), ART)
				var h: float = snappedf(lerpf(2.5, 5.0, LookNoise.unit(noise_seed, row, column * 5 + 1)), ART)
				var jitter := Vector2(LookNoise.unit(noise_seed, row, column * 5 + 2), LookNoise.unit(noise_seed, row, column * 5 + 3))
				var at := Vector2(x, y) + (Vector2(RUBBLE_CELL, RUBBLE_CELL) - Vector2(w, h)) * jitter
				var piece: Rect2 = Rect2(at.snapped(Vector2(ART, ART)), Vector2(w, h)).intersection(doorway)
				if not piece.intersects(gap) and piece.size.x >= 1.0 and piece.size.y >= 1.0:
					_stones.append(piece)
					_stone_shade.append(0 if roll < 0.35 else 1)
			x += RUBBLE_CELL
			column += 1
		y += RUBBLE_CELL * 0.8
		row += 1
	_pebbles.resize(PEBBLES)
	for p in PEBBLES:
		_pebbles[p] = (doorway.position + doorway.size * Vector2(LookNoise.unit(noise_seed, p, 40), LookNoise.unit(noise_seed, p, 41))).snapped(Vector2(ART, ART))


## Draws the rubble and the block on `canvas`: the block `slid` cells along the way as drawn (eased,
## sub-pixel), `moving` its share of a cell's slide still to go (0 at rest), `settle` its settling
## (1 just stopped ... 0 at rest).
func draw(canvas: CanvasItem, block: Rect2, moving: float, settle: float) -> void:
	if not _floor.has_area():
		return
	_draw_rubble(canvas)
	_draw_scrapes(canvas, block)
	_draw_block(canvas, block, settle)
	_draw_dust(canvas, block, moving, settle)


func _draw_rubble(canvas: CanvasItem) -> void:
	# The rubble's shade on the floor first, then its stones back to front.
	for at in _stones.size():
		var piece: Rect2 = _stones[at]
		canvas.draw_rect(Rect2(piece.position + Vector2(ART * 2.0, ART * 2.0), piece.size), Color(outline, 0.45))
	for at in _stones.size():
		var piece: Rect2 = _stones[at]
		var base: Color = stone[_stone_shade[at]]
		var lit: Color = stone[_stone_shade[at] + 1]
		canvas.draw_rect(piece.grow(ART), outline)
		canvas.draw_rect(piece, base)
		canvas.draw_rect(Rect2(piece.position, Vector2(piece.size.x - ART, ART)), lit)
		canvas.draw_rect(Rect2(piece.position, Vector2(ART, piece.size.y - ART)), lit)
		canvas.draw_rect(Rect2(piece.position + Vector2(0.0, piece.size.y - ART), Vector2(piece.size.x, ART)), stone[0] if _stone_shade[at] == 1 else outline)
	for p in _pebbles.size():
		if _gap.has_point(_pebbles[p]):
			continue
		canvas.draw_rect(Rect2(_pebbles[p], Vector2(ART * 2.0, ART)), stone[2] if p % 2 == 0 else stone[1])


## The grooves the block has scraped from its gap to where it stands, and the floor it bared.
func _draw_scrapes(canvas: CanvasItem, block: Rect2) -> void:
	var span: Rect2 = _gap.merge(block)
	if span.size.is_equal_approx(block.size):
		return
	var across := Vector2(absf(_way.y), absf(_way.x))
	var along := Vector2(absf(_way.x), absf(_way.y))
	var length: float = span.size.dot(along)
	var width: float = block.size.dot(across)
	for groove in 3:
		var at: float = width * (0.2 + 0.3 * float(groove))
		var start: Vector2 = span.position + across * snappedf(at, ART)
		canvas.draw_rect(Rect2(start, along * length + across * ART), Color(outline, 0.6))
		canvas.draw_rect(Rect2(start + across * ART, along * length + across * ART), Color(stone[2], 0.35))


func _draw_block(canvas: CanvasItem, block: Rect2, settle: float) -> void:
	# Settling: a last heave, up an art pixel and down onto the floor again.
	var lift: float = ART * sin(PI * clampf(settle, 0.0, 1.0)) * 1.5
	var at: Rect2 = Rect2(block.position - Vector2(0.0, lift), block.size)
	# The shadow it casts down and right, reaching further while it heaves up.
	canvas.draw_rect(Rect2(block.position + Vector2(ART * 3.0, ART * 3.0) + Vector2(lift, lift), block.size), Color(outline, 0.55))
	var top := Rect2(at.position, Vector2(at.size.x, at.size.y - FRONT))
	var face := Rect2(Vector2(at.position.x, top.end.y), Vector2(at.size.x, FRONT))
	# The outline, its corners worn off.
	canvas.draw_rect(Rect2(at.position + Vector2(ART, -ART), Vector2(at.size.x - ART * 2.0, at.size.y + ART * 2.0)), outline)
	canvas.draw_rect(Rect2(at.position + Vector2(-ART, ART), Vector2(at.size.x + ART * 2.0, at.size.y - ART * 2.0)), outline)
	# The top face: base, its lit top and left edges, its shaded bottom and right.
	canvas.draw_rect(top, stone[1])
	canvas.draw_rect(Rect2(top.position + Vector2(ART, 0.0), Vector2(top.size.x - ART * 2.0, ART)), stone[2])
	canvas.draw_rect(Rect2(top.position + Vector2(0.0, ART), Vector2(ART, top.size.y - ART * 2.0)), stone[2])
	canvas.draw_rect(Rect2(top.position + Vector2(top.size.x - ART, ART), Vector2(ART, top.size.y - ART)), stone[0])
	# A chipped corner (top right) and the worn one (bottom left of the top face).
	canvas.draw_rect(Rect2(top.position + Vector2(top.size.x - ART * 2.0, 0.0), Vector2(ART * 2.0, ART)), outline)
	canvas.draw_rect(Rect2(top.position + Vector2(top.size.x - ART, ART), Vector2(ART, ART)), outline)
	# The bevelled panel: sunk, so shaded on its top and left, lit on its bottom and right.
	var panel: Rect2 = top.grow(-ART * 3.0)
	canvas.draw_rect(Rect2(panel.position, Vector2(panel.size.x, ART)), stone[0])
	canvas.draw_rect(Rect2(panel.position, Vector2(ART, panel.size.y)), stone[0])
	canvas.draw_rect(Rect2(panel.position + Vector2(ART, panel.size.y - ART), Vector2(panel.size.x - ART, ART)), stone[2])
	canvas.draw_rect(Rect2(panel.position + Vector2(panel.size.x - ART, ART), Vector2(ART, panel.size.y - ART)), stone[2])
	_draw_glyph(canvas, panel.get_center().snapped(Vector2(ART, ART)))
	# A crack from the bottom-left of the top face.
	var crack: Vector2 = top.position + Vector2(ART * 2.0, top.size.y - ART * 2.0)
	for step in 4:
		canvas.draw_rect(Rect2(crack + Vector2(ART * float(step), -ART * float(floori(float(step) * 0.5))), Vector2(ART, ART)), stone[0])
	# The front face: darker, lit along its top edge, darkest at its foot, moss at its foot.
	canvas.draw_rect(face, stone[0])
	canvas.draw_rect(Rect2(face.position + Vector2(ART, 0.0), Vector2(face.size.x - ART * 2.0, ART)), stone[1])
	for line in 3:
		canvas.draw_rect(Rect2(face.position + Vector2(face.size.x * (0.25 + 0.25 * float(line)), ART * 2.0), Vector2(ART, face.size.y - ART * 3.0)), outline)
	canvas.draw_rect(Rect2(face.position + Vector2(ART, face.size.y - ART), Vector2(ART * 4.0, ART)), leaf[0])
	canvas.draw_rect(Rect2(face.position + Vector2(face.size.x - ART * 6.0, face.size.y - ART), Vector2(ART * 3.0, ART)), leaf[0])


## A carved double arrow along the way: it can be pushed either way. Cut in, so dark with a lit lip
## below and right of each groove.
func _draw_glyph(canvas: CanvasItem, middle: Vector2) -> void:
	var along := Vector2(absf(_way.x), absf(_way.y))
	var across := Vector2(along.y, along.x)
	for s in 2:
		var side: float = SIDES[s]
		# The shaft's half, its tip, then the head's barbs widening back from the tip.
		for step in SHAFT:
			_groove(canvas, middle + along * side * ART * float(step))
		var tip: Vector2 = middle + along * side * ART * float(SHAFT)
		for barb in BARBS:
			var back: Vector2 = tip - along * side * ART * float(barb + 1)
			_groove(canvas, back + across * ART * float(barb + 1))
			_groove(canvas, back - across * ART * float(barb + 1))


func _groove(canvas: CanvasItem, at: Vector2) -> void:
	canvas.draw_rect(Rect2(at + Vector2(ART, ART), Vector2(ART, ART)), stone[2])
	canvas.draw_rect(Rect2(at, Vector2(ART, ART)), outline)


## Dust thrown as it slides (from its trailing foot and its sides), and a puff round its foot as it
## settles: pale motes drifting out and fading.
func _draw_dust(canvas: CanvasItem, block: Rect2, moving: float, settle: float) -> void:
	var along := Vector2(absf(_way.x), absf(_way.y))
	var across := Vector2(along.y, along.x)
	if moving > 0.0:
		var thrown: float = 1.0 - moving
		var behind: Vector2 = -_way.normalized()
		var trailing: Vector2 = block.get_center() + behind * (block.size.dot(along) * 0.5)
		for d in DUST:
			var spread: float = (float(d) / float(DUST - 1) - 0.5) * block.size.dot(across)
			var out: Vector2 = behind * (thrown * DUST_REACH * (0.5 + LookNoise.unit(d, 1, 2))) + across * spread * (1.0 + thrown * 0.3)
			var colour: Color = bone[0] if d % 2 == 0 else stone[2]
			colour.a = 0.75 * sin(PI * thrown)
			canvas.draw_rect(Rect2(trailing + out, Vector2(ART, ART) * (1.0 + float(d % 2))), colour)
	if settle > 0.0:
		var spent: float = 1.0 - settle
		var foot: Vector2 = Vector2(block.get_center().x, block.end.y)
		for d in DUST:
			var side: float = -1.0 if d % 2 == 0 else 1.0
			var reach: float = block.size.x * 0.5 + spent * DUST_REACH * (0.4 + LookNoise.unit(d, 3, 4))
			var colour: Color = bone[0] if d % 3 == 0 else stone[2]
			colour.a = 0.7 * settle
			canvas.draw_rect(Rect2(foot + Vector2(side * reach, -ART * float(d % 3) - spent * ART * 2.0), Vector2(ART, ART) * (1.0 + float(d % 2))), colour)
