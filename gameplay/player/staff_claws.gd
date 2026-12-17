class_name StaffClaws
extends StaffForm
## The talons a claws staff splits into (its `form` pose channel, `staff_form` "claws"): a node drawn
## over a staff's sprite, placed and leaned as the sprite is, that draws three curved talons out of the
## staff's tip as filled shapes (no shader: three small hooks, which polygons draw crisply on both
## renderers).
##
## Its shape is one function (`talon_points`), shared by what is drawn and where it strikes
## (`contact`): TALONS hooks, each TALON_LONG long at size 1, splayed SPLAY radians apart round the
## staff's line, each bending back toward the middle by CURL at its point. As its `form` channel rises
## they grow out of the tip together and splay open (whole at 1/GROW_RATE of the way); as it falls
## after the rakes they close and draw back in, the same way back (docs/STYLE.md, "Smooth": no jump).
## Bone with a light edge, outlined; the middle talon's point is in the glow's colour (its spell's
## first infusion's, the player's with none), brighter as it glows.

## How many talons, and their length at size 1 in world units past the staff's tip.
const TALONS: int = 3
const TALON_LONG: float = 14.0
## The angle between two talons when open (radians), and how much each bends back toward the
## middle by its point (radians).
const SPLAY: float = 0.5
const CURL: float = 0.6
## Their half-width at the root (world units), narrowing to a point.
const ROOT_HALF: float = 2.2
## How fast they form with the channel: whole at 0.8 of the way.
const GROW_RATE: float = 1.25
## The points each talon's outline is drawn with along one side (the other mirrors it).
const SEGMENTS: int = 5
## The outline's width (an art pixel is 0.5 world units).
const OUTLINE_WIDE: float = 1.0
## Their shades (Bone, docs/STYLE.md: the middle talon its base, the outer two its shadow), and the
## least grown they are drawn filled (smaller, each is a line from the tip to its point: too thin a
## shape for the art's pixels).
const BONE: Color = Color("d4d0e0")
const BONE_DARK: Color = Color("a39fb8")
const LEAST_FILLED: float = 0.35
## The middle talon, the straight one.
const MIDDLE: int = 1

## An empty array `contact` hands `talon_points`, which only reads it: none is made a call.
static var _none: PackedVector2Array = PackedVector2Array()

## What it was last shown with: drawn again when any changes.
var _tip: Vector2 = Vector2.RIGHT
var _amount: float = 0.0
var _size: float = 1.0
var _colour: Color = Color.WHITE
var _glow: float = 0.0
## One talon's outline, reused each draw (2 * SEGMENTS + 1 points).
var _shape: PackedVector2Array = PackedVector2Array()
var _ring: PackedVector2Array = PackedVector2Array()
## One triangle of a fill, its colour, and no UVs (reused each draw).
var _tri: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _tri_colour: PackedColorArray = PackedColorArray([Color.WHITE])
var _no_uvs: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	name = "Claws"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shape.resize(2 * SEGMENTS + 1)
	_ring.resize(2 * SEGMENTS + 2)
	visible = false


func show_on(sprite: Sprite2D, tip: Vector2, amount: float, size: float, _squash: float, colour: Color, glow: float, infusions: PackedColorArray) -> void:
	visible = amount > 0.0
	if amount <= 0.0:
		return
	position = sprite.position
	rotation = sprite.rotation
	var shade: Color = infusions[0] if infusions.size() > 0 else colour
	shade.a = 1.0
	if tip == _tip and amount == _amount and size == _size and shade == _colour and glow == _glow:
		return
	_tip = tip
	_amount = amount
	_size = size
	_colour = shade
	_glow = glow
	queue_redraw()


func fade(amount: float) -> void:
	visible = amount > 0.0
	if amount > 0.0 and amount != _amount:
		_amount = amount
		queue_redraw()


## How far (0 to 1) it is drawn now, for tests.
func amount() -> float:
	return _amount


## How far grown its talons are, `amount` of the way formed: 0 to 1.
static func grown(amount: float) -> float:
	return clampf(amount * GROW_RATE, 0.0, 1.0)


## Talon `n` (0 to TALONS - 1, the middle one straight) of a staff whose drawn tip is `tip` (from the
## grip), `amount` of the way formed, `size` times its size: its outline written into `points` (2 *
## SEGMENTS + 1 of them: one side from the root out, its point, the other side back) when it is that
## long, and its point returned.
static func talon_points(points: PackedVector2Array, tip: Vector2, amount: float, size: float, n: int) -> Vector2:
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	var g: float = grown(amount)
	var off: float = float(n) - float(TALONS - 1) * 0.5
	var long: float = TALON_LONG * maxf(size, 1.0) * g
	var half: float = ROOT_HALF * maxf(size, 1.0) * g
	var writes: bool = points.size() == 2 * SEGMENTS + 1
	# Walked out from the tip, turning from its splay back toward the middle as it goes.
	var at: Vector2 = tip
	var piece: float = long / SEGMENTS
	for i in SEGMENTS:
		var s: float = (float(i) + 0.5) / SEGMENTS
		var way: Vector2 = DMath.rotated(dir, off * (SPLAY * g - CURL * g * s * s))
		var across: Vector2 = Vector2(-way.y, way.x) * half * (1.0 - float(i) / SEGMENTS)
		if writes:
			points[i] = at + across
			points[2 * SEGMENTS - i] = at - across
		at += way * piece
	if writes:
		points[SEGMENTS] = at
	return at


func _draw() -> void:
	if _amount <= 0.0:
		return
	var filled: bool = grown(_amount) >= LEAST_FILLED
	var hot: Color = _colour.lerp(Palette.WHITE_HOT, clampf(_glow * 0.5, 0.0, 0.5))
	var wide: float = OUTLINE_WIDE * maxf(_size, 1.0)
	for n in TALONS:
		var point: Vector2 = talon_points(_shape, _tip, _amount, _size, n)
		for i in _shape.size():
			# On the art's pixels (2 a world unit), crisp.
			_shape[i] = (_shape[i] * 2.0).round() * 0.5
			_ring[i] = _shape[i]
		_ring[_shape.size()] = _shape[0]
		if not filled:
			draw_line(_shape[0].lerp(_shape[2 * SEGMENTS], 0.5), (point * 2.0).round() * 0.5, BONE_DARK, wide)
			continue
		draw_polyline(_ring, Palette.OUTLINE, wide)
		_fill(BONE if n == MIDDLE else BONE_DARK)
		draw_line(_shape[SEGMENTS - 1], (point * 2.0).round() * 0.5, hot, wide)


## Fills the talon in `_shape` with `colour`, a pair of triangles a segment (side to side, root to
## point), never as one polygon: snapped to the art's pixels a small or curled talon's outline may
## touch itself, which a polygon cannot be triangulated from.
func _fill(colour: Color) -> void:
	_tri_colour[0] = colour
	var last: int = 2 * SEGMENTS
	for i in SEGMENTS:
		_tri[0] = _shape[i]
		_tri[1] = _shape[i + 1]
		_tri[2] = _shape[last - i]
		draw_primitive(_tri, _tri_colour, _no_uvs)
		_tri[0] = _shape[last - i - 1]
		draw_primitive(_tri, _tri_colour, _no_uvs)


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the talons `made` (x how far the staff is one, y its size): the middle talon's point, as far
## past the tip as they have grown. No array is made: an empty one (`_none`) is only read.
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	return talon_points(_none, tip, made.x, made.y, MIDDLE)
