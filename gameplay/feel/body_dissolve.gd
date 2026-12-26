extends RefCounted
## One body drawn coming apart, and together again (`body_dissolve.gdshader`), whatever it is made of:
## every canvas item under it that has no material of its own is drawn through the shader, and one that has
## (a glow, a weapon a staff turned into) grows clear instead. A body of light (`SpiritBody`) comes apart in
## its own shader (`BodyPose.faded`), so it is left to it; its staff's pieces are not.
##
## Only the canvas items are written, on the rendering server, no member of a node, so the body's own look
## goes on under it and has its own back at `let_go`. `fade_look.gd` keeps one for each body that vanishes.
## View only.

const SpawnMotionScript := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
const SHADER: Shader = preload("res://gameplay/feel/body_dissolve.gdshader")

## The shader's numbers: how fast it eats, how much later the head goes than the feet, and half its torn
## edge's depth.
const EATS: float = 1.32
const HEAD_LAST: float = 0.85
const TORN: float = 0.225
## How far a body reaches past the top of its hurt shape (px).
const HEAD: float = 6.0

var material := ShaderMaterial.new()
## How far up from its feet the body reaches (world pixels).
var tall: float = 0.0
## Its items drawn through the shader, and those with a material of their own.
var _items: Array[CanvasItem] = []
var _own: Array[CanvasItem] = []


func _init() -> void:
	material.shader = SHADER


## When a point `up` (0 the feet, 1 the head) of a body has come loose: the share of the way gone at which
## the edge passes it.
static func freed_at(up: float) -> float:
	return (up * HEAD_LAST + TORN) / EATS


## Take what `body` is made of now (again when that may have changed).
func take(body: Actor) -> void:
	let_go()
	tall = SpawnMotionScript.size_top(body) + HEAD
	material.set_shader_parameter(&"tall", tall)
	_gather(body, false)


func _gather(node: Node, of_light: bool) -> void:
	for child in node.get_children():
		var item := child as CanvasItem
		if item != null:
			if item.material == null or item.material.has_meta(StaffForms.HIT_FLASH) or item.material.has_meta(ActorLook.PASSING):
				_items.append(item)
			elif not (of_light or item is SpiritBody):
				_own.append(item)
		_gather(child, of_light or child is SpiritBody)


## Draw it `gone` (0 to 1) of the way, standing at `feet`, its edge glowing in `light`.
func show(feet: Vector2, gone: float, clock: float, light: Color) -> void:
	material.set_shader_parameter(&"feet", feet)
	material.set_shader_parameter(&"gone", gone)
	material.set_shader_parameter(&"clock", clock)
	material.set_shader_parameter(&"light", light)
	var paint: RID = material.get_rid()
	# Written each frame: a hit's flash that ends puts the sprite's own material back.
	for item in _items:
		if is_instance_valid(item):
			RenderingServer.canvas_item_set_material(item.get_canvas_item(), paint)
	for item in _own:
		if is_instance_valid(item):
			var tint: Color = item.self_modulate
			tint.a *= 1.0 - smoothstep(0.0, 1.0, gone)
			RenderingServer.canvas_item_set_self_modulate(item.get_canvas_item(), tint)


## The body is drawn by its own look again.
func let_go() -> void:
	for item in _items:
		if is_instance_valid(item):
			RenderingServer.canvas_item_set_material(item.get_canvas_item(), item.material.get_rid() if item.material != null else RID())
			LitArt.again(item)
	for item in _own:
		if is_instance_valid(item):
			RenderingServer.canvas_item_set_self_modulate(item.get_canvas_item(), item.self_modulate)
	_items.clear()
	_own.clear()


## How many canvas items it draws through the shader, and how many it makes clear (tests).
func items() -> int:
	return _items.size()


func own_items() -> int:
	return _own.size()
