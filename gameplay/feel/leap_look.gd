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
## still orders the body by where it stands: its root is never moved, but over a prop (below). View only.
##
## **A body that hovers** (`Actor.hovers`) floats the same way: drawn HOVER pixels up,
## bobbing BOB either way over BOB_SECONDS on this look's own clock, each body at its own point of it.
## It eases up as its spawn ends, and one first seen standing is up already (a machine that joins, a
## body back near a view). Over a prop's ground (`Mover.over_props`) it is drawn over that prop: the
## world's y-sort is given its root as if it stood OVER pixels past its footprint lower
## (`DrawnPlaces.sort_lower`), its parts drawn where they were. It rises as its hover begins, dips as one
## for a while comes to its end (`HoverEndLook.dip`) and, once it hovers no more, sinks to the floor as
## smoothly as it rose.
##
## Nothing here allocates while bodies jump (its scratch of ids is made once; the dictionary of the
## bodies it drew grows only when a body first jumps; a body's drawn shadows are looked for once a
## jump, as it starts).

const ActorsScript := preload("res://core/actors/actors.gd")
const SpawnMotionScript := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const HoverEndLookScript := preload("res://gameplay/feel/hover_end_look.gd")

const VIEW_ONLY: bool = true

## How high a hovering body floats (pixels), its bob, and the seconds of one bob and of its rise.
const HOVER: float = 7.0
const BOB: float = 1.5
const BOB_SECONDS: float = 2.6
const RISE_SECONDS: float = 0.5
## How far past its footprint a hovering body over a prop is sorted: a cell, the deepest a prop's
## ground reaches up from the prop's own feet.
const OVER: float = 32.0
## How fast the share of its height a dip draws it at may change (a second): faster than any dip, so only a
## warning cut short (another hover begun, a relic put on or taken off) is eased by it.
const DIP_SPEED: float = 8.0

## The open ids, scratch.
var _ids: PackedInt32Array = PackedInt32Array()
## The bodies drawn in the air (by instance id) and how high each was last drawn (pixels).
var _drawn: Dictionary[int, float] = {}
## Each of those bodies' own drawn shadows (`LightSpot.DRAWN_SHADOW`), found as its jump starts.
var _shadows: Dictionary[int, Array] = {}
## The bodies that hover, or sink from it: how far each has risen (0 to 1; 0 while it spawns in), and
## this look's clock, in seconds.
var _risen: Dictionary[int, float] = {}
var _clock: float = 0.0
## The share of its height each of them was last drawn at (`HoverEndLook.dip`).
var _dips: Dictionary[int, float] = {}
## The frame each body of `_drawn` was last drawn in, and the frame's number.
var _drawn_at: Dictionary[int, int] = {}
var _frame: int = 0


func _init() -> void:
	_ids.resize(ActorsScript.ACTORS)


## Draw every body of `table` in the air as high as it is, and put back the bodies that landed; with
## `near`, only its bodies (Feel's: the bodies near the views, `near_bodies.gd`), the rest put back.
## `delta`: the frame's seconds (a hover's bob and rise).
func step(actor_table: ActorsScript, near: NearBodiesScript = null, delta: float = 0.0) -> void:
	_clock = fposmod(_clock + delta, BOB_SECONDS)
	_frame += 1
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	var up: int = 0
	var hovering: int = 0
	if table != null:
		var ids: PackedInt32Array = near.movers if near != null else _ids
		var count: int = near.mover_count if near != null else table.open_ids(_ids)
		for n in count:
			var body := table.node_of(ids[n]) as Actor
			# The jump as the body's view row has it (`Actor.seen`, perf plan T4-10d).
			if body == null:
				continue
			if body.seen.hovers():
				hovering += 1
				if body.seen.is_spawning():
					_risen[body.get_instance_id()] = 0.0
			elif _is_sinking(body):
				hovering += 1
			if not _is_up(body):
				continue
			up += 1
			var height: float = roundf(body.seen.air_height())
			var over: float = 0.0
			if body.seen.hovers() or _is_sinking(body):
				height += _hover_of(body, delta)
				over = body.seen.wall_radius() + OVER if body.seen.is_over_props() else 0.0
			_drawn[body.get_instance_id()] = height
			_drawn_at[body.get_instance_id()] = _frame
			_lift(body, height, over)
			table.drawn.sort_lower(ids[n], over)
	if _drawn.size() > up:
		_put_back(table)
	if _risen.size() > hovering:
		_forget_risen()


