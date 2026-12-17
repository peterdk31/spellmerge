class_name StaffChakram
extends StaffForm
## The ring blade a chakram's staff head turns into (its `form` pose channel, `staff_form` "chakram"):
## a node drawn over a staff's sprite by its own shader (`SHADER`), a square round the grip, grown so
## its ring is never cut off. The staff's head becomes a spinning steel ring with hooked teeth, its
## inner edge wrapped in its infusions' colours (the player's with none): it grows round the head,
## which the staff's sprite stops drawing (`cut_share`, the head cut off where a collar closes it);
## while its carrier throws it (`reach`, the point its animation strikes) the ring is out there, and
## back on the tip when caught. Its shape (`RING_*`, `TOOTH_LONG`, `HEAD_CUT`) is here, handed to its
## shader, so where it strikes (`contact`) and what is drawn are one.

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
## How much of the staff, back from its tip, is its head (world units): what the staff's sprite stops
## drawing once it is a ring (the ring's middle sits on the tip, its rim on the cut).
const HEAD_CUT: float = 7.0
## How fast it forms with its channel: whole at 0.8 of the way (the shader's `grow`).
const GROW_RATE: float = 1.25
## The most infusions its wraps show (its shader's `chakram_infusions[2]`).
const INFUSIONS_MOST: int = 2

## The size its square was last drawn for (world units each way): drawn again when it grows.
var _extent: float = EXTENT
## The share of the tip past which the staff's sprite is not drawn now (`cut_share`), and the tip's
## length it was last shown on.
var _cut: float = INF
var _tip_long: float = 0.0


func _init() -> void:
	name = "Chakram"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter(&"ring_radius", RING_RADIUS)
	made.set_shader_parameter(&"ring_inner", RING_INNER)
	made.set_shader_parameter(&"tooth_long", TOOTH_LONG)
	material = made
	visible = false


## The square its shader draws in, round the grip.
func _draw() -> void:
	draw_rect(Rect2(-Vector2.ONE * _extent, Vector2.ONE * _extent * 2.0), Color.WHITE)


## How far its square reaches each way round the grip now.
func extent() -> float:
	return _extent


func show_on(sprite: Sprite2D, tip: Vector2, amount: float, size: float, _squash: float, colour: Color, glow: float, infusions: PackedColorArray) -> void:
	visible = amount > 0.0
	if amount <= 0.0:
		_cut = INF
		return
	position = sprite.position
	rotation = sprite.rotation
	var made := Vector2(amount, size)
	var ring: Vector2 = ring_at(tip, made, (reach - position).rotated(-rotation) if reach.is_finite() else Vector2.INF)
	var needed: float = square(ring, size)
	if needed > _extent or (needed < _extent and needed >= EXTENT and _extent - needed >= EXTENT_STEP * 2.0):
		_extent = maxf(needed, EXTENT)
		queue_redraw()
	_tip_long = tip.length()
	_cut = cut_of(_tip_long, amount)
	var shown := material as ShaderMaterial
	shown.set_shader_parameter(&"chakram", amount)
	shown.set_shader_parameter(&"chakram_size", size)
	shown.set_shader_parameter(&"chakram_dir", tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT)
	shown.set_shader_parameter(&"chakram_reach", _tip_long)
	shown.set_shader_parameter(&"chakram_ring", ring)
	shown.set_shader_parameter(&"chakram_cut", _cut * _tip_long if is_finite(_cut) else _tip_long)
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"chakram_glow", glow)
	shown.set_shader_parameter(&"chakram_infusions", infusions)
	shown.set_shader_parameter(&"chakram_infusion_count", mini(infusions.size(), INFUSIONS_MOST))


func fade(amount: float) -> void:
	visible = amount > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"chakram", amount)
	_cut = cut_of(_tip_long, amount) if amount > 0.0 else INF


## The share of the staff's tip past which its sprite is not drawn while its head is a ring.
func cut_share() -> float:
	return _cut if visible else INF


## The share of a tip `tip_long` from the grip past which the staff's sprite is not drawn, its head
## `amount` (0 to 1) of the way a ring: its head goes from the top down as the ring grows round it,
## all of HEAD_CUT gone once it is whole (GROW_RATE); INF for none.
static func cut_of(tip_long: float, amount: float) -> float:
	var length: float = cut_length(tip_long, amount)
	return length / tip_long if is_finite(length) else INF


## How far from the grip a staff whose tip is `tip_long` from it is cut, its head `amount` of the way
## a ring: from just past the head's top (nothing cut) to the head's foot; INF for no cut.
static func cut_length(tip_long: float, amount: float) -> float:
	if amount <= 0.0 or tip_long <= HEAD_CUT:
		return INF
	var grow: float = clampf(amount * GROW_RATE, 0.0, 1.0)
	return tip_long + RING_RADIUS - (HEAD_CUT + RING_RADIUS) * grow


## The square its drawing needs each way round the grip, `made.y` big, its ring's middle at `ring`.
static func square(ring: Vector2, size: float) -> float:
	var needed: float = ceilf((ring.length() + (RING_RADIUS + TOOTH_LONG + 8.0) * size) / EXTENT_STEP) * EXTENT_STEP
	return maxf(needed, EXTENT)


## Where the ring's middle is from the grip, for the drawn tip `tip` (from the grip, as stretched),
## the chakram `made` (x how far the head is one, y its size) and the ring out at `out` (from the grip,
## in the same frame; INF while it is on the staff): on the tip, or out where it was thrown.
static func ring_at(tip: Vector2, _made: Vector2, out: Vector2) -> Vector2:
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	if not out.is_finite():
		return dir * tip.length()
	return out


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the chakram `made` (x how far the head is one, y its size): the ring's rim past the tip, as far
## as the ring has grown (out on its throw it strikes where its carrier says).
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	return tip + dir * RING_RADIUS * made.y * clampf(made.x * GROW_RATE, 0.0, 1.0)
