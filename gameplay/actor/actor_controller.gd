class_name ActorController
extends Node
## What drives an actor (actors G4, docs/milestones/M2-actors.md, "The actor"): the base of the
## player's controller (gameplay/player, the seat and its input) and the AI's (gameplay/ai). One
## controller drives an actor at a time; the actor's own is its `home_controller`, and
## `Actor.drive` hands it a guest (possess, G9).
##
## A controller only writes the actor's intent (`actor.intent`) in `think`; it never moves the
## body, casts or touches health itself. The actor's team and seat are its driver's: the actor
## table (`core/actors`) follows every change of driver.
##
## A subclass overrides `think`, and `started`/`stopped` when it keeps state about the actor it
## drives (an AI's target and windup start over when it comes back), `bind`/`unbind` when it hears
## the signals of the actor it drives (connected there only, so a restored snapshot moves them:
## `rebuild_derived`), `set_aside` when it keeps
## state about another controller taking its actor (possess, G9), and `watch_home` when it reads
## its own body while it is away (a seat set aside shows its own wizard on its panel).
##
## `driving` is the actor it drives now (null for none), kept by `Actor.drive` only: a controller
## drives at most one actor, and handing it to another takes it off the first.
##
## Possess (G9, `possession.gd`): `possessions` are the bodies it possesses, oldest first. It
## drives the oldest; the others are driven by puppets (`PuppetController`) that copy its intent.
## `home_actor` is the body whose home controller it is, and `leader()` the controller a
## possession cast from the body it drives belongs to (a puppet's is its leader's).

const ActorsScript := preload("res://core/actors/actors.gd")

## Whom it aims at (`Actors.TEAM_WIZARDS`, `Actors.TEAM_ENEMIES`, ...). Teams are for aim only.
@export var team: int = ActorsScript.TEAM_ENEMIES
## The human seat (0-3) it is, or -1 for none (an AI).
@export var seat: int = ActorsScript.NONE

## State as who they point at: the bodies it drives and is home to, never entered (core/sim/README.md;
## a controller's own list is REFS, so this one is named after the base).
const REFS_CONTROLLER: Array[StringName] = [&"driving", &"home_actor"]
## Not state: the body whose signals it hears now (`bind`), which its connections are; set up again
## from `driving` (`rebuild_derived`).
const DERIVED_CONTROLLER: Array[StringName] = [&"_bound"]

## The actor it drives now, or null. Set by `Actor.drive` (and the home actor's `_ready`) only.
var driving: Actor = null
## The actor whose home controller it is (set by that actor's `_ready`), or null.
var home_actor: Actor = null
## The possessions it holds, oldest first (kept by `Possession` only).
var possessions: Array[Possession] = []
## The body whose signals it hears now (`bind`), or null.
var _bound: Actor = null


## The body it is a child of enters play in the tick's steps, its node not yet in the tree
## (`Actor.enter_play`, perf plan change 4): what it does as its node enters the tree, done now
## (none here; the AI finds its Entities).
func entering_play() -> void:
	pass


## The body it is a child of leaves play in the tick's steps, its node still in the tree or never yet in
## it (`Actor.leave_play`, `tree_refused`): what it does as its node leaves the tree, done now (none
## here; the AI forgets its body's entities).
func leaving_play() -> void:
	pass


## The body it is a child of dies while it is away possessing, and it moves on to `parent` (`Actor.die`):
## at once for the simulation, its node after the tick's steps. What it does as its node leaves the
## body and enters `parent`, done now (none here; the AI forgets its body's entities).
func moving_on(_parent: Node) -> void:
	pass


## Write `actor.intent` for this step (`delta` seconds). The base wants nothing.
func think(_actor: Actor, _delta: float) -> void:
	pass


## It starts driving `actor` (its home actor's `_ready`, or a `drive`).
func started(_actor: Actor) -> void:
	pass


## It stops driving `actor` (a `release`, or a guest taking over).
func stopped(_actor: Actor) -> void:
	pass


## It hears the signals of `actor`, the body it starts driving, and nothing else changes. A
## subclass that hears the body it drives connects them here (after the base's) and calls it from
## its `started`, so a restored snapshot can move them (`rebuild_derived`) without a fresh start.
func bind(actor: Actor) -> void:
	_bound = actor


