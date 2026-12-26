@tool
class_name BasinWater
extends Resource
## The water in a prop's basin (`PropLayer.water`): drawn by gameplay/feel/basin_water.gdshader where the layer's map
## says water stands (red: 4 a world px in from its bank; green: the shade on it; clear: none). Its colours' alpha
## is how much each hides. Drawn only: nothing in the game reads it.

@export var rim: Color = Color.WHITE
@export var thin: Color = Color.WHITE
@export var shallow: Color = Color.WHITE
@export var deep: Color = Color.WHITE
@export var light: Color = Color.WHITE
@export var shade: Color = Color.BLACK
## A step of its bed, and how far in it is as deep as it gets (px); its bank's line and a thread's width.
@export var shelf: float = 4.0
@export var reach: float = 40.0
@export var line: float = 1.0
@export var thread: float = 0.02
@export var mesh: float = 0.062
@export var calm: float = 0.6
## How much of its skin the slow swells lift into the light.
@export var swell: float = 0.0
## What stands over it (the shader's `moon`, `window_a`, `window_b`), from the picture's middle (px).
@export var moon: Vector4 = Vector4.ZERO
@export var moon_light: Color = Color.WHITE
@export var window_a: Vector4 = Vector4.ZERO
@export var window_b: Vector4 = Vector4.ZERO
@export var window_light: Color = Color.WHITE
## A stream falling in: from, to, and half its width.
@export var fall: Vector4 = Vector4.ZERO
@export var fall_wide: float = 0.0

var _made: ShaderMaterial = null


## Its paint, made once and shared by every prop with this water.
func material() -> ShaderMaterial:
	if _made == null:
		_made = ShaderMaterial.new()
		_made.shader = load("res://gameplay/feel/basin_water.gdshader")
		for named: StringName in [&"rim", &"thin", &"shallow", &"deep", &"light", &"shade", &"shelf", &"reach", &"line", &"thread", &"mesh", &"calm", &"swell", &"moon", &"moon_light", &"window_a", &"window_b", &"window_light", &"fall", &"fall_wide"]:
			_made.set_shader_parameter(named, get(named))
	return _made
