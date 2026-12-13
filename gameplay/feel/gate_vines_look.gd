extends RefCounted
## Thorn vines across a doorway, as `gate_band_looks.gd` draws them (open-world OW5b; the redraw of
## 2026-12-11): a thick tangle of strands rooted in a knot of roots at each of the doorway's walls,
## back strands darker under front ones, each front strand set with pale thorns and olive leaves, a
## shadow cast down and right on the floor under them (light from the top-left, docs/STYLE.md). At
## rest they sway, a strand's middle most, stepping by art pixels.
##
## **Burning** (`burn` 0 ... 1, `GateBandLooks.BURN_SECONDS`), one movement in stages, each ending where
## the next begins (docs/STYLE.md, "Smooth"):
## - **Embers run** (0 ... RUN): from each strand's middle out to its walls, a glowing front; what it
##   has passed blazes in fire's shades and cools to char.
## - **Char and curl** (RUN ... FALL): each strand breaks at its middle and its halves curl back toward
##   their walls, dropping flakes of ash, down to a stub.
## - **Ash** (FALL ... 1): the last flakes settle and fade; the floor keeps a scatter of ash.
## - **Cleared** (1): a few charred stubs stay at the edges, by the roots.
##
## Drawn in world space from the band's floor (the doorway), strands running across it (`across`)
## and waving along it (`along`), so a band on either axis is drawn alike; every piece is an
## axis-aligned rectangle of whole art pixels (2x detail: ART world pixels), lit from the top-left
## whatever the band's axis. Its strands are laid once from the band's number; nothing is allocated a
## frame.

const LookNoise := preload("res://gameplay/feel/gate_look_noise.gd")

## One art pixel in world pixels (2x detail).
const ART: float = 1.0 / float(ArtDetail.DETAIL)
## The strands: back ones first (drawn under), then front ones.
const BACK: int = 5
const FRONT: int = 6
## A strand's thickness (world pixels), back and front.
const BACK_THICK: float = 1.5
const FRONT_THICK: float = 2.0
## How far a strand's middle sways at rest (world pixels) and how fast (radians a second); it steps at
## SWAY_FPS so it moves as pixel art does.
const SWAY: float = 0.75
const SWAY_SPEED: float = 1.6
const SWAY_FPS: float = 8.0
## How far a strand is drawn per piece across (world pixels).
const STEP: float = 1.0
## A thorn every THORN_EVERY and a leaf every LEAF_EVERY world pixels along a front strand.
const THORN_EVERY: float = 5.0
const LEAF_EVERY: float = 9.0
## The burn's stages (shares of `burn`): embers run until RUN, the strands curl back until FALL.
const RUN: float = 0.4
const FALL: float = 0.85
## How long a piece glows after the embers pass (shares of `burn`) and how long it takes to char.
const GLOW: float = 0.08
const CHAR: float = 0.22
## How long a stub stays at each wall (world pixels), and how far into the wall the roots reach.
const STUB: float = 3.0
const ROOT: float = 3.0
## What a pass over a strand draws: its cast shadow, its outline, its body and lit edge, its thorns,
## leaves and embers (each pass over the whole strand, so one piece's outline never cuts the next).
const PASS_SHADOW: int = 0
const PASS_OUTLINE: int = 1
const PASS_BODY: int = 2
const PASS_DRESS: int = 3
## Flakes of ash a strand drops, and the specks of ash left on the floor.
const FLAKES: int = 4
const ASH_SPECKS: int = 14

var leaf: PackedColorArray = Palette.shades_of(&"leaf")
var wood: PackedColorArray = Palette.shades_of(&"wood")
var bone: PackedColorArray = Palette.shades_of(&"bone")
var fire: PackedColorArray = Palette.shades_of(&"fire")
var spark: PackedColorArray = Palette.shades_of(&"spark")
var stone: PackedColorArray = Palette.shades_of(&"stone")
var oil: PackedColorArray = Palette.shades_of(&"oil")
var outline: Color = Palette.OUTLINE

