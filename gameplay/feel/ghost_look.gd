extends Node
## The look of a ghost, a foe that got up again on its killer's side (`BodyView.is_ghost`; the Second Chance
## card, gameplay/ai/README.md, "Ghosts"): a dark see-through veil in the shape of the foe it was, its rim and eyes in its
## raiser's colour, hanging in the air with a torn hem (`ghost.gdshader`, one for every kind).
##
## - **Drawn from the body's state**, never from an event, so a machine that joins or a snapshot restored
##   draws it as it is: it rises (`spawn_share`: a light up through its wreck, then it is drawn out of it), flickers
##   in its last FLICKERS seconds (`ghost_left`) and goes up in motes (`ghost_shown`).
## - **Laid together first:** the body is made a canvas group on the rendering server, so all its parts are one
##   picture the shader reads; a ghost costs one such pass, its body's rect and a margin. Its eyes go in marked
##   (`ghost_eyes.gdshader`). What is drawn at a height of its own (a whip's line) is not in the group and keeps
##   its look; what tells about the body (its damage numbers, a possession's timer) is lifted out of it.
## - **It hangs behind:** `trail`, eased, from the way it goes, and kicked back by a cast that leaves.
##
## A ghost is one from when it is made until it is freed, so nothing is put back. Feel steps it once a frame over
## the bodies near the views. View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SpawnMotionScript := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
const SHADER: Shader = preload("res://gameplay/feel/ghost.gdshader")
const EYES_SHADER: Shader = preload("res://gameplay/feel/ghost_eyes.gdshader")

const VIEW_ONLY: bool = true

## How far a body reaches past the top of its hurt shape (px).
const HEAD: float = 6.0
## How far round its body it may draw (px): its motes' way up.
const MARGIN: float = 52.0
## How far it hangs behind (px for each px a second), at most, how fast it follows (shares a second), the kick
## of a cast (px) and how fast that ends (shares a second).
const TRAIL: float = 0.16
const TRAIL_MOST: float = 13.0
const TRAIL_RATE: float = 9.0
const KICK: float = 12.0
const KICK_ENDS: float = 3.5
## The seconds it flickers before it leaves, how fast at first and at the end (radians a second), and how
## much of it goes.
const FLICKERS: float = 2.0
const FLICKER_SLOW: float = 9.0
const FLICKER_FAST: float = 24.0
const FLICKER_DEPTH: float = 0.5


## One ghost it draws.
class Drawn:
	extends RefCounted
	var material := ShaderMaterial.new()
	var eyes_material := ShaderMaterial.new()
	var trail: Vector2 = Vector2.ZERO
	var kick: float = 0.0
	var winding: bool = false
	## How far its flicker has come (radians).
	var flicker: float = 0.0
	## Its eyes.
	var eyes: Array[CanvasItem] = []
	## Up already as its parts were last found.
	var up: bool = false

	func _init() -> void:
		material.shader = SHADER
		eyes_material.shader = EYES_SHADER


var _drawn: Dictionary[int, Drawn] = {}
var _ids: PackedInt32Array = PackedInt32Array()
var _clock: float = 0.0


func _init() -> void:
	_ids.resize(ActorsScript.ACTORS)
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(EYES_SHADER, ShaderWarmupScript.RECT)


## Draw every ghost of `actor_table` as it is now; with `near`, only its bodies. `delta`: the frame's seconds.
func step(actor_table: ActorsScript, near: NearBodiesScript = null, delta: float = 0.0) -> void:
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table == null:
		_drawn.clear()
		return
	_clock += delta
	var ids: PackedInt32Array = near.movers if near != null else _ids
	var count: int = near.mover_count if near != null else table.open_ids(_ids)
	var stepped: int = 0
	for n in count:
		var body := table.node_of(ids[n]) as Actor
		if body != null and body.seen.is_ghost and body.is_inside_tree():
			_step_body(table, body, delta)
			stepped += 1
	if _drawn.size() > stepped:
		_forget_gone()


## How many ghosts it draws, and what `body` is drawn through (null: it is none) (tests).
func count() -> int:
	return _drawn.size()


func material_of(body: Actor) -> ShaderMaterial:
	var drawn: Drawn = _drawn.get(body.get_instance_id())
	return drawn.material if drawn != null else null


