extends Sprite2D
## One fountain's pool as the view draws it (connected biomes CB11; the owner's redesign of
## 2026-12-08: "a rejuvenating pool with nice healing liquid"): a sunken stone basin set into the
## floor, an octagon with a carved rim, holding a teal-green liquid level with the floor, dark at its
## edge and lit from its middle, soft rings and a few bubbles in it, motes rising off it and a soft glow round it
## (`fountain_pool.gdshader`).
## Two sprites of one shader: this one the basin, on the floor under the bodies and lit by the room;
## its child `light` its light, added over the room's light at GLOW_Z (so it glows in a dark room).
## A room may bring a basin of its own in place of the cut stone (`lie_in`, `RoomBasin`): the liquid is the same.
## Made and stepped by `special_room_looks.gd`, from what `fountain_changed` says; view only, on real
## time, nothing in the game reads it.
##
## **Smooth** (docs/STYLE.md): it fades in as its room opens (`come`), and as it is drunk dry the
## level it shows (`shown`) runs to the level it holds (`wanted`) a little each frame, never more
## than DRAIN_STEP a frame at 60 fps, so the surface sinks, its light steps down and the glow and
## motes fade through every stage between, to a dim puddle in a dark, wet basin. Forgotten and not
## said again (its world gone), it fades out the way it came in (`going`), then is freed by its parent.

const SHADER: Shader = preload("res://gameplay/feel/fountain_pool.gdshader")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
## Its light is added just over the room's light, with the motes (under every spell and telegraph).
const GLOW_Z: int = SpectacleScript.MOTE_Z
## The margin round the pool's area the sprite covers (world units): the rim and its glow at the sides
## and foot, and the motes' rise over its top.
const SIDE: float = 22.0
const TOP: float = 30.0
## How far the shown level moves a frame at 60 fps (a share of full): at most DRAIN_STEP, and at least
## DRAIN_LEAST while it is off (an ease: quick for a big change, gentle as it settles).
const DRAIN_STEP: float = 0.02
const DRAIN_LEAST: float = 0.002
const DRAIN_EASE: float = 0.06
## Frames it takes to fade in, at 60 fps.
const COME_FRAMES: float = 12.0
## Frames it takes to come to rest, or to stir again, as the effects' row changes (`moving`), at 60 fps.
const REST_FRAMES: float = 30.0
## How much of its own light it adds where the room's dark leaves its basin (`RoomBase.ambient`): all of it up to DARK,
## BY_DAY of it from DAY on (a lamplit night lies between them).
const DARK: float = 0.5
const DAY: float = 0.75
const BY_DAY: float = 0.42

## The pool's area (world units), and the level it holds and shows (0 dry, 1 full).
var area: Rect2 = Rect2()
var wanted: float = 1.0
var shown: float = 1.0
## Frames come in, and its own clock (seconds).
var come_frames: float = 0.0
var clock: float = 0.0
## Forgotten (a -1 said): it goes unless said again by the next step.
var forgotten: bool = false
## Going (forgotten and not said again): it fades out, then `gone()`.
var going: bool = false
## Whether it moves (the effects' row, `EffectsQuality.floor_shimmer`), and how much it does now (0: at rest, 1).
var moving: bool = true
var stir: float = 1.0
## Its light: the glow, the shine and the motes, added over the room's light.
var light: Sprite2D = null
## Its two sprites' paints (the basin's, the light's), and the level and fade they were last given.
var _basin_paint: ShaderMaterial = null
var _light_paint: ShaderMaterial = null
var _painted_fill: float = -1.0
var _painted_come: float = -1.0
var _painted_stir: float = -1.0

static var _white: ImageTexture = null


func _init() -> void:
	centered = false
	# Under what its parent draws itself (keys, items), on the floor.
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture = _white_texture()
	_basin_paint = _paint_of(false)
	_light_paint = _paint_of(true)
	material = _basin_paint
	light = Sprite2D.new()
	light.name = "Light"
	light.centered = false
	light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	light.texture = texture
	light.material = _light_paint
	light.z_as_relative = false
	light.z_index = GLOW_Z
	add_child(light)


