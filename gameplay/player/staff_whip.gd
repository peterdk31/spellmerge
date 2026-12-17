class_name StaffWhip
extends StaffForm
## The whip a whip's staff turns into (its `form` pose channel, `staff_form` "whip"): the staff
## reshapes into its handle (`StaffMorph`, `outline`), and from its tip the lash uncoils, drawn by this
## node, placed and leaned as the staff's sprite is, as lines from the tip (no shader: a lash is a curve, which lines draw crisply on both renderers).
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
##
## Its length fits its strike: where its carrier tells the staff animation its lash ends (`reach`,
## `StaffForms.reach_to`: its reach short of a wall in the wind-up, the body it struck from the crack
## on) it uncoils to there, turning toward that point as it straightens, and lies on it at the crack,
## so a Reach card's longer lash is drawn longer and one that strikes a near body stops on it. That
## end is eased (EASE_RATE), never jumped to; with no `reach` it is LASH_LONG times its size.

## The lash at size 1, in world units past the staff's tip, with no `reach` to fit: with the tip
## (about 16 from the grip) and the arm, about the whip card's 96 px.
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
## Its strokes (`stroke_from`): the outline twice, the leather twice, the cracker.
const STROKES: int = 5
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
## How fast its end eases to a new `reach` (per second: the share of the way left it closes is
## 1 - e^(-EASE_RATE * seconds)), and how near counts as there.
const EASE_RATE: float = 60.0
const EASE_NEAR: float = 0.25
## Its shortest whole length (world units), where its end is at or behind the tip (a body touching
## the staff).
const SHORTEST: float = 4.0
## How far round from the tip's way (its cosine) its end may be and it still goes all the way there
## (60°; its animation turns its staff 10° off the aim at the crack): past that it reaches less, and
## behind the tip only SHORTEST.
const FACING_ALL: float = 0.5

## What it was last shown with: drawn again when any changes.
var _tip: Vector2 = Vector2.RIGHT
var _amount: float = 0.0
var _size: float = 1.0
var _curl_way: float = -1.0
var _colour: Color = Color.WHITE
var _glow: float = 0.0
## Where its end is drawn out to (`reach`, eased toward `_end_want`), in its parent's frame; INF for
## none (LASH_LONG long).
var _end: Vector2 = Vector2.INF
var _end_want: Vector2 = Vector2.INF
## Its end in its own frame as last drawn.
var _end_drawn: Vector2 = Vector2.INF
## How many times what is drawn has changed (each `queue_redraw`): a drawer of its own lays it again
## only when this moves (`changes`).
var _changes: int = 0
## The curve's points, from the tip to its end (reused: drawn every frame it changes).
var _points: PackedVector2Array = PackedVector2Array()
var _thick: PackedVector2Array = PackedVector2Array()
var _cracker: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	name = "Whip"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_points.resize(SEGMENTS + 1)
	visible = false
	set_process(false)


func show_on(sprite: Sprite2D, tip: Vector2, amount: float, size: float, _squash: float, colour: Color, glow: float, infusions: PackedColorArray) -> void:
	# Hidden since it was last shown (`StaffForms` hides a form by its `visible`): a new lash, whose
	# end starts where its own reach is, never eased from the last one's.
	if not visible:
		_forget_end()
	visible = amount > 0.0
	if amount <= 0.0:
		_forget_end()
		return
	position = sprite.position
	rotation = sprite.rotation
	_aim_end()
	# Its coil curls toward the top of the screen, whichever way the staff points.
	var up_here: Vector2 = DMath.rotated(Vector2.UP, -rotation)
	var way: float = -1.0 if tip.cross(up_here) < 0.0 else 1.0
	var shade: Color = infusions[0] if infusions.size() > 0 else colour
	shade.a = 1.0
	if _end_here() == _end_drawn and tip == _tip and amount == _amount and size == _size and way == _curl_way and shade == _colour and glow == _glow:
		return
	_tip = tip
	_amount = amount
	_size = size
	_curl_way = way
	_colour = shade
	_glow = glow
	_changes += 1
	queue_redraw()


func fade(amount: float) -> void:
	visible = amount > 0.0
	if amount <= 0.0:
		_forget_end()
	elif amount != _amount:
		_amount = amount
		_changes += 1
		queue_redraw()


