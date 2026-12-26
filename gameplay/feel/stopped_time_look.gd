extends Node2D
## What a player sees and hears of time standing still (`StoppedTime`, read off `ActorsView.stopped`; the
## Pocket Watch, the owner, 2026-12-26): a watch's face opens large and faint on the floor where it was
## stopped, the colour drains out of the enemies and all of theirs (one global, `time_drain`:
## core/display/time_drain.gdshaderinc), and dust hangs in the air. Over the last WARN seconds it ticks, and
## with each tick a part of the colour is back, so a foe is itself again as it moves; then the face opens on
## and fades and the dust falls.
##
## All of it follows from the time left, so a machine that joins sees it as it is; what it shows is eased, so
## a stop cut short (a new run) goes the same way, only at once begun. While no time stands still it does
## nothing at all. Feel steps it once a frame. View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const FACE_SHADER: Shader = preload("res://gameplay/feel/watch_face.gdshader")
const DRAINED_SHADER: Shader = preload("res://gameplay/feel/body_drained.gdshader")
const FACE_TEXTURE: Texture2D = preload("res://art/vfx/beam.svg")

const VIEW_ONLY: bool = true

const UNIFORM: StringName = &"time_drain"
const STANDS: StringName = &"stands"
## The sounds of its end: each tick, and time going on again (its start is the use's own cue).
const TICK_CUE: StringName = &"time_tick"
const GOES_CUE: StringName = &"time_goes_on"
## The seconds before its end it ticks, and how many times: a tick begins each part.
const WARN: float = 0.5
const TICKS: int = 3
## Seconds the colour takes to go, the face to open and to leave, and a tick's light to fade.
const DRAINS: float = 0.28
const OPENS: float = 0.35
const LEAVES: float = 0.45
const TICK_FADES: float = 0.14
## The most the drain changes a second: faster than it does by itself, so only one cut short is eased by it.
const DRAIN_SPEED: float = 8.0
## The face's radius, and how much smaller it begins and larger it ends.
const RADIUS: float = 104.0
const BEGINS: float = 0.72
const ENDS: float = 1.12
const EDGE: float = 4.0
## The third hand's turn: how far it comes round as the face opens to where it stands, and each tick's step.
const HAND_STANDS: float = -0.42
const HAND_COMES: float = 2.2
const HAND_STEP: float = 0.14
## How fast it turns from one tick's place to the next, radians a second.
const HAND_SPEED: float = 2.4
## The dust: how many specks, how far round, and how far they fall as time goes on.
const SPECKS: int = 90
const DUST_REACH: Vector2 = Vector2(300.0, 180.0)
const DUST_FALLS: float = 14.0
const DUST_COLOUR: Color = Color(0.86, 0.84, 0.90, 0.62)

## Plays a cue (Feel's): (cue, actor, at, way, size).
var play_cue: Callable = Callable()

## The dust's layer over the bodies (Feel's z), set before it enters the tree.
var air_z: int = 0

var _face: Sprite2D = null
var _paint: ShaderMaterial = null
var _dust: MultiMeshInstance2D = null
## The one material the drained bodies wear.
var _drained: ShaderMaterial = null
## The sprites wearing it, by instance id.
var _worn: Dictionary[int, bool] = {}
## The glow materials told that their body stands.
var _glowing: Array[ShaderMaterial] = []
var _was_left: float = 0.0
var _at: Vector2 = Vector2.ZERO
var _shown: bool = false
var _drain: float = 0.0
var _drain_set: float = 0.0
## The face's: how far it has opened, and the seconds since time went on again (its leaving).
var _open: float = 0.0
var _gone_for: float = 0.0
var _hand: float = HAND_STANDS
var _tick_light: float = 0.0
var _ticked: int = 0


