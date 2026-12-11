extends RefCounted
## The hole across a doorway, as `gate_band_looks.gd` draws it (open-world OW5b; the redraw of
## 2026-12-11): a drop no walk crosses, which a move card (a dash, a leap, a teleport) does.
##
## - **Its depth:** the void's black, its far side's wall seen falling away into the dark under the
##   lip (a wall's top falling into the dark, docs/STYLE.md "Rooms"), with a ledge or two fainter below.
## - **Its lip:** broken edge stones round it, overhanging the drop, lit from the top-left; cracks run
##   from it into the floor, and rubble lies by it.
## - **Its air:** faint motes rising out of the dark and fading.
##
## Drawn in world space on the doorway's floor, every piece an axis-aligned rectangle of whole art
## pixels (2x detail) but the motes, which drift by sub-pixels. Laid once from the band's number;
## nothing is allocated a frame.

const LookNoise := preload("res://gameplay/feel/gate_look_noise.gd")

## One art pixel in world pixels (2x detail).
const ART: float = 1.0 / float(ArtDetail.DETAIL)
## How tall the far wall's face shows under the far lip (world pixels; less on a shallow hole).
const FACE: float = 6.0
## Loose stones by the rim, and motes rising.
const RUBBLE: int = 8
const MOTES: int = 12
## How far a mote rises over its life (world pixels) and its life (seconds).
const MOTE_RISE: float = 7.0
const MOTE_LIFE: float = 3.5

var stone: PackedColorArray = Palette.shades_of(&"stone")
var bone: PackedColorArray = Palette.shades_of(&"bone")
var outline: Color = Palette.OUTLINE

## The pit (the doorway's floor) and the seed its motes are laid from.
var _pit: Rect2 = Rect2()
var _seed: int = 0
## The lip's stones (rectangles) round the edge, the rubble by it, and the cracks' starts and runs.
var _lip: Array[Rect2] = []
var _lip_shade: PackedInt32Array = PackedInt32Array()
var _rubble: Array[Rect2] = []
var _cracks: PackedVector2Array = PackedVector2Array()
var _crack_ways: PackedVector2Array = PackedVector2Array()


## Lays the pit on `pit` (the doorway's floor), along `way`, from `seed`.
func lay(pit: Rect2, way: Vector2, noise_seed: int) -> void:
	_pit = pit
	_seed = noise_seed
	_lip.clear()
	_lip_shade.clear()
	_rubble.clear()
	_cracks.clear()
	_crack_ways.clear()
	var along := Vector2(absf(way.x), absf(way.y))
	var across := Vector2(along.y, along.x)
	# The lip's stones along the two edges the way crosses (the near and far lips), and the two by the
	# walls: each a stone overhanging the edge by an art pixel or three.
	var corners: Array[Vector2] = [pit.position, pit.position + pit.size * along, pit.position, pit.position + pit.size * across]
	var runs: Array[Vector2] = [across, across, along, along]
	var inward: Array[Vector2] = [along, -along, across, -across]
	for edge in 4:
		var length: float = pit.size.dot(runs[edge])
		var at: float = 0.0
		var k: int = 0
		while at < length:
			var long: float = minf(snappedf(lerpf(1.5, 4.5, LookNoise.unit(noise_seed, edge, k * 2)), ART), length - at)
			var over: float = snappedf(lerpf(ART, ART * 6.0, pow(LookNoise.unit(noise_seed, edge, k * 2 + 1), 1.5)), ART)
			if LookNoise.unit(noise_seed, edge, k * 2 + 7) < 0.15:
				# Crumbled away here: a gap in the lip.
				at += long
				k += 1
				continue
			var start: Vector2 = corners[edge] + runs[edge] * at
			# A stone reaching over the edge into the pit by `over`, and out onto the floor an art pixel.
			var a: Vector2 = start - inward[edge] * ART
			var b: Vector2 = start + runs[edge] * long + inward[edge] * over
			_lip.append(Rect2(a.min(b), (b - a).abs()))
			_lip_shade.append(1 if k % 3 != 1 else 0)
			if k % 3 == 0:
				_cracks.append(start + runs[edge] * long * 0.5 - inward[edge] * ART)
				_crack_ways.append(-inward[edge] + runs[edge] * (0.5 if k % 2 == 0 else -0.5))
			at += long
			k += 1
	for r in RUBBLE:
		var side: float = -1.0 if r % 2 == 0 else 1.0
		var on: float = LookNoise.unit(noise_seed, r, 30)
		var middle: Vector2 = pit.get_center() + across * (on - 0.5) * pit.size.dot(across) * 0.9
		var out: Vector2 = middle + along * side * (pit.size.dot(along) * 0.5 + lerpf(1.0, 3.0, LookNoise.unit(noise_seed, r, 31)))
		var size: float = snappedf(lerpf(1.0, 2.0, LookNoise.unit(noise_seed, r, 32)), ART)
		_rubble.append(Rect2(out.snapped(Vector2(ART, ART)), Vector2(size, size * 0.75).snapped(Vector2(ART, ART))))


## Draws the pit on `canvas` at `time` seconds (its motes).
func draw(canvas: CanvasItem, time: float) -> void:
	if not _pit.has_area():
		return
	_draw_depth(canvas)
	_draw_motes(canvas, time)
	_draw_cracks(canvas)
	_draw_lip(canvas)
	_draw_rubble(canvas)


