class_name StormStrike
extends Node2D
## One strike from the sky, as a boss about lightning needs it (the Lightning Rod:
## docs/milestones/boss-lightning-rod.md, "The call"): a jagged channel that tapers, with a white core and an
## edge of Arc's lime, branches that die from their ends back, a return stroke, a thin blue after-image, arcs
## that run out over the floor, and the light it throws: each wet slate by itself, with hard shadows behind what
## stands in it.
##
## It is three draw calls while it lasts and none after: the bolt's mesh (made as it strikes, from its `key`, so
## a replay draws the same one), the floor arcs' mesh, and one quad of light. Over its life only `age` and the
## light's `strength` change. With the "Flashes" setting off (`flashes` false) nothing flashes: it glows, slowly.
##
## Drawn only: the strike's place, its warning and its hit are the cast's own.

const VIEW_ONLY: bool = true
const BOLT: Shader = preload("res://gameplay/feel/storm_bolt.gdshader")
const LIGHT: Shader = preload("res://gameplay/feel/storm_light.gdshader")

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
## With the marks: on the floor, under every body, wherever this node is in the room.
const FLOOR_Z: int = RoomBase.FLOOR_Z + 1
const AIR_Z: int = ProjectilesScript.DRAW_Z + 2
const SECONDS: float = 0.9
const SKY: float = 420.0
## Its kinds of line, as the shader knows them.
enum Line { CHANNEL, BRANCH, GLOW, FLOOR }
## What a line's width is written against (the shader's own two).
const WIDEST: float = 40.0
const FINEST: float = 4.0
## How far each half of a line strays from its middle, of its length, and how often it is halved.
const STRAY: float = 0.13
const HALVED: int = 6
const BRANCHES: int = 8
const FLOOR_ARCS: int = 9
## The floor is seen from above and in front: what lies on it is this much less tall.
const FLAT := Vector2(1.0, 0.8)
const GLOW_WIDE: float = 34.0
const MOST_STANDING: int = 8
## How far its light goes over the floor (world px).
const REACH: float = 230.0

## False: the "Flashes" setting is off.
var flashes: bool = true
var age: float = SECONDS

var _bolt: MeshInstance2D = null
var _floor: MeshInstance2D = null
var _light: MeshInstance2D = null
## Where the top of what it struck was as it struck, from its foot.
var _tip: Vector2 = Vector2.ZERO
var _dice := RandomNumberGenerator.new()
var _points := PackedVector2Array()
var _across := PackedVector2Array()
var _wide := PackedColorArray()
var _corners := PackedInt32Array()


func _init() -> void:
	_bolt = _mesh(AIR_Z, BOLT)
	_light = _mesh(FLOOR_Z, LIGHT)
	_light.mesh = _square(REACH)
	_floor = _mesh(FLOOR_Z, BOLT)


func _mesh(z: int, shader: Shader) -> MeshInstance2D:
	var made := MeshInstance2D.new()
	var how := ShaderMaterial.new()
	how.shader = shader
	made.material = how
	made.z_index = z
	made.visible = false
	add_child(made)
	return made


## A square `half` px each way round nothing, its UV 0 to 1.
static func _square(half: float) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## The floor it lights (`inside`, the world), and the size of its slates (zero: none), whose rows start at its
## corner.
func lies_on(inside: Rect2, slate: Vector2 = Vector2.ZERO) -> void:
	_set_light(&"inside", Vector4(inside.position.x, inside.position.y, inside.size.x, inside.size.y))
	_set_light(&"slate", slate)
	_set_light(&"slate_from", inside.position)


## Strike what stands at `foot` (the world) at its top, `tip` px from there, from the sky; `key` picks its shape.
## `standing`: what else stands in its light (xy its foot in the world, z half its width, w its height; the first
## MOST_STANDING).
func strike(foot: Vector2, tip: Vector2, key: int, standing: PackedVector4Array = PackedVector4Array()) -> void:
	global_position = foot
	_dice.seed = key
	var top := Vector2(_dice.randf_range(60.0, 130.0) * (1.0 if key % 2 == 0 else -1.0), -SKY) + tip
	_tip = tip
	_bolt.position = Vector2.ZERO
	_clear()
	var channel: PackedVector2Array = _jagged(top, tip, STRAY, HALVED)
	_ribbon(_every(channel, 4), GLOW_WIDE, GLOW_WIDE * 0.7, Line.GLOW)
	for i in BRANCHES:
		var from: int = roundi(channel.size() * _dice.randf_range(0.3, 0.92))
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var way: Vector2 = Vector2.DOWN.rotated(side * _dice.randf_range(0.45, 1.25))
		_branch(channel[mini(from, channel.size() - 1)], way, _dice.randf_range(46.0, 130.0), 1.15, 2)
	_ribbon(channel, 3.8, 2.0, Line.CHANNEL)
	_bolt.mesh = _made()
	_clear()
	for i in FLOOR_ARCS:
		var way := Vector2.from_angle((float(i) + _dice.randf_range(-0.45, 0.45)) / FLOOR_ARCS * TAU)
		var line: PackedVector2Array = _jagged(way * 4.0, way * _dice.randf_range(26.0, 96.0) * FLAT, 0.2, 5)
		_ribbon(line, 0.8, 0.1, Line.FLOOR)
		var from: int = roundi(line.size() * _dice.randf_range(0.3, 0.7))
		var fork: Vector2 = way.rotated(_dice.randf_range(0.5, 1.0) * (1.0 if i % 2 == 0 else -1.0))
		_ribbon(_jagged(line[from], line[from] + fork * _dice.randf_range(12.0, 30.0) * FLAT, 0.2, 3), 0.4, 0.1, Line.FLOOR)
	_floor.mesh = _made()
	var stands: Array[Vector4] = []
	for i in mini(standing.size(), MOST_STANDING):
		stands.append(standing[i] - Vector4(foot.x, foot.y, 0.0, 0.0))
	_set_light(&"standing", stands.size())
	stands.resize(MOST_STANDING)
	_set_light(&"stands", stands)
	_set_light(&"at", foot)
	_set_light(&"high", -tip.y)
	_set_light(&"reach", REACH)
	for one: MeshInstance2D in [_bolt, _floor]:
		(one.material as ShaderMaterial).set_shader_parameter(&"flash", 1.0 if flashes else 0.0)
	age = 0.0
	step(0.0)


