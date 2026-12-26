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
## **The wet sand** it ran over is a second sprite (`wet_sand.gdshader`), in `wet_layer`, which whoever
## owns this adds under the ground cover, so the water the wave leaves lies over it; it gleams and dries
## on the frame's time alone, long after the wave is gone.
##
## A room's sprite is made with its first wave and kept, hidden, between them: with no wave coming a
## frame costs a look at one count. Pure view: the simulation reads nothing here.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/tide.gdshader")
const WET_SHADER: Shader = preload("res://gameplay/feel/wet_sand.gdshader")
## The longest tick (`SessionRules.sim_rate`), in seconds: how far a wave is drawn past the time told.
const TICK: float = 1.0 / 30.0
## Seconds the last water takes to thin once the wave is past (the shader's `leave`).
const LEAVE: float = RoomTide.LEAVE
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
## The cue of a wave that breaks on a body, and how big the smallest is taken to be (px).
const BREAKS: StringName = &"tide_breaks"
const LEAST: float = 8.0
## Seconds the wet sand takes to dry once the wave is past (its shader's `dry`).
const DRY: float = 12.0
## How dark the line the foam carries before it is, where the room's sea has one (`RoomSea.rim`).
const RIM_SHARE: float = 0.75

## The bus and the registry (Feel's).
var events: EventsScript = null
var registry: RegistryScript = null
## Plays a cue: (cue: StringName, actor: int, at: Vector2, way: Vector2, size: float). Set by Feel.
var play_cue: Callable = Callable()
## Washes the floor's marks away: (over: Rect2, world pixels), once a wave as its front is halfway. Set by Feel.
var wash: Callable = Callable()
## The waves' looks, by room, and how many are showing.
var _looks: Dictionary[int, Look] = {}
var _showing: int = 0
## How the sea of each room that has one of its own looks (`RoomBase.sea`), by room.
var _seas: Dictionary[int, RoomSea] = {}
var _z: int = 0
## The wet sands' layer, its owner's to add under the ground cover.
var wet_layer: Node2D = Node2D.new()
var _wet_showing: int = 0


## One room's wave as drawn.
class Look:
	extends RefCounted
	var sprite: Sprite2D = null
	var shading: ShaderMaterial = null
	var clock: float = 0.0
	var told: float = 0.0
	## The wave, and how far in it comes a lane: where it breaks on what stands in it.
	var tide: RoomTide = null
	var reaches: PackedFloat32Array = PackedFloat32Array()
	var inward: Transform2D = Transform2D.IDENTITY
	## The floor its lanes come over on the whole (the world), and when its front is halfway over that.
	var over: Rect2 = Rect2()
	var halfway: float = 0.0
	## When the wave is past, and when nothing of it is left.
	var past: float = 0.0
	var gone: float = 0.0
	## The wet sand it leaves, on a clock of its own from the wave's last telling.
	var wet: Sprite2D = null
	var wet_shading: ShaderMaterial = null
	var wet_clock: float = 0.0
	var wet_gone: float = 0.0


## Waves drawn at `z` (Feel's MARK_Z).
func _init(z: int) -> void:
	_z = z
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(WET_SHADER, ShaderWarmupScript.RECT)
	wet_layer.name = "WetSand"
	wet_layer.z_index = z


## A layer nobody added goes with this.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(wet_layer) and wet_layer.get_parent() == null:
		wet_layer.free()


func _ready() -> void:
	if events == null:
		return
	ViewLater.hear(events.tide_told, _on_tide_told)
	ViewLater.hear(events.tide_moved, _on_tide_moved)
	ViewLater.hear(events.room_built, _on_room_built)
	ViewLater.hear(events.piece_laid, _on_piece_laid)


## How many waves are showing (for tests).
func showing() -> int:
	return _showing


## The look of room `room`'s wave, or null (for tests).
func look_of(room: int) -> Look:
	return _looks.get(room)


func step(real_delta: float, table: ActorsView = null, near: NearBodiesScript = null) -> void:
	if _showing == 0 and _wet_showing == 0:
		return
	for room: int in _looks:
		var look: Look = _looks[room]
		_step_wet(look, real_delta)
		if not look.sprite.visible:
			continue
		var was: float = look.clock
		look.clock = maxf(look.clock + real_delta, look.told)
		if look.told + TICK < look.past:
			look.clock = minf(look.clock, look.told + TICK)
		look.shading.set_shader_parameter(&"clock", look.clock)
		if table != null and near != null and look.clock > look.tide.warn and look.clock < look.past:
			_break_on(look, was, table, near)
		if was < look.halfway and look.clock >= look.halfway and wash.is_valid():
			wash.call(look.over)
		if look.clock >= look.gone:
			_hide(look)


## The wave of `look` came on since `was`: it breaks on each body its front met meanwhile (BREAKS), as big as
## that body is.
func _break_on(look: Look, was: float, table: ActorsView, near: NearBodiesScript) -> void:
	var from: float = look.tide.speed * (was - look.tide.warn)
	var to: float = look.tide.speed * (look.clock - look.tide.warn)
	for n in near.mover_count:
		var id: int = near.movers[n]
		var at: Vector2 = table.places[id]
		var inland: Vector2 = look.inward * at
		if inland.x <= from or inland.x > to or inland.y < 0.0:
			continue
		var lane: int = int(inland.y / float(RoomTide.CELL))
		if lane < look.reaches.size() and inland.x <= look.reaches[lane]:
			var body := table.node_of(id) as Actor
			play_cue.call(BREAKS, id, at, look.sprite.transform.x, maxf(body.seen.hurt_radius(), LEAST) if body != null else LEAST)


