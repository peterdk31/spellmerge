class_name SoulStorm
extends BodyPart
## Everybody a body ever swallowed, out of it at last as it dies (docs/milestones/wizard-boss.md, "He dies"): eyes by the
## hundred on a turning storm right across the room, the light they come out with, two rings of it over the floor, rags of
## what held them, and at the end what is left, fallen on the floor (`left`).
##
## A part of a body with a burial (`EnemyBase.burial`, `BossBurial`), in its stages: light in `LEAKS`, the storm from
## `BURSTS` on, `left` falls in `FALLS`. Until then there is nothing of it to see.
##
## Where each of them is, the shaders work out from the seconds alone (`soul_storm.gdshaderinc`), so it costs a uniform a
## frame. Drawn only; its dice are fixed.

const BatchesScript := preload("res://core/projectiles/batches.gd")
const EYES: Shader = preload("res://gameplay/actor/soul_storm_eyes.gdshader")
const TAILS: Shader = preload("res://gameplay/actor/soul_storm_tails.gdshader")
const LIGHT: Shader = preload("res://gameplay/actor/soul_storm_light.gdshader")

const LEAKS: StringName = &"leaks"
const BURSTS: StringName = &"bursts"
const FALLS: StringName = &"falls"

## The spiral's arms, and how far beside one they go (radians).
const ARMS: int = 5
const BESIDE: float = 0.30
## The first come out so long before the burst, the most in it, the last so long after (s).
const FIRST: float = 1.0
const MOST: float = 1.1
const LAST: float = 1.9
## The pieces of a ribbon.
const RIBBON: int = 10
## How large the light's rectangle is (px), and how far it reaches as it leaks and as it bursts.
const LIT: Vector2 = Vector2(1200.0, 760.0)
const LEAKS_FAR: float = 210.0
const BURSTS_FAR: float = 480.0
## Seconds after the burst's start its light is strongest, and gone.
const BRIGHT: float = 0.7
const DARK: float = 2.8
## How strong it is before the burst.
const LEAK_POWER: float = 0.55
## From how high what is left comes down (px), and how far it swings.
const DROPS: float = 62.0
const FLUTTERS: float = 0.22

@export var eyes_many: int = 190
@export var rags: int = 40
## What is left of the body, and where it comes to lie, from the body's feet (px).
@export var left: Texture2D = null
@export var left_at: Vector2 = Vector2(-8.0, -20.0)
## From the storm's middle down to the floor (px).
@export var floor_under: float = 44.0
## The body's lamp, brighter as its light breaks out (null: none), and by how much.
@export var lamp: BodyLamp = null
@export var lamp_by: float = 2.6

var _eyes: MultiMeshInstance2D = null
var _tails: MultiMeshInstance2D = null
var _light: Sprite2D = null
var _left: Sprite2D = null


## Its shaders are compiled before the first room (`ShaderWarmup`).
static func warm(want: Callable, batch: int, rect: int) -> void:
	want.call(EYES, batch)
	want.call(TAILS, batch)
	want.call(LIGHT, rect)


func _ready() -> void:
	z_index = SpiritBody.LIT_Z
	_light = Sprite2D.new()
	_light.name = "Light"
	_light.texture = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	# By its corner: half of one pixel, scaled so, would be half of the whole.
	_light.centered = false
	_light.position = LIT * -0.5
	_light.scale = LIT
	_light.material = _shaded(LIGHT)
	(_light.material as ShaderMaterial).set_shader_parameter(&"size", LIT)
	(_light.material as ShaderMaterial).set_shader_parameter(&"floor_under", floor_under)
	add_child(_light)
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	_tails = _batch("Tails", _ribbon(), eyes_many, TAILS)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_eyes = _batch("Eyes", quad, eyes_many + rags, EYES)
	for i in eyes_many + rags:
		var rag: bool = i >= eyes_many
		var arm: float = TAU * float(i % ARMS) / float(ARMS) + dice.randf_range(-BESIDE, BESIDE)
		if rag:
			arm = dice.randf() * TAU
		# Most of them at once, a few before and after.
		var when: float = lerpf(0.0, MOST, sqrt(dice.randf()))
		if rag:
			when = dice.randf_range(0.1, 0.9)
		elif i < eyes_many / 12:
			when = dice.randf_range(-FIRST, 0.0)
		elif i < eyes_many / 6:
			when = dice.randf_range(MOST, LAST)
		var own := Color(arm, when, dice.randf_range(0.6, 1.5), dice.randf() * (0.83 if rag else 1.0))
		_eyes.multimesh.set_instance_transform_2d(i, Transform2D.IDENTITY)
		_eyes.multimesh.set_instance_custom_data(i, own)
		_eyes.multimesh.set_instance_color(i, Color.BLACK if rag else Color.WHITE)
		if not rag:
			_tails.multimesh.set_instance_transform_2d(i, Transform2D.IDENTITY)
			_tails.multimesh.set_instance_custom_data(i, own)
	if left != null:
		_left = Sprite2D.new()
		_left.name = "Left"
		_left.texture = left
		_left.scale = Vector2.ONE / float(ArtDetail.of(left))
		_left.visible = false
		add_child(_left)
		move_child(_left, 0)
	_show(false)


