extends Node2D
## The look of the waves that run in over a shore (BJ1, docs/milestones/third-place.md; the tide area,
## gameplay/tide): one sprite a room whose wave is coming, drawn by `tide.gdshader` from the lanes'
## reaches. The foam runs up and stands where the wave will end; the wave comes in over it, and what is
## left of it thins away. Feel's own part, heard from `tide_told` and `tide_moved`.
##
## **On the game's time:** each frame moves a wave on by the frame's time, held between the time the
## tide last told and a tick past it, so it stands still in a hit stop and is drawn where it pushes.
## Once the wave is past, its last water thins on the frame's time alone.
##
## A room's sprite is made with its first wave and kept, hidden, between them: with no wave coming a
## frame costs a look at one count. Pure view: the simulation reads nothing here.

const EventsScript := preload("res://core/events/events.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/tide.gdshader")
## The longest tick (`SessionRules.sim_rate`), in seconds: how far a wave is drawn past the time told.
const TICK: float = 1.0 / 30.0
## Seconds the last water takes to thin once the wave is past (the shader's `leave`).
const LEAVE: float = RoomTide.LEAVE

## The bus (Feel's).
var events: EventsScript = null
## The waves' looks, by room, and how many are showing.
var _looks: Dictionary[int, Look] = {}
var _showing: int = 0
var _z: int = 0


## One room's wave as drawn.
class Look:
	extends RefCounted
	var sprite: Sprite2D = null
	var shading: ShaderMaterial = null
	var clock: float = 0.0
	var told: float = 0.0
	## When the wave is past, and when nothing of it is left.
	var past: float = 0.0
	var gone: float = 0.0


## Waves drawn at `z` (Feel's MARK_Z).
func _init(z: int) -> void:
	_z = z
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)


func _ready() -> void:
	if events == null:
		return
	ViewLater.hear(events.tide_told, _on_tide_told)
	ViewLater.hear(events.tide_moved, _on_tide_moved)
	ViewLater.hear(events.room_built, _on_room_built)


## How many waves are showing (for tests).
func showing() -> int:
	return _showing


## The look of room `room`'s wave, or null (for tests).
func look_of(room: int) -> Look:
	return _looks.get(room)


func step(real_delta: float) -> void:
	if _showing == 0:
		return
	for room: int in _looks:
		var look: Look = _looks[room]
		if not look.sprite.visible:
			continue
		look.clock = maxf(look.clock + real_delta, look.told)
		if look.told + TICK < look.past:
			look.clock = minf(look.clock, look.told + TICK)
		look.shading.set_shader_parameter(&"clock", look.clock)
		if look.clock >= look.gone:
			_hide(look)


func _hide(look: Look) -> void:
	if look.sprite.visible:
		look.sprite.visible = false
		_showing -= 1


## A new world: the last one's waves go with it.
func _on_room_built(_room_id: StringName, number: int, _layout_root: Node) -> void:
	if number != EventsScript.FIRST_ROOM:
		return
	for room: int in _looks:
		_hide(_looks[room])
		_looks[room].sprite.queue_free()
	_looks.clear()


func _on_tide_moved(room: int, seconds: float) -> void:
	var look: Look = _looks.get(room)
	if look != null:
		look.told = seconds


func _on_tide_told(room: int, tide: RoomTide, corner: Vector2, inland: Vector2, along: Vector2, reaches: PackedFloat32Array, seconds: float) -> void:
	var look: Look = _looks.get(room)
	if reaches.is_empty() and look != null:
		_hide(look)
	if tide == null or reaches.is_empty():
		return
	if look == null:
		look = _made()
		_looks[room] = look
	var most: float = 0.0
	for reach in reaches:
		most = maxf(most, reach)
	# The sprite's own way right is inland and its way down the shore, whichever side the sea is on.
	look.sprite.transform = Transform2D(inland, along, corner)
	look.sprite.region_rect = Rect2(0.0, 0.0, most, float(reaches.size() * RoomTide.CELL))
	# A texel a lane, read softly: one bent line, no steps.
	look.sprite.texture = ImageTexture.create_from_image(Image.create_from_data(reaches.size(), 1, false, Image.FORMAT_RF, reaches.to_byte_array()))
	look.clock = seconds
	look.told = seconds
	look.past = tide.warn + tide.seconds_past(most)
	look.gone = look.past + LEAVE
	look.shading.set_shader_parameter(&"clock", seconds)
	look.shading.set_shader_parameter(&"warn", tide.warn)
	look.shading.set_shader_parameter(&"speed", tide.speed)
	look.shading.set_shader_parameter(&"depth", tide.depth)
	look.shading.set_shader_parameter(&"past", look.past)
	look.shading.set_shader_parameter(&"leave", LEAVE)
	look.shading.set_shader_parameter(&"area", look.sprite.region_rect.size)
	if not look.sprite.visible:
		look.sprite.visible = true
		_showing += 1


func _made() -> Look:
	var look := Look.new()
	look.shading = ShaderMaterial.new()
	look.shading.shader = SHADER
	look.shading.set_shader_parameter(&"deep", Palette.shades_of(&"water")[0])
	look.shading.set_shader_parameter(&"water", Palette.shades_of(&"water")[1])
	look.shading.set_shader_parameter(&"light", Palette.shades_of(&"water")[2])
	look.shading.set_shader_parameter(&"foam", Palette.shades_of(&"bone")[2])
	look.sprite = Sprite2D.new()
	look.sprite.name = "Wave"
	look.sprite.centered = false
	look.sprite.region_enabled = true
	look.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	look.sprite.material = look.shading
	look.sprite.z_index = _z
	look.sprite.visible = false
	add_child(look.sprite)
	return look
