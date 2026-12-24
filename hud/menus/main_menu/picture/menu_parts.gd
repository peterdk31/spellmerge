extends RefCounted
## The menu picture's parts (`art/menu/`, drawn by tools/menu_art.py): one atlas of colours, one of the way
## each pixel faces, and where each part is in them. It hands out sprites that all share one material, so
## they draw as one batch and the hole and the spell light them as they turn.

const SCRIPT_PARTS: JSON = preload("res://art/menu/parts.json")
const COLOURS: Texture2D = preload("res://art/menu/parts@2x.png")
const FACING: Texture2D = preload("res://art/menu/parts_normals@2x.png")
const SHADER: Shader = preload("res://hud/menus/main_menu/picture/menu_part.gdshader")

var material: ShaderMaterial = ShaderMaterial.new()
var _places: Dictionary = {}
var _faces: Dictionary = {}


func _init() -> void:
	var data: Dictionary = SCRIPT_PARTS.data
	_places = data["parts"]
	_faces = data["faces"]
	material.shader = SHADER
	material.set_shader_parameter(&"facing", FACING)


## A sprite of the part `name`, turning about the point it was drawn round.
func sprite(name: String) -> Sprite2D:
	var place: Array = _places[name]
	var made: Sprite2D = Sprite2D.new()
	made.name = name.to_pascal_case()
	made.texture = COLOURS
	made.material = material
	made.centered = false
	made.region_enabled = true
	made.region_rect = Rect2(place[0], place[1], place[2], place[3])
	made.offset = -Vector2(place[4], place[5])
	return made


## The picture's pixels a world unit of the staff `tag` is drawn at.
func face_scale(tag: String) -> float:
	return float(_faces.get(tag, 4.7))
