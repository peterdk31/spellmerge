class_name PartLying
extends PartLeaving
## What lies on the floor off its body as that body dies (`PinPart`): it stays where it is a while, and fades.

const LIES: float = 3.0
const FADES: float = 0.6

var _at: Transform2D = Transform2D.IDENTITY
var _age: float = 0.0


## The leaving of `piece`, a sprite where it lies.
static func of(piece: Sprite2D) -> PartLying:
	var going := PartLying.new()
	going.texture = piece.texture
	going.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	going._at = piece.global_transform
	return going


func step(delta: float) -> bool:
	_age += delta
	global_transform = _at
	z_index = PartToppling.LIES_Z
	self_modulate.a = 1.0 - smoothstep(LIES, LIES + FADES, _age)
	return _age < LIES + FADES
