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
## **Under the ground** (`UnderMove`) it is the same walk, unseen, but on the floor alone: no hover and no walk over the
## void carries it there (`goes_under`).
##
## - The Burrow card's (`go_under`, `Tunnel`) is steered, lasts as its cards say and ends as its button is let go. Its foes
##   see the earth move, so they still go for it (`is_hidden`).
## - An attack's (`BurrowMove`, `AttackPlan.burrows`) nobody steers. It is moved to a door its body dug (`Digs`), the
##   ground shaking there before it is up; with none left it comes up where it is, dazed.

enum Stage { NONE, OUT, GONE, IN }

var stage: Stage = Stage.NONE
## The move under way or last made, and its stage's seconds left.
var move: FadeMove = null
var left: float = 0.0
## The seconds the move under way is gone in all, and the pixels a second it is steered at (its move's, or its cards').
var gone_seconds: float = 0.0
var gone_speed: float = 0.0
## The Burrow cards it goes under the ground for (null: none yet).
var tunnel: Tunnel = null
## Seconds until a card may take it under again (`SpellLimits.BURROW_REST`), whichever of its staffs or payloads asks.
var tired: float = 0.0
## The way whoever drives the body steers its glow this step (its walk, at most 1 long).
var steer: Vector2 = Vector2.ZERO
## The door it went under at and the one it comes up at, by their actor ids (NONE: none yet).
var went_by: int = Digs.ActorsScript.NONE
var door: int = Digs.ActorsScript.NONE


## One made in play (`Actor.vanisher`) and made again by a snapshot was never set up: its body is its parent.
func _enter_tree() -> void:
	if actor == null:
		actor = get_parent() as Actor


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
	_begin(asked, asked.glow_seconds, asked.steer_speed)
	return true


## A Burrow card asks it under the ground for `seconds` in all, steered at `speed` (`Tunnel`). Under way already, it
## is one way under for both. Where it cannot go under, or is coming up or just came, it says so at once from where it stands.
func go_under(speed: float, seconds: float, tag: int) -> void:
	if tunnel == null:
		tunnel = Tunnel.new()
	var under_way: bool = tunnel.is_on() and (stage == Stage.OUT or stage == Stage.GONE)
	if not under_way and not _may_go_under():
		tunnel.answer(actor, tag)
		return
	tunnel.ask(tag)
	if not under_way:
		_begin(Tunnel.MOVE, maxf(seconds - Tunnel.MOVE.out_seconds, Tunnel.LEAST_UNDER), speed)


## Whether a card may take it under where it stands: rested since the last one, on its feet, on floor that is no prop's ground, pit or void.
func _may_go_under() -> bool:
	if stage != Stage.NONE or tired > 0.0 or not actor.is_present() or actor.is_dying() or actor.is_airborne():
		return false
	var grid: RoomGrid = actor.projectiles.grid() if actor.projectiles != null else null
	var at: Vector2 = actor.place()
	return grid == null or not (grid.is_void(at) or grid.is_hole(at) or grid.over_ground(at, actor.wall_radius()))


func _begin(asked: FadeMove, seconds: float, speed: float) -> void:
	move = asked
	gone_seconds = seconds
	gone_speed = speed
	door = Digs.ActorsScript.NONE
	went_by = actor.digs.nearest(asked as BurrowMove) if asked is BurrowMove and actor.digs != null else Digs.ActorsScript.NONE
	_enter(Stage.OUT, asked.out_seconds)
	_let_go()
	if actor.data != null and not is_tunnelling():
		actor.show_cue(actor.data.vanish_cue)


## Call off one that has not gone yet: the body stays, and shows again from as far as it had faded (so
## it never comes back in one jump). One that is gone or coming back runs to its end.
func cancel() -> void:
	if stage != Stage.OUT:
		return
	if tunnel != null:
		tunnel.forget()
	var lost: float = 1.0 - shown()
	_enter(Stage.IN, move.in_seconds * lost)


## The body was placed anew (`Actor.placed`): whatever was under way is over.
func drop() -> void:
	if stage == Stage.NONE:
		return
	var was_gone: bool = is_gone()
	if tunnel != null:
		tunnel.forget()
	_end()
	if was_gone:
		actor.air_changed()


