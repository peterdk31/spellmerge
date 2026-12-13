class_name LeapLook
extends RefCounted
## The look of a jump (a Leap, content/spells/carriers/leap/; the owner, 2026-11-30): a body in the
## air is drawn above its place on the floor, along the arc one gravity gives its jump
## (`Actor.air_height`, `AirRules`), drawn from its state, never only from the cast's events, so a
## machine that joins mid-jump draws it and a snapshot restored mid-jump shows it where it is. Its
## shadow stays on the floor and shrinks as it rises (`body_shadows.gd`, and here for a body's own
## drawn shadow). Feel steps it once a frame (`step`), after the frame's ticks have put every body's
## node where its row says (`Actor.show_places`), over the actor table's open bodies; a body whose
## jump is over (or that is gone) is drawn where it stands again.
##
## It moves only what is drawn: each of the body's direct drawn children is drawn `height` whole
## pixels up (its canvas item, re-set every frame, as a rising spawn's parts are:
## `spawn_motions/rise.gd`), no node's place touched, so nothing that reads where the body is (the
## simulation, the camera, the shadows, the cues at its feet) sees the lift, and the world's y-sort
## still orders the body by where it stands: its root is never moved. View only.
##
## Nothing here allocates while bodies jump (its scratch of ids is made once; the dictionary of the
## bodies it drew grows only when a body first jumps; a body's drawn shadows are looked for once a
## jump, as it starts).

const ActorsScript := preload("res://core/actors/actors.gd")
const SpawnMotionScript := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")

const VIEW_ONLY: bool = true

## The open ids, scratch.
var _ids: PackedInt32Array = PackedInt32Array()
## The bodies drawn in the air (by instance id) and how high each was last drawn (pixels).
var _drawn: Dictionary[int, float] = {}
## Each of those bodies' own drawn shadows (`LightSpot.DRAWN_SHADOW`), found as its jump starts.
var _shadows: Dictionary[int, Array] = {}


func _init() -> void:
	_ids.resize(ActorsScript.ACTORS)


## Draw every body of `table` in the air as high as it is, and put back the bodies that landed; with
## `near`, only its bodies (Feel's: the bodies near the views, `near_bodies.gd`), the rest put back.
func step(actor_table: ActorsScript, near: NearBodiesScript = null) -> void:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	var up: int = 0
	if table != null:
		var ids: PackedInt32Array = near.ids if near != null else _ids
		var count: int = near.count if near != null else table.open_ids(_ids)
		for n in count:
			var body := table.node_of(ids[n]) as Actor
			# The jump as the body's view row has it (`Actor.seen`, perf plan T4-10d).
			if body == null or not body.seen.is_airborne() or not body.is_inside_tree():
				continue
			up += 1
			var height: float = roundf(body.seen.air_height())
			_drawn[body.get_instance_id()] = height
			_lift(body, height)
	if _drawn.size() > up:
		_put_back()


## How high the body `body` was last drawn (pixels; 0 on the floor), for tests.
func height_of(body: Actor) -> float:
	return _drawn.get(body.get_instance_id(), 0.0)


## How many bodies it draws in the air now (tests).
func drawn() -> int:
	return _drawn.size()


## The body's drawn parts `height` pixels up from where they are (`SpawnMotion.shift_parts`: each
## direct child's canvas item, as a rising spawn shifts them; never the root, which the world's
## y-sort orders by its own place), and its own drawn shadows (`LightSpot.DRAWN_SHADOW`, found as its
## jump starts) left on the floor, smaller the higher it is.
func _lift(body: Actor, height: float) -> void:
	SpawnMotionScript.shift_parts(body, Vector2(0.0, -height / maxf(absf(body.seen.size), 0.01)))
	var key: int = body.get_instance_id()
	if not _shadows.has(key):
		var found: Array[Node2D] = []
		_find_shadows(body, found)
		_shadows[key] = found
	var share: float = AirRules.shadow_share(height)
	for shadow: Node2D in _shadows[key]:
		if not is_instance_valid(shadow) or not shadow.is_inside_tree():
			continue
		var holder := shadow.get_parent() as Node2D
		var on_floor: Transform2D = shadow.get_transform().scaled_local(Vector2(share, share))
		# Back down by what its body's parts are up, in its parent's own space. A shadow that is
		# itself a direct child of the body was shifted up just above: this sets it again.
		on_floor.origin += holder.get_global_transform().affine_inverse().basis_xform(Vector2(0.0, height)) if holder != null and shadow.get_parent() != body else Vector2.ZERO
		RenderingServer.canvas_item_set_transform(shadow.get_canvas_item(), on_floor)


## The drawn shadows under `node`, into `out`.
static func _find_shadows(node: Node, out: Array[Node2D]) -> void:
	for child: Node in node.get_children():
		if child is Node2D and child.is_in_group(LightSpot.DRAWN_SHADOW):
			out.append(child as Node2D)
		_find_shadows(child, out)


## Every body drawn in the air that is in it no more (or went) is drawn where it stands again.
func _put_back() -> void:
	for key: int in _drawn.keys():
		var body := instance_from_id(key) as Actor
		if body != null and body.seen.is_airborne() and body.is_inside_tree():
			continue
		if body != null and body.is_inside_tree():
			_lift(body, 0.0)
		_drawn.erase(key)
		_shadows.erase(key)
