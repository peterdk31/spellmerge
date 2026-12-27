class_name StormWeather
extends Node2D
## The storm over a room that has one (`RoomBase.weather`, a `RoomWeather`; the castle's roof): laid on the room's
## layout as it is built, as its rim is (`rim_ruins.gd`), by `StormWeather.Laying`, which Feel holds.
##
## Two draw calls a room: a quad over the floor and past the walls (`storm_roof.gdshader`: slates, puddles, gutters,
## clouds) and the rain, one batch (`storm_rain.gdshader`). The processor only counts the time and tells both how bright
## a strike is (`step`), so a room out of view costs nothing drawn.
##
## With the "Flashes" setting off the sky and the rain never brighten: a strike glows at its own place alone.
## View only.

const VIEW_ONLY: bool = true
const RegistryScript := preload("res://core/registry/registry.gd")
const Batches := preload("res://core/projectiles/batches.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ROOF: Shader = preload("res://gameplay/feel/storm_roof.gdshader")
const RAIN: Shader = preload("res://gameplay/feel/storm_rain.gdshader")
const NODE: StringName = &"StormWeather"
const RAIN_Z: int = ProjectilesScript.DRAW_Z - 1
## How far past the room its sky goes: past the farthest view of its edge (px).
const SKY: float = 700.0
## How far past the room it rains.
const RAINS: float = 60.0
## A far lightning's seconds, and how bright it is.
const FAR_SECONDS: float = 1.0
const FAR_LIGHT: float = 0.8
## How fast its clouds tear open, and close again (shares a second).
const TEARS: float = 0.7
const CLOSES: float = 0.12
## Seconds until a far lightning answers as the clouds begin to tear.
const ANSWERS: float = 0.9
## How much more often its far lightnings come once it is wide open.
const OFTENER: float = 1.5
## The shaders' clock starts again after so long, before its steps grow coarse (s).
const CLOCK_MOST: float = 14400.0


## Lays the storm of each room built that has one, and steps those there are.
class Laying extends RefCounted:
	var registry: RegistryScript = null
	var _laid: Array[StormWeather] = []

	func bind(events: EventBus, from: RegistryScript) -> void:
		registry = from
		if events != null and not ViewLater.hears(events.room_built, _on_room_built):
			ViewLater.hear(events.room_built, _on_room_built)
			ViewLater.hear(events.piece_laid, _on_room_built)

	func _on_room_built(room_id: StringName, _number: int, layout_root: Node) -> void:
		var room: RoomBase = registry.get_resource(&"rooms", room_id) as RoomBase if registry != null else null
		if room != null and room.weather != null and layout_root is Node2D and not layout_root.has_node(NodePath(NODE)):
			var made := StormWeather.new()
			made.take(room.weather)
			layout_root.add_child(made)
			_laid.append(made)

	## `delta` real seconds on; `light` (0 to 1) is how bright a strike at `at` (the world) lights things now.
	## `torn` (0 to 1) is how far the clouds are to be torn open; `rings` what is crowed out over it (null: nothing).
	func step(delta: float, light: float, at: Vector2, flashes: bool, torn: float = 0.0, rings: StormRings = null) -> void:
		for n in range(_laid.size() - 1, -1, -1):
			if is_instance_valid(_laid[n]):
				_laid[n].step(delta, light, at, flashes, torn)
				_laid[n].ring(rings)
			else:
				_laid.remove_at(n)


var weather: RoomWeather = null
var _roof: ShaderMaterial = null
var _rain: ShaderMaterial = null
var _clock: float = 0.0
## How far the clouds have torn open now, and are to.
var _torn: float = 0.0
var _torn_to: float = 0.0
var _far_in: float = 0.0
## How strong the rings over it are now.
var _ringing: float = 0.0
var _far_age: float = FAR_SECONDS
var _dice: RandomNumberGenerator = FeelDice.made(0x5701)


func _init() -> void:
	name = NODE


func take(what: RoomWeather) -> void:
	weather = what
	_far_in = what.far_every.x
	var walls: Rect2 = what.walls_box
	_roof = _material(ROOF)
	_roof.set_shader_parameter(&"slates_box", _ends_of(what.floor_box))
	_roof.set_shader_parameter(&"walls_box", _ends_of(walls))
	_roof.set_shader_parameter(&"slate", what.slate)
	var puddles: Array[Vector4] = what.puddles.duplicate()
	_roof.set_shader_parameter(&"puddle_count", puddles.size())
	puddles.resize(RoomWeather.PUDDLES_MOST)
	_roof.set_shader_parameter(&"puddles", puddles)
	var skylights: Array[Vector4] = what.skylights.duplicate()
	_roof.set_shader_parameter(&"skylight_count", skylights.size())
	skylights.resize(RoomWeather.SKYLIGHTS_MOST)
	_roof.set_shader_parameter(&"skylights", skylights)
	var under := MeshInstance2D.new()
	under.mesh = _quad(walls.grow(SKY))
	under.material = _roof
	under.z_as_relative = false
	under.z_index = RoomBase.FLOOR_Z
	add_child(under)
	if what.drops > 0:
		var box: Rect2 = walls.grow(RAINS)
		_rain = _material(RAIN)
		_rain.set_shader_parameter(&"box", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
		var batch: MultiMesh = Batches.multimesh()
		batch.mesh = _quad(Rect2(-1.0, -1.0, 2.0, 2.0))
		batch.instance_count = what.drops
		for n in what.drops:
			batch.set_instance_transform_2d(n, Transform2D.IDENTITY)
		var rain := MultiMeshInstance2D.new()
		rain.multimesh = batch
		rain.material = _rain
		rain.z_as_relative = false
		rain.z_index = RAIN_Z
		add_child(rain)


## How far its clouds have torn open now (0 to 1).
func torn() -> float:
	return _torn


func step(delta: float, light: float, at: Vector2, flashes: bool, torn_to: float = 0.0) -> void:
	if torn_to > _torn_to:
		_far_in = ANSWERS
	_torn_to = torn_to
	_torn = move_toward(_torn, torn_to, delta * (TEARS if torn_to > _torn else CLOSES))
	if not flashes:
		light = 0.0
	_clock = fmod(_clock + delta, CLOCK_MOST)
	_far_age += delta
	if weather.far_every.y > 0.0 and flashes:
		_far_in -= delta * (1.0 + OFTENER * _torn)
		if _far_in <= 0.0:
			_far_in = _dice.randf_range(weather.far_every.x, weather.far_every.y)
			_far_age = 0.0
			_roof.set_shader_parameter(&"far_at", _far_place())
	_roof.set_shader_parameter(&"clock", _clock)
	_roof.set_shader_parameter(&"torn", smoothstep(0.0, 1.0, _torn))
	_roof.set_shader_parameter(&"flash", light)
	_roof.set_shader_parameter(&"flash_at", to_local(at))
	_roof.set_shader_parameter(&"far_flash", far_light())
	if _rain != null:
		_rain.set_shader_parameter(&"t", _clock)
		_rain.set_shader_parameter(&"lit", light)
		_rain.set_shader_parameter(&"wind", smoothstep(0.0, 1.0, _torn))


## Lays `rings` over it (null: none).
func ring(rings: StormRings) -> void:
	var strength: float = rings.strength() if rings != null else 0.0
	if strength == 0.0 and _ringing == 0.0:
		return
	_ringing = strength
	_ring_on(_roof, rings)
	if _rain != null:
		_ring_on(_rain, rings)


func _ring_on(material: ShaderMaterial, rings: StormRings) -> void:
	material.set_shader_parameter(&"rings", _ringing)
	if _ringing > 0.0:
		material.set_shader_parameter(&"ring_far", rings.far)
		material.set_shader_parameter(&"ring_at", to_local(rings.at))


## How bright the far lightning is now: it swells twice and dies.
func far_light() -> float:
	if _far_age >= FAR_SECONDS:
		return 0.0
	var on: float = _far_age / FAR_SECONDS
	return FAR_LIGHT * smoothstep(0.0, 0.12, on) * (1.0 - smoothstep(0.45, 1.0, on)) * (1.0 - 0.5 * smoothstep(0.12, 0.2, on) * (1.0 - smoothstep(0.24, 0.34, on)))


## Somewhere past the walls, near enough to be seen from the roof.
func _far_place() -> Vector2:
	var box: Rect2 = weather.walls_box
	var side: float = -1.0 if _dice.randf() < 0.5 else 1.0
	if _dice.randf() < 0.5:
		return Vector2(box.get_center().x + side * (box.size.x * 0.5 + 60.0), _dice.randf_range(box.position.y, box.end.y))
	return Vector2(_dice.randf_range(box.position.x, box.end.x), box.get_center().y + side * (box.size.y * 0.5 + 40.0))


static func _ends_of(box: Rect2) -> Vector4:
	return Vector4(box.position.x, box.position.y, box.end.x, box.end.y)


static func _material(shader: Shader) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = shader
	return made


static func _quad(box: Rect2) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