## `delta` on. False once it is over.
func step(delta: float) -> bool:
	age += delta
	var on: bool = age < SECONDS
	_bolt.visible = on
	_floor.visible = on
	_light.visible = on
	if on:
		for one: MeshInstance2D in [_bolt, _floor]:
			(one.material as ShaderMaterial).set_shader_parameter(&"age", age)
		_set_light(&"strength", light())
	return on


## What it struck has moved: its top is now `tip` px from its foot, and the bolt stays on it.
func follow(tip: Vector2) -> void:
	_bolt.position = tip - _tip


## How bright it lights what is round it now (0 to 1): for its light on the floor, and for whoever lights the
## sky and the bodies by it.
func light() -> float:
	if age >= SECONDS:
		return 0.0
	if not flashes:
		return 0.5 * smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(0.35, SECONDS, age))
	var first: float = smoothstep(0.0, 0.035, age) * (1.0 - 0.45 * smoothstep(0.08, 0.13, age))
	return first * (1.0 - smoothstep(0.18, 0.75, age))


func _set_light(what: StringName, to: Variant) -> void:
	(_light.material as ShaderMaterial).set_shader_parameter(what, to)


func _branch(from: Vector2, way: Vector2, long: float, thick: float, forks: int) -> void:
	var line: PackedVector2Array = _jagged(from, from + way * long, 0.16, 4)
	_ribbon(line, thick, 0.15, Line.BRANCH)
	for i in forks:
		var at: Vector2 = line[roundi(line.size() * _dice.randf_range(0.35, 0.8))]
		_branch(at, way.rotated(_dice.randf_range(0.35, 0.8) * (1.0 if i % 2 == 0 else -1.0)), long * _dice.randf_range(0.3, 0.5), thick * 0.6, 0)


## A line from `from` to `to` halved again and again, each middle thrown aside.
func _jagged(from: Vector2, to: Vector2, stray: float, halved: int) -> PackedVector2Array:
	var line := PackedVector2Array([from, to])
	var far: float = from.distance_to(to) * stray
	for turn in halved:
		var finer := PackedVector2Array()
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			finer.append(a)
			finer.append(a.lerp(b, _dice.randf_range(0.35, 0.65)) + (b - a).orthogonal().normalized() * _dice.randf_range(-far, far))
		finer.append(to)
		line = finer
		far *= 0.55
	return line


static func _every(line: PackedVector2Array, nth: int) -> PackedVector2Array:
	var some := PackedVector2Array()
	for i in range(0, line.size() - 1, nth):
		some.append(line[i])
	some.append(line[line.size() - 1])
	return some


## Add a ribbon along `line`, its core `thick` half wide at its start and `thin` at its end.
func _ribbon(line: PackedVector2Array, thick: float, thin: float, kind: Line) -> void:
	var first: int = _points.size()
	var count: int = line.size()
	for i in count:
		var at: float = float(i) / float(count - 1)
		var half: float = lerpf(thick, thin, at)
		var drawn: float = half if kind == Line.GLOW else half * 1.35 + 1.2
		var way: Vector2 = (line[mini(i + 1, count - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()
		for side: float in [-1.0, 1.0]:
			_points.append(line[i] + way * drawn * side)
			_across.append(Vector2(at + 2.0 * float(kind), drawn * side))
			_wide.append(Color(half / (WIDEST if kind == Line.GLOW else FINEST), 0.0, 0.0))
		if i > 0:
			var c: int = first + i * 2
			_corners.append_array([c - 2, c - 1, c, c - 1, c + 1, c])


func _clear() -> void:
	_points.clear()
	_across.clear()
	_wide.clear()
	_corners.clear()


func _made() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_TEX_UV] = _across
	arrays[Mesh.ARRAY_COLOR] = _wide
	arrays[Mesh.ARRAY_INDEX] = _corners
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
