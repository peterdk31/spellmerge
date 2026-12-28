class_name FrontGuard
extends ActorComponent
## Something a body carries before it that stops shots from its front, and only from there (the
## Pallbearer's slab, docs/milestones/graveyard.md; the Castaway's parasol, docs/milestones/third-place.md):
## its sides and its back are open.
##
## - **What it stops:** the shots of other teams that come into the wedge `half_arc` degrees either
##   side of the body's aim, within `reach` of its middle (`Actor.body_offset`), each as a shield
##   stops one (`Projectiles.block_shot`), with no charges to spend. A blade, a slam or a pool is none
##   and passes. With `stops_beams` a ray (a beam, a zap, a chain's jump) and everything else that is shot (a
##   saw disc, wisps, a chakram, a jet, a pulse) ends at it too (`ShotFronts`, laid each step it is up); with `lands_past` what falls from above does not.
## - **It turns the body slowly:** the aim follows what the controller asks at `turn_speed` degrees a
##   second (`turned`), whoever drives the body, so walking round it works.
## - **It is put down to cast:** from the moment the body winds up a cast until `open_time` seconds
##   after the cast is over (or broken by a stagger), it is down and stops nothing. Going down and
##   coming up again each take `move_time`; it stops shots while it is more than half up. With `shut_by`
##   only the casts of the staffs that wind up one of those cues (`StaffBase.wind_cue`, the name a gesture
##   goes by too) put it down: such a staff has a wind-up. A wind-up of another staff ends that, so it opens
##   for the next cast.
## - **A phase may say** (`EnemyPhase.front`): open from now on, shut, or gone (it stops nothing, and turns as any
##   body). A dazed body's is down with `drops_dazed`.
## - **Shut, its body staggers sooner:** what fills its stagger meter counts `shut_stagger` times.
##
## The aim and the clocks run at the body's pace: a chill slows them, a freeze holds them.
## Its look is a `TurnedPart` (`BodyView.guard_up`) or a `CanopyBody` (`BodyView.guard_shut` too).

const ActorsScript := preload("res://core/actors/actors.gd")
const VIEW: Array[StringName] = [&"stops", &"stop_at"]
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
## It stops beams too.
@export var stops_beams: bool = false
## What falls from above (Skyfall) lands past it.
@export var lands_past: bool = false
## Up, it stops its body's own shots too: those that come home to it (Return) from any side, as a parasol its
## thrown ribs, and any other from its front.
@export var catches_own: bool = false
## The wind-up cues of the staffs whose casts put it down (none: every cast does).
@export var shut_by: Array[StringName] = []
## It is down while its body is dazed.
@export var drops_dazed: bool = false
## How many times over a stagger fills while it is down.
@export_range(1.0, 10.0) var shut_stagger: float = 1.0
## The cue shown where it stops a shot.
@export var block_cue: StringName = &"shield_block"

## How far up it is (1 up, 0 down), and the seconds it stays down yet.
var up: float = 1.0
var open_left: float = 0.0
## What its body's phase says of it, and whether a cast that puts it down still works from the hand.
var mode: EnemyPhase.Front = EnemyPhase.Front.OPEN
var _by_cast: bool = false
## Drawn only: how many it stopped so far, and where the last one was (the world).
var stops: int = 0
var stop_at: Vector2 = Vector2.ZERO


## The aim after `delta` seconds of turning from `from` toward `wanted` (any length above 0).
func turned(from: Vector2, wanted: Vector2, delta: float) -> Vector2:
	if mode == EnemyPhase.Front.GONE:
		return wanted.normalized()
	var off: float = DMath.angle_to(from, wanted)
	var most: float = deg_to_rad(turn_speed) * delta * _pace()
	if absf(off) <= most:
		return wanted.normalized()
	return DMath.rotated(from, signf(off) * most).normalized()


## The phase that begins says how it is from now on.
func take_phase(front: EnemyPhase.Front) -> void:
	if front != EnemyPhase.Front.KEEP:
		mode = front


## How far shut it is (0 open or gone, 1 shut), for its look.
func shut() -> float:
	return 0.0 if mode == EnemyPhase.Front.GONE else 1.0 - up


## True while it stops shots.
func is_guarding() -> bool:
	return up > STOPS_FROM and mode != EnemyPhase.Front.GONE and not actor.is_down() and not actor.is_out_of_reach() and not actor.is_polymorphed()


