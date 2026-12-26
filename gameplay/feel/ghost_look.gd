extends Node
## The look of a ghost, a foe that got up again on its killer's side (`BodyView.is_ghost`; the Second Chance
## card, gameplay/ai/README.md, "Ghosts"): its own body drawn through `ghost.gdshader`, pale and see-through with its lines
## in its raiser's colour, its eyes lit in that colour. It comes up out of the ground where it fell
## (`spawn_share`) and fades as it leaves (`fade_shown`).
##
## Drawn from the body's state, never from an event, so a machine that joins or a snapshot restored
## draws it as it is. Every canvas item of the body that has no material of its own is drawn through the
## shader, written on the rendering server only; one with its own (a glow) is drawn thinner. What tells about the
## body (its damage numbers) is left as it is, and so is a hit's flash while it lasts. A ghost is one from when it is
## made until it is freed, so nothing is put back.
##
## Feel steps it once a frame over the bodies near the views. View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SpawnMotionScript := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
const SHADER: Shader = preload("res://gameplay/feel/ghost.gdshader")

const VIEW_ONLY: bool = true

## How much of an item with a material of its own shows.
const OWN_SHARE: float = 0.6
## How far a body reaches past the top of its hurt shape (px).
const HEAD: float = 6.0


## One ghost it draws.
class Drawn:
	extends RefCounted
	var body := ShaderMaterial.new()
	var eyes := ShaderMaterial.new()
	## Its items through the body's paint, those of its face, and those with a material of their own.
	var items: Array[CanvasItem] = []
	var face_items: Array[CanvasItem] = []
	var own: Array[CanvasItem] = []
	## Up already as its items were last found.
	var up: bool = false

	func _init() -> void:
		body.shader = SHADER
		eyes.shader = SHADER
		eyes.set_shader_parameter(&"eyes", 1.0)

	func paint(parameter: StringName, value: Variant) -> void:
		body.set_shader_parameter(parameter, value)
		eyes.set_shader_parameter(parameter, value)


var _drawn: Dictionary[int, Drawn] = {}
var _ids: PackedInt32Array = PackedInt32Array()
var _clock: float = 0.0


func _init() -> void:
	_ids.resize(ActorsScript.ACTORS)
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)


## Draw every ghost of `actor_table` as it is now; with `near`, only its bodies. `delta`: the frame's seconds.
func step(actor_table: ActorsScript, near: NearBodiesScript = null, delta: float = 0.0) -> void:
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table == null:
		_drawn.clear()
		return
	_clock += delta
	var ids: PackedInt32Array = near.movers if near != null else _ids
	var count: int = near.mover_count if near != null else table.open_ids(_ids)
	for n in count:
		var body := table.node_of(ids[n]) as Actor
		if body != null and body.seen.is_ghost and body.is_inside_tree():
			_step_body(table, body)
	if not _drawn.is_empty():
		_forget_gone()


## How many ghosts it draws (tests).
func count() -> int:
	return _drawn.size()


func _step_body(table: ActorsView, body: Actor) -> void:
	var key: int = body.get_instance_id()
	var drawn: Drawn = _drawn.get(key)
	var risen: float = body.seen.spawn_share()
	if drawn == null:
		drawn = Drawn.new()
		_drawn[key] = drawn
		var light: Color = ProjectileManagerScript.ramp_light(table.ramp_of(body.id))
		drawn.paint(&"light", light)
		drawn.paint(&"tall", SpawnMotionScript.size_top(body) + HEAD)
		_take(body, drawn)
		var face: Face = body.face()
		if face != null:
			face.restyle(-1, light)
	elif risen >= 1.0 and not drawn.up:
		# Looked through again once it is up: its looks were still being set up as it began.
		drawn.up = true
		_take(body, drawn)
	drawn.paint(&"feet", body.seen.place_seen())
	drawn.paint(&"risen", smoothstep(0.0, 1.0, risen))
	drawn.paint(&"shown", body.seen.fade_shown())
	drawn.paint(&"clock", _clock)
	_wear(drawn.items, drawn.body.get_rid())
	_wear(drawn.face_items, drawn.eyes.get_rid())
	var share: float = OWN_SHARE * body.seen.fade_shown() * risen
	for item in drawn.own:
		if is_instance_valid(item):
			var tint: Color = item.self_modulate
			tint.a *= share
			RenderingServer.canvas_item_set_self_modulate(item.get_canvas_item(), tint)


## `items` drawn through `paint`: written each frame, as a hit's flash that ends puts the sprite's own back.
static func _wear(items: Array[CanvasItem], paint: RID) -> void:
	for item in items:
		if is_instance_valid(item) and (item.material == null or not item.material.has_meta(StaffForms.HIT_FLASH)):
			RenderingServer.canvas_item_set_material(item.get_canvas_item(), paint)


static func _take(body: Actor, drawn: Drawn) -> void:
	drawn.items.clear()
	drawn.face_items.clear()
	drawn.own.clear()
	_gather(body, drawn, false)


static func _gather(node: Node, drawn: Drawn, of_face: bool) -> void:
	for child in node.get_children():
		if child is DamageNumbers or child is PossessedLook:
			continue
		var in_face: bool = of_face or child is Face
		var item := child as CanvasItem
		if item != null:
			if item.material != null and not (item.material.has_meta(StaffForms.HIT_FLASH) or item.material.has_meta(ActorLook.PASSING)):
				drawn.own.append(item)
			elif in_face:
				drawn.face_items.append(item)
			else:
				drawn.items.append(item)
		_gather(child, drawn, in_face)


func _forget_gone() -> void:
	for key: int in _drawn.keys():
		var body := instance_from_id(key) as Actor
		if body == null or body.is_queued_for_deletion() or body.id == ActorsScript.NONE:
			_drawn.erase(key)
