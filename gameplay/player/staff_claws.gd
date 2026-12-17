class_name StaffClaws
extends StaffForm
## The talons a claws staff splits into (its `form` pose channel, `staff_form` "claws"): a node drawn
## over a staff's sprite by its own shader (`SHADER`, its drawing in `staff_claws.gdshaderinc`, which
## Feel's stand-ins' batch draws too), a square EXTENT pixels each way round the grip at size 1. A
## whole weapon in the staff's place: a bone arm from about the grip to the tip, its knuckle bound in
## the glow's colour, and three curved bone talons grow out of the staff's tip and splay open, each bending back toward the middle
## by its point, outlined, the middle one lighter, their points in the glow's colour (its spell's
## first infusion's, the player's with none). As its `form` channel rises they grow out (whole at
## 1/GROW_RATE of the way) and splay; as it falls after the rakes they close and draw back in, the same
## way back (docs/STYLE.md, "Smooth": no jump). Its shape (TALON_LONG, SPLAY, CURL, ROOT_HALF) is here,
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
## How fast they form with the channel: whole at 0.8 of the way.
const GROW_RATE: float = 1.25
## The arm the staff becomes, the talons' haft (world units at size 1): how far back from the tip it
## reaches (about the staff's whole length, so the claws are a whole weapon standing in for the staff,
## not talons stuck on its head: the owner, 2026-12-17, every form morphs the whole staff), its
## half-width, and the knuckle's length at its front, bound in its colour, where the talons root.
const ARM_BACK: float = 15.0
const ARM_HALF_WIDE: float = 1.75
const KNUCKLE_LONG: float = 2.5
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
	material.set_shader_parameter(&"claws_grow_rate", GROW_RATE)
	material.set_shader_parameter(&"claws_arm_back", ARM_BACK)
	material.set_shader_parameter(&"claws_arm_half_wide", ARM_HALF_WIDE)
	material.set_shader_parameter(&"claws_knuckle_long", KNUCKLE_LONG)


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


## How far grown its talons are, `amount` of the way formed: 0 to 1.
static func grown(amount: float) -> float:
	return clampf(amount * GROW_RATE, 0.0, 1.0)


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