func _ready() -> void:
	top_level = true
	ShaderWarmupScript.want(FACE_SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(DRAINED_SHADER, ShaderWarmupScript.RECT)
	_drained = ShaderMaterial.new()
	_drained.shader = DRAINED_SHADER
	_drained.set_meta(ActorLook.PASSING, true)
	_paint = ShaderMaterial.new()
	_paint.shader = FACE_SHADER
	_face = Sprite2D.new()
	_face.name = "Face"
	_face.texture = FACE_TEXTURE
	_face.centered = false
	_face.region_enabled = true
	_face.material = _paint
	_face.visible = false
	add_child(_face)
	var side: float = 2.0 * ceilf(RADIUS * ENDS + EDGE)
	_face.offset = Vector2(-side * 0.5, -side * 0.5)
	_face.region_rect = Rect2(0.0, 0.0, side, side)
	_paint.set_shader_parameter(&"side", side)
	_dust = _specks()
	_dust.z_as_relative = false
	_dust.z_index = air_z
	add_child(_dust)


func _exit_tree() -> void:
	_set_drain(0.0)


## How far the colour is gone with `left` of `whole` seconds left: it goes as time stops, and a part of it
## is back with each tick.
static func drain_at(left: float, whole: float) -> float:
	if left <= 0.0:
		return 0.0
	var going: float = smoothstep(0.0, DRAINS, whole - left)
	if left >= WARN:
		return going
	var part: float = (WARN - left) / WARN * float(TICKS)
	var back: float = (floorf(part) + smoothstep(0.0, 0.7, part - floorf(part))) / float(TICKS)
	return going * (1.0 - back)


## How many of its ticks have begun with `left` seconds left.
static func ticks_at(left: float) -> int:
	return clampi(floori((WARN - left) / WARN * float(TICKS)) + 1, 0, TICKS) if left < WARN else 0


## A frame of `delta` seconds; `near` the bodies near the views.
func step(actor_table: ActorsScript, near: NearBodiesScript, delta: float) -> void:
	var table: ActorsView = actor_table.view if actor_table != null else null
	var left: float = table.stopped.left if table != null else 0.0
	if left <= 0.0 and not _shown:
		return
	var whole: float = table.stopped.whole if left > 0.0 else 0.0
	if left > 0.0 and _shown and table.stopped.at != _at:
		# Stopped again somewhere else while the last face was leaving: it leaves first.
		_gone_for += delta
		if _gone_for >= LEAVES:
			_begin(table.stopped.at)
	elif left > 0.0 and (not _shown or left > _was_left):
		_begin(table.stopped.at)
	elif left <= 0.0 and _was_left > 0.0:
		_play(GOES_CUE)
	_was_left = left
	_tick_on(left, delta)
	_drain = move_toward(_drain, drain_at(left, whole), delta * DRAIN_SPEED)
	_set_drain(_drain)
	if left > 0.0:
		if table.stopped.at == _at:
			_gone_for = maxf(_gone_for - delta, 0.0)
			_open = minf(_open + delta / OPENS, 1.0)
		_drain_bodies(table, near)
	else:
		_gone_for += delta
		if _drain <= 0.0:
			_undress()
	if _gone_for >= LEAVES and _drain <= 0.0:
		_end()
		return
	_draw_face(delta)


## Time stopped at `at` (or stopped again, before the last stop had left the floor).
func _begin(at: Vector2) -> void:
	if not _shown or at != _at:
		_open = 0.0
		_gone_for = 0.0
		_hand = HAND_STANDS
	_shown = true
	_at = at
	_ticked = 0
	_face.position = at.round()
	_face.visible = true
	_dust.position = _face.position
	_dust.visible = true


func _end() -> void:
	_shown = false
	_open = 0.0
	_tick_light = 0.0
	_face.visible = false
	_dust.visible = false
	_undress()


## The drained bodies wear their own again: at no drain, so nothing is seen of it, and a wind-up's glow may
## come on at once.
func _undress() -> void:
	if _worn.is_empty() and _glowing.is_empty():
		return
	for id: int in _worn:
		var sprite := instance_from_id(id) as Sprite2D
		if sprite != null and sprite.material == _drained:
			sprite.material = null
			LitArt.again(sprite)
	_worn.clear()
	for glow in _glowing:
		glow.set_shader_parameter(STANDS, 0.0)
	_glowing.clear()


func _tick_on(left: float, delta: float) -> void:
	_tick_light = maxf(_tick_light - delta / TICK_FADES, 0.0)
	if left <= 0.0:
		return
	var ticks: int = ticks_at(left)
	if ticks > _ticked:
		_ticked = ticks
		_tick_light = 1.0
		_play(TICK_CUE)


func _play(cue: StringName) -> void:
	if play_cue.is_valid():
		play_cue.call(cue, ActorsScript.NONE, _at, Vector2.ZERO, 0.0)


## The face and the dust as they are now.
func _draw_face(delta: float) -> void:
	var opened: float = 1.0 - pow(1.0 - _open, 3.0)
	var leaving: float = clampf(_gone_for / LEAVES, 0.0, 1.0)
	var shown: float = smoothstep(0.0, 0.6, _open) * (1.0 - smoothstep(0.0, 1.0, leaving))
	_paint.set_shader_parameter(&"radius", RADIUS * (lerpf(BEGINS, 1.0, opened) + (ENDS - 1.0) * leaving * leaving))
	_paint.set_shader_parameter(&"shown", shown)
	_paint.set_shader_parameter(&"tick", _tick_light)
	_hand = move_toward(_hand, HAND_STANDS + HAND_STEP * float(_ticked), delta * HAND_SPEED)
	_paint.set_shader_parameter(&"hand", _hand - HAND_COMES * (1.0 - opened))
	_dust.position = _face.position + Vector2(0.0, DUST_FALLS * leaving * leaving - 6.0 * (1.0 - opened))
	_dust.modulate = Color(1.0, 1.0, 1.0, shown)


func _set_drain(to: float) -> void:
	if to != _drain_set:
		_drain_set = to
		RenderingServer.global_shader_parameter_set(UNIFORM, to)


## Every foe near the views wears the drained material: each sprite of its body with none of its own (one
## that has its own reads the drain in its shader), again after a flash took it off. One glowing in its
## wind-up keeps the glow's, told that it stands.
func _drain_bodies(table: ActorsView, near: NearBodiesScript) -> void:
	for n in near.mover_count:
		var body := table.node_of(near.movers[n]) as Actor
		if body == null or not body.is_inside_tree():
			continue
		var team: int = table.team_of(body.id)
		if team == ActorsScript.TEAM_WORLD or not table.stopped.stands(team):
			continue
		_wear(body)


func _wear(from: Node) -> void:
	for at in from.get_child_count():
		var child: Node = from.get_child(at)
		var sprite := child as Sprite2D
		if sprite != null and sprite.material == null and not sprite.use_parent_material:
			sprite.material = _drained
			_worn[sprite.get_instance_id()] = true
		elif sprite != null and sprite.material is ShaderMaterial and (sprite.material as ShaderMaterial).shader == ActorLook.SPRITE_SHADER:
			var glow := sprite.material as ShaderMaterial
			if not _glowing.has(glow):
				glow.set_shader_parameter(STANDS, 1.0)
				_glowing.append(glow)
		_wear(child)


## The dust: specks of an art pixel or two at places of their own, the same each time.
func _specks() -> MultiMeshInstance2D:
	var batch: MultiMesh = BatchesScript.multimesh()
	batch.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	batch.mesh = quad
	batch.instance_count = SPECKS
	for i in SPECKS:
		# Places spread evenly by the golden ratio, more of them near the middle.
		var far: float = sqrt((float(i) + 0.5) / float(SPECKS))
		var way := Vector2.from_angle(float(i) * 2.399963)
		var size: float = 1.0 if i % 3 == 0 else 0.5
		var place: Vector2 = (way * far * DUST_REACH * 2.0).round() * 0.5
		batch.set_instance_transform_2d(i, Transform2D(Vector2(size, 0.0), Vector2(0.0, size), place + Vector2(size, size) * 0.5))
		var colour: Color = DUST_COLOUR
		colour.a *= 0.45 + 0.55 * fposmod(float(i) * 0.618034, 1.0)
		batch.set_instance_color(i, colour)
	var node := MultiMeshInstance2D.new()
	node.name = "Dust"
	node.multimesh = batch
	node.visible = false
	return node


## How far the colour is gone as drawn, and whether anything of it shows (tests).
func drain() -> float:
	return _drain


func is_showing() -> bool:
	return _shown
