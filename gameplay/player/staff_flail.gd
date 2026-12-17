class_name StaffFlail
extends StaffForm
## The flail a flail's staff turns into (its `form` pose channel, `staff_form` "flail"): a node drawn
## over a staff's sprite by its own shader (`SHADER`), a square round the grip, grown so its head is
## never cut off. The staff's head swells into a spiked iron ball on a collar bound in its
## infusions' colours (the player's with none); while its carrier whirls it (`reach`, the point its
## animation strikes) the ball is out there on a chain of links from the staff's tip, and back on the
## tip when the chain is hauled in. Its shape (`HEAD_*`, `SPIKE_LONG`, `LINK_LONG`) is here, handed to
## its shader, so where it strikes (`contact`) and what is drawn are one.

const SHADER: Shader = preload("res://core/projectiles/staff_flail.gdshader")
## The least square it is drawn in, each way round the grip at size 1 (the staff's tip, the ball on
## it and its light); more when the head is further out, in steps of EXTENT_STEP so it is redrawn
## only now and then.
const EXTENT: float = 32.0
const EXTENT_STEP: float = 16.0
## The ball at size 1, in world units: its radius, its spikes' length past it, and a chain link's
## length. Big enough to read as a heavy weight beside the staff, small enough that its spikes stay
## clear points at the art's detail.
const HEAD_RADIUS: float = 4.0
const SPIKE_LONG: float = 2.0
const LINK_LONG: float = 3.5
## How fast it forms with its channel: whole at 0.8 of the way (the shader's `grow`).
const GROW_RATE: float = 1.25
## The most infusions its collar shows (its shader's `flail_infusions[2]`).
const INFUSIONS_MOST: int = 2

## The size its square was last drawn for (world units each way): drawn again when it grows.
var _extent: float = EXTENT


func _init() -> void:
	name = "Flail"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = SHADER
	shape(made)
	material = made
	visible = false


## Its shape's numbers on `material` (its own, or the stand-ins' ghost batch's, which draws it by the
## same include: gameplay/feel/stand_in_ghosts.gd).
static func shape(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"head_radius", HEAD_RADIUS)
	material.set_shader_parameter(&"spike_long", SPIKE_LONG)
	material.set_shader_parameter(&"link_long", LINK_LONG)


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
	var head: Vector2 = head_at(tip, Vector2(amount, size), (reach - position).rotated(-rotation) if reach.is_finite() else Vector2.INF)
	var needed: float = square(head, size)
	if needed > _extent or (needed < _extent and needed >= EXTENT and _extent - needed >= EXTENT_STEP * 2.0):
		_extent = maxf(needed, EXTENT)
		queue_redraw()
	var shown := material as ShaderMaterial
	shown.set_shader_parameter(&"flail", amount)
	shown.set_shader_parameter(&"flail_size", size)
	shown.set_shader_parameter(&"flail_dir", tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT)
	shown.set_shader_parameter(&"flail_reach", tip.length())
	shown.set_shader_parameter(&"flail_head", head)
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"flail_glow", glow)
	shown.set_shader_parameter(&"flail_infusions", infusions)
	shown.set_shader_parameter(&"flail_infusion_count", mini(infusions.size(), INFUSIONS_MOST))


func fade(amount: float) -> void:
	visible = amount > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"flail", amount)


## How far each way round the grip a square must reach to hold the ball at `head` (from the grip)
## of size `size`, its spikes and its light: in steps of EXTENT_STEP.
static func square(head: Vector2, size: float) -> float:
	return ceilf((head.length() + (HEAD_RADIUS + SPIKE_LONG + 8.0) * size) / EXTENT_STEP) * EXTENT_STEP


## Where the ball's middle is from the grip, for the drawn tip `tip` (from the grip, as stretched),
## the flail `made` (x how far the staff is one, y its size) and its head out at `out` (from the
## grip, in the same frame; INF while it is on the staff): on the tip, as far past it as the ball has
## grown; out on its chain, never nearer the grip than that (a chain hauled in is a ball on the tip).
static func head_at(tip: Vector2, made: Vector2, out: Vector2) -> Vector2:
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	var sits: float = tip.length() + HEAD_RADIUS * made.y * clampf(made.x * GROW_RATE, 0.0, 1.0)
	if not out.is_finite() or out.is_zero_approx():
		return dir * sits
	return out.normalized() * maxf(out.length(), sits)


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the flail `made` (x how far the staff is one, y its size): the ball's far side on the tip, as
## far past it as the ball has grown (out on its chain it strikes where its carrier says).
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	return tip + dir * HEAD_RADIUS * 2.0 * made.y * clampf(made.x * GROW_RATE, 0.0, 1.0)
