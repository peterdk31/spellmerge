class_name Polymorph
extends ActorComponent
## Being something else for a while: a sheep (the Polymorph card; the owner, 2026-12-27: "turns anyone hit
## into a slow walking sheep with no abilities"), by the numbers of a `PolymorphKind`. A body gets
## this part when it is first turned (`Actor.polymorpher`), whoever drives it, and keeps it.
##
## While it is one, whoever drives it walks it, slowly (`Mover` asks `walk_speed`). It casts nothing and uses no
## item (`Actor.holds_casts`, `ItemUses.refusal`), its touch hurts nobody and its front stops nothing. What it
## held ended as it turned (`_let_go`); what had left its hand goes on. It is hurt, pushed, slowed and frozen as
## ever, falls as ever, keeps its health, statuses and place, and dies as itself.
##
## **For how long** is the hit's (the card's by its level, `CarrierCard.turned_seconds`), the same for everyone.
## Its time is the simulation's, whatever holds the body (a freeze, a hit-stop). A hit on one that is a sheep
## already starts the time anew, never on top of what is left, and a shorter one never shortens it. Nothing
## keeps it from being turned again once it is itself (the owner, 2026-12-27: "Don't add the 4 seconds cool
## down"). Going down or being placed in another room ends it (`end`, `drop`).
##
## **Who turns** (`can_turn`): any body with a life of its own. Not a boss or a mini
## boss, a prop, or what belongs to somebody (a totem, a soul, a ghost). What cannot turn is still hit;
## the hit leaves only wool. Whether a hit lands at all is Combat's, as for every hit.
##
## All of it is state and nothing here is drawn: the looks read it through the body's view row
## (`BodyView.sheep_*`).

const ActorsScript := preload("res://core/actors/actors.gd")

## What it is turned into (null: it is itself), the seconds of that since the last hit that turned it, in all
## and left, and those since it first turned.
var kind: PolymorphKind = null
var seconds: float = 0.0
var left: float = 0.0
var age: float = 0.0
## Whether it runs in this step (an AI's, frightened: its grazing says so anew each step).
var runs: bool = false
## Its hand is still to be emptied: at its own step, never inside the hit that turned it.
var _lets_go: bool = false


## One made in play (`Actor.polymorpher`) and made again by a snapshot was never set up: its body is its parent.
func _enter_tree() -> void:
	if actor == null:
		actor = get_parent() as Actor


## Turn `body` into `into` for `for_seconds` from now, or leave only wool on it. Returns whether it is one.
static func turn(body: Actor, into: PolymorphKind, for_seconds: float) -> bool:
	if not can_turn(body):
		body.show_cue(into.refused_cue)
		return false
	var part: Polymorph = body.polymorpher()
	if part.kind == into:
		part._begin_anew(for_seconds)
	else:
		part._begin(into, for_seconds)
	return true


## `turner` turned the player's body `turned` just now: no player itself, it casts nothing for a moment
## (`PolymorphKind.turner_rests`), so nobody is struck helpless by the very one that made it so.
static func spare(turned: Actor, turner: Actor, into: PolymorphKind) -> void:
	if turner != null and turner.caster != null and turned.is_seat_body() and not turner.is_seat_body():
		turner.caster.rest(into.turner_rests)


static func can_turn(body: Actor) -> bool:
	if body.prop != null or body.belongs_to != ActorsScript.NONE or body.is_dying() or body.is_down():
		return false
	return body.data == null or not (body.data.boss or body.data.is_mini_boss())


func is_on() -> bool:
	return kind != null


## How fast it walks, `own` being its body's own speed.
func walk_speed(own: float) -> float:
	return kind.pace_of(own, runs) if kind != null else own


## Whether it trembles: it is itself again soon.
func is_warning() -> bool:
	return kind != null and left <= kind.warns


## Its time, `delta` seconds of the simulation's, whatever holds its body (`Actor.step` asks first).
func count(delta: float) -> void:
	if kind == null:
		return
	if actor.is_downed() or actor.is_dying():
		end()
		return
	if _lets_go:
		_let_go()
	runs = false
	var warned: bool = is_warning()
	left -= delta
	age += delta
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
	actor.show_cue(was.back_cue)


## The body was placed anew (`Actor.placed`): it is itself, quietly.
func drop() -> void:
	if kind == null:
		return
	kind = null
	seconds = 0.0
	left = 0.0
	age = 0.0
	runs = false
	_lets_go = false
	_touches(true)
	actor.view_due = true


## Hit as one it is already: its time from now, and a little wool.
func _begin_anew(for_seconds: float) -> void:
	left = maxf(left, for_seconds)
	seconds = left
	actor.view_due = true
	actor.show_cue(kind.refused_cue)


func _begin(into: PolymorphKind, for_seconds: float) -> void:
	kind = into
	seconds = for_seconds
	left = seconds
	age = 0.0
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
		# Where its dash or leap ends its card strikes nothing: hushed first.
		actor.mover.hush()
		actor.mover.stop()
	if actor.fade != null:
		actor.fade.cancel()
	if actor.ambush != null:
		actor.ambush.cancel()
	if actor.home_controller != null:
		actor.home_controller.end_possessions()
	if actor.caster != null:
		actor.caster.forget_waits()
		actor.caster.hush_souls()
	if actor.spells != null:
		actor.spells.empty_hand(actor.id)


## Its touch hurts as its data says (`on`), or nobody.
func _touches(on: bool) -> void:
	if actor.combat != null and actor.contact != null:
		actor.combat.set_contact(actor, actor.contact.damage if on else 0)