## The doorway's floor, the unit across it (wall to wall) and along it, its width and depth.
var _floor: Rect2 = Rect2()
var _across: Vector2 = Vector2.RIGHT
var _along: Vector2 = Vector2.DOWN
var _width: float = 0.0
var _depth: float = 0.0
## By strand: where it meets each wall (along), its wave's size, waves and phase, its sway's phase,
## where it breaks as it burns (across), its thickness.
var _from: PackedFloat32Array = PackedFloat32Array()
var _to: PackedFloat32Array = PackedFloat32Array()
var _wave: PackedFloat32Array = PackedFloat32Array()
var _waves: PackedFloat32Array = PackedFloat32Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _sway_phase: PackedFloat32Array = PackedFloat32Array()
var _break: PackedFloat32Array = PackedFloat32Array()
var _thick: PackedFloat32Array = PackedFloat32Array()
## The ash left on the floor (across, along).
var _ash: PackedVector2Array = PackedVector2Array()
## The pieces across a strand (STEP apart, from -ROOT / 2 to past the far wall) and, by strand and piece
## (`s * _pieces + i`), its resting curve and its belly, laid once (`along_at` less the sway and the
## curl: the web's frame of 2026-12-13, when the four passes worked each piece's curve out four times a
## draw). Kept in 64 bits, as GDScript reckons, so a piece lies to the bit where `along_at` puts it.
var _pieces: int = 0
var _rest: PackedFloat64Array = PackedFloat64Array()
var _belly: PackedFloat64Array = PackedFloat64Array()
## A draw's rows (scratch, sized at lay), by strand and piece as `_rest`: each piece's place along
## (`along_at`) and whether it is still there (`_kept`), filled once a draw.
var _row_v: PackedFloat64Array = PackedFloat64Array()
var _row_kept: PackedByteArray = PackedByteArray()
## And each piece's body's corner in the world (the passes' `_piece`, worked out once a draw).
var _row_at: PackedVector2Array = PackedVector2Array()
## Each piece's place across (`u`, as the passes step it), and the pieces that may wear a thorn or a
## leaf (`_dress_piece`), in order: laid once.
var _piece_u: PackedFloat64Array = PackedFloat64Array()
var _dressed: PackedInt32Array = PackedInt32Array()


## Lays the strands across `floor` (the doorway's floor) along `way` (the bridge's), from `seed`.
func lay(doorway: Rect2, way: Vector2, noise_seed: int) -> void:
	_floor = doorway
	_across = Vector2(absf(way.y), absf(way.x))
	_along = Vector2(absf(way.x), absf(way.y))
	_width = doorway.size.dot(_across)
	_depth = doorway.size.dot(_along)
	var strands: int = BACK + FRONT
	_from.resize(strands)
	_to.resize(strands)
	_wave.resize(strands)
	_waves.resize(strands)
	_phase.resize(strands)
	_sway_phase.resize(strands)
	_break.resize(strands)
	_thick.resize(strands)
	for s in strands:
		var front: bool = s >= BACK
		# Front strands keep off the band's very edges so their thorns stay on it.
		var inset: float = 2.5 if front else 1.0
		_from[s] = lerpf(inset, _depth - inset, LookNoise.unit(noise_seed, s, 0))
		_to[s] = lerpf(inset, _depth - inset, LookNoise.unit(noise_seed, s, 1))
		_wave[s] = lerpf(1.0, minf(3.5, _depth * 0.22), LookNoise.unit(noise_seed, s, 2))
		_waves[s] = lerpf(0.8, 2.4, LookNoise.unit(noise_seed, s, 3))
		_phase[s] = LookNoise.unit(noise_seed, s, 4) * TAU
		_sway_phase[s] = LookNoise.unit(noise_seed, s, 5) * TAU
		_break[s] = _width * lerpf(0.35, 0.65, LookNoise.unit(noise_seed, s, 6))
		_thick[s] = FRONT_THICK if front else BACK_THICK
	_lay_rows()
	_ash.resize(ASH_SPECKS)
	for a in ASH_SPECKS:
		_ash[a] = Vector2(lerpf(STUB, _width - STUB, LookNoise.unit(noise_seed, 100 + a, 0)), lerpf(0.5, _depth - 0.5, LookNoise.unit(noise_seed, 100 + a, 1)))


