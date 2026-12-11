extends Node2D
## A dark way's darkness, drawn by `gate_dark.gdshader` over its doorway's floor (open-world OW5b; the
## redraw of 2026-12-11; `gate_band_looks.gd` makes one a dark band and tells it its lamps' light).
## The shader works it out an art pixel at a time; this node only draws its rectangle and hands the
## shader the band and the lamps. View only.

const SHADER: Shader = preload("res://gameplay/feel/gate_dark.gdshader")

## How far a lit lamp's light reaches (world pixels): the rectangle drawn reaches past the band's ends
## by as much, so a pool is never cut off along the bridge (across it, the doorway's walls bound it).
const REACH: float = 30.0
## How far the dark frays past the band's ends (world pixels).
const SPILL: float = 10.0

var _rect: Rect2 = Rect2()
var _lit: Vector2 = Vector2(-1.0, -1.0)


func _init() -> void:
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = SHADER
	(material as ShaderMaterial).set_shader_parameter(&"dark", Palette.OUTLINE)
	(material as ShaderMaterial).set_shader_parameter(&"warm", Palette.shades_of(&"fire")[2])
	(material as ShaderMaterial).set_shader_parameter(&"smoke", Palette.shades_of(&"stone")[0])
	(material as ShaderMaterial).set_shader_parameter(&"reach", REACH)
	(material as ShaderMaterial).set_shader_parameter(&"spill", SPILL)


## Lays the dark over `floor` (the doorway's floor) along `way`, its lamps at `lamps`.
func lay(doorway: Rect2, way: Vector2, lamps: PackedVector2Array) -> void:
	var along := Vector2(absf(way.x), absf(way.y))
	_rect = Rect2(doorway.position - along * REACH, doorway.size + along * REACH * 2.0)
	var shading := material as ShaderMaterial
	shading.set_shader_parameter(&"band", Vector4(doorway.position.x, doorway.position.y, doorway.size.x, doorway.size.y))
	shading.set_shader_parameter(&"along", along)
	if lamps.size() >= 2:
		shading.set_shader_parameter(&"lamp_a", lamps[0])
		shading.set_shader_parameter(&"lamp_b", lamps[1])
	queue_redraw()


## Each lamp's light (0 ... 1), told every frame it changes.
func light(a: float, b: float) -> void:
	var lit := Vector2(a, b)
	if lit == _lit:
		return
	_lit = lit
	(material as ShaderMaterial).set_shader_parameter(&"lit_a", a)
	(material as ShaderMaterial).set_shader_parameter(&"lit_b", b)


## The rectangle drawn (tests).
func rect() -> Rect2:
	return _rect


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)
