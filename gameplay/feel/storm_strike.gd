class_name StormStrike
extends Node2D
## One strike from the sky, as a boss about lightning needs it (the Lightning Rod:
## docs/milestones/boss-lightning-rod.md, "The call"): a jagged channel that tapers, with a white core and an
## edge of Arc's lime, branches that die from their ends back, a return stroke, a thin blue after-image, arcs
## that run out over the floor, and the light it throws: each wet slate by itself, with hard shadows behind what
## stands in it. Behind what it struck a halo bursts, and slates jump off the roof round its foot.
##
## It is five draw calls while it lasts and none after: the halo, the slates, the bolt's mesh (made from its `key`, so a replay draws
## the same one, and ahead of the strike: `prepare`), the floor arcs' mesh, and one quad of light. Over its life only `age` and the
## light's `strength` change. With the "Flashes" setting off (`flashes` false) nothing flashes: it glows, slowly.
##
## Drawn only: the strike's place, its warning and its hit are the cast's own.

const VIEW_ONLY: bool = true
const BOLT: Shader = preload("res://gameplay/feel/storm_bolt.gdshader")
const LIGHT: Shader = preload("res://gameplay/feel/storm_light.gdshader")

const HALO: Shader = preload("res://gameplay/feel/storm_halo.gdshader")
const SLATES: Shader = preload("res://gameplay/feel/storm_slates.gdshader")

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
## With the marks: on the floor, under every body, wherever this node is in the room.
const FLOOR_Z: int = RoomBase.FLOOR_Z + 1
const AIR_Z: int = ProjectilesScript.DRAW_Z + 2
const SECONDS: float = 0.9
const SKY: float = 420.0
## How much farther up the channel goes on, plain: past the top of the farthest view.
const ABOVE: float = 1100.0
## Its kinds of line, as the shader knows them.
enum Line { CHANNEL, BRANCH, GLOW, FLOOR }
## What a line's width is written against (the shader's own two).
const WIDEST: float = 80.0
const FINEST: float = 14.0
## The seconds a bolt's times are written against (the shader's own); how fast it comes down and runs over the
## floor (px a second), and when its branches and its floor arcs die, at their roots and at their ends.
const LAST: float = 0.7
const COMES: float = 10000.0
const RUNS: float = 1400.0
const BRANCH_DIES := Vector2(0.32, 0.18)
const ARC_DIES := Vector2(0.62, 0.42)
## How far each half of a line strays from its middle, of its length, and how often it is halved.
const STRAY: float = 0.13
const HALVED: int = 6
const BRANCHES: int = 11
const FLOOR_ARCS: int = 13
## Half the channel's width in the sky and where it strikes: the thickest thing of its fight.
const CHANNEL_WIDE := Vector2(9.5, 6.0)
const BRANCH_WIDE: float = 3.0
## The seconds the bolt stands whole, what it struck dark before it, and how long that takes to go.
const HELD: float = 0.14
const HELD_GOES: float = 0.16
## Half the halo (world px), and how many slates jump.
const HALO_REACH: float = 150.0
const JUMPING: int = 26
## The floor is seen from above and in front: what lies on it is this much less tall.
const FLAT := Vector2(1.0, 0.8)
const GLOW_WIDE: float = 72.0
const MOST_STANDING: int = 8
## How far its light goes over the floor (world px).
const REACH: float = 320.0

## False: the "Flashes" setting is off.
var flashes: bool = true
var age: float = SECONDS

var _bolt: MeshInstance2D = null
var _floor: MeshInstance2D = null
var _light: MeshInstance2D = null
var _halo: MeshInstance2D = null
var _slates: MeshInstance2D = null
## The floor has slates to throw.
var _slated: bool = false
## What `prepare` made (the bolt, the floor's arcs) and of which key: drawn from the next strike on.
var _next_bolt: ArrayMesh = null
var _next_floor: ArrayMesh = null
var _key: int = 0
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
	_halo = _mesh(FLOOR_Z, HALO)
	_halo.mesh = _square(HALO_REACH)
	_tell(_halo, &"reach", HALO_REACH)
	_slates = _mesh(AIR_Z, SLATES)
	_slates.mesh = _jumping()


func _mesh(z: int, shader: Shader) -> MeshInstance2D:
	var made := MeshInstance2D.new()
	var how := ShaderMaterial.new()
	how.shader = shader
	made.material = how
	made.z_index = z
	made.z_as_relative = false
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


## The slates that jump, each a small quad that knows its own way (`storm_slates.gdshader`).
static func _jumping() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = JUMPING
	var points := PackedVector2Array()
	var ways := PackedVector2Array()
	var hows := PackedColorArray()
	var corners := PackedInt32Array()
	for i in JUMPING:
		var half := Vector2(dice.randf_range(2.5, 6.0), dice.randf_range(2.0, 4.5))
		var way: Vector2 = Vector2.from_angle((float(i) + dice.randf()) / JUMPING * TAU) * dice.randf_range(50.0, 170.0) * FLAT
		var how := Color(dice.randf_range(0.4, 1.0), dice.randf(), dice.randf(), dice.randf())
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(0.8, 1), Vector2(-0.8, 1)] as Array[Vector2]:
			points.append(corner * half)
			ways.append(way)
			hows.append(how)
		corners.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	return _mesh_of(points, ways, hows, corners)