## Each strand's resting curve and belly at each piece (`_rest`, `_belly`), as `along_at` works them out.
func _lay_rows() -> void:
	_pieces = 0
	var u: float = -ROOT * 0.5
	while u < _width + ROOT * 0.5:
		_pieces += 1
		u += STEP
	var strands: int = BACK + FRONT
	_rest.resize(strands * _pieces)
	_belly.resize(strands * _pieces)
	_row_v.resize(strands * _pieces)
	_row_kept.resize(strands * _pieces)
	_row_at.resize(strands * _pieces)
	_piece_u.resize(_pieces)
	_dressed.resize(0)
	u = -ROOT * 0.5
	for i in _pieces:
		_piece_u[i] = u
		if i % int(THORN_EVERY / STEP) == 2 or i % int(LEAF_EVERY / STEP) == 4:
			_dressed.append(i)
		u += STEP
	for s in strands:
		u = -ROOT * 0.5
		for i in _pieces:
			var t: float = clampf(u / _width, 0.0, 1.0)
			var belly: float = sin(PI * t)
			_belly[s * _pieces + i] = belly
			_rest[s * _pieces + i] = lerpf(_from[s], _to[s], t) + _wave[s] * sin(TAU * _waves[s] * t + _phase[s]) * belly
			u += STEP


## Strand `s`'s rows at `burn` and `time` (`_row_v`, `_row_kept`): `along_at` and `_kept` of each
## piece, reckoned once a draw for the four passes.
func _fill_rows(s: int, burn: float, time: float) -> void:
	var still: float = 1.0 - _share(burn, 0.0, RUN)
	var sway: float = SWAY * still * sin(time * SWAY_SPEED + _sway_phase[s])
	var curling: bool = _share(burn, RUN, FALL) > 0.0
	var thick: float = _thick[s]
	var base: int = s * _pieces
	var u: float = -ROOT * 0.5
	for i in _pieces:
		var v: float = _rest[base + i] + sway * _belly[base + i]
		if curling:
			v += _curl_at(s, u, burn) * 3.0
			_row_kept[base + i] = 1 if _kept(s, u, burn) else 0
		else:
			_row_kept[base + i] = 1
		var snapped: float = snappedf(clampf(v, 0.0, _depth), ART)
		_row_v[base + i] = snapped
		_row_at[base + i] = _floor.position + _across * u + _along * (snapped - thick * 0.5)
		u += STEP


## Strand `s`'s rows as they are filled (tests: each equals `along_at` and `_kept`).
func rows_of(s: int, burn: float, time: float) -> Array:
	_fill_rows(s, burn, time)
	return [_row_v.slice(s * _pieces, (s + 1) * _pieces), _row_kept.slice(s * _pieces, (s + 1) * _pieces)]


## Draws the vines on `canvas` burnt `burn` (0 standing ... 1 gone), at `time` seconds (their sway).
func draw(canvas: CanvasItem, burn: float, time: float) -> void:
	if _width <= 0.0:
		return
	var stepped: float = floorf(time * SWAY_FPS) / SWAY_FPS
	var standing: float = 1.0 - _share(burn, RUN, FALL)
	# The tangle's shade over the doorway's floor, going as the vines do (each front strand also casts
	# its own shadow down and right: PASS_SHADOW).
	if standing > 0.0:
		canvas.draw_rect(_floor, Color(outline, 0.28 * standing))
	_draw_ash(canvas, burn)
	for s in BACK + FRONT:
		_fill_rows(s, burn, stepped)
	if standing > 0.0:
		for s in range(BACK, BACK + FRONT):
			_draw_strand(canvas, s, burn, PASS_SHADOW)
	for s in BACK + FRONT:
		_draw_strand(canvas, s, burn, PASS_OUTLINE)
		_draw_strand(canvas, s, burn, PASS_BODY)
		_draw_strand(canvas, s, burn, PASS_DRESS)
	_draw_roots(canvas, burn)
	_draw_flakes(canvas, burn)


## Strand `s`'s piece at `u` across: how far along it lies (world pixels, on an art pixel).
func along_at(s: int, u: float, time: float, burn: float) -> float:
	var t: float = clampf(u / _width, 0.0, 1.0)
	var belly: float = sin(PI * t)
	var v: float = lerpf(_from[s], _to[s], t) + _wave[s] * sin(TAU * _waves[s] * t + _phase[s]) * belly
	var still: float = 1.0 - _share(burn, 0.0, RUN)
	v += SWAY * still * sin(time * SWAY_SPEED + _sway_phase[s]) * belly
	# Curling back as it burns: the free end lifts toward the floor's near side.
	var curl: float = _curl_at(s, u, burn)
	v += curl * 3.0
	return snappedf(clampf(v, 0.0, _depth), ART)


