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

var _ids: PackedInt32Array = PackedInt32Array()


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


func step(actor_table: ActorsScript, near: NearBodiesScript = null) -> void:
	var table: ActorsView = actor_table.view if actor_table != null else null
	_begin_rings()
	if table != null:
		var ids: PackedInt32Array = near.ids if near != null else _ids
		var count: int = near.count if near != null else table.open_ids(_ids)
		for n in count:
			var body := table.node_of(ids[n]) as Actor
			if body == null or not body.is_inside_tree() or body.seen.is_gone():
				continue
			var t: float = through(body.seen.hover_left())
			if t > 0.0:
				_ring(body.seen.place_seen(), (body.seen.wall_radius() + PAD) * smoothstep(0.0, OPENS, t) * (1.0 - t * t), t, _tint_of(table, body))
	_end_rings()
