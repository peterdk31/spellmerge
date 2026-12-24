class_name FadeAway
extends ActorComponent
## Vanishing: fading out, gone, and in again where its glow was steered (graveyard GY13; the owner,
## 2026-12-22), by the numbers of a `FadeMove`. A wizard has this part in its scene, an enemy from its
## actor when it wears a relic (`EnemyBase.relics`); a relic's use starts it (`VanishUse`). From there the
## body runs it to its end by itself, whoever drives it.
##
##     OUT   it stands where it is and fades. It casts nothing, and is still hit and touched as ever.
##           The beams it holds end as it starts (`Spells.let_go`): none burns on from a body that is
##           no longer all there. Its time runs at the body's pace (`Combat.own_pace`): a chill stretches it, a freeze or a
##           daze holds it. A phase that begins, or the body going down, calls it off (`cancel`).
##     GONE  it is out of everyone's reach (`Actor.is_gone`): nothing hits, touches, homes on or targets
##           it and it touches nothing, as a body in the air (`Actor.is_out_of_reach`), and what is on it
##           (its statuses, its stagger) stands still. What it held (an orbit, a swing) ended
##           quietly as it went. A glow shows where it is, and whoever drives it steers that with its walk.
##     IN    it is back: hit and touched from the first step, standing and casting nothing until whole.
##
## **The glow goes where its body could walk** ("Vanish should not allow walking over pits"): it is the
## body itself that walks unseen, so walls, shut doors, sealed fights, props and a pit's lip stop it as
## they stop a walk, and one that hovers crosses props and pits. Its hover's time runs on meanwhile: ending
## over a pit it ends the vanish there (`end_here`) and the body falls. Whoever asks where a body stands to
## let it take, open, enter or press something asks `Actor.is_present`, which a gone one is not.
##
## All of it is state but nothing here is drawn: the views read `shown` and `glow` through the body's
## view row (`BodyView.fade_shown`, `fade_glow`).

##
## **Under the ground** (`BurrowMove`, an attack's: `AttackPlan.burrows`): nobody steers it. It is moved to a door its
## body dug (`Digs`), the ground shaking there before it is up; with none left it comes up where it is, dazed.

enum Stage { NONE, OUT, GONE, IN }

var stage: Stage = Stage.NONE
## The move under way or last made, and its stage's seconds left.
var move: FadeMove = null
var left: float = 0.0
## The way whoever drives the body steers its glow this step (its walk, at most 1 long).
var steer: Vector2 = Vector2.ZERO
## The door it went under at and the one it comes up at, by their actor ids (NONE: none yet).
var went_by: int = Digs.ActorsScript.NONE
var door: int = Digs.ActorsScript.NONE


## True when it could start `asked` now. Not while a card moves it, nor while it
## glides where it is led (an add circling its caller).
func ready_for(asked: FadeMove) -> bool:
	if asked == null or stage != Stage.NONE:
		return false
	return not actor.is_down() and not actor.is_dying() and not actor.is_out_of_reach() and not (actor.mover != null and (actor.mover.is_moving() or actor.mover.gliding))


## Start `asked`: returns false, with nothing changed, when it may not.
func start(asked: FadeMove) -> bool:
	if not ready_for(asked):
		return false
	move = asked
	door = Digs.ActorsScript.NONE
	went_by = actor.digs.nearest(asked as BurrowMove) if asked is BurrowMove and actor.digs != null else Digs.ActorsScript.NONE
	_enter(Stage.OUT, asked.out_seconds)
	_let_go()
	if actor.data != null:
		actor.show_cue(actor.data.vanish_cue)
	return true


## Call off one that has not gone yet: the body stays, and shows again from as far as it had faded (so
## it never comes back in one jump). One that is gone or coming back runs to its end.
func cancel() -> void:
	if stage != Stage.OUT:
		return
	var lost: float = 1.0 - shown()
	_enter(Stage.IN, move.in_seconds * lost)


## The body was placed anew (`Actor.placed`): whatever was under way is over.
func drop() -> void:
	if stage == Stage.NONE:
		return
	var was_gone: bool = is_gone()
	_end()
	if was_gone:
		actor.air_changed()


## True while the body is nowhere: from when it is faded out until it starts to fade in.
func is_gone() -> bool:
	return stage == Stage.GONE