## The black, the far wall's face falling into it, and fainter ledges below.
func _draw_depth(canvas: CanvasItem) -> void:
	canvas.draw_rect(_pit, outline)
	var face: float = minf(FACE, _pit.size.y * 0.4)
	var rows: int = int(face / ART)
	for row in rows:
		var t: float = float(row) / float(rows)
		# A wall's top falling into the dark: the one gradient a room's void may have (docs/STYLE.md, "Rooms").
		var colour: Color = stone[1].lerp(stone[0], minf(t * 2.0, 1.0)).lerp(outline, t * t)
		canvas.draw_rect(Rect2(_pit.position + Vector2(0.0, float(row) * ART), Vector2(_pit.size.x, ART)), colour)
	# The face's courses: a joint every few art pixels, staggered by row.
	var course: float = ART * 4.0
	var y: float = 0.0
	var band: int = 0
	while y < face - ART:
		var x: float = _pit.position.x + (ART * 3.0 if band % 2 == 0 else 0.0)
		while x < _pit.end.x:
			canvas.draw_rect(Rect2(Vector2(x, _pit.position.y + y), Vector2(ART, minf(course, face - y))), Color(outline, 0.6))
			x += ART * 7.0
		canvas.draw_rect(Rect2(Vector2(_pit.position.x, _pit.position.y + y + course - ART), Vector2(_pit.size.x, ART)), Color(outline, 0.4))
		y += course
		band += 1
	# Its sides falling away: each edge's shade fading into the black, an art pixel at a time.
	var fall: int = 8
	for row in fall:
		var shade := Color(stone[0], 0.85 * pow(1.0 - float(row) / float(fall), 1.6))
		var inset: float = float(row) * ART
		canvas.draw_rect(Rect2(Vector2(_pit.position.x + inset, _pit.position.y + face), Vector2(ART, _pit.size.y - face - inset)), shade)
		canvas.draw_rect(Rect2(Vector2(_pit.end.x - inset - ART, _pit.position.y + face), Vector2(ART, _pit.size.y - face - inset)), shade)
		canvas.draw_rect(Rect2(Vector2(_pit.position.x + inset, _pit.end.y - inset - ART), Vector2(_pit.size.x - inset * 2.0, ART)), Color(shade, shade.a * 0.6))
	# A ledge or two far below: the void's layered depth, fainter as it goes.
	for ledge in 2:
		var at: float = face + ART * 3.0 + float(ledge) * ART * 6.0
		if at >= _pit.size.y - ART * 2.0:
			break
		var inset: float = ART * (2.0 + float(ledge) * 3.0)
		canvas.draw_rect(Rect2(_pit.position + Vector2(inset, at), Vector2(_pit.size.x - inset * 2.0, ART)), Color(stone[0], 0.6 - 0.25 * float(ledge)))


## Motes of dust rising out of the dark and fading, each on its own clock.
func _draw_motes(canvas: CanvasItem, time: float) -> void:
	var room: Rect2 = _pit.grow(-ART * 2.0)
	for m in MOTES:
		var life: float = MOTE_LIFE * lerpf(0.7, 1.3, LookNoise.unit(_seed, m, 50))
		var age: float = fposmod(time + life * LookNoise.unit(_seed, m, 51), life) / life
		var x: float = room.position.x + room.size.x * LookNoise.unit(_seed, m, 52) + sin(time * 0.9 + float(m)) * ART * 2.0
		var low: float = room.position.y + room.size.y * lerpf(0.55, 1.0, LookNoise.unit(_seed, m, 53))
		var y: float = maxf(low - age * MOTE_RISE, room.position.y)
		var colour: Color = bone[0] if m % 3 == 0 else stone[2]
		colour.a = 0.85 * sin(PI * age)
		canvas.draw_rect(Rect2(Vector2(x, y), Vector2(ART, ART)), colour)


func _draw_cracks(canvas: CanvasItem) -> void:
	for c in _cracks.size():
		var at: Vector2 = _cracks[c].snapped(Vector2(ART, ART))
		var way: Vector2 = _crack_ways[c]
		for step in 4:
			canvas.draw_rect(Rect2((at + way * ART * float(step)).snapped(Vector2(ART, ART)), Vector2(ART, ART)), Color(outline, 0.75))


func _draw_lip(canvas: CanvasItem) -> void:
	for at in _lip.size():
		var piece: Rect2 = _lip[at]
		canvas.draw_rect(piece.grow(ART), outline)
	for at in _lip.size():
		var piece: Rect2 = _lip[at]
		var shade: int = _lip_shade[at]
		canvas.draw_rect(piece, stone[shade])
		canvas.draw_rect(Rect2(piece.position, Vector2(piece.size.x, ART)), stone[shade + 1])
		canvas.draw_rect(Rect2(piece.position, Vector2(ART, piece.size.y)), stone[shade + 1])


func _draw_rubble(canvas: CanvasItem) -> void:
	for at in _rubble.size():
		var piece: Rect2 = _rubble[at]
		canvas.draw_rect(Rect2(piece.position + Vector2(ART, ART), piece.size), Color(outline, 0.5))
		canvas.draw_rect(piece.grow(ART), outline)
		canvas.draw_rect(piece, stone[1])
		canvas.draw_rect(Rect2(piece.position, Vector2(piece.size.x, ART)), stone[2])
