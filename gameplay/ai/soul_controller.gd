class_name SoulController
extends DecoyController
## A soul's controller (`Entities`, gameplay/ai/README.md, "Souls"; the owner, 2026-12-04): a pale ghost
## of a staff with a summoning sigil (`SigilBase.summons`), fighting for the one who holds it. It aims as
## a decoy does (`DecoyController`: the nearest foe it can see, looked for again every
## `AIBrain.RETARGET_TIME`), floats to its own spot beside its holder (`holder`, an actor id: its body
## read from the actor table each step; the spot one of `Entities.SOUL_SPOTS`) and holds its one
## staff's button (hand 0, the copy of its holder's staff) while its target is within that staff's next cast's reach and in a clear line: the Caster casts it at
## its own cooldown and mana. It winds up nothing an AI telegraphs (it is on the players' side, and
## nobody warns of it). Nothing here allocates per step.

## Its walk slows within this many pixels of its spot (so it settles there), and stops within
## `AIBrain.CLOSE_ENOUGH`.
const SETTLE: float = 24.0

## The actor id of the body it follows (its holder's), or NONE: then it stays where it is.
var holder: int = ActorsScript.NONE
## Where it floats from its holder's feet.
var spot: Vector2 = Vector2.ZERO


func think(actor: Actor, delta: float) -> void:
	super.think(actor, delta)
	actor.intent.move = _follow(actor)
	actor.intent.hold(0, _fires(actor))


## Its holder's body in play, or null.
func holder_body(actor: Actor) -> Node2D:
	if holder == ActorsScript.NONE or actor.actors == null or not actor.actors.is_open(holder):
		return null
	var body: Node2D = actor.actors.node_of(holder) as Node2D
	return body if body != null and TreeLater.in_play(body) else null


## The walk toward its spot by its holder: full speed while far, easing in over SETTLE, none once there
## (or with no holder in play).
func _follow(actor: Actor) -> Vector2:
	var body: Node2D = holder_body(actor)
	if body == null:
		return Vector2.ZERO
	var to: Vector2 = Actor.place_of(body) + spot - actor.place()
	var gap: float = to.length()
	if gap <= AIBrain.CLOSE_ENOUGH:
		return Vector2.ZERO
	return to / gap * minf(1.0, gap / SETTLE)


## True while its target is within its staff's next cast's reach of its body and in a clear line, and
## the staff can cast (its holder's copy, on hand 0).
func _fires(actor: Actor) -> bool:
	if target == null or actor.caster == null or actor.projectiles == null:
		return false
	var from: Vector2 = actor.place() + actor.body_offset
	var at: Vector2 = Actor.place_of(target)
	var reach: float = actor.caster.next_cast_reach(0)
	if reach <= 0.0 or from.distance_squared_to(at) > reach * reach:
		return false
	return AISight.line_clear(actor.projectiles, from, at)
