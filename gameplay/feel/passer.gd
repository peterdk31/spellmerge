extends Node2D
## The wizard going by behind one hall's arches (`passing.gd` says when and where; docs/milestones/wizards-castle.md,
## "He walks past"). In order: his steps (dust comes down, `dust`; flames and papers lean, `Gusts`), his candle's light
## through the arch before him, his long shadow over the floor, and he himself, as much of him as an arch shows. He
## never looks.
##
## His light is two `BodyLamp`s, so what stands in the hall throws its shade as he goes by (light_blockers.gd). View
## only: nothing in the game reads him, and nothing of him is drawn over a body, a shot or a warning.

const PassingScript := preload("res://gameplay/feel/passing.gd")
const SHADER: Shader = preload("res://gameplay/feel/passer.gdshader")
const WALKER: Texture2D = preload("res://art/castle/walker@2x.png")
const SHADOW: Texture2D = preload("res://art/castle/shadow@2x.png")
const FLAMES: Texture2D = preload("res://art/castle/flames@2x.png")

const VIEW_ONLY: bool = true

## World units one of the art's pixels is (2x detail).
const ART_PIXEL: float = 0.5
const TINT: Color = Color(1.0, 0.72, 0.42)
## His candle from the middle under him: ahead of him, and over the floor (px).
const CANDLE_AHEAD: float = 73.0
const CANDLE_UP: float = 140.0
## How far from an arch's middle his candle's light begins to come through it, and is whole (px).
const LIGHT_FROM: float = 118.0
const LIGHT_WHOLE: float = 44.0
## The same for his shadow, from the middle under him; how dark it is, and how it lies: ahead of him as he comes,
## behind him as he goes (how far to the side its hat is for each px down, there and there).
const SHADOW_FROM: float = 132.0
const SHADOW_WHOLE: float = 56.0
const SHADOW_DARK: float = 0.86
const LIES_AHEAD: float = 0.62
const LIES_BEHIND: float = -0.42
## The light in the arch, and the light it lets fall on the floor: how far they reach (px), how bright, and how far
## over the arch's foot the second is.
const ARCH_REACH: float = 150.0
const ARCH_STRENGTH: float = 0.9
const FLOOR_REACH: float = 250.0
const FLOOR_STRENGTH: float = 1.0
const FLOOR_DOWN: float = 20.0
## How far one of his steps is felt (px), and the dust it brings down: how many motes, how far round him, and how high.
const STEP_SOUND: StringName = &"amb_castle_step"
const FELT: float = 520.0
const DUST: int = 5
const DUST_ROUND: float = 210.0
const DUST_HIGH: Vector2 = Vector2(90.0, 170.0)
## How many px he sinks with a step, and lifts a foot.
const SINKS: float = 2.0
const LIFTS: float = 5.0
const FLAMES_A_SECOND: float = 9.0

var passing: PassingScript = null
## Drops a mote of dust over a place on the floor, from so high: (at, high). None: no dust.
var dust: Callable = Callable()
## Makes the sound of a step: its id, and where. None: he is not heard.
var say: Callable = Callable()

## Each arch's middle at the floor (the layout's pixels), and its material.
var _arches: PackedVector2Array = PackedVector2Array()
var _paints: Array[ShaderMaterial] = []
var _shadow: Sprite2D = Sprite2D.new()
var _in_arch: BodyLamp = BodyLamp.new()
var _on_floor: BodyLamp = BodyLamp.new()
var _clock: float = 0.0
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


## Stands him behind `ways` (the pictures of what is behind each arch, their feet on the floor) of a hall `long` px long.
func stand_behind(ways: Array[Sprite2D], long: float) -> void:
	passing = PassingScript.new(long)
	for arch in ways:
		var size: Vector2 = arch.texture.get_size()
		var paint := ShaderMaterial.new()
		paint.shader = SHADER
		paint.set_shader_parameter(&"walker", WALKER)
		paint.set_shader_parameter(&"flames", FLAMES)
		paint.set_shader_parameter(&"picture", size)
		paint.set_shader_parameter(&"sheet", WALKER.get_size())
		var seen := Sprite2D.new()
		seen.texture = arch.texture
		seen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		seen.transform = arch.transform
		seen.material = paint
		add_child(seen)
		_paints.append(paint)
		_arches.append(arch.position + Vector2(0.0, size.y * 0.5 * arch.scale.y))
	_shadow.texture = SHADOW
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow.centered = false
	_shadow.offset = Vector2(-SHADOW.get_width() * 0.5, 0.0)
	add_child(_shadow)
	for lamp: BodyLamp in [_in_arch, _on_floor]:
		lamp.tint = TINT
		lamp.flicker = 0.08
		lamp.level = 0.0
		add_child(lamp)
	_in_arch.reach = ARCH_REACH
	_in_arch.strength = ARCH_STRENGTH
	_in_arch.ground = Vector2(0.0, CANDLE_UP + FLOOR_DOWN)
	_on_floor.reach = FLOOR_REACH
	_on_floor.strength = FLOOR_STRENGTH
	visible = false


