class_name StaffKatana
extends StaffForm
## The katana the Katana card's staff turns into (its `form` pose channel, `staff_form` "katana"; the owner,
## 2026-12-18: "Swing needs a morph. It shoud be a katana"): the whole staff reshapes into it
## (`StaffMorph`: the shaft into a wrapped grip, a round guard swelling across it, the head drawn out
## into a long blade, `outline`), drawn by this node's own shader (`SHADER`), a square EXTENT pixels
## each way round the grip at size 1, grown with the blade so it is never cut off. A wrapped grip
## from behind the hand (its wrap in its infusions' colours, the player's with none, crossing over
## pale diamonds, an iron cap at its butt), a small round iron guard just past the hand, a brass
## collar, then a long single-edged blade on past the staff's tip, curving gently back toward its
## spine, its edge a bright line and its point cut from the edge up to the spine. Its shape
## (`GRIP_*`, `GUARD_*`, `BLADE_*`) is here, handed to its shader, so where it strikes (`contact`) and
## what is drawn are one.

const SHADER: Shader = preload("res://core/projectiles/staff_katana.gdshader")
## The square it is drawn in, each way round the grip at size 1: the staff's tip as stretched by a
## swing, the blade past it and its light.
const EXTENT: float = 48.0
## The grip at size 1, in world units: how far behind the hand its butt is, and its half width.
const GRIP_BUTT: float = -7.0
const GRIP_HALF_WIDE: float = 1.25
## The guard: its middle this far past the hand, half as thick along the blade, and its half width
## across (grown with the blade).
const GUARD_AT: float = 3.0
const GUARD_HALF_THICK: float = 1.0
const GUARD_HALF_WIDE: float = 2.5
## The blade: how far past the staff's tip its point is, its half width, how far its point curves
## back toward its spine (the sweep of its curve, across), and how long its cut point is; all grown
## with its size. Long and slender: it reads as a sword at a glance.
const BLADE_PAST: float = 10.0
const BLADE_HALF_WIDE: float = 1.25
const BLADE_CURVE: float = 2.0
const BLADE_POINT: float = 3.0
## A staff's tip from its grip, about (its art's, unstretched): where the outline reckons its curve.
const STAFF_TIP: float = 16.0
## The most infusions its wrap shows (its shader's `katana_infusions[2]`).
const INFUSIONS_MOST: int = 2

## The size its square was last drawn for: drawn again when it changes.
var _extent: float = 1.0


func _init() -> void:
	name = "Katana"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = SHADER
	shape(made)
	material = made
	visible = false


## Its shape's numbers on `material` (its own, or the stand-ins' ghost batch's, which draws it by the
## same include: gameplay/feel/stand_in_ghosts.gd).
static func shape(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"katana_grip_butt", GRIP_BUTT)
	material.set_shader_parameter(&"katana_grip_half_wide", GRIP_HALF_WIDE)
	material.set_shader_parameter(&"katana_guard_at", GUARD_AT)
	material.set_shader_parameter(&"katana_guard_half_thick", GUARD_HALF_THICK)
	material.set_shader_parameter(&"katana_guard_half_wide", GUARD_HALF_WIDE)
	material.set_shader_parameter(&"katana_blade_past", BLADE_PAST)
	material.set_shader_parameter(&"katana_blade_half_wide", BLADE_HALF_WIDE)
	material.set_shader_parameter(&"katana_blade_curve", BLADE_CURVE)
	material.set_shader_parameter(&"katana_blade_point", BLADE_POINT)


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
	shown.set_shader_parameter(&"katana", amount)
	shown.set_shader_parameter(&"katana_size", size)
	shown.set_shader_parameter(&"katana_dir", tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT)
	shown.set_shader_parameter(&"katana_reach", tip.length())
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"katana_glow", glow)
	shown.set_shader_parameter(&"katana_infusions", infusions)
	shown.set_shader_parameter(&"katana_infusion_count", mini(infusions.size(), INFUSIONS_MOST))


func fade(amount: float) -> void:
	visible = amount > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"katana", amount)


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the katana `made` (x how far the staff is one, y its size): the blade's point, past the tip
## and curved back toward its spine, as far as the staff has reshaped into it (`StaffMorph.shaped`).
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	# Its spine's side: against the shader's `across` (the edge is on its side).
	var spine := Vector2(dir.y, -dir.x)
	var shaped: float = StaffMorph.shaped(made.x)
	return tip + (dir * BLADE_PAST + spine * (BLADE_CURVE + BLADE_HALF_WIDE)) * made.y * shaped


## The outline its staff reshapes into at size `size` (`StaffForms.outline`): the grip from its butt,
## the guard across it, then the blade from the collar to its point, bending back toward its spine.
static func outline(size: float, into: PackedVector4Array) -> void:
	StaffMorph.room(into)
	var guard_from: float = GUARD_AT - GUARD_HALF_THICK
	var guard_to: float = GUARD_AT + GUARD_HALF_THICK
	var blade: float = BLADE_HALF_WIDE * size
	var curve: float = BLADE_CURVE * size
	into[0] = StaffMorph.from_grip(GRIP_BUTT, GRIP_HALF_WIDE)
	into[1] = StaffMorph.from_grip(guard_from, GRIP_HALF_WIDE)
	into[2] = StaffMorph.from_grip(guard_from, GUARD_HALF_WIDE * size)
	into[3] = StaffMorph.from_grip(guard_to, GUARD_HALF_WIDE * size)
	into[4] = StaffMorph.from_grip(guard_to, blade)
	# Where its curve has taken it back (`-across`) at the tip and at its cut point's start: the
	# curve's share as the blade's length goes, for a staff about STAFF_TIP long.
	into[5] = StaffMorph.past_tip(0.0, blade, -curve * _curve_at(0.0, size))
	into[6] = StaffMorph.past_tip((BLADE_PAST - BLADE_POINT) * size, blade, -curve * _curve_at((BLADE_PAST - BLADE_POINT) * size, size))
	into[7] = StaffMorph.past_tip(BLADE_PAST * size, 0.0, -curve - blade)


## How far (0 to 1) along its curve the blade is `past` world units past the tip (its shader's
## t * t, t the share of the blade from its collar to its point), for a staff STAFF_TIP long: an
## outline to reshape into, so near enough for a staff a swing stretches a little.
static func _curve_at(past: float, size: float) -> float:
	var from: float = GUARD_AT + GUARD_HALF_THICK
	var to: float = STAFF_TIP + BLADE_PAST * size
	var t: float = clampf((STAFF_TIP + past - from) / maxf(to - from, 0.001), 0.0, 1.0)
	return t * t


## Its haft (`StaffForms.haft`): none, its grip is its own (drawn by its shader, wrapped).
static func haft(_size: float) -> Vector4:
	return Vector4.ZERO
