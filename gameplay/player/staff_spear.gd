class_name StaffSpear
extends StaffForm
## The spear a javelin's staff turns into (its `form` pose channel, `staff_form` "spear"): the staff
## reshapes into it (`StaffMorph`: a long haft from the grip, its head thinning into a leaf, `outline`),
## and its blade is drawn by this node's own shader (`SHADER`), a square EXTENT pixels each way round
## the grip at size 1, grown with the spear so it is never cut off. A leaf-shaped blade stands on
## the staff's tip on a collar bound in its infusions' colours (the player's with none). Its shape
## (`BLADE_*`) is here, handed to its shader, so where it strikes (`contact`) and what is drawn are
## one.

const SHADER: Shader = preload("res://core/projectiles/staff_spear.gdshader")
## The square it is drawn in, each way round the grip at size 1: the staff's tip as stretched by a
## lunge, the blade and its light.
const EXTENT: float = 48.0
## The blade at size 1, in world units: its length past the tip, its widest half-width and where
## along it that is (a share of its length), and the collar's length back from the tip and
## half-width. A long, narrow leaf: it reads as a spear's head at a glance, and its point is a
## clear point to strike with.
const BLADE_LONG: float = 12.0
const BLADE_HALF_WIDE: float = 3.0
const BLADE_WIDEST: float = 0.3
const COLLAR_LONG: float = 2.5
const COLLAR_HALF_WIDE: float = 1.5
## The most infusions its collar shows (its shader's `spear_infusions[2]`).
const INFUSIONS_MOST: int = 2

## The size its square was last drawn for, and how much further its haft reached (`StaffForms.far`:
## a grown weapon drawn longer): drawn again when either changes.
var _extent: float = 1.0
var _far: float = 0.0


func _init() -> void:
	name = "Spear"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = SHADER
	shape(made)
	material = made
	visible = false


## Its shape's numbers on `material` (its own, or the stand-ins' ghost batch's, which draws it by the
## same include: gameplay/feel/stand_in_ghosts.gd).
static func shape(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"blade_long", BLADE_LONG)
	material.set_shader_parameter(&"blade_half_wide", BLADE_HALF_WIDE)
	material.set_shader_parameter(&"blade_widest", BLADE_WIDEST)
	material.set_shader_parameter(&"spear_collar_long", COLLAR_LONG)
	material.set_shader_parameter(&"spear_collar_half_wide", COLLAR_HALF_WIDE)


## The square its shader draws in, round the grip: EXTENT each way times its size, and as much
## further as its haft is drawn longer (`StaffForms.far`).
func _draw() -> void:
	var extent: float = EXTENT * _extent + _far
	draw_rect(Rect2(-Vector2.ONE * extent, Vector2.ONE * extent * 2.0), Color.WHITE)


## The size its square is drawn for (1 until it is shown bigger).
func extent() -> float:
	return _extent


func show_on(sprite: Sprite2D, tip: Vector2, amount: float, size: float, _squash: float, colour: Color, glow: float, infusions: PackedColorArray) -> void:
	visible = amount > 0.0
	if amount <= 0.0:
		return
	var far: float = StaffForms.far(tip.length())
	if size != _extent or far != _far:
		_extent = size
		_far = far
		queue_redraw()
	position = sprite.position
	rotation = sprite.rotation
	var shown := material as ShaderMaterial
	shown.set_shader_parameter(&"spear", amount)
	shown.set_shader_parameter(&"spear_size", size)
	shown.set_shader_parameter(&"spear_dir", tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT)
	shown.set_shader_parameter(&"spear_reach", tip.length())
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"spear_glow", glow)
	shown.set_shader_parameter(&"spear_infusions", infusions)
	shown.set_shader_parameter(&"spear_infusion_count", mini(infusions.size(), INFUSIONS_MOST))


func fade(amount: float) -> void:
	visible = amount > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"spear", amount)


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the spear `made` (x how far the staff is one, y its size): the blade's point, as far past the
## tip as the staff has reshaped into it (`StaffMorph.shaped`).
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	return tip + dir * BLADE_LONG * made.y * StaffMorph.shaped(made.x)


## The outline its staff reshapes into at size `size` (`StaffForms.outline`): the haft from the grip,
## the collar, the leaf from the tip to its point.
static func outline(size: float, into: PackedVector4Array) -> void:
	StaffMorph.room(into)
	into[0] = StaffMorph.from_grip(StaffForms.HAFT_BUTT, StaffForms.HAFT_HALF * size)
	into[1] = StaffMorph.past_tip(-COLLAR_LONG * size, StaffForms.HAFT_HALF * size)
	into[2] = StaffMorph.past_tip(-COLLAR_LONG * size, COLLAR_HALF_WIDE * size)
	into[3] = StaffMorph.past_tip(0.0, BLADE_HALF_WIDE * 0.55 * size)
	into[4] = StaffMorph.past_tip(BLADE_LONG * BLADE_WIDEST * size, BLADE_HALF_WIDE * size)
	into[5] = StaffMorph.past_tip(BLADE_LONG * size, 0.0)
	StaffMorph.close(into, 6)


## Its haft at size `size` (`StaffForms.haft`): from the butt to its collar, as many times as thick as
## its blade is big (the owner, 2026-12-18: the spear grows "like the rest of the weapons"), its
## outline a pixel as ever.
static func haft(size: float) -> Vector4:
	return Vector4(StaffForms.HAFT_BUTT, -COLLAR_LONG * size, StaffForms.HAFT_HALF * size, 0.0)
