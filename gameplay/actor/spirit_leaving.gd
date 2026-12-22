class_name SpiritLeaving
extends PartLeaving
## How a body of light (`SpiritBody`) goes when it dies: it stands where it stood, lets go of its
## pieces (they fall as the other parts of a dead body do, gameplay/feel/remnants.gd), and rises and
## comes apart into light over SECONDS (its shader's `parting`), from the look it died with: a flinch, a
## daze or a cast it died in lets go over EASE, and its afterimages fade where they stood.

## Seconds it takes, and how far it rises meanwhile (px).
const SECONDS: float = 2.8
const RISE: float = 26.0
## Seconds in which it lets go of the look it died with.
const EASE: float = 0.45

var _age: float = 0.0
## The shaders told: its own, and that of what it draws over beams.
var _shades: Array[ShaderMaterial] = []
## Its shader's clock, going on from the body's.
var _clock: float = 0.0
var _from: Vector2 = Vector2.INF
## The look it died with, and its afterimages: their shaders, where they stood and how far gone.
var _state: Vector4 = Vector4.ZERO
var _casting: Vector2 = Vector2.ZERO
var _echoes: Array[Sprite2D] = []
var _echo_at: PackedVector2Array = PackedVector2Array()
var _echo_gone: PackedFloat32Array = PackedFloat32Array()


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
	going._shades.append(going.material as ShaderMaterial)
	if body.over_beams:
		going._shades.append(SpiritBody.add_front(going, body.lets_through))
	var clock: Variant = shading.get_shader_parameter(&"clock")
	if clock is float:
		going._clock = clock
		going._state = shading.get_shader_parameter(&"state")
		going._casting = shading.get_shader_parameter(&"casting")
	var echoes: Array[Sprite2D] = body.echo_sprites()
	for at in echoes.size():
		if body.echo_shows(at):
			going._keep_echo(echoes[at])
	return going


## Its body's afterimage `echo`, to fade where it stands.
func _keep_echo(echo: Sprite2D) -> void:
	var kept := Sprite2D.new()
	kept.texture = echo.texture
	kept.offset = echo.offset
	kept.show_behind_parent = true
	kept.material = echo.material.duplicate()
	add_child(kept)
	_echoes.append(kept)
	_echo_at.append(echo.global_position)
	_echo_gone.append(float((echo.material as ShaderMaterial).get_shader_parameter(&"echo")))


func step(delta: float) -> bool:
	if _from == Vector2.INF:
		_from = global_position
	_age += delta
	var share: float = minf(_age / SECONDS, 1.0)
	_clock += delta
	var held: float = maxf(1.0 - _age / EASE, 0.0)
	for shade in _shades:
		shade.set_shader_parameter(&"clock", _clock)
		shade.set_shader_parameter(&"parting", share)
		shade.set_shader_parameter(&"state", Vector4(_state.x, _state.y * held, _state.z * held, _state.w))
		shade.set_shader_parameter(&"casting", _casting * held)
	global_position = _from - Vector2(0.0, RISE * share * share)
	for i in _echoes.size():
		_echoes[i].visible = held > 0.0
		_echoes[i].global_position = _echo_at[i]
		(_echoes[i].material as ShaderMaterial).set_shader_parameter(&"echo", lerpf(1.0, _echo_gone[i], held))
	return share < 1.0