## How far (0 to 1) it is drawn now, for tests.
func amount() -> float:
	return _amount


## Where its end is drawn out to now, in its parent's frame (INF for none: LASH_LONG long), for tests.
func end_point() -> Vector2:
	return _end


## Where its lash ends as it was last shown, in its own frame (`to_global` puts it in the world), for
## tests.
func drawn_end() -> Vector2:
	return lash_points(PackedVector2Array(), _tip, _amount, _size, _curl_way, _end_here())


## Sets where its end goes from its `reach`: there at once the first time it is shown, else eased there.
func _aim_end() -> void:
	# No reach while it is shown (its animation broken off: `StaffPoses.settle` lets go of its point
	# while the lash coils back): it keeps the end it had, never jumping to LASH_LONG.
	if not reach.is_finite():
		return
	_end_want = reach
	if not _end.is_finite():
		_end = reach
	elif _end != reach:
		set_process(true)


## Its end from nothing: the next `reach` it is shown with is where it is at once.
func _forget_end() -> void:
	_end = Vector2.INF
	_end_want = Vector2.INF
	set_process(false)


## Eases its end `delta` seconds on toward where it goes (EASE_RATE); false once it is there.
func ease_end(delta: float) -> bool:
	if not _end.is_finite() or not _end_want.is_finite():
		return false
	_end = _end.lerp(_end_want, 1.0 - DMath.exp(-EASE_RATE * delta))
	var there: bool = _end.distance_to(_end_want) <= EASE_NEAR
	if there:
		_end = _end_want
	_changes += 1
	queue_redraw()
	return not there


func _process(delta: float) -> void:
	if not ease_end(delta):
		set_process(false)


## Its end in its own frame (the grip's, the staff along its tip): `_end` as it is placed and leaned
## now; INF for none.
func _end_here() -> Vector2:
	return DMath.rotated(_end - position, -rotation) if _end.is_finite() else Vector2.INF


func _draw() -> void:
	if not lay():
		return
	var thick_end: int = stroke_to(1)
	var cracker_from: int = stroke_from(STROKES - 1)
	_thick.resize(thick_end + 1)
	for i in thick_end + 1:
		_thick[i] = _points[i]
	_cracker.resize(_points.size() - cracker_from)
	for i in _points.size() - cracker_from:
		_cracker[i] = _points[cracker_from + i]
	for stroke in STROKES:
		var from: int = stroke_from(stroke)
		draw_polyline(_points if from == 0 and stroke_to(stroke) == SEGMENTS else (_thick if from == 0 else _cracker), stroke_colour(stroke), stroke_width(stroke))


## Lays the lash as last shown: its points (`laid_points`, on the art's pixels, from the tip to its
## end) and its strokes (`stroke_*`); false when nothing is drawn. `_draw` draws it so, and a drawer
## of its own (Feel's stand-ins' batch) can too.
func lay() -> bool:
	if _amount <= 0.0:
		return false
	var count: int = SEGMENTS + 1
	_end_drawn = _end_here()
	lash_points(_points, _tip, _amount, _size, _curl_way, _end_drawn)
	for i in count:
		# On the art's pixels (2 a world unit), crisp.
		_points[i] = (_points[i] * 2.0).round() * 0.5
	return true


## How many times what is drawn has changed: the same number, the same lash.
func changes() -> int:
	return _changes


## The lash's points as last laid (`lay`), from the tip to its end, in its own frame.
func laid_points() -> PackedVector2Array:
	return _points


## Its strokes, in the order drawn: the outline under (the whole lash, then the handle end thicker),
## the leather over (the same two), the cracker at its end. Each is a polyline over the laid points
## from `stroke_from` to `stroke_to`, `stroke_width` wide in `stroke_colour`.
func stroke_from(stroke: int) -> int:
	return clampi(roundi(SEGMENTS * (1.0 - CRACKER_SHARE)), 0, SEGMENTS - 1) if stroke == STROKES - 1 else 0


func stroke_to(stroke: int) -> int:
	return clampi(roundi(SEGMENTS * THICK_SHARE), 1, SEGMENTS) if stroke == 1 or stroke == 3 else SEGMENTS