## How much strand `s`'s piece at `u` has curled (0 ... 1): pieces near a burnt strand's free ends.
func _curl_at(s: int, u: float, burn: float) -> float:
	var k: float = _share(burn, RUN, FALL)
	if k <= 0.0:
		return 0.0
	var left_end: float = lerpf(_break[s], STUB, k)
	var right_end: float = lerpf(_break[s], _width - STUB, k)
	var near: float = minf(absf(u - left_end), absf(u - right_end))
	var bend: float = clampf(1.0 - near / 6.0, 0.0, 1.0)
	return bend * bend * k * (1.0 - k * 0.5)


## Whether strand `s`'s piece at `u` is still there (burnt strands keep their halves, shrinking).
func _kept(s: int, u: float, burn: float) -> bool:
	var k: float = _share(burn, RUN, FALL)
	if k <= 0.0:
		return true
	return u <= lerpf(_break[s], STUB, k) or u >= lerpf(_break[s], _width - STUB, k)


## When the embers reach strand `s`'s piece at `u` (a share of `burn`).
func _reached(s: int, u: float) -> float:
	var reach: float = maxf(_break[s], _width - _break[s])
	return RUN * absf(u - _break[s]) / maxf(reach, 1.0)


## Strand `s`'s colour at `u` (`light`: its lit edge), burnt `burn`.
func _colour_at(s: int, u: float, burn: float, light: bool) -> Color:
	var front: bool = s >= BACK
	var green: Color = (leaf[2] if light else leaf[1]) if front else leaf[0]
	if burn <= 0.0:
		return green
	var since: float = burn - _reached(s, u)
	if since < 0.0:
		return green
	var charred: Color = oil[0].lerp(stone[0], 0.35) if light else oil[0]
	if since < GLOW * 0.4:
		return green.lerp(spark[2], since / (GLOW * 0.4))
	if since < GLOW:
		return spark[2].lerp(fire[1], (since - GLOW * 0.4) / (GLOW * 0.6))
	if since < CHAR:
		return fire[1].lerp(fire[0], (since - GLOW) / (CHAR - GLOW) * 0.5).lerp(charred, (since - GLOW) / (CHAR - GLOW))
	return charred


## Strand `s`, pass `pass_kind`, from its rows (`_fill_rows`). Each piece's rectangle is `_piece`'s,
## worked out in the same order once a draw (`_row_at`); what is the same for every piece (its size,
## its colours unburnt) is worked out once a pass. Each pass has its own loop, and at rest (unburnt)
## the dress pass visits only the pieces that wear a thorn or a leaf (`_dressed`), in the same order.
func _draw_strand(canvas: CanvasItem, s: int, burn: float, pass_kind: int) -> void:
	var front: bool = s >= BACK
	var thick: float = _thick[s]
	var fade: float = 1.0 - _share(burn, FALL - 0.1, 1.0) * 0.4
	var size: Vector2 = _size(STEP, thick)
	var burning: bool = burn > 0.0
	var base: int = s * _pieces
	match pass_kind:
		PASS_SHADOW:
			var shadow := Color(outline, 0.35)
			var shift := Vector2(1.0, 1.0)
			for index in _pieces:
				if _row_kept[base + index] != 0:
					canvas.draw_rect(Rect2(_row_at[base + index] + shift, size), shadow)
		PASS_OUTLINE:
			# `Rect2.grow(ART)`, as it works it out.
			var line := Color(outline, fade)
			var grow_by := Vector2(ART, ART)
			var grown: Vector2 = size + Vector2(ART * 2.0, ART * 2.0)
			for index in _pieces:
				if _row_kept[base + index] != 0:
					canvas.draw_rect(Rect2(_row_at[base + index] - grow_by, grown), line)
		PASS_BODY:
			var edge_size: Vector2 = _size(STEP, ART)
			var body_colour: Color = _colour_at(s, 0.0, 0.0, false)
			body_colour.a = fade
			var edge_colour: Color = _colour_at(s, 0.0, 0.0, true)
			edge_colour.a = fade
			if not burning:
				for index in _pieces:
					if _row_kept[base + index] != 0:
						var at: Vector2 = _row_at[base + index]
						canvas.draw_rect(Rect2(at, size), body_colour)
						if front:
							canvas.draw_rect(Rect2(at, edge_size), edge_colour)
				return
			var u: float = -ROOT * 0.5
			for index in _pieces:
				if _row_kept[base + index] != 0:
					var at: Vector2 = _row_at[base + index]
					var colour: Color = _colour_at(s, u, burn, false)
					colour.a = fade
					canvas.draw_rect(Rect2(at, size), colour)
					if front:
						var edge: Color = _colour_at(s, u, burn, true)
						edge.a = fade
						canvas.draw_rect(Rect2(at, edge_size), edge)
				u += STEP
		PASS_DRESS:
			var embers: bool = burning and burn < RUN + GLOW
			if not embers:
				for index in _dressed:
					if _row_kept[base + index] != 0:
						_dress_piece(canvas, s, index, front, thick, burn, fade)
				return
			var u: float = -ROOT * 0.5
			for index in _pieces:
				if _row_kept[base + index] != 0:
					_dress_piece(canvas, s, index, front, thick, burn, fade)
					_draw_ember(canvas, s, u, _row_v[base + index], burn)
				u += STEP