func _step_body(table: ActorsView, body: Actor, delta: float) -> void:
	var key: int = body.get_instance_id()
	var drawn: Drawn = _drawn.get(key)
	var risen: float = body.seen.spawn_share()
	if drawn == null:
		drawn = Drawn.new()
		_drawn[key] = drawn
		_take(body, drawn, ProjectileManagerScript.ramp_light(table.ramp_of(body.id)))
	elif risen >= 1.0 and not drawn.up:
		# Looked through again once it is up: its looks were still being set up as it began.
		drawn.up = true
		_find_parts(body, drawn)
	_hang(body, drawn, delta)
	var paint: ShaderMaterial = drawn.material
	paint.set_shader_parameter(&"feet", body.seen.place_seen())
	paint.set_shader_parameter(&"risen", risen)
	paint.set_shader_parameter(&"gone", 1.0 - body.seen.ghost_shown())
	paint.set_shader_parameter(&"strength", _flicker(body, drawn, delta))
	paint.set_shader_parameter(&"trail", drawn.trail)
	paint.set_shader_parameter(&"clock", _clock)
	_mark_eyes(body, drawn)


## `drawn`'s eyes marked for the shader, coming apart with a body that vanishes (`fade_look.gd`). Eyes lifted over
## the dark (`Face.lift_eyes`) are drawn on their own, out of the group, so they are not marked. Written each
## frame: a hit's flash that ends puts an eye's own material back.
static func _mark_eyes(body: Actor, drawn: Drawn) -> void:
	var leaves: float = body.seen.ghost_shown()
	drawn.eyes_material.set_shader_parameter(&"shown", body.seen.fade_shown() / leaves if leaves > 0.0 else 0.0)
	var face: Face = body.face()
	var paint: RID = RID() if face != null and face.eyes_lifted() else drawn.eyes_material.get_rid()
	for item in drawn.eyes:
		if is_instance_valid(item) and (item.material == null or not item.material.has_meta(StaffForms.HIT_FLASH)):
			RenderingServer.canvas_item_set_material(item.get_canvas_item(), paint)


## `body` laid together and drawn through `drawn`'s own paint, in `light`.
func _take(body: Actor, drawn: Drawn, light: Color) -> void:
	drawn.material.set_shader_parameter(&"light", light)
	drawn.material.set_shader_parameter(&"tall", SpawnMotionScript.size_top(body) + HEAD)
	var item: RID = body.get_canvas_item()
	RenderingServer.canvas_item_set_canvas_group_mode(item, RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT, MARGIN, true, MARGIN)
	RenderingServer.canvas_item_set_material(item, drawn.material.get_rid())
	_find_parts(body, drawn)


static func _find_parts(body: Actor, drawn: Drawn) -> void:
	drawn.eyes.clear()
	for child in body.get_children():
		if child is DamageNumbers or child is PossessedLook:
			RenderingServer.canvas_item_set_z_index((child as CanvasItem).get_canvas_item(), 1)
	var face: Face = body.face()
	if face != null:
		_gather(face, drawn.eyes)


static func _gather(node: Node, eyes: Array[CanvasItem]) -> void:
	for child in node.get_children():
		var item := child as CanvasItem
		if item != null and item.material == null:
			eyes.append(item)
		_gather(child, eyes)


## How far it hangs behind the way it goes, eased.
static func _hang(body: Actor, drawn: Drawn, delta: float) -> void:
	var winding: bool = body.seen.is_telegraphing()
	if drawn.winding and not winding:
		drawn.kick = 1.0
	drawn.winding = winding
	drawn.kick = move_toward(drawn.kick, 0.0, KICK_ENDS * delta)
	var behind: Vector2 = -body.seen.velocity * TRAIL - body.seen.aim * KICK * drawn.kick
	drawn.trail = drawn.trail.lerp(behind.limit_length(TRAIL_MOST), 1.0 - exp(-delta * TRAIL_RATE))


## How much of it shows in its last seconds: a flicker that quickens, in and out of it eased.
static func _flicker(body: Actor, drawn: Drawn, delta: float) -> float:
	var near_end: float = clampf(1.0 - body.seen.ghost_left() / FLICKERS, 0.0, 1.0)
	if near_end <= 0.0:
		return 1.0
	drawn.flicker += delta * lerpf(FLICKER_SLOW, FLICKER_FAST, near_end)
	# It settles as it leaves, where the motes tell it.
	var settled: float = smoothstep(0.0, 0.3, 1.0 - body.seen.ghost_shown())
	return 1.0 - FLICKER_DEPTH * smoothstep(0.0, 0.15, near_end) * (1.0 - settled) * (0.5 - 0.5 * cos(drawn.flicker))


func _forget_gone() -> void:
	for key: int in _drawn.keys():
		var body := instance_from_id(key) as Actor
		if body == null or body.is_queued_for_deletion() or body.id == ActorsScript.NONE:
			_drawn.erase(key)