## True while the body is nowhere: from when it is faded out until it starts to fade in.
func is_gone() -> bool:
	return stage == Stage.GONE


## Whether its move is one under the ground: it sinks and rises, and no glow shows where it is.
func is_under() -> bool:
	return stage != Stage.NONE and move is UnderMove


## Whether it walks under the ground now: on the floor alone.
func goes_under() -> bool:
	return stage == Stage.GONE and move is UnderMove


## Whether a Burrow card has it under way.
func is_tunnelling() -> bool:
	return tunnel != null and tunnel.is_on()


## Whether `step` takes every step's intent for its own way (a glow's steering, a Burrow's button) and leaves none to stand
## for the next: whoever drives the body must say it anew each step.
func takes_intent() -> bool:
	return is_gone() or is_tunnelling()


## Whether nobody knows where it is: gone, but for a Burrow, whose earth shows its way.
func is_hidden() -> bool:
	return stage == Stage.GONE and not is_tunnelling()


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
		end_here(under.stuck_cue)
		if actor.combat != null:
			actor.combat.daze(actor, under.stuck_seconds, under.stuck_takes)
		return true
	left = maxf(left, under.warns)
	actor.set_place(actor.digs.spot(door, under))
	actor.show_cue(under.warn_cue)
	return false


## The velocity its glow goes at now.
func glow_velocity() -> Vector2:
	return steer * gone_speed if is_gone() else Vector2.ZERO


## How far its glow can still go, in pixels (0 while it is not gone).
func reach_left() -> float:
	return left * gone_speed if is_gone() else 0.0


## It ends where it is now, its body coming back at once: the ground is lost under it.
## `cue` is shown in place of its `appear_cue`, when it comes back in a way of its own (stuck).
func end_here(cue: StringName = &"") -> void:
	if is_gone():
		_enter(Stage.IN, move.in_seconds)
		actor.stand_clear()
		actor.air_changed()
		if is_tunnelling():
			tired = SpellLimits.BURROW_REST
			tunnel.come_up(actor)
		elif actor.data != null:
			actor.show_cue(cue if cue != &"" else actor.data.appear_cue)


## True from its start until it is whole again.
func is_fading() -> bool:
	return stage != Stage.NONE


## One step of `delta` seconds: its clocks, and the intent of whoever drives the body while it fades.
func step(delta: float) -> void:
	tired = maxf(tired - delta, 0.0)
	if stage == Stage.NONE:
		return
	if stage == Stage.OUT and actor.is_down():
		cancel()
		return
	steer = actor.intent.move.limit_length(1.0) if is_gone() and not move is BurrowMove else Vector2.ZERO
	var called_up: bool = is_tunnelling() and tunnel.let_go(actor.intent)
	actor.intent.clear()
	if stage == Stage.OUT:
		# A cast that was still winding up may let one out.
		_let_go()
	var pace: float = 1.0
	if stage == Stage.OUT and actor.combat != null:
		pace = 0.0 if actor.combat.own_dazed(actor, actor.id) else actor.combat.own_pace(actor, actor.id)
	left -= delta * pace
	if is_gone() and move is BurrowMove and _seek_door():
		return
	if called_up and is_gone() and gone_seconds - left >= Tunnel.LEAST_UNDER:
		left = 0.0
	if left > 0.0:
		return
	match stage:
		Stage.OUT:
			if actor.mover != null:
				# What still moved it says where it ended: here.
				actor.mover.stop()
			_enter(Stage.GONE, gone_seconds)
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
	return clampf(1.0 - left / maxf(gone_seconds, 0.001), 0.0, 1.0) if stage == Stage.GONE else 0.0


## How far the ground is stirred where it comes up, 0 (still) to 1 (as it breaks out, and until it is whole). For looks.
func stirs() -> float:
	if door == Digs.ActorsScript.NONE or not is_under() or stage == Stage.OUT:
		return 0.0
	return clampf(1.0 - left / (move as BurrowMove).warns, 0.0, 1.0) if stage == Stage.GONE else 1.0


## What it comes up out of (`UnderMove.earth`). For looks.
func earth() -> StringName:
	return (move as UnderMove).earth if is_under() else &""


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
