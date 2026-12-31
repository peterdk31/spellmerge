extends Node2D
## The ropes a weaving whip has out (Spiral on a Whip; the owner, 2026-12-31, of the moving mockup "waves down a rope"),
## drawn by Feel from one typed read of them a frame (`SpellsView.ropes`, a `RopeView`): nothing here is simulated.
##
## Each rope is a leather lash from its staff's drawn tip along the very points it strikes at, outlined and bound with
## darker bands, a ball in its spell's colour (its element's, else its caster's ramp's) at its end, and behind it GHOSTS
## faint dashed lines of that colour where it was a moment ago, which say which way it moves. Its cards' motes come off it.
## Lines, no shader: a rope is a curve, which lines draw crisply on both renderers, as `StaffWhip`'s lash.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const SawLooksScript := preload("res://gameplay/feel/saw_looks.gd")

const VIEW_ONLY: bool = true

## Drawn with the shots.
const DRAW_Z: int = ProjectilesScript.DRAW_Z - 1
## Its widths at the whip card's hit radius (world units; an art pixel is 0.5), and that radius.
const OUTLINE: float = 5.0
const LEATHER: float = 3.0
const RADIUS: float = 3.0
const BALL: float = 3.0
## Pixels between its bands, and how strongly an element tints its leather.
const BAND_STEP: float = 11.0
const TINT: float = 0.45
## The lines behind it: how fast each comes after it (a second; the share of the way it closes is 1 - e^(-rate * seconds)),
## and how faint each is.
const GHOSTS: PackedFloat32Array = [22.0, 11.0, 7.0]
const GHOST_ALPHA: PackedFloat32Array = [0.7, 0.5, 0.35]
## How much paler than its spell's colour they are.
const PALE: float = 0.3
## Where it leaves the hand with no staff's tip to leave from, and the pixels past the tip over which it comes onto its
## line.
const HAND: float = 14.0
const EASE_ON: float = 36.0
## How much of it an echo's shows.
const ECHO_ALPHA: float = 0.6
## Seconds a rope comes and goes over.
const FADE: float = 0.12
## Motes a second along each rope.
const MOTES: float = 26.0

## Where a caster's staff is drawn to end (`feel_casts.gd`): given its id and the point to answer with no staff drawn.
var staff_tip: Callable = Callable()

var _none: RopeView = RopeView.new()
## The ropes drawn, a row each (-1 for a free one): its rope's id, whether it is out this frame, how much of it shows (0 to
## 1), its colour, whether that is an element's, how thick it is, and its points (POINTS each) and its ghosts' (GHOSTS.size()
## times as many) as drawn.
var _id: PackedInt64Array = PackedInt64Array()
var _out: PackedByteArray = PackedByteArray()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _colour: PackedColorArray = PackedColorArray()
var _tinted: PackedByteArray = PackedByteArray()
var _echoed: PackedByteArray = PackedByteArray()
var _size: PackedFloat32Array = PackedFloat32Array()
var _points: PackedVector2Array = PackedVector2Array()
var _ghosts: PackedVector2Array = PackedVector2Array()
## Scratch: one rope's line, a ghost's dashes, the bands.
var _line: PackedVector2Array = PackedVector2Array()
var _dashes: PackedVector2Array = PackedVector2Array()
var _bands: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	name = "RopeLooks"
	z_index = DRAW_Z
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_line.resize(RopeView.POINTS)
	# Every other step of a rope, two points each.
	_dashes.resize(RopeView.POINTS - 1)


## Draws the ropes of `view` this frame, `real_delta` seconds after the last, in the ramp `ramp_of` gives a rope's
## caster, their cards' motes into `births` (null: none). One that is out no more (its caster fell) fades where it lay.
func step(view: RopeView, ramp_of: Callable, births: BirthsScript, real_delta: float) -> void:
	if view == null:
		view = _none
	_out.fill(0)
	for v in view.ropes:
		var r: int = _id.find(view.id[v])
		var is_new: bool = r < 0
		if is_new:
			r = _take(view.id[v])
		_out[r] = 1
		var ramp: int = int(ramp_of.call(view.caster[v]))
		_colour[r] = SawLooksScript.colour_of(view.core[v], ramp)
		_tinted[r] = 0 if view.core[v].is_equal_approx(Color.WHITE) else 1
		_echoed[r] = view.echoed[v]
		_size[r] = clampf(view.radius[v] / RADIUS, 0.75, 3.0)
		_lay(r, view, v)
		_haunt(r, is_new, real_delta)
		if births != null:
			for n in births.roll(MOTES * real_delta):
				var at: Vector2 = _points[r * RopeView.POINTS + int(births.dice() * (RopeView.POINTS - 1))]
				if not births.add(at, Vector2.ZERO, 0, ramp, view.look[v], _colour[r], view.tag[v]):
					break
	var any: bool = false
	for r in _id.size():
		if _id[r] < 0:
			continue
		any = true
		_shown[r] = move_toward(_shown[r], float(_out[r]), real_delta / FADE)
		if _shown[r] <= 0.0 and _out[r] == 0:
			_id[r] = -1
	if any:
		queue_redraw()


