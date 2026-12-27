class_name Polymorph
extends ActorComponent
## Being something else for a while: a sheep (the Polymorph card; the owner, 2026-12-27: "turns anyone hit
## into a slow walking sheep with no abilities for 5 sec"), by the numbers of a `PolymorphKind`. A body gets
## this part when it is first turned (`Actor.polymorpher`), whoever drives it, and keeps it.
##
##     ON     whoever drives it walks it, slowly (`Mover` asks `walk_speed`). It casts nothing and uses no item
##            (`Actor.holds_casts`, `ItemUses.refusal`), its touch hurts nobody and its front stops nothing. What
##            it held ended as it turned (`_let_go`); what had left its hand goes on. It is hurt, pushed, slowed
##            and frozen as ever, falls as ever, keeps its health, statuses and place, and dies as itself.
##     GUARD  it is itself again, and nothing turns it for `guard_seconds`.
##
## **Never longer than its kind says:** its time is the simulation's, whatever holds the body (a freeze, a
## hit-stop), and a hit while it is on or guarded adds nothing. Going down or being placed in another room
## ends it (`end`, `drop`).
##
## **Who turns** (`can_turn`): any body with a life of its own, an elite for less long. Not a boss or a mini
## boss, a prop, or what belongs to somebody (a totem, a soul, a ghost). What cannot turn is still hit;
## the hit leaves only wool. Whether a hit lands at all is Combat's, as for every hit.
##
## All of it is state and nothing here is drawn: the looks read it through the body's view row
## (`BodyView.sheep_*`).

const ActorsScript := preload("res://core/actors/actors.gd")

## What it is turned into (null: it is itself), the seconds of that in all and left, and of the guard after.
var kind: PolymorphKind = null
var seconds: float = 0.0
var left: float = 0.0
var guard: float = 0.0
## Whether it runs now (an AI's, frightened).
var runs: bool = false
## Its hand is still to be emptied: at its own step, never inside the hit that turned it.
var _lets_go: bool = false


## One made in play (`Actor.polymorpher`) and made again by a snapshot was never set up: its body is its parent.
func _enter_tree() -> void:
	if actor == null:
		actor = get_parent() as Actor


## Turn `body` into `kind`, or leave only wool on it. Returns whether it turned.
static func turn(body: Actor, into: PolymorphKind) -> bool:
	if not can_turn(body):
		body.show_cue(into.refused_cue)
		return false
	body.polymorpher()._begin(into)
	return true


static func can_turn(body: Actor) -> bool:
	if body.prop != null or body.belongs_to != ActorsScript.NONE or body.is_dying() or body.is_down():
		return false
	if body.data != null and (body.data.boss or body.data.is_mini_boss()):
		return false
	return body.polymorph == null or (body.polymorph.kind == null and body.polymorph.guard <= 0.0)


func is_on() -> bool:
	return kind != null


## It is nobody else and guards nothing: nothing of it is left to count.
func at_rest() -> bool:
	return kind == null and guard <= 0.0


## How fast it walks, `own` being its body's own speed.
func walk_speed(own: float) -> float:
	return kind.pace_of(own, runs) if kind != null else own


## Whether it trembles: it is itself again soon.
func is_warning() -> bool:
	return kind != null and left <= kind.warns


## Seconds since it turned (0 while it is itself).
func age() -> float:
	return seconds - left if kind != null else 0.0


## Its time, `delta` seconds of the simulation's, whatever holds its body (`Actor.step` asks first).
func count(delta: float) -> void:
	if kind == null:
		guard = maxf(guard - delta, 0.0)
		return
	if actor.is_downed() or actor.is_dying():
		end()
		return
	if _lets_go:
		_let_go()
	var warned: bool = is_warning()
	left -= delta
	if left <= 0.0:
		end()
	elif not warned and is_warning():
		actor.show_cue(kind.warn_cue)


## It is itself again, now.
func end() -> void:
	if kind == null:
		return
	var was: PolymorphKind = kind
	drop()
	guard = was.guard_seconds
	actor.show_cue(was.back_cue)


## The body was placed anew (`Actor.placed`): it is itself, quietly, and may be turned again.
func drop() -> void:
	guard = 0.0
	if kind == null:
		return
	kind = null
	seconds = 0.0
	left = 0.0
	runs = false
	_lets_go = false
	_touches(true)
	actor.view_due = true


func _begin(into: PolymorphKind) -> void:
	kind = into
	seconds = into.elite_seconds if actor.is_elite() else into.seconds
	left = seconds
	runs = false
	_lets_go = true
	if actor.spells != null:
		# What it winds up breaks at once, as a stagger breaks it, before it can leave.
		actor.spells.interrupt_winds(actor.id)
	_touches(false)
	actor.view_due = true
	actor.show_cue(into.turn_cue)


## All it holds or does ends: its moves, its fade out, how it lies in wait, whom it possesses, and what its
## hand still holds or would still cast (`Spells.empty_hand`).
func _let_go() -> void:
	_lets_go = false
	if actor.mover != null:
		actor.mover.stop()
	if actor.fade != null:
		actor.fade.cancel()
	if actor.ambush != null:
		actor.ambush.cancel()
	if actor.home_controller != null:
		actor.home_controller.end_possessions()
	if actor.caster != null:
		actor.caster.forget_waits()
	if actor.spells != null:
		actor.spells.empty_hand(actor.id)


## Its touch hurts as its data says (`on`), or nobody.
func _touches(on: bool) -> void:
	if actor.combat != null and actor.contact != null:
		actor.combat.set_contact(actor, actor.contact.damage if on else 0)
