class_name StaffWhip
extends StaffForm
## The lash a whip's staff uncoils into (its `form` pose channel, `staff_form` "whip"): a node drawn
## over a staff's sprite, placed and leaned as the sprite is, that draws the lash as lines from the
## staff's tip (no shader: a lash is a curve, which lines draw crisply on both renderers).
##
## Its shape is one curve (`lash_points`), shared by what is drawn and where it strikes (`contact`):
## a lash LASH_LONG long at size 1 whose way bends more toward its end, by `curl` (radians at its
## end, growing with the square of how far along). As its `form` channel rises it comes out of the
## tip as a tight coil (to EMERGE_UNTIL), then uncoils (the curl falls to 0 and it grows to its whole
## length) with a ripple running down it, and lies straight along the aim as it cracks (1); as the
## channel falls after the crack it coils back into the staff, the same way back (docs/STYLE.md,
## "Smooth": no jump). Its body is leather (Wood), outlined, thicker near the handle; its last
## stretch, the cracker, is in the glow's colour (its spell's first infusion's, the player's with
## none), brighter as it glows.

## The lash at size 1, in world units past the staff's tip: with the tip (about 16 from the grip)
## and the arm, it reaches the whip card's 96 px.
const LASH_LONG: float = 76.0
## The segments it is drawn in (enough for a smooth coil at its tightest).
const SEGMENTS: int = 32
## How far the channel goes before the lash is all out of the tip, still coiled; and its length
## then, as a share of its whole.
const EMERGE_UNTIL: float = 0.35
const COILED_SHARE: float = 0.3
## How many turns its end is curled at its tightest, and which way (1 toward the screen's top of the
## way it points; set as it is shown).
const COIL_TURNS: float = 1.6
## The ripple that runs down it as it uncoils: its most bend (radians) and how many waves fit on it.
const RIPPLE: float = 0.5
const RIPPLE_WAVES: float = 1.5
## The share of its length that is thicker (the handle end) and the cracker's share at its end.
const THICK_SHARE: float = 0.3
const CRACKER_SHARE: float = 0.12
## Its widths, in world units (an art pixel is 0.5): the outline's and the leather's, the handle
## end's and the rest's.
const OUTLINE_THICK: float = 2.0
const OUTLINE_THIN: float = 1.5
const CORE_THICK: float = 1.0
const CORE_THIN: float = 0.5
## Its leather's shades (Wood, docs/STYLE.md) and its outline.
const LEATHER: Color = Color("7a4a35")
const LEATHER_LIGHT: Color = Color("b27a4a")

## What it was last shown with: drawn again when any changes.
var _tip: Vector2 = Vector2.RIGHT
var _amount: float = 0.0
var _size: float = 1.0
var _curl_way: float = -1.0
var _colour: Color = Color.WHITE
var _glow: float = 0.0
## The curve's points, from the tip to its end (reused: drawn every frame it changes).
var _points: PackedVector2Array = PackedVector2Array()
var _thick: PackedVector2Array = PackedVector2Array()
var _cracker: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	name = "Whip"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_points.resize(SEGMENTS + 1)
	visible = false


func show_on(sprite: Sprite2D, tip: Vector2, amount: float, size: float, _squash: float, colour: Color, glow: float, infusions: PackedColorArray) -> void:
	visible = amount > 0.0
	if amount <= 0.0:
		return
	position = sprite.position
	rotation = sprite.rotation
	# Its coil curls toward the top of the screen, whichever way the staff points.
	var up_here: Vector2 = DMath.rotated(Vector2.UP, -rotation)
	var way: float = -1.0 if tip.cross(up_here) < 0.0 else 1.0
	var shade: Color = infusions[0] if infusions.size() > 0 else colour
	shade.a = 1.0
	if tip == _tip and amount == _amount and size == _size and way == _curl_way and shade == _colour and glow == _glow:
		return
	_tip = tip
	_amount = amount
	_size = size
	_curl_way = way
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


func _draw() -> void:
	if _amount <= 0.0:
		return
	var count: int = SEGMENTS + 1
	lash_points(_points, _tip, _amount, _size, _curl_way)
	for i in count:
		# On the art's pixels (2 a world unit), crisp.
		_points[i] = (_points[i] * 2.0).round() * 0.5
	var thick_end: int = clampi(roundi(SEGMENTS * THICK_SHARE), 1, SEGMENTS)
	var cracker_from: int = clampi(roundi(SEGMENTS * (1.0 - CRACKER_SHARE)), 0, SEGMENTS - 1)
	_thick.resize(thick_end + 1)
	for i in thick_end + 1:
		_thick[i] = _points[i]
	_cracker.resize(count - cracker_from)
	for i in count - cracker_from:
		_cracker[i] = _points[cracker_from + i]
	var hot: Color = _colour.lerp(Palette.WHITE_HOT, clampf(_glow * 0.5, 0.0, 0.5))
	# Outline under, leather over, the cracker at its end.
	draw_polyline(_points, Palette.OUTLINE, OUTLINE_THIN * maxf(_size, 1.0))
	draw_polyline(_thick, Palette.OUTLINE, OUTLINE_THICK * maxf(_size, 1.0))
	draw_polyline(_points, LEATHER, CORE_THIN * maxf(_size, 1.0))
	draw_polyline(_thick, LEATHER_LIGHT, CORE_THICK * maxf(_size, 1.0))
	draw_polyline(_cracker, hot, CORE_THIN * maxf(_size, 1.0) + 0.5)


## The lash of a staff whose drawn tip is `tip` (from the grip), `amount` (0 to 1) of the way
## uncoiled, `size` times its size, its coil curling `way` (1 or -1) round the tip's way: written into
## `points` (SEGMENTS + 1 of them, from the tip to its end) when it is that long, and its end
## returned. The one curve both what is drawn and `contact` read.
static func lash_points(points: PackedVector2Array, tip: Vector2, amount: float, size: float, way: float = -1.0) -> Vector2:
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	var out: float = clampf(amount / EMERGE_UNTIL, 0.0, 1.0)
	var uncoil: float = clampf((amount - EMERGE_UNTIL) / (1.0 - EMERGE_UNTIL), 0.0, 1.0)
	var length: float = LASH_LONG * maxf(size, 1.0) * out * lerpf(COILED_SHARE, 1.0, uncoil)
	var left: float = 1.0 - uncoil
	var curl: float = way * COIL_TURNS * TAU * left * left
	var ripple: float = way * RIPPLE * 4.0 * uncoil * left
	var writes: bool = points.size() == SEGMENTS + 1
	# Walked along in its segments, each bent as its middle is: more toward its end.
	var at: Vector2 = tip
	var piece: float = length / SEGMENTS
	if writes:
		points[0] = at
	for i in SEGMENTS:
		var s: float = (float(i) + 0.5) / SEGMENTS
		var bend: float = curl * s * s + ripple * DMath.sin(TAU * (RIPPLE_WAVES * s - 2.0 * uncoil))
		at += DMath.rotated(dir, bend) * piece
		if writes:
			points[i + 1] = at
	return at


## The drawn point that strikes from the grip, for the drawn tip `tip` and the lash `made` (x how far
## the staff is one, y its size): the lash's end, as drawn when it is straight (`made.x` 0 or 1); part
## way it curls the default way, which a whip never lands on (its pose has no `land`). No array is
## made: an empty one is only read.
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	return lash_points(PackedVector2Array(), tip, made.x, made.y)