static func _paint_of(glow_layer: bool) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter(&"glow_layer", glow_layer)
	return paint


## A one-pixel white texture, made once and shared: the shader draws every pixel.
static func _white_texture() -> ImageTexture:
	if _white == null:
		var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(image)
	return _white


## It lies in `basin` as its room is laid (`mirror`, `PieceShape`'s); null: in the cut-stone basin.
func lie_in(basin: RoomBasin, mirror: int) -> void:
	_both(&"own_basin", basin != null)
	if basin == null:
		return
	_both(&"basin_art", basin.art)
	_both(&"basin_bed", basin.bed)
	_both(&"basin_size", basin.size())
	_both(&"basin_turn", float(mirror) if basin.turns else 0.0)
	_both(&"basin_deep", basin.deep)
	_both(&"basin_sinks", basin.sinks)


## It lies in a room as light as `ambient` (`RoomBase.ambient`): the darker, the more of its own light it adds.
func lie_under(ambient: float) -> void:
	_both(&"own_light", own_light_in(ambient))


static func own_light_in(ambient: float) -> float:
	return lerpf(1.0, BY_DAY, clampf(inverse_lerp(DARK, DAY, ambient), 0.0, 1.0))


## Say where it lies and what it holds (`left` of `most`); a new pool shows its level at once.
func say(at: Rect2, left: float, most: float, first: bool) -> void:
	area = Rect2(at.position.round(), at.size.round())
	wanted = share_of(left, most)
	if first:
		shown = wanted
		stir = 1.0 if moving else 0.0
	forgotten = false
	going = false
	position = area.position - Vector2(SIDE, TOP)
	scale = area.size + Vector2(SIDE * 2.0, TOP + SIDE)
	_both(&"box_size", scale)
	_both(&"pool_at", Vector2(SIDE, TOP))
	_both(&"pool_size", area.size)
	_paint()


## `frames` frames on (at 60 fps): it comes in, and its shown level runs toward the one it holds.
func step(frames: float, seconds: float) -> void:
	stir = move_toward(stir, 1.0 if moving else 0.0, frames / REST_FRAMES)
	clock += seconds * stir
	come_frames = maxf(come_frames - frames, 0.0) if going else minf(come_frames + frames, COME_FRAMES)
	shown = next_shown(shown, wanted, frames)
	_paint()


## The share of full a pool holding `left` of `most` is at.
static func share_of(left: float, most: float) -> float:
	return clampf(left / most, 0.0, 1.0) if most > 0.0 else 0.0


## The level shown `frames` frames after one at `from` that runs toward `to`: an ease, at most
## DRAIN_STEP and at least DRAIN_LEAST a frame, never past `to`.
static func next_shown(from: float, to: float, frames: float) -> float:
	var gap: float = to - from
	if absf(gap) <= 0.0:
		return to
	var move: float = clampf(absf(gap) * DRAIN_EASE, DRAIN_LEAST, DRAIN_STEP) * frames
	return to if move >= absf(gap) else from + signf(gap) * move


## How far it has come in (0 to 1).
func come() -> float:
	return clampf(come_frames / COME_FRAMES, 0.0, 1.0)


## True once it has faded out after it was let go.
func gone() -> bool:
	return going and come_frames <= 0.0


## How strong its glow is now (the shader's `strength`, before `own_light`) (0 when dry): they fade with its level, slower at first.
func glow() -> float:
	return shown * (1.6 - 0.6 * shown)


func _paint() -> void:
	if shown != _painted_fill:
		_painted_fill = shown
		_both(&"fill", shown)
	var faded: float = come()
	if faded != _painted_come:
		_painted_come = faded
		_both(&"come", faded)
	if stir != _painted_stir:
		_painted_stir = stir
		_both(&"stir", stir)
	_both(&"clock", clock)


## Uniform `key` set to `value` on both its sprites.
func _both(key: StringName, value: Variant) -> void:
	_basin_paint.set_shader_parameter(key, value)
	_light_paint.set_shader_parameter(key, value)
