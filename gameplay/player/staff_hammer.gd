class_name StaffHammer
extends StaffForm
## The hammer a slam's staff turns into (its `form` pose channel, `staff_form` "hammer"): the
## staff reshapes into it (`StaffMorph`: its haft from the grip, its head swelling into a block of
## stone, `outline`), and its head is drawn by this node's own shader (`StaffLook.HAMMER_SHADER`), a square `StaffLook.HAMMER_EXTENT` pixels
## each way round the grip at size 1, grown with the hammer so it is never cut off. Whoever draws a
## staff shows it each step through its `StaffForms` (`show_on`): the wizard's look (`StaffLook`), a
## soul's and the stand-in of a slam no staff holds (Feel's `stand_ins.gd`), so they are one hammer. Its shape
## (`face`, `KEPT`, `contact`) is here too, handed to its shader, so where it lands and what is
## drawn are one.

## What its head's smush keeps where it is, as its shader's `hammer_down` reads it: x along its length
## (0 its middle), y along the staff (1 its striking face): the middle of its striking face, which
## came down on the point it struck (`face`).
const KEPT: Vector2 = Vector2(0.0, 1.0)

## The size its square was last drawn for, and how much further its haft reached (`StaffForms.far`:
## a grown weapon drawn longer): drawn again when either changes.
var _extent: float = 1.0
var _far: float = 0.0


func _init() -> void:
	name = "Hammer"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = StaffLook.HAMMER_SHADER
	shape(made)
	material = made
	visible = false


## Its shape's numbers on `material` (its own, or the stand-ins' ghost batch's, which draws it by the
## same include: gameplay/feel/stand_in_ghosts.gd).
static func shape(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"hammer_half_thick", StaffLook.HAMMER_HALF_THICK)
	material.set_shader_parameter(&"hammer_half_long", StaffLook.HAMMER_HALF_LONG)
	material.set_shader_parameter(&"hammer_back", StaffLook.HAMMER_BACK)


## The square its shader draws in, round the grip: HAMMER_EXTENT each way times its size, and as
## much further as its haft is drawn longer (`StaffForms.far`).
func _draw() -> void:
	var extent: float = StaffLook.HAMMER_EXTENT * _extent + _far
	draw_rect(Rect2(-Vector2.ONE * extent, Vector2.ONE * extent * 2.0), Color.WHITE)


## Shows it `amount` of the way formed where it was last shown.
func fade(amount: float) -> void:
	visible = amount > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"hammer", amount)


## The size its square is drawn for (1 until it is shown bigger).
func extent() -> float:
	return _extent


## Shows the hammer on the staff drawn by `sprite` (placed and leaned as it is, never scaled with
## it: its head smushes by its own rule), whose drawn tip is `tip` from the grip: `amount` (0 to 1)
## a hammer, hidden at 0; `size` times its size; its head smushed by `squash`; glowing `glow` in
## `colour`; one of `infusions` in each of its bands.
func show_on(sprite: Sprite2D, tip: Vector2, amount: float, size: float, squash: float, colour: Color, glow: float, infusions: PackedColorArray) -> void:
	visible = amount > 0.0
	if amount <= 0.0:
		return
	# Its square as big as it is, so a hammer of many bigger cards is never cut off.
	var far: float = StaffForms.far(tip.length())
	if size != _extent or far != _far:
		_extent = size
		_far = far
		queue_redraw()
	position = sprite.position
	rotation = sprite.rotation
	var shown := material as ShaderMaterial
	shown.set_shader_parameter(&"hammer", amount)
	shown.set_shader_parameter(&"hammer_size", size)
	shown.set_shader_parameter(&"hammer_squash", squash)
	var way: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	shown.set_shader_parameter(&"hammer_dir", way)
	# Its smush keeps the middle of its striking face, what struck, where it is.
	shown.set_shader_parameter(&"hammer_down", KEPT)
	shown.set_shader_parameter(&"hammer_reach", tip.length())
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"hammer_glow", glow)
	# Every infusion on its spell shows, one in each of its bands (the owner, 2026-11-08: as a beam's
	# several infusions show).
	shown.set_shader_parameter(&"hammer_infusions", infusions)
	shown.set_shader_parameter(&"hammer_infusion_count", mini(infusions.size(), StaffLook.HAMMER_INFUSIONS_MOST))


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the hammer `hammer` (`StaffForms`' `made`) (x how far the staff is one, y its size): the tip, moved toward the
## middle of the head's striking face (`face`) as far as the staff has reshaped into it (`StaffMorph.shaped`).
static func contact(tip: Vector2, hammer: Vector2) -> Vector2:
	if hammer.x <= 0.0:
		return tip
	return tip + face(tip, hammer.y) * StaffMorph.shaped(hammer.x)


## The outline its staff reshapes into at size `size` (`StaffForms.outline`): the haft from the grip,
## then the head across it, HAMMER_HALF_LONG each way, from its back face to its striking face.
static func outline(size: float, into: PackedVector4Array) -> void:
	StaffMorph.room(into)
	var back: float = -StaffLook.HAMMER_BACK
	var long: float = StaffLook.HAMMER_HALF_LONG * size
	into[0] = StaffMorph.from_grip(StaffForms.HAFT_BUTT, StaffForms.HAFT_HALF * size)
	into[1] = StaffMorph.past_tip(back - 0.5, StaffForms.HAFT_HALF * size)
	into[2] = StaffMorph.past_tip(back, long)
	into[3] = StaffMorph.past_tip(back + StaffLook.HAMMER_HALF_THICK * 2.0 * size, long)
	StaffMorph.close(into, 4)


## Its haft at size `size` (`StaffForms.haft`): from the butt to its head's back face, as many times
## as thick as its head is big (the owner, 2026-12-18: its handle grows to match its head), its
## outline and bands a pixel as ever.
static func haft(size: float) -> Vector4:
	return Vector4(StaffForms.HAFT_BUTT, -StaffLook.HAMMER_BACK, StaffForms.HAFT_HALF * size, 0.0)


## From the drawn tip `tip` (from the grip) to the middle of the striking face (its face away from
## the grip) of a whole hammer head of size `size` on it (its shape as its shader draws it, at rest):
## what comes down on the point a slam strikes, its head squarely in the middle of its ring, at any
## size (the owner, 2026-12-18: "Face centred on the ring", in place of 2026-11-08's lowest corner).
static func face(tip: Vector2, size: float) -> Vector2:
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	var thick: float = floorf(StaffLook.HAMMER_HALF_THICK * size + 0.5)
	return dir * (thick * 2.0 - StaffLook.HAMMER_BACK)