## Strand `s`'s piece `index`: its thorn (front strands) and its leaf, where it wears them.
func _dress_piece(canvas: CanvasItem, s: int, index: int, front: bool, thick: float, burn: float, fade: float) -> void:
	var thorn_every: int = int(THORN_EVERY / STEP)
	var leaf_every: int = int(LEAF_EVERY / STEP)
	var u: float = _piece_u[index]
	var v: float = _row_v[s * _pieces + index]
	if front and index % thorn_every == 2:
		_draw_thorn(canvas, u, v, thick, (floori(float(index) / float(thorn_every))) % 2 == 0, burn > _reached(s, u) + GLOW, fade)
	if index % leaf_every == 4 and u > 2.0 and u < _width - 2.0:
		_draw_leaf(canvas, s, u, v, thick, (floori(float(index) / float(leaf_every)) + s) % 2 == 0, burn, fade)


## A glowing front where the embers are on strand `s` at `u` (an effect: it may glow).
func _draw_ember(canvas: CanvasItem, s: int, u: float, v: float, burn: float) -> void:
	if burn <= 0.0 or burn >= RUN + GLOW:
		return
	var since: float = burn - _reached(s, u)
	if since < 0.0 or since > GLOW:
		return
	var heat: float = 1.0 - since / GLOW
	var at: Vector2 = _point(u + STEP * 0.5, v)
	if int(u) % 3 == 0:
		canvas.draw_circle(at, 2.0, Color(fire[2], 0.14 * heat))
	canvas.draw_rect(Rect2(at - Vector2(ART, ART), Vector2(ART, ART) * 2.0), Color(spark[2], heat))


## A thorn off a strand's side: a pale spike two art pixels long, its tip lit; charred once the
## embers have passed it.
func _draw_thorn(canvas: CanvasItem, u: float, v: float, thick: float, out: bool, charred: bool, fade: float) -> void:
	var side: float = (v - thick * 0.5 - ART * 2.0) if out else (v + thick * 0.5)
	canvas.draw_rect(_piece(u + ART, side, ART, ART * 2.0), Color(oil[0] if charred else bone[0], fade))
	var tip_v: float = side if out else side + ART
	canvas.draw_rect(_piece(u + ART, tip_v, ART, ART), Color(stone[0] if charred else bone[1], fade))


## A leaf off strand `s`'s side: an outlined oval two by three art pixels, lit at its top-left.
func _draw_leaf(canvas: CanvasItem, s: int, u: float, v: float, thick: float, out: bool, burn: float, fade: float) -> void:
	var front: bool = s >= BACK
	var since: float = burn - _reached(s, u) if burn > 0.0 else -1.0
	# A leaf shrivels faster than its strand: it is gone once charred.
	if since > CHAR:
		return
	var wither: float = clampf(since / CHAR, 0.0, 1.0) if since > 0.0 else 0.0
	var side: float = (v - thick * 0.5 - ART * 3.0) if out else (v + thick * 0.5)
	# A pointed leaf: its middle row full, the rows either side a pixel shorter at the tip.
	var body: Rect2 = _piece(u - ART, side + ART, ART * 5.0, ART)
	var blade: Rect2 = _piece(u - ART, side, ART * 4.0, ART * 3.0)
	var green: Color = leaf[1] if front else leaf[0]
	var lit: Color = leaf[2] if front else leaf[1]
	var colour: Color = green.lerp(fire[1], wither).lerp(oil[0], wither * wither)
	canvas.draw_rect(blade.grow(ART), Color(outline, fade))
	canvas.draw_rect(body.grow(ART), Color(outline, fade))
	canvas.draw_rect(blade, Color(colour, fade))
	canvas.draw_rect(body, Color(colour, fade))
	canvas.draw_rect(Rect2(blade.position, Vector2(ART * 2.0, ART)), Color(lit.lerp(colour, wither), fade))


