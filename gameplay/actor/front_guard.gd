class_name FrontGuard
extends ActorComponent
## Something a body carries before it that stops shots from its front, and only from there (the
## Pallbearer's slab, docs/milestones/graveyard.md): its sides and its back are open.
##
## - **What it stops:** the shots of other teams that come into the wedge `half_arc` degrees either
##   side of the body's aim, within `reach` of its middle (`Actor.body_offset`), each as a shield
##   stops one (`Projectiles.block_shot`), with no charges to spend. Only shots: a beam, a swing, a
##   slam or a pool is none and passes, as with every shield on a shot.
## - **It turns the body slowly:** the aim follows what the controller asks at `turn_speed` degrees a
##   second (`turned`), whoever drives the body, so walking round it works.
## - **It is put down to cast:** from the moment the body winds up a cast until `open_time` seconds
##   after the cast is over (or broken by a stagger), it is down and stops nothing. Going down and
##   coming up again each take `move_time`; it stops shots while it is more than half up.
##
## The aim and the clocks run at the body's pace: a chill slows them, a freeze holds them.
## Its look is a `TurnedPart` (`BodyView.guard_up`).

const ActorsScript := preload("res://core/actors/actors.gd")
## Up enough to stop a shot.
const STOPS_FROM: float = 0.5
## Shots further than this many steps from their closest to the body's middle are not looked at. That is
## counted to the middle, not to the reach: a shot just outside the reach that flies past it into the body
## in one step is up to about seven steps from the middle (a big shot; four for a bolt).
const STEPS_AHEAD: float = 10.0

## Degrees either side of the aim that it covers.
@export_range(0.0, 180.0) var half_arc: float = 60.0
## Pixels from the body's middle within which it meets a shot.
@export var reach: float = 18.0
## Degrees a second the body turns.
@export var turn_speed: float = 60.0
## Seconds it stays down after a cast, and seconds it takes to go down or come up.
@export var open_time: float = 1.0
@export var move_time: float = 0.3
## The cue shown where it stops a shot.
@export var block_cue: StringName = &"shield_block"

## How far up it is (1 up, 0 down), and the seconds it stays down yet.
var up: float = 1.0
var open_left: float = 0.0


## The aim after `delta` seconds of turning from `from` toward `wanted` (any length above 0).
func turned(from: Vector2, wanted: Vector2, delta: float) -> Vector2:
	var off: float = DMath.angle_to(from, wanted)
	var most: float = deg_to_rad(turn_speed) * delta * _pace()
	if absf(off) <= most:
		return wanted.normalized()
	return DMath.rotated(from, signf(off) * most).normalized()


## True while it stops shots.
func is_guarding() -> bool:
	return up > STOPS_FROM and not actor.is_down() and not actor.is_out_of_reach()


func step(delta: float) -> void:
	var paced: float = delta * _pace()
	if actor.caster != null and actor.caster.is_casting():
		open_left = open_time
	else:
		open_left = maxf(open_left - paced, 0.0)
	up = move_toward(up, 0.0 if open_left > 0.0 else 1.0, paced / maxf(move_time, 0.001))
	if is_guarding():
		_stop_shots(delta)


## The body grew or shrank by `factor` (`Actor.set_size`).
func scale_by(factor: float) -> void:
	reach *= factor


func at_rest() -> bool:
	return up >= 1.0 and open_left <= 0.0


func _pace() -> float:
	return actor.combat.own_pace(actor, actor.id) if actor.combat != null else 1.0


func _stop_shots(delta: float) -> void:
	if actor.projectiles == null or actor.id == ActorsScript.NONE:
		return
	var middle: Vector2 = actor.place() + actor.body_offset
	# Most steps no shot is near: the threat to a body is asked of a grid, the wedge of every shot.
	if actor.projectiles.threat(middle, reach, actor.team(), actor.id, delta * STEPS_AHEAD) < 0.0:
		return
	var arc: float = deg_to_rad(half_arc)
	for i in actor.projectiles.shots_in_wedge(actor.id, middle, actor.aim, 1, -arc, arc, reach, delta):
		var slot: int = actor.projectiles.guard_slots[i]
		var at: Vector2 = actor.projectiles.get_position_of(slot)
		if not _comes_from_front(at - middle, actor.projectiles.get_velocity_of(slot), actor.projectiles.get_radius_of(slot)):
			continue
		if actor.projectiles.block_shot(slot, actor.id, 0) and actor.events != null:
			actor.events.cue_shown.emit(actor.id, block_cue, at, (at - middle).normalized(), 0.0, Color.WHITE, 0)


## True when a shot `from` the body's middle, flying at `velocity`, meets the reach from the front: by
## where it comes in, since the next step of a fast one from behind already ends on the front side.
func _comes_from_front(from: Vector2, velocity: Vector2, radius: float) -> bool:
	var enters: Vector2 = from
	if from.length_squared() > reach * reach and not velocity.is_zero_approx():
		var way: Vector2 = velocity.normalized()
		var along: float = -from.dot(way)
		var across: float = (from + way * along).length()
		enters = from + way * (along - sqrt(maxf(reach * reach - across * across, 0.0)))
	if enters.is_zero_approx():
		return true
	return absf(DMath.angle_to(actor.aim, enters)) <= deg_to_rad(half_arc) + radius / maxf(reach, 1.0)
