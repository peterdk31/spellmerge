class_name StaffChakram
extends StaffForm
## The ring blade a chakram's staff turns into (its `form` pose channel, `staff_form` "chakram"): the
## staff reshapes into it (`StaffMorph`: a haft from the grip, a collar, its head swelling into the
## ring, `outline`), and its ring and collar are drawn by this node's own shader (`SHADER`), a square
## round the grip, grown so its ring is never cut off. A spinning steel ring with hooked teeth, its
## inner edge wrapped in its infusions' colours (the player's with none); while its carrier throws it
## (`reach`, the point its animation strikes) the ring is out there, the haft left headless, and back
## on the tip when caught. Its shape (`RING_*`, `TOOTH_LONG`, `COLLAR*`) is here, handed to its shader,
## so where it strikes (`contact`) and what is drawn are one.

const SHADER: Shader = preload("res://core/projectiles/staff_chakram.gdshader")
## The least square it is drawn in, each way round the grip at size 1 (the staff's tip, the ring on
## it and its light); more when the ring is further out, in steps of EXTENT_STEP so it is redrawn only
## now and then.
const EXTENT: float = 32.0
const EXTENT_STEP: float = 16.0
## The ring at size 1, in world units: its radius to its rim, its hole's radius, and how far its
## teeth stand past the rim. As wide as its strike (its card's `radius`, 7), so what is seen to cut
## is what cuts.
const RING_RADIUS: float = 6.0
const RING_INNER: float = 3.5
const TOOTH_LONG: float = 2.0
## The collar where the haft meets the ring's rim, at size 1: its length and half-width (its shader's).
const COLLAR: float = 2.0
const COLLAR_HALF_WIDE: float = 1.5
## The most infusions its wraps show (its shader's `chakram_infusions[2]`).
const INFUSIONS_MOST: int = 2

## The size its square was last drawn for (world units each way): drawn again when it grows.
var _extent: float = EXTENT


func _init() -> void:
	name = "Chakram"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = SHADER
	shape(made)
	material = made
	visible = false


## Its shape's numbers on `material` (its own, or the stand-ins' ghost batch's, which draws it by the
## same include: gameplay/feel/stand_in_ghosts.gd).
static func shape(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"ring_radius", RING_RADIUS)
	material.set_shader_parameter(&"ring_inner", RING_INNER)
	material.set_shader_parameter(&"tooth_long", TOOTH_LONG)


## The square its shader draws in, round the grip.
func _draw() -> void:
	draw_rect(Rect2(-Vector2.ONE * _extent, Vector2.ONE * _extent * 2.0), Color.WHITE)


## How far its square reaches each way round the grip now.
func extent() -> float:
	return _extent


func show_on(sprite: Sprite2D, tip: Vector2, amount: float, size: float, _squash: float, colour: Color, glow: float, infusions: PackedColorArray) -> void:
	visible = amount > 0.0
	if amount <= 0.0:
		return
	position = sprite.position
	rotation = sprite.rotation
	var ring: Vector2 = ring_at(tip, Vector2(amount, size), (reach - position).rotated(-rotation) if reach.is_finite() else Vector2.INF)
	var needed: float = square(ring, size)
	if needed > _extent or (needed < _extent and needed >= EXTENT and _extent - needed >= EXTENT_STEP * 2.0):
		_extent = maxf(needed, EXTENT)
		queue_redraw()
	var shown := material as ShaderMaterial
	shown.set_shader_parameter(&"chakram", amount)
	shown.set_shader_parameter(&"chakram_size", size)
	shown.set_shader_parameter(&"chakram_dir", tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT)
	shown.set_shader_parameter(&"chakram_reach", tip.length())
	shown.set_shader_parameter(&"chakram_ring", ring)
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"chakram_glow", glow)
	shown.set_shader_parameter(&"chakram_infusions", infusions)
	shown.set_shader_parameter(&"chakram_infusion_count", mini(infusions.size(), INFUSIONS_MOST))


func fade(amount: float) -> void:
	visible = amount > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"chakram", amount)


## How far each way round the grip a square must reach to hold the ring at `ring` (from the grip) of
## size `size`, its teeth and its light: in steps of EXTENT_STEP, never less than EXTENT.
static func square(ring: Vector2, size: float) -> float:
	var needed: float = ceilf((ring.length() + (RING_RADIUS + TOOTH_LONG + 8.0) * size) / EXTENT_STEP) * EXTENT_STEP
	return maxf(needed, EXTENT)


## Where the ring's middle is from the grip, for the drawn tip `tip` (from the grip, as stretched),
## the chakram `made` (x how far the staff is one, y its size) and the ring out at `out` (from the grip,
## in the same frame; INF while it is on the staff): on the tip, or out where it was thrown.
static func ring_at(tip: Vector2, _made: Vector2, out: Vector2) -> Vector2:
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	if not out.is_finite():
		return dir * tip.length()
	return out


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the chakram `made` (x how far the staff is one, y its size): the ring's rim past the tip, as far
## as the staff has reshaped into it (`StaffMorph.shaped`; out on its throw it strikes where its
## carrier says).
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	return tip + dir * RING_RADIUS * made.y * StaffMorph.shaped(made.x)


## The outline its staff reshapes into at size `size` (`StaffForms.outline`): the haft from the grip,
## the collar, the ring (its teeth's reach) round the tip. Thrown, the ring leaves it, as a whole
## chakram.
static func outline(size: float, into: PackedVector4Array) -> void:
	StaffMorph.room(into)
	var rim: float = (RING_RADIUS + TOOTH_LONG) * size
	var low: float = -rim * 0.7
	var round_at_low: float = sqrt(maxf(rim * rim - low * low, 0.0))
	into[0] = StaffMorph.from_grip(StaffForms.HAFT_BUTT, StaffForms.HAFT_HALF)
	into[1] = StaffMorph.past_tip(-rim - COLLAR * size, StaffForms.HAFT_HALF)
	into[2] = StaffMorph.past_tip(-rim - COLLAR * size, COLLAR_HALF_WIDE * size)
	into[3] = StaffMorph.past_tip(-rim, COLLAR_HALF_WIDE * size)
	into[4] = StaffMorph.past_tip(low, round_at_low)
	into[5] = StaffMorph.past_tip(0.0, rim)
	into[6] = StaffMorph.past_tip(-low, round_at_low)
	into[7] = StaffMorph.past_tip(rim, 0.0)


## Its haft at size `size` (`StaffForms.haft`): from the butt to its collar.
static func haft(size: float) -> Vector4:
	return Vector4(StaffForms.HAFT_BUTT, -(RING_RADIUS + TOOTH_LONG + COLLAR) * size, StaffForms.HAFT_HALF, 0.0)
