@tool
class_name NearPicture
extends AtlasTexture
## A picture a room's scene shows that is loaded only for the pieces near a view: the scene says its file (`path`) and its
## size (`region`, the whole file), so whatever measures the sprite measures it as ever; it draws nothing until it is worn.
## All pieces of a room share the one its scene holds, so each piece that shows it wears it and takes it off again
## (Feel's: gameplay/feel/ground/ground_art.gd). tools/near_pictures.py puts them into the scenes. In the editor it is
## always worn. View only.

@export_file("*.png") var path: String = "":
	set(value):
		path = value
		if Engine.is_editor_hint() and path != "":
			atlas = load("res://core/registry/registry.gd").call(&"art_in_editor", path)

## The pieces that show it now.
var _wearers: int = 0


## Never saved with the scene: a scene that names the picture itself holds it.
func _validate_property(property: Dictionary) -> void:
	if property["name"] == "atlas":
		property["usage"] = int(property["usage"]) & ~PROPERTY_USAGE_STORAGE


## One more piece shows it, as `picture`.
func wear(picture: Texture2D) -> void:
	_wearers += 1
	if picture != null and atlas != picture:
		atlas = picture


## One piece fewer shows it: with none left it lets its picture go.
func take_off() -> void:
	_wearers = maxi(_wearers - 1, 0)
	if _wearers == 0:
		atlas = null


## The file `texture` is of ("": none): a near one's, else its own.
static func file_of(texture: Texture2D) -> String:
	if texture is NearPicture:
		return (texture as NearPicture).path
	return texture.resource_path if texture != null else ""