## A row for the rope `id`, new this frame.
func _take(id: int) -> int:
	var r: int = _id.find(-1)
	if r < 0:
		r = _id.size()
		var room: int = maxi(4, r * 2)
		_id.resize(room)
		for free in range(r, room):
			_id[free] = -1
		_out.resize(room)
		_shown.resize(room)
		_colour.resize(room)
		_tinted.resize(room)
		_echoed.resize(room)
		_size.resize(room)
		_points.resize(room * RopeView.POINTS)
		_ghosts.resize(room * RopeView.POINTS * GHOSTS.size())
	_id[r] = id
	_shown[r] = 0.0
	return r


## Rope `r`'s points as drawn: those of rope `v` of `view`, but for its first stretch, which comes from its staff's drawn
## tip onto them.
func _lay(r: int, view: RopeView, v: int) -> void:
	var first: int = v * RopeView.POINTS
	var hand: Vector2 = view.points[first]
	var length: float = view.length[v]
	var step_long: float = maxf(length / (RopeView.POINTS - 1), 0.001)
	var from: float = minf(HAND, length)
	var tip: Vector2 = hand + view.way[v] * from
	if view.held[v] != 0 and staff_tip.is_valid():
		tip = staff_tip.call(view.caster[v], tip)
		from = clampf((tip - hand).dot(view.way[v]), 0.0, length)
	var off: Vector2 = tip - _between(view, first, from / step_long)
	for n in RopeView.POINTS:
		# Spread again from the tip to its end, so its bends stay smooth however near the end is.
		var along: float = lerpf(from, length, float(n) / (RopeView.POINTS - 1))
		_points[r * RopeView.POINTS + n] = _between(view, first, along / step_long) + off * (1.0 - smoothstep(0.0, EASE_ON, along - from))


## The point `place` points along the rope of `view` whose first is `first` (between two of them).
static func _between(view: RopeView, first: int, place: float) -> Vector2:
	var n: int = clampi(int(place), 0, RopeView.POINTS - 2)
	return view.points[first + n].lerp(view.points[first + n + 1], clampf(place - n, 0.0, 1.0))


## Rope `r`'s ghosts `real_delta` seconds on: each after its points, on them for a rope new this frame.
func _haunt(r: int, is_new: bool, real_delta: float) -> void:
	for g in GHOSTS.size():
		var share: float = 1.0 if is_new else 1.0 - exp(-GHOSTS[g] * real_delta)
		var to: int = (r * GHOSTS.size() + g) * RopeView.POINTS
		for n in RopeView.POINTS:
			_ghosts[to + n] = _ghosts[to + n].lerp(_points[r * RopeView.POINTS + n], share)


func _draw() -> void:
	for r in _id.size():
		if _id[r] >= 0:
			_draw_rope(r)


func _draw_rope(r: int) -> void:
	var first: int = r * RopeView.POINTS
	var colour: Color = _colour[r]
	var alpha: float = _shown[r] * (ECHO_ALPHA if _echoed[r] != 0 else 1.0)
	var size: float = _size[r]
	var pale: Color = colour.lerp(Palette.WHITE_HOT, PALE)
	for g in GHOSTS.size():
		var at: int = (r * GHOSTS.size() + g) * RopeView.POINTS
		for n in _dashes.size():
			_dashes[n] = _snapped(_ghosts[at + n])
		draw_multiline(_dashes, Color(pale, GHOST_ALPHA[g] * alpha), 1.5 * size)
	_bands.resize(0)
	var run: float = 0.0
	for n in RopeView.POINTS:
		_line[n] = _snapped(_points[first + n])
		if n == 0:
			continue
		var piece: Vector2 = _points[first + n] - _points[first + n - 1]
		run += piece.length()
		if run >= BAND_STEP and not piece.is_zero_approx():
			run -= BAND_STEP
			var across: Vector2 = piece.normalized().orthogonal() * LEATHER * 0.5 * size
			_bands.append(_line[n] - across)
			_bands.append(_line[n] + across)
	var tint: float = TINT if _tinted[r] != 0 else 0.0
	draw_polyline(_line, Color(Palette.OUTLINE, alpha), OUTLINE * size, false)
	draw_polyline(_line, Color(StaffWhip.LEATHER_LIGHT.lerp(colour, tint), alpha), LEATHER * size, false)
	if _bands.size() >= 2:
		draw_multiline(_bands, Color(StaffWhip.LEATHER.lerp(colour, tint * 0.4), alpha), size)
	var end: Vector2 = _line[RopeView.POINTS - 1]
	draw_circle(end, (BALL + 1.0) * size, Color(Palette.OUTLINE, alpha))
	draw_circle(end, BALL * size, Color(colour, alpha))
	draw_circle(end - Vector2(0.5, 0.5) * size, BALL * 0.45 * size, Color(Palette.WHITE_HOT, alpha))


## On the art's pixels (2 a world unit), crisp.
static func _snapped(at: Vector2) -> Vector2:
	return (at * 2.0).round() * 0.5


## How many ropes it draws, those fading out too; and row `r`'s points as drawn (tests).
func drawn() -> int:
	return _id.size() - _id.count(-1)


func drawn_points(r: int) -> PackedVector2Array:
	return _points.slice(r * RopeView.POINTS, (r + 1) * RopeView.POINTS)
