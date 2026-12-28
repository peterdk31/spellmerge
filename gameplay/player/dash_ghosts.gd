class_name DashGhosts
extends Node2D
## The copies a dash leaves of a staff where it was (`StaffLook`), all drawn by one node, one draw call: how much of a
## copy still stands is in the colour of its own draw command, which `dash_ghost.gdshader` reads. (As sprites, however
## alike, they would be a call each on the web: its renderer starts a new one wherever an item's `modulate` is another.)

const SHADER: Shader = preload("res://core/projectiles/dash_ghost.gdshader")
const VIEW_ONLY: bool = true

## The sprite they are copies of.
var _of: Sprite2D = null
## Each copy's place from its wizard's, the newest first, and what is left of it (1 whole, 0 gone).
var _places: PackedVector2Array = PackedVector2Array()
var _whole: PackedFloat32Array = PackedFloat32Array()
var _light: Color = Color.WHITE
var _wears: ShaderMaterial = ShaderMaterial.new()


func _init(of: Sprite2D, copies: int, glow: float) -> void:
	_of = of
	_places.resize(copies)
	_whole.resize(copies)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_wears.shader = SHADER
	_wears.set_shader_parameter(&"sprite_glow", glow)
	_wears.set_shader_parameter(&"light", _light)
	material = _wears


## Copy `copy` is at `place`, `dissolve` of the way fallen apart (0 whole, 1 gone).
func put(copy: int, place: Vector2, dissolve: float) -> void:
	_places[copy] = place
	_whole[copy] = 1.0 - dissolve


## All of them put: drawn as their sprite is now, falling apart in `light`.
func show_in(light: Color) -> void:
	if light != _light:
		_light = light
		_wears.set_shader_parameter(&"light", light)
	visible = true
	queue_redraw()


## How much of copy `copy` is left (1 whole, 0 gone).
func whole(copy: int) -> float:
	return _whole[copy]


func count() -> int:
	return _whole.size()


func _draw() -> void:
	var art: Texture2D = _of.texture
	if art == null:
		return
	var size: Vector2 = art.get_size() / Vector2(_of.hframes, _of.vframes)
	var from := Rect2(Vector2(_of.frame_coords) * size, size)
	var to := Rect2(_of.offset - (size * 0.5 if _of.centered else Vector2.ZERO), size)
	for copy in _whole.size():
		draw_set_transform(_of.position + _places[copy], _of.rotation, _of.scale)
		draw_texture_rect_region(art, to, from, Color(Color.WHITE, _whole[copy]))