## Whether its move is one under the ground: it sinks and rises, and no glow shows where it is.
func is_under() -> bool:
	return stage != Stage.NONE and move is BurrowMove


## Under the ground: the door it comes up at is drawn as its warning is due, and drawn again if that is shut. Returns
## true when there is none left: it came up where it is, stuck.
func _seek_door() -> bool:
	var under := move as BurrowMove
	if door != Digs.ActorsScript.NONE and actor.digs.is_door(door, under):
		return false
	if door == Digs.ActorsScript.NONE and left > under.warns:
		return false
	door = actor.digs.draw(under, went_by)
	if door == Digs.ActorsScript.NONE:
		end_here()
		if actor.combat != null:
			actor.combat.daze(actor, under.stuck_seconds, under.stuck_takes)
		actor.show_cue(under.stuck_cue)
		return true
	left = maxf(left, under.warns)
	actor.set_place(actor.digs.spot(door, under))
	actor.show_cue(under.warn_cue)
	return false


## The velocity its glow goes at now.
func glow_velocity() -> Vector2:
	return steer * move.steer_speed if is_gone() else Vector2.ZERO


## How far its glow can still go, in pixels (0 while it is not gone).
func reach_left() -> float:
	return left * move.steer_speed if is_gone() else 0.0


## It ends where it is now, its body coming back at once: the ground is lost under it.
func end_here() -> void:
	if is_gone():
		_enter(Stage.IN, move.in_seconds)
		actor.air_changed()
		if actor.data != null:
			actor.show_cue(actor.data.appear_cue)


## True from its start until it is whole again.
func is_fading() -> bool:
	return stage != Stage.NONE


## One step of `delta` seconds: its clocks, and the intent of whoever drives the body while it fades.
func step(delta: float) -> void:
	if stage == Stage.NONE:
		return
	if stage == Stage.OUT and actor.is_down():
		cancel()
		return
	steer = actor.intent.move.limit_length(1.0) if is_gone() and not is_under() else Vector2.ZERO
	actor.intent.clear()
	if stage == Stage.OUT:
		# A cast that was still winding up may let one out.
		_let_go()
	var pace: float = 1.0
	if stage == Stage.OUT and actor.combat != null:
		pace = 0.0 if actor.combat.own_dazed(actor, actor.id) else actor.combat.own_pace(actor, actor.id)
	left -= delta * pace
	if is_gone() and is_under() and _seek_door():
		return
	if left > 0.0:
		return
	match stage:
		Stage.OUT:
			_enter(Stage.GONE, move.glow_seconds)
			actor.air_changed()
		Stage.GONE:
			end_here()
		Stage.IN:
			_end()


## How much of the body shows, 0 (gone) to 1 (whole). For looks.
func shown() -> float:
	match stage:
		Stage.OUT:
			return clampf(left / maxf(move.out_seconds, 0.001), 0.0, 1.0)
		Stage.GONE:
			return 0.0
		Stage.IN:
			return clampf(1.0 - left / maxf(move.in_seconds, 0.001), 0.0, 1.0)
	return 1.0


## How far the glow has come to its end, 0 to 1 (0 while there is none). For looks.
func glow() -> float:
	return clampf(1.0 - left / maxf(move.glow_seconds, 0.001), 0.0, 1.0) if stage == Stage.GONE else 0.0


## How far the ground is stirred where it comes up, 0 (still) to 1 (as it breaks out, and until it is whole). For looks.
func stirs() -> float:
	if door == Digs.ActorsScript.NONE or not is_under() or stage == Stage.OUT:
		return 0.0
	return clampf(1.0 - left / (move as BurrowMove).warns, 0.0, 1.0) if stage == Stage.GONE else 1.0


## What it comes up out of (`BurrowMove.earth`). For looks.
func earth() -> StringName:
	return (move as BurrowMove).earth if is_under() else &""


## The body's beams end.
func _let_go() -> void:
	if actor.spells != null:
		actor.spells.let_go(actor.id)


func _enter(next: Stage, seconds: float) -> void:
	stage = next
	left = seconds


func _end() -> void:
	_enter(Stage.NONE, 0.0)
	steer = Vector2.ZERO
