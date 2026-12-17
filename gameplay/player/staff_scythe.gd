class_name StaffScythe
extends StaffForm
## The blade a scythe's staff grows (its `form` pose channel, `staff_form` "scythe"): a node drawn
## over a staff's sprite by its own shader (`SHADER`), a square EXTENT pixels each way round the grip
## at size 1, grown with the blade so it is never cut off. A crescent blade grows out of the staff's
## head across it, its two horns swept back toward the grip (a scythe's spin turns either way by
## turns, `CarrierSwing.pose_side`, so the blade cuts both ways and always leads with an edge), on a
## collar bound in its infusions' colours (the player's with none). Its shape (`BLADE_*`) is here,
## handed to its shader, so where it strikes (`contact`) and what is drawn are one.

const SHADER: Shader = preload("res://core/projectiles/staff_scythe.gdshader")
## The square it is drawn in, each way round the grip at size 1: the staff's tip as stretched by a
## spin, the blade's horns and its light.
const EXTENT: float = 48.0
## The blade at size 1, in world units, from the staff's tip along it: the crescent is what is inside
## its outer circle (`BLADE_OUT_BACK` back from the tip, `BLADE_OUT_RADIUS` round) and outside its
## inner one (`BLADE_IN_BACK` back, `BLADE_IN_RADIUS` round). Its front edge is BLADE_FRONT past the
## tip (3.5 thick there, on a tang from the tip), its horns tapering to points 10 either side of the
## staff and a little back toward the grip: a crescent as wide as the staff is long, so it reads as a
## blade at a glance past the staff's own head, still small beside the 40 px it sweeps.
const BLADE_OUT_BACK: float = 0.0
const BLADE_OUT_RADIUS: float = 10.0
const BLADE_IN_BACK: float = 3.5
const BLADE_IN_RADIUS: float = 10.0
## How far past the tip its front edge is: the outer circle's front.
const BLADE_FRONT: float = BLADE_OUT_RADIUS - BLADE_OUT_BACK
## The collar's length back from the tip and half-width.
const COLLAR_LONG: float = 2.5
const COLLAR_HALF_WIDE: float = 1.5
## How fast it forms with its channel: whole at 0.8 of the way (handed to its shader, `grow_rate`), so
## the blade is all there for the last of the wind-up.
const GROW_RATE: float = 1.25
## The most infusions its collar shows (its shader's `scythe_infusions[2]`).
const INFUSIONS_MOST: int = 2

## The size its square was last drawn for: drawn again when it changes.
var _extent: float = 1.0


func _init() -> void:
	name = "Scythe"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = SHADER
	shape(made)
	material = made
	visible = false


## Its shape's numbers on `material` (its own, or the stand-ins' ghost batch's, which draws it by the
## same include: gameplay/feel/stand_in_ghosts.gd).
static func shape(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"out_back", BLADE_OUT_BACK)
	material.set_shader_parameter(&"out_radius", BLADE_OUT_RADIUS)
	material.set_shader_parameter(&"in_back", BLADE_IN_BACK)
	material.set_shader_parameter(&"in_radius", BLADE_IN_RADIUS)
	material.set_shader_parameter(&"scythe_collar_long", COLLAR_LONG)
	material.set_shader_parameter(&"scythe_collar_half_wide", COLLAR_HALF_WIDE)
	material.set_shader_parameter(&"grow_rate", GROW_RATE)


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
	shown.set_shader_parameter(&"scythe", amount)
	shown.set_shader_parameter(&"scythe_size", size)
	shown.set_shader_parameter(&"scythe_dir", tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT)
	shown.set_shader_parameter(&"scythe_reach", tip.length())
	shown.set_shader_parameter(&"glow_color", colour)
	shown.set_shader_parameter(&"scythe_glow", glow)
	shown.set_shader_parameter(&"scythe_infusions", infusions)
	shown.set_shader_parameter(&"scythe_infusion_count", mini(infusions.size(), INFUSIONS_MOST))


func fade(amount: float) -> void:
	visible = amount > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"scythe", amount)


## The drawn point that strikes from the grip, for the drawn tip `tip` (from the grip, as stretched)
## and the blade `made` (x how far the staff is one, y its size): the middle of the blade's front
## edge, as far past the tip as the blade has grown.
static func contact(tip: Vector2, made: Vector2) -> Vector2:
	if made.x <= 0.0:
		return tip
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	return tip + dir * BLADE_FRONT * made.y * clampf(made.x * GROW_RATE, 0.0, 1.0)
