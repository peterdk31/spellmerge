extends RefCounted
## A body with no parts of its own to bury (`BodyPart.buried`) going into the ground and coming out of it (`BodyView.is_under`):
## a wizard's staff, a plain enemy. It twirls about its own axis, faster as it goes, and sinks past the floor's line,
## where it is cut; it bursts out the same way round, a hop over the floor before it stands. (A staff turns itself
## upright for it: `staff_look.gd`.)
##
## The cut is a rising spawn's (`spawn_motions/rise.gd`): the body's root is a clip parent, its mask everything over the
## line, and only the canvas items of its parts are moved, no node. `FadeLook` steps it after the hovering bodies are
## lifted (`LeapLook`), so one that hovers sinks from as high as it hangs. View only.

const SpawnMotionScript := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")

const VIEW_ONLY: bool = true
## The share of the way at which it starts to sink: until then it only turns, and its shadow draws in.
const SINKS_FROM: float = 0.25
const TWIRLS: float = 2.0
## How high it hops as it comes out (px), and how far under its feet its drawn shadow may reach.
const HOP: float = 7.0
const SHADOW_UNDER: float = 6.0
## Where the floor cuts it, under its feet, and how much taller it may stand than it lay (px).
const FLOOR: float = 1.0
const TALLER: float = 14.0


## One body it draws.
class Sinking:
	extends RefCounted
	var tall: float = 0.0
	var bottom: float = 0.0
	var parts: bool = false
	var was_gone: bool = false
	var shadows: Array[Node2D] = []


## How high a body hangs over the floor: (body: Actor) -> float px. Set by Feel (none: on it).
var lift_of: Callable = Callable()
var _drawn: Dictionary[int, Sinking] = {}


## `body`, on its way in or out, as its state says now.
func follow(body: Actor) -> void:
	var key: int = body.get_instance_id()
	var sinking: Sinking = _drawn.get(key)
	if sinking == null:
		sinking = Sinking.new()
		sinking.parts = has_parts(body)
		sinking.bottom = SpawnMotionScript.body_bottom(body)
		sinking.tall = SpawnMotionScript.body_height(body) + sinking.bottom + TALLER
		LeapLook.find_shadows(body, sinking.shadows)
		_drawn[key] = sinking
	if sinking.parts:
		return
	var shown: float = body.seen.fade_shown()
	sinking.was_gone = sinking.was_gone or body.seen.is_gone()
	var way: float = 1.0 - shown
	var sunk: float = smoothstep(SINKS_FROM, 1.0, way)
	var hop: float = HOP * sin(PI * smoothstep(0.35, 1.0, shown)) if sinking.was_gone else 0.0
	var size: float = maxf(absf(body.seen.size), 0.01)
	var by: float = lerpf(-_lift(body), sinking.tall, sunk) - hop
	body.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	place_parts(body, by / size, cos(way * way * TWIRLS * TAU))
	var shadow: float = 1.0 - smoothstep(0.0, SINKS_FROM, way)
	for item in sinking.shadows:
		if is_instance_valid(item):
			RenderingServer.canvas_item_set_transform(item.get_canvas_item(), item.get_transform().scaled_local(Vector2(shadow, shadow)))
	var item: RID = body.get_canvas_item()
	RenderingServer.canvas_item_clear(item)
	# The art may reach under its feet (a staff aimed down): the cut comes up to the floor as it turns, before it sinks.
	RenderingServer.canvas_item_add_rect(item, SpawnMotionScript.mask_rect(maxf(sinking.bottom, SHADOW_UNDER) * shadow + FLOOR, size), Color.WHITE)


## Every body whole again (or gone) has its own look back.
func step() -> void:
	for key: int in _drawn:
		var body := instance_from_id(key) as Actor
		if body == null or not body.is_inside_tree() or not body.seen.is_under():
			_let_go(key, body)
			# From the start again: a dictionary is not changed as it is walked.
			step()
			return


func _let_go(key: int, body: Actor) -> void:
	var sinking: Sinking = _drawn[key]
	_drawn.erase(key)
	if body == null or sinking.parts:
		return
	body.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
	RenderingServer.canvas_item_clear(body.get_canvas_item())
	body.queue_redraw()
	place_parts(body, -_lift(body) / maxf(absf(body.seen.size), 0.01), 1.0)
	for item in sinking.shadows:
		if is_instance_valid(item):
			RenderingServer.canvas_item_set_transform(item.get_canvas_item(), item.get_transform())


func _lift(body: Actor) -> float:
	return float(lift_of.call(body)) if lift_of.is_valid() else 0.0


## Each drawn child of `body` drawn `by` of its own px lower and `wide` times as wide about the body's axis (under 0:
## from behind).
static func place_parts(body: Actor, by: float, wide: float) -> void:
	var to := Transform2D(Vector2(wide, 0.0), Vector2(0.0, 1.0), Vector2(0.0, by))
	for i in body.get_child_count():
		var part := body.get_child(i) as Node2D
		if part != null and not part.top_level:
			RenderingServer.canvas_item_set_transform(part.get_canvas_item(), to * part.get_transform())


## Whether `node` has a part that buries itself (`BodyPart.buried`): a boss's. A living staff's loose parts do not.
static func has_parts(node: Node) -> bool:
	for child in node.get_children():
		var part := child as BodyPart
		if (part != null and part.buried > 0.0) or has_parts(child):
			return true
	return false


## How many bodies it draws now (tests).
func drawn() -> int:
	return _drawn.size()
