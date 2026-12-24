extends "res://gameplay/feel/floor_rings.gd"
## The sign that a hover for a while (`Mover.hover_for`, a relic's) is about to end: over its last WARN
## seconds a ring lies on the floor under the body and closes on its feet as the time runs out, while
## the body itself dips and rises again (`LeapLook`, which asks `dip`). It warns, no more: over a pit the
## body falls. One that a relic it wears holds up anyway shows none. Drawn from the body's state
## (`BodyView.hover_left`), so a machine that joins sees it as it is. Feel steps it once a frame over the
## bodies near the views. View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")

## The seconds before its end the sign begins, how far past the body's footprint the ring opens, and
## the share of the sign it takes to open.
const WARN: float = 1.2
const PAD: float = 14.0
const OPENS: float = 0.2
## How much of its height the body dips by at the deepest, and how many times.
const DIP: float = 0.8
const DIPS: float = 3.0
## How fast a ring's size (pixels a second) and its shade (its time run, a second) may change: faster than
## the sign itself does, so only one cut short is eased by it.
const RING_SPEED: float = 240.0
const SHADE_SPEED: float = 5.0

var _ids: PackedInt32Array = PackedInt32Array()
## The hovering bodies (by instance id): the radius and the shade each one's ring was last drawn at, and
## the frame it was drawn in.
var _shown: Dictionary[int, Vector3] = {}
var _frame: int = 0
var _kept: int = 0


func _init() -> void:
	_ids.resize(ActorsScript.ACTORS)


## How far through its sign a hover with `left` seconds is: 0 before it, 1 at its end.
static func through(left: float) -> float:
	return clampf(1.0 - left / WARN, 0.0, 1.0)


## The share of its height a body is drawn at with `left` seconds of its hover: whole before the sign
## and at its end, dipping in between, deeper as the end comes.
static func dip(left: float) -> float:
	var t: float = through(left)
	return 1.0 - DIP * sqrt(t) * (0.5 - 0.5 * cos(t * DIPS * TAU))


## `delta`: the frame's seconds (a sign cut short closes over some frames).
func step(actor_table: ActorsScript, near: NearBodiesScript = null, delta: float = 0.0) -> void:
	var table: ActorsView = actor_table.view if actor_table != null else null
	_frame += 1
	_kept = 0
	_begin_rings()
	if table != null:
		var ids: PackedInt32Array = near.movers if near != null else _ids
		var count: int = near.mover_count if near != null else table.open_ids(_ids)
		for n in count:
			var body := table.node_of(ids[n]) as Actor
			if body != null and body.is_inside_tree():
				_step_body(table, body, delta)
	_end_rings()
	if _shown.size() > _kept:
		for key: int in _shown.keys():
			if int(_shown[key].z) != _frame:
				_shown.erase(key)


## `body`'s ring this frame: as its hover's time says, or, when that jumped (a relic put on, another
## hover begun, the body downed or gone), on its way there. One first seen is drawn as it is.
func _step_body(table: ActorsView, body: Actor, delta: float) -> void:
	var key: int = body.get_instance_id()
	var known: bool = _shown.has(key)
	var gone: bool = body.seen.is_gone()
	if not known and (gone or not body.seen.hovers()):
		return
	var t: float = 0.0 if gone else through(body.seen.hover_left())
	var ring := Vector2((body.seen.wall_radius() + PAD) * smoothstep(0.0, OPENS, t) * (1.0 - t * t), t)
	if known:
		var last: Vector3 = _shown[key]
		ring = Vector2(move_toward(last.x, ring.x, delta * RING_SPEED), move_toward(last.y, ring.y, delta * SHADE_SPEED))
	if ring.x > 0.0:
		_ring(body.seen.place_seen(), ring.x, ring.y, _tint_of(table, body))
	elif gone or not body.seen.hovers():
		return
	_shown[key] = Vector3(ring.x, ring.y, _frame)
	_kept += 1