## A knot of roots at each wall the strands grow from: wood under leaf, charring as the vines burn.
func _draw_roots(canvas: CanvasItem, burn: float) -> void:
	var char_share: float = _share(burn, RUN * 0.5, FALL)
	var bark: Color = wood[0].lerp(oil[0], char_share)
	var bark_lit: Color = wood[1].lerp(stone[0], char_share)
	var moss: Color = leaf[0].lerp(oil[0], char_share)
	for wall in 2:
		var v: float = 0.0
		var knot: int = 0
		while v < _depth:
			var h: float = minf(2.0 + 1.5 * LookNoise.unit(7, knot, wall), _depth - v)
			var w: float = ROOT + 1.0 + LookNoise.unit(9, knot, wall) * 1.5
			# From a cell into the wall to a pixel out onto the floor.
			var u: float = _width - 1.0 if wall == 1 else 1.0 - w
			var piece: Rect2 = _piece(u, v, w, h)
			canvas.draw_rect(piece.grow(ART), outline)
			canvas.draw_rect(piece, bark)
			canvas.draw_rect(Rect2(piece.position, Vector2(ART * 2.0, ART * 2.0)), bark_lit)
			if knot % 2 == 1:
				canvas.draw_rect(Rect2(piece.end - Vector2(ART * 3.0, ART * 2.0), Vector2(ART * 2.0, ART * 2.0)), moss)
			v += h
			knot += 1


## How much the flakes of ash still show at `burn` (1 ... 0 over the burn's last tenth): the last
## of them fade out with it, never cut off.
static func flakes_shown(burn: float) -> float:
	return 1.0 - _share(burn, 0.9, 1.0)


## Flakes of ash dropped by the curling strands, drifting and fading.
func _draw_flakes(canvas: CanvasItem, burn: float) -> void:
	# The last flakes fade out with the burn's end, never cut off.
	var ending: float = flakes_shown(burn)
	if burn <= RUN or ending <= 0.0:
		return
	for s in BACK + FRONT:
		for f in FLAKES:
			var born: float = lerpf(RUN, FALL, (float(f) + LookNoise.unit(s, f, 11)) / float(FLAKES))
			var life: float = (burn - born) / 0.2
			if life <= 0.0 or life >= 1.0:
				continue
			var k: float = _share(born, RUN, FALL)
			var left: bool = f % 2 == 0
			var u: float = lerpf(_break[s], STUB, k) if left else lerpf(_break[s], _width - STUB, k)
			var v: float = along_at(s, u, 0.0, born)
			var drift := Vector2(sin(life * 5.0 + float(s)) * 1.0, life * 4.0)
			var at: Vector2 = _point(u, v) + drift
			var colour: Color = stone[2].lerp(bone[0], LookNoise.unit(s, f, 12))
			colour.a = (1.0 - life) * ending
			canvas.draw_rect(Rect2(at.snapped(Vector2(ART, ART)), Vector2(ART, ART) * (1.0 + float(f % 2))), colour)


## The ash the vines leave on the floor: specks fading in as they fall.
func _draw_ash(canvas: CanvasItem, burn: float) -> void:
	var settled: float = _share(burn, RUN + 0.1, 1.0)
	if settled <= 0.0:
		return
	for a in _ash.size():
		var colour: Color = stone[0] if a % 3 != 0 else stone[1]
		colour.a = settled * 0.8
		canvas.draw_rect(_piece(_ash[a].x, _ash[a].y, ART * (2.0 if a % 2 == 0 else 1.0), ART), colour)


## The world point `u` across and `v` along the doorway's floor.
func _point(u: float, v: float) -> Vector2:
	return _floor.position + _across * u + _along * v


## The world rectangle `du` across and `dv` along from (`u`, `v`).
func _piece(u: float, v: float, du: float, dv: float) -> Rect2:
	return Rect2(_point(u, v), _size(du, dv))


func _size(du: float, dv: float) -> Vector2:
	return _across * du + _along * dv


## How far `t` has come from `from` to `to` (0 ... 1).
static func _share(t: float, from: float, to: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)
