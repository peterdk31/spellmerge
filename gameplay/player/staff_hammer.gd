class_name StaffHammer
extends StaffForm
## The hammer a slam's staff turns into (its `form` pose channel, `staff_form` "hammer"): the
## staff reshapes into it (`StaffMorph`: its haft from the grip, its head swelling into a block of
## stone, `outline`), and its head is drawn by this node's own shader (`StaffLook.HAMMER_SHADER`), a square `StaffLook.HAMMER_EXTENT` pixels
## each way round the grip at size 1, grown with the hammer so it is never cut off. Whoever draws a
## staff shows it each step through its `StaffForms` (`show_on`): the wizard's look (`StaffLook`), a
## soul's and the stand-in of a slam no staff holds (Feel's `stand_ins.gd`), so they are one hammer. Its shape
## (`bottom`, `down`, `contact`) is here too, handed to its shader, so where it lands and what is
## drawn are one.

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
	# Its smush keeps its lowest corner, the one that hit the ground, where it is.
	shown.set_shader_parameter(&"hammer_down", down(way))
	shown.set_shader_parameter(&"hammer_reach", tip.length())
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"hammer_glow", glow)
	# Every infusion on its spell shows, one in each of its bands (the owner, 2026-11-08: as a beam's
	# several infusions show).
	shown.set_shader_parameter(&"hammer_infusions", infusions)
	shown.set_shader_parameter(&"hammer_infusion_count", mini(infusions.size(), StaffLook.HAMMER_INFUSIONS_MOST))


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the hammer `hammer` (`StaffForms`' `made`) (x how far the staff is one, y its size): the tip, moved toward the
## hammer head's lowest corner as far as the staff has reshaped into it (`StaffMorph.shaped`).
static func contact(tip: Vector2, hammer: Vector2) -> Vector2:
	if hammer.x <= 0.0:
		return tip
	return tip + bottom(tip, hammer.y) * StaffMorph.shaped(hammer.x)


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


## From the drawn tip `tip` (from the grip) to the lowest corner on the screen of a whole hammer head
## of size `size` on it (its shape as its shader draws it, at rest).
static func bottom(tip: Vector2, size: float) -> Vector2:
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	var across: Vector2 = Vector2(-dir.y, dir.x)
	var thick: float = floorf(StaffLook.HAMMER_HALF_THICK * size + 0.5)
	var long: float = floorf(StaffLook.HAMMER_HALF_LONG * size + 0.5)
	var low: Vector2 = down(dir)
	return dir * (thick - StaffLook.HAMMER_BACK) + across * low.x * long + dir * low.y * thick


## Which corner of the head is lowest on the screen, for a staff pointing along `dir`: x the end of
## its length (1 along its `across`, -1 the other), y the face along the staff (1 the tip's, -1 the
## back, 0 for a staff lying flat across the screen, whose two faces are as low).
static func down(dir: Vector2) -> Vector2:
	var across: Vector2 = Vector2(-dir.y, dir.x)
	var along: float = 0.0 if absf(dir.y) < 0.05 else signf(dir.y)
	return Vector2(1.0 if across.y >= 0.0 else -1.0, along)