## Whether `body` hovered, hovers no more and has not sunk to the floor yet.
func _is_sinking(body: Actor) -> bool:
	return not body.seen.hovers() and _risen.get(body.get_instance_id(), 0.0) > 0.0


## Whether it draws `body` off the floor now: in the air, or hovering or sinking from it (from when it
## stands: its spawn is its style's to draw). One that falls as its hover ends sinks as it falls.
func _is_up(body: Actor) -> bool:
	return (body.seen.is_airborne() or (not body.seen.is_spawning() and (_is_sinking(body) or (body.seen.hovers() and not body.seen.is_falling())))) and body.is_inside_tree()


## How high `body` hovers now, `delta` seconds after its last frame.
func _hover_of(body: Actor, delta: float) -> float:
	var key: int = body.get_instance_id()
	# First seen, it is as far up as its hover is old.
	var risen: float = clampf(body.seen.hover_age() / RISE_SECONDS, 0.0, 1.0)
	if _risen.has(key):
		risen = move_toward(_risen[key], 1.0 if body.seen.hovers() else 0.0, delta / RISE_SECONDS)
	_risen[key] = risen
	var dip: float = HoverEndLookScript.dip(body.seen.hover_left())
	if _dips.has(key):
		dip = move_toward(_dips[key], dip, delta * DIP_SPEED)
	_dips[key] = dip
	var turn: float = _clock / BOB_SECONDS + fposmod(float(body.id) * 0.37, 1.0)
	return (HOVER + sin(turn * TAU) * BOB) * smoothstep(0.0, 1.0, risen) * dip


## How high the body `body` was last drawn (pixels; 0 on the floor), for tests.
func height_of(body: Actor) -> float:
	return _drawn.get(body.get_instance_id(), 0.0)


## How many bodies it draws in the air now (tests).
func drawn() -> int:
	return _drawn.size()


## The body's drawn parts `height` pixels up from where they are (`SpawnMotion.shift_parts`: each
## direct child's canvas item, as a rising spawn shifts them; never the root, which the world's
## y-sort orders by its own place), and its own drawn shadows (`LightSpot.DRAWN_SHADOW`, found as its
## jump starts) left on the floor, smaller the higher it is. With `over`, the root is sorted that many
## pixels lower (`step`), so its parts are drawn as many higher.
func _lift(body: Actor, height: float, over: float = 0.0) -> void:
	SpawnMotionScript.shift_parts(body, Vector2(0.0, -(height + over) / maxf(absf(body.seen.size), 0.01)))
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
		on_floor.origin += holder.get_global_transform().affine_inverse().basis_xform(Vector2(0.0, height + over)) if holder != null and shadow.get_parent() != body else Vector2(0.0, -over / maxf(absf(body.seen.size), 0.01))
		RenderingServer.canvas_item_set_transform(shadow.get_canvas_item(), on_floor)


## The drawn shadows under `node`, into `out`.
static func _find_shadows(node: Node, out: Array[Node2D]) -> void:
	for child: Node in node.get_children():
		if child is Node2D and child.is_in_group(LightSpot.DRAWN_SHADOW):
			out.append(child as Node2D)
		_find_shadows(child, out)


## Forget how far the bodies that are gone, or are no longer drawn here, had risen.
func _forget_risen() -> void:
	for key: int in _risen.keys():
		var body := instance_from_id(key) as Actor
		if body == null or (not _drawn.has(key) and not body.seen.is_spawning()):
			_risen.erase(key)
			_dips.erase(key)


## Every body drawn in the air that is in it no more (or went, or is far from every view) is drawn
## where it stands again.
func _put_back(table: ActorsView) -> void:
	for key: int in _drawn.keys():
		var body := instance_from_id(key) as Actor
		if _drawn_at[key] == _frame:
			continue
		if body != null and body.is_inside_tree():
			_lift(body, 0.0)
			if table != null and body.id != ActorsScript.NONE:
				table.drawn.sort_lower(body.id, 0.0)
		_drawn.erase(key)
		_drawn_at.erase(key)
		_shadows.erase(key)
		_risen.erase(key)
		_dips.erase(key)
