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
## Motes a second along each rope.
const MOTES: float = 26.0

## Where a caster's staff is drawn to end (`feel_casts.gd`): given its id and the point to answer with no staff drawn.
var staff_tip: Callable = Callable()

var _none: RopeView = RopeView.new()
var _view: RopeView = _none
## Each rope's points as drawn (POINTS each) and its ghosts' (GHOSTS.size() times as many), its colour; and the ropes
## of last frame, whose ghosts go on.
var _points: PackedVector2Array = PackedVector2Array()
var _ghosts: PackedVector2Array = PackedVector2Array()
var _colour: PackedColorArray = PackedColorArray()
var _last_id: PackedInt64Array = PackedInt64Array()
var _last_ghosts: PackedVector2Array = PackedVector2Array()
var _last_count: int = 0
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
## caster, their cards' motes into `births` (null: none).
func step(view: RopeView, ramp_of: Callable, births: BirthsScript, real_delta: float) -> void:
	var had: bool = _view.ropes > 0 or _last_count > 0
	_view = view if view != null else _none
	if _view.ropes == 0 and not had:
		return
	_hold(_view.ropes)
	for r in _view.ropes:
		var ramp: int = int(ramp_of.call(_view.caster[r]))
		_colour[r] = SawLooksScript.colour_of(_view.core[r], ramp)
		_lay(r)
		_haunt(r, real_delta)
		if births != null:
			for n in births.roll(MOTES * real_delta):
				var at: Vector2 = _points[r * RopeView.POINTS + int(births.dice() * (RopeView.POINTS - 1))]
				if not births.add(at, Vector2.ZERO, 0, ramp, _view.look[r], _colour[r], _view.tag[r]):
					break
	_last_count = _view.ropes
	for r in _view.ropes:
		_last_id[r] = _view.id[r]
	var ghosts: PackedVector2Array = _last_ghosts
	_last_ghosts = _ghosts
	_ghosts = ghosts
	queue_redraw()


## Room for `ropes` ropes (grown, never shrunk).
func _hold(ropes: int) -> void:
	if _colour.size() >= ropes:
		return
	var room: int = maxi(ropes, _colour.size() * 2)
	_colour.resize(room)
	_last_id.resize(room)
	_points.resize(room * RopeView.POINTS)
	_ghosts.resize(room * RopeView.POINTS * GHOSTS.size())
	_last_ghosts.resize(room * RopeView.POINTS * GHOSTS.size())


## Rope `r`'s points as drawn: the view's, but for its first stretch, which comes from its staff's drawn tip onto them.
func _lay(r: int) -> void:
	var first: int = r * RopeView.POINTS
	var hand: Vector2 = _view.points[first]
	var length: float = _view.length[r]
	var from: float = minf(HAND, length)
	var step_long: float = length / (RopeView.POINTS - 1)
	var way: Vector2 = _view.way[r]
	var tip: Vector2 = hand + way * from
	if _view.held[r] != 0 and staff_tip.is_valid():
		tip = staff_tip.call(_view.caster[r], tip)
		from = clampf((tip - hand).dot(way), 0.0, length)
	var off: Vector2 = tip - _at(r, from / maxf(step_long, 0.001))
	for n in RopeView.POINTS:
		# Spread again from the tip to its end, so its bends stay smooth however near the end is.
		var along: float = lerpf(from, length, float(n) / (RopeView.POINTS - 1))
		_points[first + n] = _at(r, along / maxf(step_long, 0.001)) + off * (1.0 - smoothstep(0.0, EASE_ON, along - from))


## The view's rope `r` at `place` (points along it, between two).
func _at(r: int, place: float) -> Vector2:
	var n: int = clampi(int(place), 0, RopeView.POINTS - 2)
	var first: int = r * RopeView.POINTS + n
	return _view.points[first].lerp(_view.points[first + 1], clampf(place - n, 0.0, 1.0))


## Rope `r`'s ghosts `real_delta` seconds on: each after its points, from them for a rope new this frame.
func _haunt(r: int, real_delta: float) -> void:
	var was: int = -1
	for other in _last_count:
		if _last_id[other] == _view.id[r]:
			was = other
			break
	for g in GHOSTS.size():
		var share: float = 1.0 - exp(-GHOSTS[g] * real_delta)
		var to: int = (r * GHOSTS.size() + g) * RopeView.POINTS
		var from: int = (was * GHOSTS.size() + g) * RopeView.POINTS
		for n in RopeView.POINTS:
			var point: Vector2 = _points[r * RopeView.POINTS + n]
			_ghosts[to + n] = point if was < 0 else _last_ghosts[from + n].lerp(point, share)


func _draw() -> void:
	for r in _view.ropes:
		_draw_rope(r)


func _draw_rope(r: int) -> void:
	var first: int = r * RopeView.POINTS
	var colour: Color = _colour[r]
	var alpha: float = ECHO_ALPHA if _view.echoed[r] != 0 else 1.0
	var size: float = clampf(_view.radius[r] / RADIUS, 0.75, 3.0)
	# (`step` handed this frame's ghosts to the last's list.)
	for g in GHOSTS.size():
		var at: int = (r * GHOSTS.size() + g) * RopeView.POINTS
		for n in (RopeView.POINTS - 1) / 2:
			_dashes[n * 2] = _snapped(_last_ghosts[at + n * 2])
			_dashes[n * 2 + 1] = _snapped(_last_ghosts[at + n * 2 + 1])
		draw_multiline(_dashes, Color(colour.lerp(Palette.WHITE_HOT, PALE), GHOST_ALPHA[g] * alpha), 1.5 * size)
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
	var own: bool = not _view.core[r].is_equal_approx(Color.WHITE)
	var leather: Color = StaffWhip.LEATHER_LIGHT.lerp(colour, TINT) if own else StaffWhip.LEATHER_LIGHT
	var dark: Color = StaffWhip.LEATHER.lerp(colour, TINT * 0.4) if own else StaffWhip.LEATHER
	draw_polyline(_line, Color(Palette.OUTLINE, alpha), OUTLINE * size, false)
	draw_polyline(_line, Color(leather, alpha), LEATHER * size, false)
	if _bands.size() >= 2:
		draw_multiline(_bands, Color(dark, alpha), 1.0 * size)
	var end: Vector2 = _line[RopeView.POINTS - 1]
	draw_circle(end, (BALL + 1.0) * size, Color(Palette.OUTLINE, alpha))
	draw_circle(end, BALL * size, Color(colour, alpha))
	draw_circle(end + Vector2(-0.5, -0.5) * size, BALL * 0.45 * size, Color(Palette.WHITE_HOT, alpha))


## On the art's pixels (2 a world unit), crisp.
static func _snapped(at: Vector2) -> Vector2:
	return (at * 2.0).round() * 0.5


## How many ropes it drew this frame, and rope `r`'s points as drawn (tests).
func drawn() -> int:
	return _view.ropes


func drawn_points(r: int) -> PackedVector2Array:
	return _points.slice(r * RopeView.POINTS, (r + 1) * RopeView.POINTS)