## The wet sand's frame: with the wave while there is one, on its own time once it is past.
func _step_wet(look: Look, real_delta: float) -> void:
	if not look.wet.visible:
		return
	look.wet_clock = look.clock if look.sprite.visible else look.wet_clock + real_delta
	look.wet_shading.set_shader_parameter(&"clock", look.wet_clock)
	if look.wet_clock >= look.wet_gone:
		_hide_wet(look)


func _hide_wet(look: Look) -> void:
	if look.wet.visible:
		look.wet.visible = false
		_wet_showing -= 1


func _hide(look: Look) -> void:
	if look.sprite.visible:
		look.sprite.visible = false
		_showing -= 1


## Room `number` is of the template `room_id`: its sea's look is kept for its waves.
func _on_piece_laid(room_id: StringName, number: int, _layout_root: Node) -> void:
	var room: RoomBase = registry.get_resource(&"rooms", room_id) as RoomBase if registry != null else null
	if room != null and room.sea != null:
		_seas[number] = room.sea
	else:
		_seas.erase(number)


## A new world: the last one's waves go with it.
func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		_seas.clear()
	_on_piece_laid(room_id, number, layout_root)
	if number != EventsScript.FIRST_ROOM:
		return
	for room: int in _looks:
		_hide(_looks[room])
		_hide_wet(_looks[room])
		_looks[room].sprite.queue_free()
		_looks[room].wet.queue_free()
	_looks.clear()


func _on_tide_moved(room: int, seconds: float) -> void:
	var look: Look = _looks.get(room)
	if look != null:
		look.told = seconds


func _on_tide_told(room: int, tide: RoomTide, corner: Vector2, inland: Vector2, along: Vector2, reaches: PackedFloat32Array, seconds: float) -> void:
	var look: Look = _looks.get(room)
	if reaches.is_empty() and look != null:
		_hide(look)
		_hide_wet(look)
	if tide == null or reaches.is_empty():
		return
	if look == null:
		look = _made(_seas.get(room))
		_looks[room] = look
	var most: float = 0.0
	var all: float = 0.0
	for reach in reaches:
		most = maxf(most, reach)
		all += reach
	# The sprite's own way right is inland and its way down the shore, whichever side the sea is on.
	look.sprite.transform = Transform2D(inland, along, corner)
	look.sprite.region_rect = Rect2(0.0, 0.0, most, float(reaches.size() * RoomTide.CELL))
	# A texel a lane, read softly: one bent line, no steps.
	look.sprite.texture = ImageTexture.create_from_image(Image.create_from_data(reaches.size(), 1, false, Image.FORMAT_RF, reaches.to_byte_array()))
	look.clock = seconds
	look.told = seconds
	look.tide = tide
	look.reaches = reaches
	look.inward = look.sprite.transform.affine_inverse()
	look.past = tide.warn + tide.seconds_past(most)
	look.gone = look.past + LEAVE
	# A lane before a wall is short: as far as they come on the whole.
	var far: float = all / float(reaches.size())
	look.over = look.sprite.transform * Rect2(0.0, 0.0, far, look.sprite.region_rect.size.y)
	look.halfway = tide.warn + far * 0.5 / tide.speed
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
	_wet(look, tide)


## The wet sand of the wave just told, in the wave's own place and lanes.
func _wet(look: Look, tide: RoomTide) -> void:
	look.wet.transform = look.sprite.transform
	look.wet.region_rect = look.sprite.region_rect
	look.wet.texture = look.sprite.texture
	look.wet_clock = look.clock
	# Dry before the sea comes again, whatever that sea's time.
	var dry: float = minf(DRY, tide.every - tide.spread)
	look.wet_gone = look.past + dry
	look.wet_shading.set_shader_parameter(&"clock", look.clock)
	look.wet_shading.set_shader_parameter(&"warn", tide.warn)
	look.wet_shading.set_shader_parameter(&"speed", tide.speed)
	look.wet_shading.set_shader_parameter(&"past", look.past)
	look.wet_shading.set_shader_parameter(&"dry", dry)
	look.wet_shading.set_shader_parameter(&"area", look.wet.region_rect.size)
	if not look.wet.visible:
		look.wet.visible = true
		_wet_showing += 1


## A room's look, in the colours of its `sea` (null: the palette's water).
func _made(sea: RoomSea) -> Look:
	var look := Look.new()
	look.shading = ShaderMaterial.new()
	look.shading.shader = SHADER
	look.shading.set_shader_parameter(&"deep", sea.deep if sea != null else Palette.shades_of(&"water")[0])
	look.shading.set_shader_parameter(&"water", sea.shallow if sea != null else Palette.shades_of(&"water")[1])
	look.shading.set_shader_parameter(&"light", sea.thin if sea != null else Palette.shades_of(&"water")[2])
	look.shading.set_shader_parameter(&"foam", sea.foam if sea != null else Palette.shades_of(&"bone")[2])
	look.shading.set_shader_parameter(&"rim", Color(sea.rim, RIM_SHARE) if sea != null else Color(0.0, 0.0, 0.0, 0.0))
	look.sprite = Sprite2D.new()
	look.sprite.name = "Wave"
	look.sprite.centered = false
	look.sprite.region_enabled = true
	look.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	look.sprite.material = look.shading
	look.sprite.z_index = _z
	look.sprite.visible = false
	add_child(look.sprite)
	look.wet_shading = ShaderMaterial.new()
	look.wet_shading.shader = WET_SHADER
	look.wet = Sprite2D.new()
	look.wet.name = "Wet"
	look.wet.centered = false
	look.wet.region_enabled = true
	look.wet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	look.wet.material = look.wet_shading
	look.wet.visible = false
	wet_layer.add_child(look.wet)
	return look
