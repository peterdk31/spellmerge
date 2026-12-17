class_name StaffClaws
extends StaffForm
## The claws a claws staff turns into (its `form` pose channel, `staff_form` "claws"): the staff
## reshapes into them (`StaffMorph`: a haft from the grip, its head fanning out into three talons,
## `outline`), and the talons are drawn by this node's own shader (`SHADER`, its drawing in `staff_claws.gdshaderinc`, which
## Feel's stand-ins' batch draws too), a square EXTENT pixels each way round the grip at size 1. Three
## curved bone talons grow out of the staff's tip and splay open, each bending back toward the middle
## by its point, outlined, the middle one lighter, their points in the glow's colour (its spell's
## first infusion's, the player's with none). As its `form` channel rises the staff's head fans out
## into them (whole once reshaped, `StaffMorph.shaped`) and they take over; as it falls after the rakes
## they hand back and close, the same way back (docs/STYLE.md, "Smooth": no jump). Its shape (TALON_LONG, SPLAY, CURL, ROOT_HALF) is here,
## handed to its shader (`shape`), so where it strikes (`contact`, `talon_points`) and what is drawn
## are one.

const SHADER: Shader = preload("res://core/projectiles/staff_claws.gdshader")
## The square it is drawn in, each way round the grip at size 1: the staff's tip as stretched by a
## rake, its talons and their light.
const EXTENT: float = 40.0
## How many talons, and their length at size 1 in world units past the staff's tip.
const TALONS: int = 3
const TALON_LONG: float = 14.0
## The angle between two talons when open (radians), and how much each bends back toward the
## middle by its point (radians).
const SPLAY: float = 0.5
const CURL: float = 0.6
## Their half-width at the root (world units), narrowing to a point.
const ROOT_HALF: float = 2.2
## The middle talon, the straight one.
const MIDDLE: int = 1
## The most infusions it shows (its shader's `claws_infusions[2]`).
const INFUSIONS_MOST: int = 2
## The points `talon_points` walks a talon's middle line in.
const SEGMENTS: int = 5

## An empty array `contact` hands `talon_points`, which only reads it: none is made a call.
static var _none: PackedVector2Array = PackedVector2Array()

## The size its square was last drawn for: drawn again when it changes.
var _extent: float = 1.0


func _init() -> void:
	name = "Claws"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = SHADER
	shape(made)
	material = made
	visible = false


## Hands `material` (its own, or Feel's stand-ins' batch's) its talons' shape.
static func shape(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"claws_talon_long", TALON_LONG)
	material.set_shader_parameter(&"claws_splay", SPLAY)
	material.set_shader_parameter(&"claws_curl", CURL)
	material.set_shader_parameter(&"claws_root_half", ROOT_HALF)


## The square its shader draws in, round the grip: EXTENT each way times its size.
func _draw() -> void:
	var extent: float = EXTENT * _extent
	draw_rect(Rect2(-Vector2.ONE * extent, Vector2.ONE * extent * 2.0), Color.WHITE)


## The size its square is drawn for (1 until it is shown bigger).
func extent() -> float:
	return _extent


func show_on(sprite: Sprite2D, tip: Vector2, amount: float, size: float, _squash: float, colour: Color, glow: float, infusions: PackedColorArray) -> void:
	visible = amount > 0.0
	if amount <= 0.0:
		return
	if size != _extent:
		_extent = size
		queue_redraw()
	position = sprite.position
	rotation = sprite.rotation
	var shown := material as ShaderMaterial
	shown.set_shader_parameter(&"claws", amount)
	shown.set_shader_parameter(&"claws_size", size)
	shown.set_shader_parameter(&"claws_dir", tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT)
	shown.set_shader_parameter(&"claws_reach", tip.length())
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"claws_glow", glow)
	shown.set_shader_parameter(&"claws_infusions", infusions)
	shown.set_shader_parameter(&"claws_infusion_count", mini(infusions.size(), INFUSIONS_MOST))


func fade(amount: float) -> void:
	visible = amount > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"claws", amount)


## How far grown its talons are, `amount` of the way formed: 0 to 1, as far as the staff has
## reshaped into them (`StaffMorph.shaped`).
static func grown(amount: float) -> float:
	return StaffMorph.shaped(amount)


## Talon `n` (0 to TALONS - 1, MIDDLE straight) of a staff whose drawn tip is `tip` (from the grip),
## `amount` of the way formed, `size` times its size: its middle line's points written into `points`
## (SEGMENTS + 1 of them, from the tip out) when it is that long, and its point returned. The line
## turns from its splay back toward the middle as it goes (its shader sums the same turn).
static func talon_points(points: PackedVector2Array, tip: Vector2, amount: float, size: float, n: int) -> Vector2:
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	var g: float = grown(amount)
	var off: float = float(n - MIDDLE)
	var long: float = TALON_LONG * maxf(size, 1.0) * g
	var writes: bool = points.size() == SEGMENTS + 1
	var at: Vector2 = tip
	if writes:
		points[0] = at
	var piece: float = long / SEGMENTS
	for i in SEGMENTS:
		var s: float = (float(i) + 0.5) / SEGMENTS
		at += DMath.rotated(dir, off * (SPLAY * g - CURL * g * s * s)) * piece
		if writes:
			points[i + 1] = at
	return at


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the talons `made` (x how far the staff is one, y its size): the middle talon's point, as far
## past the tip as they have grown. No array is made: an empty one (`_none`) is only read.
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	return talon_points(_none, tip, made.x, made.y, MIDDLE)


## The outline its staff reshapes into at size `size` (`StaffForms.outline`): the haft from the grip,
## then the talons' fan from the tip, as wide as their splay holds them apart, to their points.
static func outline(size: float, into: PackedVector4Array) -> void:
	StaffMorph.room(into)
	var big: float = maxf(size, 1.0)
	var long: float = TALON_LONG * big
	into[0] = StaffMorph.from_grip(StaffForms.HAFT_BUTT, StaffForms.HAFT_HALF)
	into[1] = StaffMorph.past_tip(-0.5, StaffForms.HAFT_HALF)
	into[2] = StaffMorph.past_tip(0.0, ROOT_HALF * big)
	for i in 4:
		var s: float = float(i + 1) / 4.0
		# The outer talons' middle lines this far out (their bend back taken off), and their width there.
		var spread: float = absf(sin(SPLAY - CURL * s * s / 3.0)) * long * s + ROOT_HALF * big * (1.0 - s)
		into[3 + i] = StaffMorph.past_tip(long * s * cos(SPLAY), maxf(spread, ROOT_HALF * big * 0.5))
	into[7] = StaffMorph.past_tip(long + 0.5, 0.0)


## Its haft at size `size` (`StaffForms.haft`): from the butt to its tip.
static func haft(_size: float) -> Vector4:
	return Vector4(StaffForms.HAFT_BUTT, 0.0, StaffForms.HAFT_HALF, 0.0)
