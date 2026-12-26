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
var _made_alone: ShaderMaterial = null


## Paints `sprite` with it. Windows lie in it only where they stand behind it: in a room laid mirrored up and down
## (`PieceShape.mirror_of`) they are before it, on the side of whoever looks, and there are none in it.
func dress(sprite: CanvasItem) -> void:
	sprite.material = material()
	if window_a.z > 0.0 or window_b.z > 0.0:
		if sprite.is_inside_tree():
			_find_windows(sprite)
		else:
			sprite.tree_entered.connect(_find_windows.bind(sprite), CONNECT_ONE_SHOT)


func _find_windows(sprite: CanvasItem) -> void:
	# Its room: the laid piece beside it (a placed thing stands by its layout, not in it) whose corner lies nearest up left.
	var room: Node2D = null
	var above: Node = sprite.get_parent()
	while above != null and room == null:
		for beside: Node in above.get_children():
			var piece := beside as Node2D
			if piece == null or not piece.has_meta(PieceShape.GROUND_MIRROR_META):
				continue
			var off: Vector2 = sprite.get_global_transform().origin - piece.global_position
			if off.x >= 0.0 and off.y >= 0.0 and (room == null or piece.global_position.distance_squared_to(sprite.get_global_transform().origin) < room.global_position.distance_squared_to(sprite.get_global_transform().origin)):
				room = piece
		above = above.get_parent()
	if (PieceShape.mirror_of(room) & PieceShape.MIRROR_Y) == 0:
		return
	if _made_alone == null:
		_made_alone = material().duplicate() as ShaderMaterial
		_made_alone.set_shader_parameter(&"window_a", Vector4.ZERO)
		_made_alone.set_shader_parameter(&"window_b", Vector4.ZERO)
	sprite.material = _made_alone


## Its paint, made once and shared by every prop with this water.
func material() -> ShaderMaterial:
	if _made == null:
		_made = ShaderMaterial.new()
		_made.shader = load("res://gameplay/feel/basin_water.gdshader")
		for named: StringName in [&"rim", &"thin", &"shallow", &"deep", &"light", &"shade", &"shelf", &"reach", &"line", &"thread", &"mesh", &"calm", &"swell", &"moon", &"moon_light", &"window_a", &"window_b", &"window_light", &"fall", &"fall_wide"]:
			_made.set_shader_parameter(named, get(named))
	return _made
