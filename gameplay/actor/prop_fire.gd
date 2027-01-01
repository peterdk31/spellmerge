extends RefCounted
## What a burning layer of a prop is drawn with (`PropLayer.burns`, `prop_fire.gdshader`): one material for every prop
## that burns as high, so they join in one draw. View only.

const SHADER: Shader = preload("res://gameplay/actor/prop_fire.gdshader")

## A cache (core/sim/README.md, "Steps").
const DERIVED: Array[StringName] = [&"_made"]

static var _made: Dictionary[float, ShaderMaterial] = {}


## The material of a layer that burns `high` (0 to 1).
static func material_of(high: float) -> ShaderMaterial:
	if not _made.has(high):
		var made := ShaderMaterial.new()
		made.shader = SHADER
		made.set_shader_parameter(&"burns", high)
		var fire: PackedColorArray = Palette.shades_of(&"fire")
		made.set_shader_parameter(&"shades", PackedColorArray([fire[0], fire[1], fire[2], Palette.shades_of(&"spark")[2]]))
		_made[high] = made
	_made[high].set_shader_parameter(&"shimmer", PropLayer.waters_move)
	return _made[high]