## It stops hearing `actor`: a subclass disconnects here (before the base's) and calls it from its
## `stopped`.
func unbind(actor: Actor) -> void:
	if _bound == actor:
		_bound = null


## A snapshot restored (online-ready N10, core/sim/snapshot.gd): it hears the body it drives now,
## which may be another than before (a possession restored into a world without it).
func rebuild_derived() -> void:
	if _bound == driving:
		return
	if _bound != null and is_instance_valid(_bound):
		unbind(_bound)
	_bound = null
	if driving != null and is_instance_valid(driving):
		bind(driving)


## True while it winds up a cast it has committed to (an AI's telegraph): the face's furious
## brows (`Face`). The base never does.
func is_telegraphing() -> bool:
	return false


## How far through that wind-up it is, 0 as it starts to 1 as the cast leaves (0 while it winds up
## none): what the body's look shows it by (`BodyView.telegraph_progress`). The base never does.
func telegraph_progress() -> float:
	return 0.0


## True while it stands through a boss's phase change (an AI's TRANSITION) or is held by its adds: the body's pose
## (`BodyView.is_transitioning`). The base never does.
func is_transitioning() -> bool:
	return false


## True while its body lies in wait, a thing of the place's to the eye (an AI's `AIProfile.wakes_within`;
## `BodyView.is_lying`). The base never does.
func is_lying() -> bool:
	return false


## The element that floor lends to what it winds up now, on its way to what it aims at (a flower bed the body
## shoots across, `AIProfile.seeks_beds`; `BodyView.lent`): &"" for none. The base's is none.
func lent() -> StringName:
	return &""


## A boss's phase began on `actor`, the actor it drives (`Phases`): an AI stands through the
## transition and takes the phase's profile. The base does nothing.
func phase_started(_actor: Actor, _phase: EnemyPhase) -> void:
	pass


## Whether what it drives has still to begin the first attack of the phase in play: the seconds its health waits
## (`EnemyPhase.health_waits`) run from that attack on. The base waits for none.
func is_yet_to_attack() -> bool:
	return false


## The gesture of what it winds up now (empty: none, or it has no name): the wind-up cue of the staff the telegraph is for
## (`telegraph_staff`, `StaffBase.wind_cue`), in the hand or planted. Said by who drives the body, never guessed from the
## staff on show: what casts on by itself moves no body, and what is shown in the hand decides only that.
func winds_by() -> StringName:
	if driving == null or driving.caster == null or not is_telegraphing():
		return &""
	var staff: StaffBase = driving.caster.staff_of(telegraph_staff())
	return staff.wind_cue if staff != null else &""


## The gesture it does while it is open after an attack (`AttackOpening.cue`; empty: it is not), and how far through it
## it is (0 to 1): what the body's look shows it by (`BodyView.opens_by`). The base is never open.
func opens_by() -> StringName:
	return &""


func open_progress() -> float:
	return 0.0


## The staff a committed cast is wound up on (the telegraph's; 0 in the base).
func telegraph_staff() -> int:
	return 0


## A possession took `actor`, the actor it drove, for `seconds`; it drives nothing meanwhile
## (`stopped` came first). It is handed back with `started`. The base does nothing.
func set_aside(_actor: Actor, _seconds: float) -> void:
	pass


## Called each step of `home`, the actor whose home controller this is, while it does not drive
## it (it drives another actor, or another controller drives `home`; possess). Read only: it never
## writes the intent. The base does nothing.
func watch_home(_home: Actor, _delta: float) -> void:
	pass


## The controller whose possession a hit cast from the body it drives starts: itself.
func leader() -> ActorController:
	return self


## True when `body` is one of the bodies it possesses.
func possesses(body: Actor) -> bool:
	for possession in possessions:
		if possession.target == body:
			return true
	return false


## End every possession it holds, newest first (its home body leaves the tree with it).
func end_possessions() -> void:
	for at in range(possessions.size() - 1, -1, -1):
		if at < possessions.size():
			possessions[at].end()
