class_name StaffBazooka
extends StaffForm
## The bazooka a rocket's staff turns into while it fires (its `form` pose channel, `staff_form`
## "bazooka"; the owner, 2026-12-17: "Can rocket also transform the staff into a bazooka when
## fired?"): a node drawn over a staff's sprite by its own shader (`SHADER`), a square EXTENT pixels
## each way round the grip at size 1, grown with the tube so it is never cut off. A whole weapon, not
## a part added on top: a wide iron tube the staff's full length, from a stock behind the grip to a
## brass-ringed muzzle past the tip, with a flared vent at its back and a band in its infusions' colours
## (the player's with none), so it stands in for the staff (the owner, 2026-12-17: a form morphs the
## whole staff; the shared whole-staff morph step will hide the staff under it). Its shape (`TUBE_*`,
## `MUZZLE_*`, `VENT_*`) is here, handed to its shader, so where it fires from (`contact`) and what is
## drawn are one.

const SHADER: Shader = preload("res://core/projectiles/staff_bazooka.gdshader")
## The square it is drawn in, each way round the grip at size 1: the staff's tip as pushed by its
## recoil, the tube and its light.
const EXTENT: float = 44.0
## The tube at size 1, in world units: how far it reaches back past the grip (its stock: it runs the
## staff's whole length from there to the tip) and its half-width; the muzzle's length past the tip and half-width; the vent's length at the tube's back
## and half-width. A fat, short tube: it reads as a launcher at a glance, its muzzle a clear point
## the rocket leaves from.
const STOCK_LONG: float = 10.0
const TUBE_HALF_WIDE: float = 2.5
const MUZZLE_LONG: float = 4.0
const MUZZLE_HALF_WIDE: float = 3.0
const VENT_LONG: float = 2.0
const VENT_HALF_WIDE: float = 3.0
## How fast it forms with its channel: whole at 0.8 of the way (the shader's `grow`), so the tube is
## all there for the last of the wind-up.
const GROW_RATE: float = 1.25
## The most infusions its band shows (its shader's `bazooka_infusions[2]`).
const INFUSIONS_MOST: int = 2

## The size its square was last drawn for: drawn again when it changes.
var _extent: float = 1.0


func _init() -> void:
	name = "Bazooka"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter(&"stock_long", STOCK_LONG)
	made.set_shader_parameter(&"tube_half_wide", TUBE_HALF_WIDE)
	made.set_shader_parameter(&"muzzle_long", MUZZLE_LONG)
	made.set_shader_parameter(&"muzzle_half_wide", MUZZLE_HALF_WIDE)
	made.set_shader_parameter(&"vent_long", VENT_LONG)
	made.set_shader_parameter(&"vent_half_wide", VENT_HALF_WIDE)
	material = made
	visible = false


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
	shown.set_shader_parameter(&"bazooka", amount)
	shown.set_shader_parameter(&"bazooka_size", size)
	shown.set_shader_parameter(&"bazooka_dir", tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT)
	shown.set_shader_parameter(&"bazooka_reach", tip.length())
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"bazooka_glow", glow)
	shown.set_shader_parameter(&"bazooka_infusions", infusions)
	shown.set_shader_parameter(&"bazooka_infusion_count", mini(infusions.size(), INFUSIONS_MOST))


func fade(amount: float) -> void:
	visible = amount > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"bazooka", amount)


## The drawn point it fires from, from the grip, for the drawn tip `tip` (from the grip, as
## stretched) and the bazooka `made` (x how far the staff is one, y its size): the muzzle's mouth, as
## far past the tip as the muzzle has grown.
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	return tip + dir * MUZZLE_LONG * made.y * clampf(made.x * GROW_RATE, 0.0, 1.0)