## The floor it lights (`inside`, the world; no size: all there is), and the size of its slates (zero: none), whose
## rows start at `slates_from`.
func lies_on(inside: Rect2, slate: Vector2 = Vector2.ZERO, slates_from: Vector2 = inside.position) -> void:
	_set_light(&"inside", Vector4(inside.position.x, inside.position.y, inside.size.x, inside.size.y))
	_set_light(&"slate", slate)
	_slated = slate.x > 0.0
	_set_light(&"slate_from", slates_from)


## Make the bolt of `key` now, so that nothing is made as it strikes: while its caster still winds up. Its shape
## is its key's alone, wherever it strikes. A bolt still on screen stays as it is.
func prepare(key: int) -> void:
	_key = key
	_dice.seed = key
	var top := Vector2(_dice.randf_range(60.0, 130.0) * (1.0 if key % 2 == 0 else -1.0), -SKY)
	_clear()
	var channel: PackedVector2Array = _jagged(top, Vector2.ZERO, STRAY, HALVED)
	_ribbon(_every(channel, 4), GLOW_WIDE, GLOW_WIDE * 0.7, Line.GLOW, 0.0, COMES, Vector2(LAST, LAST))
	for i in BRANCHES:
		var from: int = roundi(channel.size() * _dice.randf_range(0.3, 0.92))
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var way: Vector2 = Vector2.DOWN.rotated(side * _dice.randf_range(0.45, 1.25))
		_branch(channel[mini(from, channel.size() - 1)], way, _dice.randf_range(70.0, 210.0), BRANCH_WIDE, 3, _along(channel, from) / COMES, BRANCH_DIES)
	_ribbon(channel, CHANNEL_WIDE.x, CHANNEL_WIDE.y, Line.CHANNEL, 0.0, COMES, Vector2(LAST, LAST))
	var high: PackedVector2Array = _jagged(top + Vector2(top.x * 0.4, -ABOVE), top, STRAY * 0.4, HALVED)
	# There from the first moment on: the bolt is seen to come from `top`.
	_ribbon(_every(high, 4), GLOW_WIDE, GLOW_WIDE, Line.GLOW, 0.0, INF, Vector2(LAST, LAST))
	_ribbon(high, CHANNEL_WIDE.x, CHANNEL_WIDE.x, Line.CHANNEL, 0.0, INF, Vector2(LAST, LAST))
	_next_bolt = _made()
	_clear()
	var lands: float = _along(channel, channel.size() - 1) / COMES
	for i in FLOOR_ARCS:
		var way := Vector2.from_angle((float(i) + _dice.randf_range(-0.45, 0.45)) / FLOOR_ARCS * TAU)
		var line: PackedVector2Array = _jagged(way * 4.0, way * _dice.randf_range(50.0, 170.0) * FLAT, 0.2, 5)
		_ribbon(line, 2.0, 0.2, Line.FLOOR, lands, RUNS, ARC_DIES)
		var from: int = roundi(line.size() * _dice.randf_range(0.3, 0.7))
		var fork: Vector2 = way.rotated(_dice.randf_range(0.5, 1.0) * (1.0 if i % 2 == 0 else -1.0))
		_ribbon(_jagged(line[from], line[from] + fork * _dice.randf_range(22.0, 60.0) * FLAT, 0.2, 3), 1.0, 0.1, Line.FLOOR, lands + _along(line, from) / RUNS, RUNS, Vector2(_dies(line, from, ARC_DIES), ARC_DIES.y))
	_next_floor = _made()


## Strike what stands at `foot` (the world) at its top, `tip` px from there, from the sky; `key` picks its shape
## (`prepare` it before, or it is made now). `standing`: what else stands in its light (xy its foot in the world,
## z half its width, w its height; the first MOST_STANDING). One strike at a time: two that overlap need two of these.
func strike(foot: Vector2, tip: Vector2, key: int, standing: PackedVector4Array = PackedVector4Array()) -> void:
	if _next_bolt == null or key != _key:
		prepare(key)
	_bolt.mesh = _next_bolt
	_floor.mesh = _next_floor
	global_position = foot
	follow(tip)
	var stands: Array[Vector4] = []
	for i in mini(standing.size(), MOST_STANDING):
		stands.append(standing[i] - Vector4(foot.x, foot.y, 0.0, 0.0))
	_set_light(&"standing", stands.size())
	stands.resize(MOST_STANDING)
	_set_light(&"stands", stands)
	_set_light(&"at", foot)
	_set_light(&"high", -tip.y)
	_set_light(&"reach", REACH)
	_tell(_bolt, &"flash", 1.0 if flashes else 0.0)
	_tell(_floor, &"flash", 1.0 if flashes else 0.0)
	_tell(_halo, &"turned", float(key % 63) * 0.1)
	_tell(_bolt, &"line", foot.y)
	_tell(_floor, &"line", foot.y)
	age = 0.0
	step(0.0)


