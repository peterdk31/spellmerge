extends Node2D
## Rings on the floor under bodies, in the colour of each one's own spells: the landing ring of a leap
## (telegraph_ring.gdshader), for the looks that draw some each frame (`hover_end_look.gd`'s sign). A look extends this and, once a frame, calls `_begin_rings`, `_ring` for
## each, and `_end_rings`, which hides what the last frame had more. The sprites are made as they are
## first needed and kept. View only.

const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const RING_SHADER: Shader = preload("res://gameplay/feel/telegraph_ring.gdshader")
const RING_TEXTURE: Texture2D = preload("res://art/vfx/beam.svg")

const DarkHallsScript := preload("res://gameplay/feel/dark_halls.gd")

const VIEW_ONLY: bool = true

## How many pixels wider than its ring a sprite is.
const RING_EDGE: float = 4.0
## How much lighter than its colour a ring's light shade is (as the lanes').
const LIGHTER: float = 0.45
## How hot a ring is by the end of its time (the ring shader's beat, which fills it).
const RING_HEAT: float = 0.6

## The dark halls of the world (Feel's; null: none), over whose dark a ring lies.
var dark_halls: DarkHallsScript = null
var _rings: Array[Sprite2D] = []
var _rings_used: int = 0
var _rings_before: int = 0


func _ready() -> void:
	top_level = true
	ShaderWarmupScript.want(RING_SHADER, ShaderWarmupScript.RECT)


func _begin_rings() -> void:
	_rings_before = _rings_used
	_rings_used = 0


func _end_rings() -> void:
	for at in range(_rings_used, _rings_before):
		_rings[at].visible = false


## The colour of `body`'s own spells.
static func _tint_of(table: ActorsView, body: Actor) -> Color:
	return ProjectileManagerScript.ramp_light(table.ramp_of(body.id))


## A ring of `radius` round `at` in the colour `tint`, its time `through` (0 to 1) run. Where a dark hall meets a lit
## room it lies on the floor and over the dark at once, as strong here as it is not there.
func _ring(at: Vector2, radius: float, through: float, tint: Color) -> void:
	if radius < 1.0:
		return
	var dark: float = dark_halls.dark_at(at) if dark_halls != null and dark_halls.any else 0.0
	if dark < DarkHallsScript.WHOLE:
		_lay_ring(at, radius, through, tint, false, 1.0 - dark if dark >= DarkHallsScript.BEGINS else 1.0)
	if dark >= DarkHallsScript.BEGINS:
		_lay_ring(at, radius, through, tint, true, dark if dark < DarkHallsScript.WHOLE else 1.0)


func _lay_ring(at: Vector2, radius: float, through: float, tint: Color, over: bool, share: float) -> void:
	if _rings_used == _rings.size():
		_rings.append(_new_ring())
	var sprite: Sprite2D = _rings[_rings_used]
	_rings_used += 1
	var side: float = 2.0 * ceilf(radius + RING_EDGE)
	sprite.visible = true
	sprite.position = at.round()
	DarkHallsScript.raise(sprite, over)
	sprite.offset = Vector2(-side * 0.5, -side * 0.5)
	sprite.region_rect = Rect2(0.0, 0.0, side, side)
	var material := sprite.material as ShaderMaterial
	material.set_shader_parameter(&"ramp_base", tint)
	material.set_shader_parameter(&"ramp_light", tint.lerp(Color.WHITE, LIGHTER))
	material.set_shader_parameter(&"ring_radius", radius)
	material.set_shader_parameter(&"ring_side", side)
	material.set_shader_parameter(&"ring_share", share)
	material.set_shader_parameter(&"telegraph_progress", through)
	material.set_shader_parameter(&"telegraph_beat", through * RING_HEAT)


func _new_ring() -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = RING_TEXTURE
	sprite.centered = false
	sprite.region_enabled = true
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	sprite.material = material
	add_child(sprite)
	return sprite


## How many rings it draws now, and the ring `at` of them (tests).
func rings() -> int:
	return _rings_used


func ring(at: int) -> Sprite2D:
	return _rings[at]
