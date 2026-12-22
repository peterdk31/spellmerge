class_name SpiritLeaving
extends PartLeaving
## How a body of light (`SpiritBody`) goes when it dies: it stands where it stood, lets go of its
## pieces (they fall as the other parts of a dead body do, gameplay/feel/remnants.gd), and rises and
## comes apart into light over SECONDS (its shader's `parting`), from the look it died with.

## Seconds it takes, and how far it rises meanwhile (px).
const SECONDS: float = 2.8
const RISE: float = 26.0

var _age: float = 0.0
## Its shader's clock, going on from the body's.
var _clock: float = 0.0
var _from: Vector2 = Vector2.INF


## The leaving of `body`: its rectangle and its shader as they are now.
static func of(body: SpiritBody) -> SpiritLeaving:
	var shading := body.material as ShaderMaterial
	if shading == null:
		return null
	var going := SpiritLeaving.new()
	going.texture = body.texture
	going.offset = body.offset
	going.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# A copy: the body draws with its own until it is freed.
	going.material = shading.duplicate()
	var clock: Variant = shading.get_shader_parameter(&"clock")
	if clock is float:
		going._clock = clock
	return going


func step(delta: float) -> bool:
	if _from == Vector2.INF:
		_from = global_position
	_age += delta
	var share: float = minf(_age / SECONDS, 1.0)
	var shade := material as ShaderMaterial
	_clock += delta
	shade.set_shader_parameter(&"clock", _clock)
	shade.set_shader_parameter(&"parting", share)
	global_position = _from - Vector2(0.0, RISE * share * share)
	return share < 1.0
