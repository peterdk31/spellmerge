extends Node2D
## The wizard's hand over his carpet, from above: its frames, the sleeve over its wrist that goes up out of the picture,
## and its shadow on the floor (art/ending/, tools/castle_art/hand.py). It stands over a place on the floor (`ground`, what
## its wrist is over) at a height (`high`); drawn as far up the picture as it is high, its shadow left where it is over, so
## the shadow comes first. View only.

const SHADER: Shader = preload("res://gameplay/feel/ending/hand_shadow.gdshader")
const ArtScript := preload("res://gameplay/feel/ending/ending_art.gd")

const VIEW_ONLY: bool = true

## World units one of the art's pixels is (2x detail).
const ART: float = 0.5
const ACROSS: int = 6
const DOWN: int = 3
const FRAME: Vector2 = Vector2(520.0, 560.0)
## The wrist in a frame, and in the sleeve's picture (art pixels).
const WRIST: Vector2 = Vector2(292.0, 66.0)
const HEM: Vector2 = Vector2(240.0, 822.0)
## Its frames: a loop of FEELING, then PATTING more to the flat hand, and TAKING from the first to finger and thumb shut.
const FEELING: int = 8
const FLAT: int = 10
const OPEN: int = 14
const SHUT: int = 17
## From the wrist (world units): the middle finger's tip, the middle of the palm, and between finger and thumb when shut.
const TIP: Vector2 = Vector2(-20.0, 236.0)
const PALM: Vector2 = Vector2(-6.0, 118.0)
const PINCH: Vector2 = Vector2(-34.0, 154.0)
## Over everything of the room, its light too; the shadow is part of that light.
const Z: int = 24
const SHADOW_Z: int = 14
## The shadow's quad about the wrist (art pixels), how far aside it lies for each px the hand is high, how soft its edge is
## at the floor and for each px, and the height its dark is half gone at.
const SHADOW_LOW: Vector2 = Vector2(-360.0, -900.0)
const SHADOW_SIZE: Vector2 = Vector2(700.0, 1440.0)
const ASIDE: float = -0.16
const SOFT: float = 5.0
const SOFTER: float = 0.055
const FADES_AT: float = 1600.0
## Where it lies still under a hand that touches the floor (world units).
const UNDER: Vector2 = Vector2(-5.0, 7.0)

var ground: Vector2 = Vector2.ZERO
var high: float = 0.0
var frame: int = 0
var shown: float = 1.0

var _hand: Sprite2D = Sprite2D.new()
var _sleeve: Sprite2D = Sprite2D.new()
var _shadow: ColorRect = ColorRect.new()
var _paint: ShaderMaterial = ShaderMaterial.new()


func _init() -> void:
	z_index = Z
	z_as_relative = false
	_hand.hframes = ACROSS
	_hand.vframes = DOWN
	_hand.offset = -WRIST
	_sleeve.offset = -HEM
	for part: Sprite2D in [_hand, _sleeve]:
		part.centered = false
		part.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		part.scale = Vector2.ONE * ART
		add_child(part)
	_paint.shader = SHADER
	_paint.set_shader_parameter(&"low", SHADOW_LOW)
	_paint.set_shader_parameter(&"quad", SHADOW_SIZE)
	_paint.set_shader_parameter(&"wrist", WRIST)
	_paint.set_shader_parameter(&"hem", HEM)
	_shadow.material = _paint
	_shadow.size = SHADOW_SIZE
	_shadow.scale = Vector2.ONE * ART
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadow.z_as_relative = false
	_shadow.z_index = SHADOW_Z
	add_child(_shadow)


## Its pictures put on.
func wear(art: ArtScript) -> void:
	_hand.texture = art.picture(ArtScript.HAND)
	_sleeve.texture = art.picture(ArtScript.SLEEVE)
	_paint.set_shader_parameter(&"hand", _hand.texture)
	_paint.set_shader_parameter(&"sleeve", _sleeve.texture)


## Where its wrist is drawn (the world's pixels).
func wrist() -> Vector2:
	return ground + Vector2(0.0, -high)


## Between its finger and thumb, as drawn.
func pinch() -> Vector2:
	return wrist() + PINCH


## Drawn as its members say.
func lay() -> void:
	global_position = wrist()
	_hand.frame = clampi(frame, 0, ACROSS * DOWN - 1)
	_paint.set_shader_parameter(&"cell", Vector2(_hand.frame % ACROSS, _hand.frame / ACROSS) * FRAME)
	_paint.set_shader_parameter(&"soft", SOFT + high * SOFTER)
	_paint.set_shader_parameter(&"shown", shown / (1.0 + high / FADES_AT))
	_shadow.position = SHADOW_LOW * ART + UNDER + Vector2(high * ASIDE, high)