static func _shaded(shader: Shader) -> ShaderMaterial:
	var shade := ShaderMaterial.new()
	shade.shader = shader
	return shade


func _batch(called: String, mesh: Mesh, many: int, shader: Shader) -> MultiMeshInstance2D:
	var batch := MultiMeshInstance2D.new()
	batch.name = called
	batch.multimesh = BatchesScript.multimesh()
	batch.multimesh.use_colors = true
	batch.multimesh.use_custom_data = true
	batch.multimesh.mesh = mesh
	batch.multimesh.instance_count = many
	batch.material = _shaded(shader)
	add_child(batch)
	return batch


## A ribbon: x from its head (0) to its end (1), y its two sides (-1, 1).
static func _ribbon() -> ArrayMesh:
	var points := PackedVector2Array()
	for i in RIBBON + 1:
		var along: float = float(i) / float(RIBBON)
		points.append(Vector2(along, -1.0))
		points.append(Vector2(along, 1.0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return mesh


func _show(on: bool) -> void:
	_eyes.visible = on
	_tails.visible = on
	_light.visible = on


func has_picture() -> bool:
	return false


func depart() -> PartLeaving:
	return PartLeaving.new()


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	if _eyes == null or body.passage == null or not body.passage.goes_down():
		return
	var burst: EntranceStage = body.passage.stage(BURSTS)
	if burst == null:
		return
	var since: float = body.into - burst.from
	var leaks: float = smoothstep(0.0, 1.0, body.passage.share(LEAKS, body.into))
	_show(leaks > 0.0)
	(_eyes.material as ShaderMaterial).set_shader_parameter(&"into", since)
	(_tails.material as ShaderMaterial).set_shader_parameter(&"into", since)
	var bright: float = smoothstep(0.0, BRIGHT, since)
	var power: float = lerpf(LEAK_POWER * leaks, 1.0, bright) * (1.0 - smoothstep(BRIGHT, DARK, since))
	var shade := _light.material as ShaderMaterial
	shade.set_shader_parameter(&"power", power)
	shade.set_shader_parameter(&"far", lerpf(LEAKS_FAR * leaks, BURSTS_FAR, bright) + 1.0)
	shade.set_shader_parameter(&"into", since)
	shade.set_shader_parameter(&"clock", body.into)
	if lamp != null:
		# The storm's light, and the last of its own as it goes dark.
		lamp.level = lerpf(1.0, lamp_by, power) * lerpf(0.35, 1.0, maxf(power, 1.0 - bright))
	if _left != null:
		_drop(body.passage.share(FALLS, body.into))


## What is left, `share` of its way down: it swings as cloth does, and lies still.
func _drop(share: float) -> void:
	_left.visible = share > 0.0
	_left.modulate.a = smoothstep(0.0, 0.3, share)
	var down: float = 1.0 - (1.0 - share) * (1.0 - share)
	var swing: float = FLUTTERS * sin(share * 7.0) * (1.0 - share)
	_left.rotation = swing
	_left.position = left_at + Vector2(swing * 40.0, floor_under - DROPS * (1.0 - down))
