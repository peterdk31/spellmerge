extends "res://gameplay/feel/spawn_motions/spawn_motion.gd"
## The motion `spring` (the Bound Three coming apart, content/bosses/bound_three/): a piece of a body that
## bursts is there at once, where that body stood (`Actor.called_from`), and leaps to its own place in an
## arc, turning over once, lands on its feet, gives in its knees and stands. With nobody it was called by it
## hops on the spot. Its mark on the floor says where it comes down. A continuous motion (`continuous`).
##
## Only the drawing of the body's direct drawn children is moved, as `rise`'s is (`shift_parts`): its root
## stays where it lands. Drawn from the share alone. View only.

## The share of the spawn it lands at, how high the leap goes (px), and how flat it is pressed as it lands
## (a share of its height).
const LANDS: float = 0.72
const HIGH: float = 64.0
const PRESSED: float = 0.24

## The bodies drawn (by instance id): how they were drawn off their place at the last cut (whole pixels,
## then degrees, then thousandths of their height).
var _drawn: Dictionary[int, PackedInt32Array] = {}


func continuous() -> bool:
	return true


func cue_share(_style: SpawnStyle) -> float:
	return LANDS


## How it is drawn at `share` of its spawn, from its feet's place: called from `from` (px from its place),
## turning about `middle`. The identity once it stands.
static func leap(share: float, from: Vector2, middle: Vector2) -> Transform2D:
	if share >= 1.0:
		return Transform2D.IDENTITY
	if share >= LANDS:
		# Down in its knees, then up with a small swing over.
		var left: float = 1.0 - (share - LANDS) / (1.0 - LANDS)
		var by: float = PRESSED * left * cos((1.0 - left) * PI * 1.5)
		return Transform2D(0.0, Vector2(1.0 + by * 0.6, 1.0 - by), 0.0, Vector2.ZERO)
	var t: float = share / LANDS
	var place: Vector2 = from * (1.0 - t) * (1.0 - t * 0.35) + Vector2.UP * HIGH * 4.0 * t * (1.0 - t)
	var way: float = -1.0 if from.x > 0.0 else 1.0
	var turn: float = way * TAU * smoothstep(0.0, 1.0, t)
	# It takes on its landing's press over the last of the fall, so nothing jumps.
	var press: float = PRESSED * smoothstep(0.9, 1.0, t)
	var pressed := Transform2D(0.0, Vector2(1.0 + press * 0.6, 1.0 - press), 0.0, Vector2.ZERO)
	return Transform2D(turn, place + middle - middle.rotated(turn)) * pressed


func apply(body: Actor, share: float, _style: SpawnStyle) -> void:
	var size: float = maxf(absf(body.seen.size), 0.01)
	var called: Vector2 = body.seen.called_from()
	var from: Vector2 = (called - body.global_position) / size if called.is_finite() else Vector2.ZERO
	var by: Transform2D = leap(share, from, body.body_offset / size)
	_drawn[body.get_instance_id()] = PackedInt32Array([roundi(by.origin.x), roundi(by.origin.y), roundi(rad_to_deg(by.get_rotation())), roundi(by.y.length() * 1000.0)])
	for i in body.get_child_count():
		var part := body.get_child(i) as Node2D
		if part != null and not part.top_level:
			RenderingServer.canvas_item_set_transform(part.get_canvas_item(), by * part.get_transform())


func put_back(key: int, body: Actor) -> void:
	if body != null:
		shift_parts(body, Vector2.ZERO)
	_drawn.erase(key)
	forget(key)


## How it drew `body` at its last cut (`_drawn`; empty: not drawn; tests).
func look_of(body: Actor) -> PackedInt32Array:
	return _drawn.get(body.get_instance_id(), PackedInt32Array())