func stroke_width(stroke: int) -> float:
	var scale: float = maxf(_size, 1.0)
	match stroke:
		0:
			return OUTLINE_THIN * scale
		1:
			return OUTLINE_THICK * scale
		2:
			return CORE_THIN * scale
		3:
			return CORE_THICK * scale
	return CORE_THIN * scale + 0.5


func stroke_colour(stroke: int) -> Color:
	match stroke:
		0, 1:
			return Palette.OUTLINE
		2:
			return LEATHER
		3:
			return LEATHER_LIGHT
	return _colour.lerp(Palette.WHITE_HOT, clampf(_glow * 0.5, 0.0, 0.5))


## Its strokes' colours but the cracker's on `material` (the stand-ins' ghost batch's, which draws a
## lash from its laid points: gameplay/feel/stand_in_ghosts.gd), as `stroke_colour` gives them.
static func shape(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"whip_outline", Palette.OUTLINE)
	material.set_shader_parameter(&"whip_leather", LEATHER)
	material.set_shader_parameter(&"whip_leather_light", LEATHER_LIGHT)


## The lash of a staff whose drawn tip is `tip` (from the grip), `amount` (0 to 1) of the way
## uncoiled, `size` times its size, its coil curling `way` (1 or -1) round the tip's way, out to
## `end` (from the grip; INF for none: LASH_LONG times its size, along the tip): written into
## `points` (SEGMENTS + 1 of them, from the tip to its end) when it is that long, and its end
## returned. Toward `end` it is as long as from the tip to there, and turns from the tip's way to
## there as it uncoils, so it lies on it at 1. The one curve what is drawn reads, and `contact`
## (with no `end`: the lash as long as LASH_LONG, as a look with no point struck draws it).
static func lash_points(points: PackedVector2Array, tip: Vector2, amount: float, size: float, way: float = -1.0, end: Vector2 = Vector2.INF) -> Vector2:
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	var out: float = clampf(amount / EMERGE_UNTIL, 0.0, 1.0)
	var uncoil: float = clampf((amount - EMERGE_UNTIL) / (1.0 - EMERGE_UNTIL), 0.0, 1.0)
	var whole: float = LASH_LONG * maxf(size, 1.0)
	# Toward its end: as long as to there, turned there as it straightens (none for an end behind the
	# tip: a body touching the staff, which it barely leaves).
	var aim_turn: float = 0.0
	if end.is_finite():
		var off: Vector2 = end - tip
		# Wholly toward it within FACING_ALL of the tip's way, less as it is more to the side, none
		# behind: no step in its length or turn as the end goes round.
		var facing: float = clampf(off.normalized().dot(dir) / FACING_ALL, 0.0, 1.0) if not off.is_zero_approx() else 0.0
		whole = lerpf(SHORTEST, maxf(off.length(), SHORTEST), facing)
		aim_turn = angle_difference(DMath.angle(dir), DMath.angle(off)) * facing if facing > 0.0 else 0.0
	var length: float = whole * out * lerpf(COILED_SHARE, 1.0, uncoil)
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
		var bend: float = aim_turn * uncoil + curl * s * s + ripple * DMath.sin(TAU * (RIPPLE_WAVES * s - 2.0 * uncoil))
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


## The outline its staff reshapes into at size `size` (`StaffForms.outline`): its handle, from the
## grip to the tip, where the lash comes out. The lash leaves it (`lash_points`).
static func outline(_size: float, into: PackedVector4Array) -> void:
	StaffMorph.room(into)
	into[0] = StaffMorph.from_grip(StaffForms.HAFT_BUTT, StaffForms.HAFT_HALF + 0.5)
	into[1] = StaffMorph.from_grip(StaffForms.HAFT_BUTT + 1.0, StaffForms.HAFT_HALF)
	into[2] = StaffMorph.past_tip(0.0, StaffForms.HAFT_HALF)
	into[3] = StaffMorph.past_tip(1.0, CORE_THICK)
	StaffMorph.close(into, 4)


## Its handle (`StaffForms.haft`): the whole of it, to the tip.
static func haft(_size: float) -> Vector4:
	return Vector4(StaffForms.HAFT_BUTT, 0.5, StaffForms.HAFT_HALF, 0.0)