## `delta` seconds on.
func step(delta: float) -> void:
	passing.step(delta)
	_clock += delta
	visible = passing.walks
	if not passing.walks:
		return
	if passing.trod:
		_tread()
	var nearest: Vector2 = _nearest_arch(passing.along)
	var candle: float = passing.along + passing.way * CANDLE_AHEAD
	var lit_arch: Vector2 = _nearest_arch(candle)
	var light: float = 1.0 - smoothstep(LIGHT_WHOLE, LIGHT_FROM, absf(candle - lit_arch.x))
	_in_arch.position = Vector2(candle, lit_arch.y - CANDLE_UP)
	_in_arch.level = light
	_on_floor.position = Vector2(candle, lit_arch.y + FLOOR_DOWN)
	_on_floor.level = light
	_show_shadow(nearest)
	_show_him(light, lit_arch)


## How much of his light comes into the hall now (0 to 1), for tests and films.
func light() -> float:
	return _on_floor.level if visible else 0.0


## How dark his shadow lies on the floor now (0 to 1), for tests and films.
func shadow_dark() -> float:
	return _shadow.modulate.a if visible else 0.0


## A foot of his comes down: felt before he is seen.
func _tread() -> void:
	var at := Vector2(passing.along, _nearest_arch(passing.along).y)
	Gusts.blow(to_global(at), FELT)
	if say.is_valid():
		say.call(STEP_SOUND, to_global(at))
	if dust.is_valid():
		for i in DUST:
			dust.call(to_global(at + Vector2(_dice.randf_range(-DUST_ROUND, DUST_ROUND), _dice.randf_range(4.0, 90.0))), _dice.randf_range(DUST_HIGH.x, DUST_HIGH.y))


func _show_shadow(arch: Vector2) -> void:
	var off: float = (passing.along - arch.x) * passing.way
	_shadow.position = Vector2(passing.along, arch.y)
	_shadow.modulate.a = SHADOW_DARK * (1.0 - smoothstep(SHADOW_WHOLE, SHADOW_FROM, absf(off)))
	var side: float = lerpf(LIES_AHEAD, LIES_BEHIND, (off / SHADOW_FROM + 1.0) * 0.5) * passing.way
	# Drawn holding his candle to the west: it goes before him either way.
	_shadow.transform = Transform2D(Vector2(-passing.way * ART_PIXEL, 0.0), Vector2(side * ART_PIXEL, ART_PIXEL), _shadow.position)


func _show_him(light: float, lit_arch: Vector2) -> void:
	var foot_a: Vector2 = passing.foot(0)
	var foot_b: Vector2 = passing.foot(1)
	for i in _paints.size():
		var paint: ShaderMaterial = _paints[i]
		paint.set_shader_parameter(&"aside", (passing.along - _arches[i].x) / ART_PIXEL)
		paint.set_shader_parameter(&"way", passing.way)
		paint.set_shader_parameter(&"foot_a", Vector2(foot_a.x, foot_a.y * LIFTS) / ART_PIXEL)
		paint.set_shader_parameter(&"foot_b", Vector2(foot_b.x, foot_b.y * LIFTS) / ART_PIXEL)
		paint.set_shader_parameter(&"sinks", passing.sinks() * SINKS / ART_PIXEL)
		paint.set_shader_parameter(&"flame", fmod(_clock * FLAMES_A_SECOND, 8.0))
		paint.set_shader_parameter(&"glow", light if _arches[i] == lit_arch else 0.0)


func _nearest_arch(x: float) -> Vector2:
	var best: Vector2 = _arches[0]
	for arch in _arches:
		if absf(arch.x - x) < absf(best.x - x):
			best = arch
	return best