func step(delta: float) -> void:
	var paced: float = delta * _pace()
	var dazed: bool = drops_dazed and actor.combat != null and actor.combat.own_dazed(actor, actor.id)
	var put_down: bool = _is_put_down()
	if put_down:
		open_left = open_time
	else:
		open_left = maxf(open_left - paced, 0.0)
	var stays_up: bool = mode == EnemyPhase.Front.OPEN and not put_down and open_left <= 0.0 and not dazed
	# A daze holds the body's own pace at 0; what it lets fall falls all the same.
	up = move_toward(up, 1.0 if stays_up else 0.0, (delta if dazed else paced) / maxf(move_time, 0.001))
	if shut_stagger != 1.0 and actor.combat != null:
		actor.combat.set_stagger_rate(actor, shut_stagger if mode != EnemyPhase.Front.GONE and up <= STOPS_FROM else 1.0)
	var guards: bool = is_guarding()
	if guards:
		_stop_shots(delta)
	if stops_beams and actor.projectiles != null and actor.id != ActorsScript.NONE:
		_stop_beams(guards)


func detach() -> void:
	if stops_beams and actor.projectiles != null and is_instance_valid(actor.projectiles):
		actor.projectiles.fronts.lift(actor.id)


## The body grew or shrank by `factor` (`Actor.set_size`).
func scale_by(factor: float) -> void:
	reach *= factor


func at_rest() -> bool:
	return up >= 1.0 and open_left <= 0.0 and mode == EnemyPhase.Front.OPEN and not _by_cast


func _pace() -> float:
	return actor.combat.own_pace(actor, actor.id) if actor.combat != null else 1.0


## Whether a cast of its body's puts it down now: any, or with `shut_by` one of those, from its wind-up until
## nothing of it works from the hand any more.
func _is_put_down() -> bool:
	var caster: Caster = actor.caster
	if caster == null:
		return false
	if shut_by.is_empty():
		return caster.is_casting()
	var other: bool = false
	for at in caster.staff_count:
		if caster.is_winding(at):
			var staff: StaffBase = caster.staff_of(at)
			if staff != null and shut_by.has(staff.wind_cue):
				_by_cast = true
				return true
			other = true
	if other or (_by_cast and not caster.is_casting()):
		_by_cast = false
	return _by_cast


## The rays' side of it: laid where it is now for the next step's beams while it is up, lifted as it goes
## down; and the moment of a beam it stopped since.
func _stop_beams(guards: bool) -> void:
	var fronts: ShotFronts = actor.projectiles.fronts
	var middle: Vector2 = actor.place() + actor.body_offset
	var struck: Vector2 = fronts.take_struck(actor.id)
	if struck.is_finite():
		_show_stop(struck, middle)
	if guards:
		fronts.lay(actor.id, actor.team(), middle, actor.aim, deg_to_rad(half_arc), reach)
	else:
		fronts.lift(actor.id)


func _show_stop(at: Vector2, middle: Vector2) -> void:
	stops += 1
	stop_at = at
	if actor.events != null:
		actor.events.cue_shown.emit(actor.id, block_cue, at, (at - middle).normalized(), 0.0, Color.WHITE, 0)


func _stop_shots(delta: float) -> void:
	if actor.projectiles == null or actor.id == ActorsScript.NONE:
		return
	var middle: Vector2 = actor.place() + actor.body_offset
	# Most steps no shot is near: the threat to a body is asked of a grid, the wedge of every shot.
	# With `catches_own` no shot is left out of the question, its body's own neither.
	var team: int = ActorsScript.NONE if catches_own else actor.team()
	if actor.projectiles.threat(middle, reach, team, ActorsScript.NONE if catches_own else actor.id, delta * STEPS_AHEAD) < 0.0:
		return
	if catches_own:
		_catch_own(middle, delta)
	var arc: float = deg_to_rad(half_arc)
	for i in actor.projectiles.shots_in_wedge(actor.id, middle, actor.aim, 1, -arc, arc, reach, delta):
		var slot: int = actor.projectiles.guard_slots[i]
		if lands_past and is_finite(actor.projectiles.get_floor_of(slot)):
			continue
		var at: Vector2 = actor.projectiles.get_position_of(slot)
		if not _comes_from_front(at - middle, actor.projectiles.get_velocity_of(slot), actor.projectiles.get_radius_of(slot)):
			continue
		if actor.projectiles.block_shot(slot, actor.id, 0):
			_show_stop(at, middle)


func _catch_own(middle: Vector2, delta: float) -> void:
	for i in actor.projectiles.shots_coming_back(actor.id, middle, reach, delta):
		var slot: int = actor.projectiles.guard_slots[i]
		if lands_past and is_finite(actor.projectiles.get_floor_of(slot)):
			continue
		if not actor.projectiles.is_coming_home(slot) and not _comes_from_front(actor.projectiles.get_position_of(slot) - middle, actor.projectiles.get_velocity_of(slot), actor.projectiles.get_radius_of(slot)):
			continue
		var at: Vector2 = actor.projectiles.get_position_of(slot)
		if actor.projectiles.block_shot(slot, actor.id, 0):
			_show_stop(at, middle)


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