## `delta` on. False once it is over.
func step(delta: float) -> bool:
	age += delta
	var on: bool = age < SECONDS
	_bolt.visible = on
	_floor.visible = on
	_light.visible = on
	_halo.visible = on
	_slates.visible = on and _slated
	if on:
		_tell(_halo, &"strength", light())
		_tell(_slates, &"age", age)
		_tell(_slates, &"lit", light())
		_tell(_bolt, &"age", age)
		_tell(_floor, &"age", age)
		_set_light(&"strength", light())
	return on


## What it struck has moved: its top is now `tip` px from its foot, and the bolt stays on it.
func follow(tip: Vector2) -> void:
	_bolt.position = tip
	_halo.position = tip * 0.6


## The top of what it struck, from its foot.
func tip() -> Vector2:
	return _bolt.position


## How bright it lights what is round it now (0 to 1): for its light on the floor, and for whoever lights the
## sky and the bodies by it.
func light() -> float:
	if age >= SECONDS:
		return 0.0
	if not flashes:
		return 0.5 * smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(0.35, SECONDS, age))
	var first: float = smoothstep(0.0, 0.035, age) * (1.0 - 0.45 * smoothstep(HELD, HELD + 0.05, age))
	return first * (1.0 - smoothstep(0.24, 0.8, age))


## How dark what it struck stands before it now (0 to 1): whole for the moment the bolt is held, never without flashes.
func darkens() -> float:
	if not flashes or age >= HELD + HELD_GOES:
		return 0.0
	return smoothstep(0.0, 0.02, age) * (1.0 - smoothstep(HELD, HELD + HELD_GOES, age))


func _set_light(what: StringName, to: Variant) -> void:
	_tell(_light, what, to)


func _tell(which: MeshInstance2D, what: StringName, to: Variant) -> void:
	(which.material as ShaderMaterial).set_shader_parameter(what, to)


## A branch and its own forks: it `comes` when the bolt reaches its root, and `dies` there (x) and at its end (y).
func _branch(from: Vector2, way: Vector2, long: float, thick: float, forks: int, comes: float, dies: Vector2) -> void:
	var line: PackedVector2Array = _jagged(from, from + way * long, 0.16, 4)
	_ribbon(line, thick, 0.15, Line.BRANCH, comes, COMES, dies)
	for i in forks:
		var root_at: int = roundi(line.size() * _dice.randf_range(0.35, 0.8))
		var turned: Vector2 = way.rotated(_dice.randf_range(0.35, 0.8) * (1.0 if i % 2 == 0 else -1.0))
		var root_dies: float = _dies(line, root_at, dies)
		_branch(line[root_at], turned, long * _dice.randf_range(0.3, 0.5), thick * 0.6, 0, comes + _along(line, root_at) / COMES, Vector2(root_dies, root_dies - 0.03))


## How far along `line` its point `at` is (px).
static func _along(line: PackedVector2Array, at: int) -> float:
	var far: float = 0.0
	for i in range(1, mini(at, line.size() - 1) + 1):
		far += line[i - 1].distance_to(line[i])
	return far


## When the point `at` of a line that dies at `dies` (its root, its end) does.
static func _dies(line: PackedVector2Array, at: int, dies: Vector2) -> float:
	return lerpf(dies.x, dies.y, float(at) / float(line.size() - 1))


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


## Add a ribbon along `line`, its core `thick` half wide at its start and `thin` at its end; it `comes` at its
## start, runs on at `speed`, and `dies` there (x) and at its end (y).
func _ribbon(line: PackedVector2Array, thick: float, thin: float, kind: Line, comes: float, speed: float, dies: Vector2) -> void:
	var first: int = _points.size()
	var reached: float = comes
	var count: int = line.size()
	for i in count:
		var at: float = float(i) / float(count - 1)
		var half: float = lerpf(thick, thin, at)
		if i > 0:
			reached += line[i - 1].distance_to(line[i]) / speed
		var drawn: float = half if kind == Line.GLOW else half * 1.35 + 1.2
		var way: Vector2 = (line[mini(i + 1, count - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()
		for side: float in [-1.0, 1.0]:
			_points.append(line[i] + way * drawn * side)
			_across.append(Vector2(float(kind), drawn * side))
			_wide.append(Color(half / (WIDEST if kind == Line.GLOW else FINEST), reached / LAST, _dies(line, i, dies) / LAST))
		if i > 0:
			var c: int = first + i * 2
			_corners.append_array([c - 2, c - 1, c, c - 1, c + 1, c])


func _clear() -> void:
	_points.clear()
	_across.clear()
	_wide.clear()
	_corners.clear()


func _made() -> ArrayMesh:
	return _mesh_of(_points, _across, _wide, _corners)


static func _mesh_of(points: PackedVector2Array, across: PackedVector2Array, colours: PackedColorArray, corners: PackedInt32Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = across
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = corners
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
